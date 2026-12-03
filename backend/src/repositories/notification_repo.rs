use chrono::{DateTime, Utc};
use sqlx::PgExecutor;
use uuid::Uuid;

use crate::{
    error::AppResult,
    models::notification::{NewNotification, Notification},
};

const SELECT: &str = "
    SELECT n.id, n.kind, n.title, n.body, n.match_id, n.bout_id, n.actor_id,
           a.display_name AS actor_name, a.photos[1] AS actor_photo,
           n.read_at, n.created_at
    FROM notifications n LEFT JOIN users a ON a.id = n.actor_id";

pub async fn insert<'e, E: PgExecutor<'e> + Copy>(ex: E, n: &NewNotification) -> AppResult<Notification> {
    let id = sqlx::query_scalar::<_, Uuid>(
        "INSERT INTO notifications (user_id, kind, title, body, match_id, bout_id, actor_id)
         VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING id",
    )
    .bind(n.user_id)
    .bind(n.kind)
    .bind(&n.title)
    .bind(&n.body)
    .bind(n.match_id)
    .bind(n.bout_id)
    .bind(n.actor_id)
    .fetch_one(ex)
    .await?;
    Ok(sqlx::query_as::<_, Notification>(&format!("{SELECT} WHERE n.id = $1"))
        .bind(id)
        .fetch_one(ex)
        .await?)
}

pub async fn list<'e>(
    ex: impl PgExecutor<'e>,
    user_id: Uuid,
    before: Option<DateTime<Utc>>,
    limit: i64,
) -> AppResult<Vec<Notification>> {
    Ok(sqlx::query_as::<_, Notification>(&format!(
        "{SELECT} WHERE n.user_id = $1 AND ($2::timestamptz IS NULL OR n.created_at < $2)
         ORDER BY n.created_at DESC LIMIT $3"
    ))
    .bind(user_id)
    .bind(before)
    .bind(limit)
    .fetch_all(ex)
    .await?)
}

pub async fn unread_count<'e>(ex: impl PgExecutor<'e>, user_id: Uuid) -> AppResult<i64> {
    Ok(sqlx::query_scalar::<_, i64>(
        "SELECT COUNT(*) FROM notifications WHERE user_id = $1 AND read_at IS NULL",
    )
    .bind(user_id)
    .fetch_one(ex)
    .await?)
}

/// `id` = None: đánh dấu tất cả đã đọc.
pub async fn mark_read<'e>(ex: impl PgExecutor<'e>, user_id: Uuid, id: Option<Uuid>) -> AppResult<()> {
    sqlx::query(
        "UPDATE notifications SET read_at = now()
         WHERE user_id = $1 AND read_at IS NULL AND ($2::uuid IS NULL OR id = $2)",
    )
    .bind(user_id)
    .bind(id)
    .execute(ex)
    .await?;
    Ok(())
}

// ───────────── Thiết bị nhận push ─────────────

pub async fn upsert_device<'e>(
    ex: impl PgExecutor<'e>,
    user_id: Uuid,
    token: &str,
    platform: &str,
) -> AppResult<()> {
    // Một token chỉ thuộc về người đăng nhập gần nhất trên thiết bị đó.
    sqlx::query(
        "INSERT INTO devices (token, user_id, platform) VALUES ($1, $2, $3)
         ON CONFLICT (token) DO UPDATE SET user_id = EXCLUDED.user_id,
                                           platform = EXCLUDED.platform, updated_at = now()",
    )
    .bind(token)
    .bind(user_id)
    .bind(platform)
    .execute(ex)
    .await?;
    Ok(())
}

pub async fn delete_device<'e>(ex: impl PgExecutor<'e>, user_id: Uuid, token: &str) -> AppResult<()> {
    sqlx::query("DELETE FROM devices WHERE token = $1 AND user_id = $2")
        .bind(token)
        .bind(user_id)
        .execute(ex)
        .await?;
    Ok(())
}

pub async fn devices<'e>(ex: impl PgExecutor<'e>, user_id: Uuid) -> AppResult<Vec<(String, String)>> {
    Ok(sqlx::query_as::<_, (String, String)>(
        "SELECT token, platform FROM devices WHERE user_id = $1",
    )
    .bind(user_id)
    .fetch_all(ex)
    .await?)
}
