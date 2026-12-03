use sqlx::PgExecutor;
use uuid::Uuid;

use crate::error::{AppError, AppResult};

#[allow(clippy::too_many_arguments)]
pub async fn insert<'e>(
    ex: impl PgExecutor<'e>,
    bout_id: Uuid,
    reviewer: Uuid,
    reviewee: Uuid,
    no_show: bool,
    sportsmanship: Option<i32>,
    punctual: Option<bool>,
    comment: &str,
) -> AppResult<()> {
    sqlx::query(
        "INSERT INTO bout_reviews
            (bout_id, reviewer_id, reviewee_id, no_show, sportsmanship, punctual, comment)
         VALUES ($1, $2, $3, $4, $5, $6, $7)",
    )
    .bind(bout_id)
    .bind(reviewer)
    .bind(reviewee)
    .bind(no_show)
    .bind(sportsmanship)
    .bind(punctual)
    .bind(comment)
    .execute(ex)
    .await
    .map_err(|e| match &e {
        sqlx::Error::Database(db) if db.is_unique_violation() => {
            AppError::Conflict("Bạn đã đánh giá trận này rồi".into())
        }
        _ => e.into(),
    })?;
    Ok(())
}
