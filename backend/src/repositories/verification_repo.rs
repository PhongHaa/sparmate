use sqlx::PgExecutor;
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::verification::Verification,
};

const SELECT: &str =
    "SELECT id, user_id, pose, status, note, created_at, reviewed_at FROM verifications";

pub async fn latest<'e>(ex: impl PgExecutor<'e>, user_id: Uuid) -> AppResult<Option<Verification>> {
    Ok(sqlx::query_as::<_, Verification>(&format!(
        "{SELECT} WHERE user_id = $1 ORDER BY created_at DESC LIMIT 1"
    ))
    .bind(user_id)
    .fetch_optional(ex)
    .await?)
}

pub async fn insert<'e>(
    ex: impl PgExecutor<'e>,
    user_id: Uuid,
    selfie_path: &str,
    pose: &str,
) -> AppResult<Verification> {
    sqlx::query_as::<_, Verification>(
        "INSERT INTO verifications (user_id, selfie_path, pose) VALUES ($1, $2, $3)
         RETURNING id, user_id, pose, status, note, created_at, reviewed_at",
    )
    .bind(user_id)
    .bind(selfie_path)
    .bind(pose)
    .fetch_one(ex)
    .await
    .map_err(|e| match &e {
        sqlx::Error::Database(db) if db.is_unique_violation() => {
            AppError::Conflict("Bạn đã có một yêu cầu đang chờ duyệt".into())
        }
        _ => e.into(),
    })
}

/// Duyệt một yêu cầu đang chờ. None nếu không có / đã duyệt.
pub async fn review<'e>(
    ex: impl PgExecutor<'e>,
    id: Uuid,
    approve: bool,
    note: Option<&str>,
) -> AppResult<Option<Verification>> {
    Ok(sqlx::query_as::<_, Verification>(
        "UPDATE verifications
         SET status = CASE WHEN $2 THEN 'approved' ELSE 'rejected' END, note = $3, reviewed_at = now()
         WHERE id = $1 AND status = 'pending'
         RETURNING id, user_id, pose, status, note, created_at, reviewed_at",
    )
    .bind(id)
    .bind(approve)
    .bind(note)
    .fetch_optional(ex)
    .await?)
}

/// Đường dẫn ảnh selfie của một người (để xoá file khi xoá tài khoản).
pub async fn selfie_paths<'e>(ex: impl PgExecutor<'e>, user_id: Uuid) -> AppResult<Vec<String>> {
    Ok(sqlx::query_scalar::<_, String>("SELECT selfie_path FROM verifications WHERE user_id = $1")
        .bind(user_id)
        .fetch_all(ex)
        .await?)
}
