use sqlx::PgExecutor;
use uuid::Uuid;

use crate::{error::AppResult, models::safety::BlockedUser};

pub async fn insert<'e>(ex: impl PgExecutor<'e>, blocker: Uuid, blocked: Uuid) -> AppResult<()> {
    sqlx::query(
        "INSERT INTO blocks (blocker_id, blocked_id) VALUES ($1, $2) ON CONFLICT DO NOTHING",
    )
    .bind(blocker)
    .bind(blocked)
    .execute(ex)
    .await?;
    Ok(())
}

/// Trả về true nếu thực sự có bản ghi bị xoá.
pub async fn delete<'e>(ex: impl PgExecutor<'e>, blocker: Uuid, blocked: Uuid) -> AppResult<bool> {
    let res = sqlx::query("DELETE FROM blocks WHERE blocker_id = $1 AND blocked_id = $2")
        .bind(blocker)
        .bind(blocked)
        .execute(ex)
        .await?;
    Ok(res.rows_affected() > 0)
}

/// Một trong hai đã chặn người kia.
pub async fn either<'e>(ex: impl PgExecutor<'e>, a: Uuid, b: Uuid) -> AppResult<bool> {
    Ok(sqlx::query_scalar::<_, bool>(
        "SELECT EXISTS (SELECT 1 FROM blocks
                        WHERE (blocker_id = $1 AND blocked_id = $2)
                           OR (blocker_id = $2 AND blocked_id = $1))",
    )
    .bind(a)
    .bind(b)
    .fetch_one(ex)
    .await?)
}

pub async fn list<'e>(ex: impl PgExecutor<'e>, blocker: Uuid) -> AppResult<Vec<BlockedUser>> {
    Ok(sqlx::query_as::<_, BlockedUser>(
        "SELECT u.id, u.display_name, u.photos[1] AS photo, b.created_at AS blocked_at
         FROM blocks b JOIN users u ON u.id = b.blocked_id
         WHERE b.blocker_id = $1
         ORDER BY b.created_at DESC",
    )
    .bind(blocker)
    .fetch_all(ex)
    .await?)
}
