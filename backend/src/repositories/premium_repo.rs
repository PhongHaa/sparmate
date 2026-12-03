use chrono::{DateTime, Utc};
use sqlx::PgExecutor;
use uuid::Uuid;

use crate::{error::AppResult, models::premium::Subscription};

/// Hạn Premium hiện tại (có thể đã qua).
pub async fn premium_until<'e>(ex: impl PgExecutor<'e>, user: Uuid) -> AppResult<Option<DateTime<Utc>>> {
    Ok(
        sqlx::query_scalar::<_, Option<DateTime<Utc>>>("SELECT premium_until FROM users WHERE id = $1")
            .bind(user)
            .fetch_optional(ex)
            .await?
            .flatten(),
    )
}

/// Khoá dòng người dùng khi gia hạn, để hai lần mua song song không cộng dồn sai.
pub async fn lock_premium_until<'e>(ex: impl PgExecutor<'e>, user: Uuid) -> AppResult<Option<DateTime<Utc>>> {
    Ok(
        sqlx::query_scalar::<_, Option<DateTime<Utc>>>("SELECT premium_until FROM users WHERE id = $1 FOR UPDATE")
            .bind(user)
            .fetch_one(ex)
            .await?,
    )
}

pub async fn is_premium<'e>(ex: impl PgExecutor<'e>, user: Uuid) -> AppResult<bool> {
    Ok(premium_until(ex, user).await?.is_some_and(|t| t > Utc::now()))
}

pub async fn set_premium_until<'e>(ex: impl PgExecutor<'e>, user: Uuid, until: DateTime<Utc>) -> AppResult<()> {
    sqlx::query("UPDATE users SET premium_until = $2 WHERE id = $1")
        .bind(user)
        .bind(until)
        .execute(ex)
        .await?;
    Ok(())
}

#[allow(clippy::too_many_arguments)]
pub async fn insert<'e>(
    ex: impl PgExecutor<'e>,
    user: Uuid,
    plan: &str,
    provider: &str,
    provider_ref: &str,
    amount_vnd: i32,
    starts_at: DateTime<Utc>,
    expires_at: DateTime<Utc>,
) -> AppResult<Subscription> {
    Ok(sqlx::query_as::<_, Subscription>(
        "INSERT INTO subscriptions (user_id, plan, provider, provider_ref, amount_vnd, starts_at, expires_at)
         VALUES ($1, $2, $3, $4, $5, $6, $7)
         RETURNING id, plan, provider, amount_vnd, starts_at, expires_at, auto_renew, created_at",
    )
    .bind(user)
    .bind(plan)
    .bind(provider)
    .bind(provider_ref)
    .bind(amount_vnd)
    .bind(starts_at)
    .bind(expires_at)
    .fetch_one(ex)
    .await?)
}

/// Gói mua gần nhất còn hiệu lực (chưa hết hạn, chưa hoàn tiền).
pub async fn current<'e>(ex: impl PgExecutor<'e>, user: Uuid) -> AppResult<Option<Subscription>> {
    Ok(sqlx::query_as::<_, Subscription>(
        "SELECT id, plan, provider, amount_vnd, starts_at, expires_at, auto_renew, created_at
         FROM subscriptions
         WHERE user_id = $1 AND refunded_at IS NULL AND expires_at > now()
         ORDER BY expires_at DESC LIMIT 1",
    )
    .bind(user)
    .fetch_optional(ex)
    .await?)
}

/// Bật / tắt tự gia hạn cho mọi gói còn hiệu lực. Trả về số gói bị ảnh hưởng.
pub async fn set_auto_renew<'e>(ex: impl PgExecutor<'e>, user: Uuid, enabled: bool) -> AppResult<u64> {
    Ok(sqlx::query(
        "UPDATE subscriptions SET auto_renew = $2
         WHERE user_id = $1 AND refunded_at IS NULL AND expires_at > now()",
    )
    .bind(user)
    .bind(enabled)
    .execute(ex)
    .await?
    .rows_affected())
}
