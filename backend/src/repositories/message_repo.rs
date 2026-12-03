use chrono::{DateTime, Utc};
use sqlx::PgExecutor;
use uuid::Uuid;

use crate::{error::AppResult, models::message::Message};

pub async fn insert<'e>(
    ex: impl PgExecutor<'e>,
    match_id: Uuid,
    sender_id: Uuid,
    body: &str,
) -> AppResult<Message> {
    Ok(sqlx::query_as::<_, Message>(
        "INSERT INTO messages (match_id, sender_id, body) VALUES ($1, $2, $3)
         RETURNING id, match_id, sender_id, body, created_at",
    )
    .bind(match_id)
    .bind(sender_id)
    .bind(body)
    .fetch_one(ex)
    .await?)
}

/// Mới nhất trước (client tự đảo ngược khi hiển thị).
pub async fn list<'e>(
    ex: impl PgExecutor<'e>,
    match_id: Uuid,
    before: Option<DateTime<Utc>>,
    limit: i64,
) -> AppResult<Vec<Message>> {
    Ok(sqlx::query_as::<_, Message>(
        "SELECT id, match_id, sender_id, body, created_at FROM messages
         WHERE match_id = $1 AND ($2::timestamptz IS NULL OR created_at < $2)
         ORDER BY created_at DESC
         LIMIT $3",
    )
    .bind(match_id)
    .bind(before)
    .bind(limit)
    .fetch_all(ex)
    .await?)
}
