use chrono::{DateTime, Utc};
use sqlx::PgExecutor;
use uuid::Uuid;

use crate::{
    error::AppResult,
    models::{
        bout::{status, Bout},
        leaderboard::BoutHistoryItem,
    },
};

const BOUT_SELECT: &str = "
    SELECT b.id, b.match_id, b.proposer_id, b.discipline, b.venue, b.scheduled_at,
           b.rounds, b.round_minutes, b.status, b.a_report, b.b_report,
           b.winner_id, b.is_draw, b.gym_id, b.a_elo_delta, b.b_elo_delta,
           b.created_at, b.updated_at,
           m.user_a, m.user_b,
           EXISTS (SELECT 1 FROM bout_reviews r WHERE r.bout_id = b.id AND r.reviewer_id = m.user_a) AS a_reviewed,
           EXISTS (SELECT 1 FROM bout_reviews r WHERE r.bout_id = b.id AND r.reviewer_id = m.user_b) AS b_reviewed
    FROM bouts b JOIN matches m ON m.id = b.match_id";

#[allow(clippy::too_many_arguments)]
pub async fn insert<'e>(
    ex: impl PgExecutor<'e>,
    match_id: Uuid,
    proposer_id: Uuid,
    discipline: &str,
    venue: &str,
    gym_id: Option<Uuid>,
    scheduled_at: DateTime<Utc>,
    rounds: i32,
    round_minutes: i32,
) -> AppResult<Uuid> {
    Ok(sqlx::query_scalar::<_, Uuid>(
        "INSERT INTO bouts (match_id, proposer_id, discipline, venue, gym_id, scheduled_at, rounds, round_minutes)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
         RETURNING id",
    )
    .bind(match_id)
    .bind(proposer_id)
    .bind(discipline)
    .bind(venue)
    .bind(gym_id)
    .bind(scheduled_at)
    .bind(rounds)
    .bind(round_minutes)
    .fetch_one(ex)
    .await?)
}

pub async fn get<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<Option<Bout>> {
    let sql = format!("{BOUT_SELECT} WHERE b.id = $1");
    Ok(sqlx::query_as::<_, Bout>(&sql)
        .bind(id)
        .fetch_optional(ex)
        .await?)
}

/// Dùng trong transaction: khoá dòng trận đấu để hai bên không ghi đè nhau.
pub async fn get_for_update<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<Option<Bout>> {
    let sql = format!("{BOUT_SELECT} WHERE b.id = $1 FOR UPDATE OF b");
    Ok(sqlx::query_as::<_, Bout>(&sql)
        .bind(id)
        .fetch_optional(ex)
        .await?)
}

pub async fn list_for_match<'e>(ex: impl PgExecutor<'e>, match_id: Uuid) -> AppResult<Vec<Bout>> {
    let sql = format!("{BOUT_SELECT} WHERE b.match_id = $1 ORDER BY b.scheduled_at DESC");
    Ok(sqlx::query_as::<_, Bout>(&sql)
        .bind(match_id)
        .fetch_all(ex)
        .await?)
}

pub async fn set_status<'e>(ex: impl PgExecutor<'e>, id: Uuid, status: &str) -> AppResult<()> {
    sqlx::query("UPDATE bouts SET status = $2, updated_at = now() WHERE id = $1")
        .bind(id)
        .bind(status)
        .execute(ex)
        .await?;
    Ok(())
}

pub async fn set_reports<'e>(
    ex: impl PgExecutor<'e>,
    id: Uuid,
    a_report: Option<&str>,
    b_report: Option<&str>,
    status: &str,
) -> AppResult<()> {
    sqlx::query(
        "UPDATE bouts SET a_report = $2, b_report = $3, status = $4, updated_at = now()
         WHERE id = $1",
    )
    .bind(id)
    .bind(a_report)
    .bind(b_report)
    .bind(status)
    .execute(ex)
    .await?;
    Ok(())
}

pub async fn complete<'e>(
    ex: impl PgExecutor<'e>,
    id: Uuid,
    winner_id: Option<Uuid>,
    is_draw: bool,
    a_elo_delta: i32,
    b_elo_delta: i32,
) -> AppResult<()> {
    sqlx::query(
        "UPDATE bouts SET status = $4, winner_id = $2, is_draw = $3,
                          a_elo_delta = $5, b_elo_delta = $6, updated_at = now()
         WHERE id = $1",
    )
    .bind(id)
    .bind(winner_id)
    .bind(is_draw)
    .bind(status::COMPLETED)
    .bind(a_elo_delta)
    .bind(b_elo_delta)
    .execute(ex)
    .await?;
    Ok(())
}

/// Lịch sử các trận đã chốt của `user`, kết quả tính theo góc của người đó.
pub async fn history<'e>(ex: impl PgExecutor<'e>, user: Uuid, limit: i64) -> AppResult<Vec<BoutHistoryItem>> {
    Ok(sqlx::query_as::<_, BoutHistoryItem>(
        "SELECT b.id, b.scheduled_at, b.discipline, b.venue,
                o.id AS opponent_id, o.display_name AS opponent_name, o.photos[1] AS opponent_photo,
                CASE WHEN b.is_draw THEN 'draw' WHEN b.winner_id = $1 THEN 'win' ELSE 'loss' END AS result,
                CASE WHEN m.user_a = $1 THEN b.a_elo_delta ELSE b.b_elo_delta END AS elo_delta
         FROM bouts b
         JOIN matches m ON m.id = b.match_id
         JOIN users o ON o.id = CASE WHEN m.user_a = $1 THEN m.user_b ELSE m.user_a END
         WHERE (m.user_a = $1 OR m.user_b = $1) AND b.status = 'completed'
         ORDER BY b.scheduled_at DESC
         LIMIT $2",
    )
    .bind(user)
    .bind(limit)
    .fetch_all(ex)
    .await?)
}

/// Đánh dấu và trả về id các trận đã chốt sắp diễn ra trong `within` tới, chưa nhắc lần nào.
pub async fn take_due_reminders<'e>(
    ex: impl PgExecutor<'e>,
    within: chrono::Duration,
) -> AppResult<Vec<Uuid>> {
    Ok(sqlx::query_scalar::<_, Uuid>(
        "UPDATE bouts SET reminded_at = now()
         WHERE status = 'accepted' AND reminded_at IS NULL
           AND scheduled_at > now() AND scheduled_at <= now() + $1
         RETURNING id",
    )
    .bind(within)
    .fetch_all(ex)
    .await?)
}
