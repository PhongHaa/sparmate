use sqlx::PgExecutor;
use uuid::Uuid;

use crate::{
    error::AppResult,
    models::matching::{MatchParticipants, MatchSummary},
};

/// Tạo kèo cho cặp (a, b), hoặc trả về kèo đã có.
pub async fn create_or_get<'e>(ex: impl PgExecutor<'e>, a: Uuid, b: Uuid) -> AppResult<Uuid> {
    Ok(sqlx::query_scalar::<_, Uuid>(
        "INSERT INTO matches (user_a, user_b) VALUES (LEAST($1, $2), GREATEST($1, $2))
         ON CONFLICT (user_a, user_b) DO UPDATE SET user_a = EXCLUDED.user_a
         RETURNING id",
    )
    .bind(a)
    .bind(b)
    .fetch_one(ex)
    .await?)
}

pub async fn participants<'e>(
    ex: impl PgExecutor<'e>,
    match_id: Uuid,
) -> AppResult<Option<MatchParticipants>> {
    Ok(sqlx::query_as::<_, MatchParticipants>(
        "SELECT id, user_a, user_b, unmatched_at FROM matches WHERE id = $1",
    )
    .bind(match_id)
    .fetch_optional(ex)
    .await?)
}

pub async fn find_between<'e>(
    ex: impl PgExecutor<'e>,
    a: Uuid,
    b: Uuid,
) -> AppResult<Option<MatchParticipants>> {
    Ok(sqlx::query_as::<_, MatchParticipants>(
        "SELECT id, user_a, user_b, unmatched_at FROM matches
         WHERE user_a = LEAST($1, $2) AND user_b = GREATEST($1, $2)",
    )
    .bind(a)
    .bind(b)
    .fetch_optional(ex)
    .await?)
}

pub async fn list_for_user<'e>(ex: impl PgExecutor<'e>, me: Uuid) -> AppResult<Vec<MatchSummary>> {
    Ok(sqlx::query_as::<_, MatchSummary>(
        "SELECT m.id, m.created_at,
                o.id AS opponent_id, o.display_name AS opponent_name,
                o.photos[1] AS opponent_photo, o.elo AS opponent_elo,
                lm.body AS last_message, lm.created_at AS last_message_at,
                lm.sender_id AS last_sender_id
         FROM matches m
         JOIN users o ON o.id = CASE WHEN m.user_a = $1 THEN m.user_b ELSE m.user_a END
         LEFT JOIN LATERAL (
             SELECT body, created_at, sender_id FROM messages
             WHERE match_id = m.id ORDER BY created_at DESC LIMIT 1
         ) lm ON true
         WHERE (m.user_a = $1 OR m.user_b = $1) AND m.unmatched_at IS NULL
           AND o.banned_at IS NULL
         ORDER BY COALESCE(lm.created_at, m.created_at) DESC",
    )
    .bind(me)
    .fetch_all(ex)
    .await?)
}

pub async fn unmatch<'e>(ex: impl PgExecutor<'e>, match_id: Uuid) -> AppResult<()> {
    sqlx::query("UPDATE matches SET unmatched_at = now() WHERE id = $1 AND unmatched_at IS NULL")
        .bind(match_id)
        .execute(ex)
        .await?;
    Ok(())
}
