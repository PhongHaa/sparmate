//! Refresh token và mã đặt lại mật khẩu. Chỉ lưu SHA-256, không lưu giá trị gốc.
use chrono::{DateTime, Utc};
use sqlx::PgExecutor;
use uuid::Uuid;

use crate::error::AppResult;

#[derive(Debug, sqlx::FromRow)]
pub struct RefreshRow {
    pub id: Uuid,
    pub user_id: Uuid,
    pub expires_at: DateTime<Utc>,
    pub revoked_at: Option<DateTime<Utc>>,
}

pub async fn insert_refresh<'e>(
    ex: impl PgExecutor<'e>,
    user_id: Uuid,
    token_hash: &str,
    expires_at: DateTime<Utc>,
) -> AppResult<()> {
    sqlx::query("INSERT INTO refresh_tokens (user_id, token_hash, expires_at) VALUES ($1, $2, $3)")
        .bind(user_id)
        .bind(token_hash)
        .bind(expires_at)
        .execute(ex)
        .await?;
    Ok(())
}

/// Khoá dòng để hai request gia hạn cùng lúc không cùng thành công.
pub async fn find_refresh_for_update<'e>(
    ex: impl PgExecutor<'e>,
    token_hash: &str,
) -> AppResult<Option<RefreshRow>> {
    Ok(sqlx::query_as::<_, RefreshRow>(
        "SELECT id, user_id, expires_at, revoked_at FROM refresh_tokens
         WHERE token_hash = $1 FOR UPDATE",
    )
    .bind(token_hash)
    .fetch_optional(ex)
    .await?)
}

pub async fn revoke<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<()> {
    sqlx::query("UPDATE refresh_tokens SET revoked_at = now() WHERE id = $1 AND revoked_at IS NULL")
        .bind(id)
        .execute(ex)
        .await?;
    Ok(())
}

pub async fn revoke_by_hash<'e>(ex: impl PgExecutor<'e>, token_hash: &str) -> AppResult<()> {
    sqlx::query(
        "UPDATE refresh_tokens SET revoked_at = now() WHERE token_hash = $1 AND revoked_at IS NULL",
    )
    .bind(token_hash)
    .execute(ex)
    .await?;
    Ok(())
}

/// Đăng xuất mọi thiết bị (đổi mật khẩu, phát hiện token bị dùng lại).
pub async fn revoke_all<'e>(ex: impl PgExecutor<'e>, user_id: Uuid) -> AppResult<()> {
    sqlx::query("UPDATE refresh_tokens SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL")
        .bind(user_id)
        .execute(ex)
        .await?;
    Ok(())
}

// ───────────── Đặt lại mật khẩu ─────────────

#[derive(Debug, sqlx::FromRow)]
pub struct ResetRow {
    pub id: Uuid,
    pub code_hash: String,
    pub attempts: i32,
}

pub async fn count_resets_since<'e>(
    ex: impl PgExecutor<'e>,
    user_id: Uuid,
    since: DateTime<Utc>,
) -> AppResult<i64> {
    Ok(sqlx::query_scalar::<_, i64>(
        "SELECT COUNT(*) FROM password_resets WHERE user_id = $1 AND created_at > $2",
    )
    .bind(user_id)
    .bind(since)
    .fetch_one(ex)
    .await?)
}

pub async fn insert_reset<'e>(
    ex: impl PgExecutor<'e>,
    user_id: Uuid,
    code_hash: &str,
    expires_at: DateTime<Utc>,
) -> AppResult<()> {
    // Mã mới thay mã cũ: vô hiệu các mã chưa dùng trước đó.
    sqlx::query(
        "WITH old AS (UPDATE password_resets SET used_at = now()
                      WHERE user_id = $1 AND used_at IS NULL)
         INSERT INTO password_resets (user_id, code_hash, expires_at) VALUES ($1, $2, $3)",
    )
    .bind(user_id)
    .bind(code_hash)
    .bind(expires_at)
    .execute(ex)
    .await?;
    Ok(())
}

/// Mã còn hiệu lực mới nhất, khoá dòng để đếm số lần thử chính xác.
pub async fn active_reset_for_update<'e>(
    ex: impl PgExecutor<'e>,
    user_id: Uuid,
) -> AppResult<Option<ResetRow>> {
    Ok(sqlx::query_as::<_, ResetRow>(
        "SELECT id, code_hash, attempts FROM password_resets
         WHERE user_id = $1 AND used_at IS NULL AND expires_at > now()
         ORDER BY created_at DESC LIMIT 1 FOR UPDATE",
    )
    .bind(user_id)
    .fetch_optional(ex)
    .await?)
}

pub async fn bump_attempts<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<()> {
    sqlx::query("UPDATE password_resets SET attempts = attempts + 1 WHERE id = $1")
        .bind(id)
        .execute(ex)
        .await?;
    Ok(())
}

pub async fn mark_reset_used<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<()> {
    sqlx::query("UPDATE password_resets SET used_at = now() WHERE id = $1")
        .bind(id)
        .execute(ex)
        .await?;
    Ok(())
}
