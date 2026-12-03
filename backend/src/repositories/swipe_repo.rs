use chrono::{DateTime, Utc};
use sqlx::PgExecutor;
use uuid::Uuid;

use crate::error::AppResult;

/// Khoá theo cặp người dùng trong transaction, tránh race khi hai người
/// quẹt phải nhau cùng lúc (cả hai đều không thấy swipe của nhau -> mất kèo).
pub async fn lock_pair<'e>(ex: impl PgExecutor<'e>, a: Uuid, b: Uuid) -> AppResult<()> {
    sqlx::query(
        "SELECT pg_advisory_xact_lock(
            hashtextextended(LEAST($1, $2)::text || GREATEST($1, $2)::text, 0))",
    )
    .bind(a)
    .bind(b)
    .execute(ex)
    .await?;
    Ok(())
}

pub async fn upsert<'e>(
    ex: impl PgExecutor<'e>,
    swiper: Uuid,
    target: Uuid,
    action: &str,
) -> AppResult<()> {
    sqlx::query(
        "INSERT INTO swipes (swiper_id, target_id, action) VALUES ($1, $2, $3)
         ON CONFLICT (swiper_id, target_id)
         DO UPDATE SET action = EXCLUDED.action, created_at = now()",
    )
    .bind(swiper)
    .bind(target)
    .bind(action)
    .execute(ex)
    .await?;
    Ok(())
}

/// `swiper` đã quẹt phải / thách đấu `target` chưa?
pub async fn has_positive_swipe<'e>(
    ex: impl PgExecutor<'e>,
    swiper: Uuid,
    target: Uuid,
) -> AppResult<bool> {
    Ok(sqlx::query_scalar::<_, bool>(
        "SELECT EXISTS (SELECT 1 FROM swipes
                        WHERE swiper_id = $1 AND target_id = $2 AND action <> 'dodge')",
    )
    .bind(swiper)
    .bind(target)
    .fetch_one(ex)
    .await?)
}

/// Số lượt thách đấu từ `since` và thời điểm của lượt cũ nhất trong khoảng đó.
pub async fn challenges_since<'e>(
    ex: impl PgExecutor<'e>,
    swiper: Uuid,
    since: DateTime<Utc>,
) -> AppResult<(i64, Option<DateTime<Utc>>)> {
    Ok(sqlx::query_as::<_, (i64, Option<DateTime<Utc>>)>(
        "SELECT COUNT(*), MIN(created_at) FROM swipes
         WHERE swiper_id = $1 AND action = 'challenge' AND created_at > $2",
    )
    .bind(swiper)
    .bind(since)
    .fetch_one(ex)
    .await?)
}

/// Lượt quẹt gần nhất của một người: (target, action, thời điểm).
pub async fn last_of<'e>(
    ex: impl PgExecutor<'e>,
    swiper: Uuid,
) -> AppResult<Option<(Uuid, String, DateTime<Utc>)>> {
    Ok(sqlx::query_as::<_, (Uuid, String, DateTime<Utc>)>(
        "SELECT target_id, action, created_at FROM swipes
         WHERE swiper_id = $1 ORDER BY created_at DESC LIMIT 1",
    )
    .bind(swiper)
    .fetch_optional(ex)
    .await?)
}

/// Xoá một lượt quẹt. Trả về false nếu không còn (đã bị xoá ở request khác).
pub async fn delete<'e>(ex: impl PgExecutor<'e>, swiper: Uuid, target: Uuid) -> AppResult<bool> {
    let res = sqlx::query("DELETE FROM swipes WHERE swiper_id = $1 AND target_id = $2")
        .bind(swiper)
        .bind(target)
        .execute(ex)
        .await?;
    Ok(res.rows_affected() > 0)
}
