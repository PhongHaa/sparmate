use std::collections::HashSet;

use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::user::{MyProfile, UpdateLocationRequest, UpdateProfileRequest, MAX_PHOTOS, UPLOAD_URL_PREFIX},
    realtime::WsEvent,
    repositories::{match_repo, user_repo, verification_repo},
    services::{auth_service, media},
    state::AppState,
};

pub async fn me(state: &AppState, me: Uuid) -> AppResult<MyProfile> {
    user_repo::get_profile(&state.db, me)
        .await?
        // Token hợp lệ nhưng user đã bị xoá
        .ok_or(AppError::Unauthorized)
}

/// Sửa hồ sơ. Với `photos`: dùng để sắp xếp lại / bỏ ảnh. Ảnh tải lên phải đi qua
/// `upload_photo`, nên danh sách mới chỉ được chứa ảnh đã có (hoặc URL ngoài).
pub async fn update(
    state: &AppState,
    me: Uuid,
    mut req: UpdateProfileRequest,
) -> AppResult<MyProfile> {
    req.validate()?;
    let mut removed = Vec::new();
    if let Some(new) = &req.photos {
        let old = user_repo::photos(&state.db, me).await?;
        let old_set: HashSet<&String> = old.iter().collect();
        if new.iter().any(|p| p.starts_with(UPLOAD_URL_PREFIX) && !old_set.contains(p)) {
            return Err(AppError::bad_request("Ảnh không thuộc hồ sơ của bạn"));
        }
        let new_set: HashSet<&String> = new.iter().collect();
        removed = old.iter().filter(|p| !new_set.contains(p)).cloned().collect();
    }

    let profile = user_repo::update_profile(&state.db, me, &req).await?;
    for p in removed {
        media::delete_photo(state, &p).await;
    }
    Ok(profile)
}

/// Tải một ảnh lên cuối album.
pub async fn upload_photo(state: &AppState, me: Uuid, bytes: &[u8]) -> AppResult<MyProfile> {
    if user_repo::photos(&state.db, me).await?.len() >= MAX_PHOTOS {
        return Err(AppError::bad_request(format!("Tối đa {MAX_PHOTOS} ảnh. Xoá bớt rồi thử lại")));
    }
    let name = media::save_image(state, media::PHOTOS_DIR, bytes).await?;
    let path = format!("{UPLOAD_URL_PREFIX}{name}");
    match user_repo::append_photo(&state.db, me, &path, MAX_PHOTOS as i32).await {
        Ok(Some(profile)) => Ok(profile),
        Ok(None) => {
            // Album vừa đầy do request song song.
            media::delete_photo(state, &path).await;
            Err(AppError::bad_request(format!("Tối đa {MAX_PHOTOS} ảnh")))
        }
        Err(e) => {
            media::delete_photo(state, &path).await;
            Err(e)
        }
    }
}

pub async fn update_location(
    state: &AppState,
    me: Uuid,
    req: UpdateLocationRequest,
) -> AppResult<MyProfile> {
    req.validate()?;
    user_repo::update_location(&state.db, me, req.lat, req.lng).await
}

/// Xoá vĩnh viễn tài khoản: hồ sơ, ảnh, quẹt, kèo, tin nhắn, trận, thông báo.
/// Đối thủ đang có kèo được báo realtime để kèo biến mất khỏi danh sách của họ.
pub async fn delete_account(state: &AppState, me: Uuid, password: String) -> AppResult<()> {
    auth_service::verify_password(state, me, password).await?;

    let opponents: Vec<(Uuid, Uuid)> = match_repo::list_for_user(&state.db, me)
        .await?
        .into_iter()
        .map(|m| (m.id, m.opponent_id))
        .collect();
    let photos = user_repo::photos(&state.db, me).await?;
    let selfies = verification_repo::selfie_paths(&state.db, me).await?;

    user_repo::delete(&state.db, me).await?;
    tracing::info!(user_id = %me, "Đã xoá tài khoản");

    for p in photos {
        media::delete_photo(state, &p).await;
    }
    for s in selfies {
        media::delete_file(state, media::VERIFICATIONS_DIR, &s).await;
    }
    for (match_id, opponent) in opponents {
        state.hub.send(opponent, &WsEvent::Unmatched { match_id }).await;
    }
    Ok(())
}
