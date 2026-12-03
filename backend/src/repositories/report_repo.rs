use sqlx::PgExecutor;
use uuid::Uuid;

use crate::error::AppResult;

pub async fn insert<'e>(
    ex: impl PgExecutor<'e>,
    reporter_id: Uuid,
    reported_id: Uuid,
    reason: &str,
) -> AppResult<()> {
    sqlx::query("INSERT INTO reports (reporter_id, reported_id, reason) VALUES ($1, $2, $3)")
        .bind(reporter_id)
        .bind(reported_id)
        .bind(reason)
        .execute(ex)
        .await?;
    Ok(())
}
