//! Xác minh danh tính: selfie làm theo một tư thế ngẫu nhiên, người duyệt so với ảnh hồ sơ.
use argon2::password_hash::rand_core::{OsRng, RngCore};
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::{
        notification::{kind, NewNotification},
        verification::{Verification, VerificationState, POSES},
    },
    repositories::{user_repo, verification_repo},
    services::{media, notification_service},
    state::AppState,
};

pub async fn state_for(state: &AppState, me: Uuid) -> AppResult<VerificationState> {
    let pose = POSES[(OsRng.next_u32() as usize) % POSES.len()].to_string();
    Ok(VerificationState { pose, latest: verification_repo::latest(&state.db, me).await? })
}

pub async fn submit(state: &AppState, me: Uuid, pose: &str, selfie: &[u8]) -> AppResult<Verification> {
    if !POSES.contains(&pose) {
        return Err(AppError::bad_request("Tư thế không hợp lệ"));
    }
    let profile = user_repo::get_profile(&state.db, me).await?.ok_or(AppError::Unauthorized)?;
    if profile.verified {
        return Err(AppError::Conflict("Bạn đã được xác minh".into()));
    }
    if profile.photos.is_empty() {
        return Err(AppError::bad_request("Thêm ít nhất một ảnh hồ sơ để đối chiếu trước khi xác minh"));
    }

    let name = media::save_image(state, media::VERIFICATIONS_DIR, selfie).await?;
    match verification_repo::insert(&state.db, me, &name, pose).await {
        Ok(v) => Ok(v),
        Err(e) => {
            media::delete_file(state, media::VERIFICATIONS_DIR, &name).await;
            Err(e)
        }
    }
}

// ───────────── Quản trị (X-Admin-Token) ─────────────

pub async fn review(state: &AppState, id: Uuid, approve: bool, note: Option<String>) -> AppResult<Verification> {
    let note = note.map(|n| n.trim().to_string()).filter(|n| !n.is_empty());
    let mut tx = state.db.begin().await?;
    let v = verification_repo::review(&mut *tx, id, approve, note.as_deref())
        .await?
        .ok_or_else(|| AppError::not_found("Không có yêu cầu đang chờ với id này"))?;
    user_repo::set_verified(&mut *tx, v.user_id, approve).await?;
    tx.commit().await?;

    let (title, body) = if approve {
        ("Đã xác minh danh tính", "Hồ sơ của bạn giờ có dấu xác minh. Đối thủ sẽ tin tưởng bạn hơn.".to_string())
    } else {
        (
            "Xác minh chưa được duyệt",
            note.clone()
                .unwrap_or_else(|| "Ảnh chưa rõ hoặc chưa đúng tư thế. Bạn thử gửi lại nhé.".into()),
        )
    };
    notification_service::notify(
        state,
        NewNotification {
            user_id: v.user_id,
            kind: kind::VERIFICATION,
            title: title.into(),
            body,
            match_id: None,
            bout_id: None,
            actor_id: None,
        },
    )
    .await;
    Ok(v)
}
