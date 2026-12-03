//! SQL cho trang quản trị.
use sqlx::PgExecutor;
use uuid::Uuid;

use crate::{
    error::AppResult,
    models::{
        admin::{
            AdminAction, AdminBout, AdminReport, AdminUser, AdminVerification, DayCount, GymInput,
            StatCounts,
        },
        gym::Gym,
    },
};

// ───────────── Tổng quan ─────────────

pub async fn stat_counts<'e>(ex: impl PgExecutor<'e>) -> AppResult<StatCounts> {
    Ok(sqlx::query_as::<_, StatCounts>(
        "SELECT
            (SELECT COUNT(*) FROM users) AS users_total,
            (SELECT COUNT(*) FROM users WHERE created_at > now() - interval '7 days') AS users_new_7d,
            (SELECT COUNT(*) FROM users WHERE verified_at IS NOT NULL) AS users_verified,
            (SELECT COUNT(*) FROM users WHERE banned_at IS NOT NULL) AS users_banned,
            (SELECT COUNT(*) FROM matches) AS matches_total,
            (SELECT COUNT(*) FROM matches WHERE created_at > now() - interval '7 days') AS matches_7d,
            (SELECT COUNT(*) FROM messages WHERE created_at > now() - interval '7 days') AS messages_7d,
            (SELECT COUNT(*) FROM bouts WHERE status = 'completed') AS bouts_completed,
            (SELECT COUNT(*) FROM bouts WHERE status = 'accepted' AND scheduled_at > now()) AS bouts_upcoming,
            (SELECT COUNT(*) FROM verifications WHERE status = 'pending') AS pending_verifications,
            (SELECT COUNT(*) FROM reports WHERE status = 'open') AS open_reports,
            (SELECT COUNT(*) FROM bouts WHERE status = 'disputed') AS disputed_bouts,
            (SELECT COUNT(*) FROM gyms) AS gyms",
    )
    .fetch_one(ex)
    .await?)
}

/// Đếm theo ngày (giờ Việt Nam) trong 14 ngày gần nhất. `source` là SQL trả về cột `ts`.
async fn by_day<'e>(ex: impl PgExecutor<'e>, source: &str) -> AppResult<Vec<DayCount>> {
    Ok(sqlx::query_as::<_, DayCount>(&format!(
        "WITH days AS (
             SELECT generate_series((now() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date - 13,
                                    (now() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date,
                                    interval '1 day')::date AS day)
         SELECT d.day, COUNT(s.ts) AS count
         FROM days d
         LEFT JOIN ({source}) s ON (s.ts AT TIME ZONE 'Asia/Ho_Chi_Minh')::date = d.day
         GROUP BY d.day ORDER BY d.day"
    ))
    .fetch_all(ex)
    .await?)
}

pub async fn signups_by_day<'e>(ex: impl PgExecutor<'e>) -> AppResult<Vec<DayCount>> {
    by_day(ex, "SELECT created_at AS ts FROM users").await
}

/// Trận đã chốt kết quả, tính theo giờ thi đấu.
pub async fn bouts_by_day<'e>(ex: impl PgExecutor<'e>) -> AppResult<Vec<DayCount>> {
    by_day(ex, "SELECT scheduled_at AS ts FROM bouts WHERE status = 'completed'").await
}

// ───────────── Người dùng ─────────────

const USER_SELECT: &str = "
    SELECT u.id, u.email, u.display_name, u.bio, u.birth_year, u.weight_kg::float8 AS weight_kg,
           u.disciplines, u.skill_level, u.photos, u.elo, u.wins, u.losses, u.draws,
           u.verified_at IS NOT NULL AS verified, u.banned_at, u.ban_reason, u.created_at,
           (SELECT COUNT(*) FROM reports r WHERE r.reported_id = u.id AND r.status = 'open') AS open_reports,
           (SELECT COUNT(*) FROM reports r WHERE r.reported_id = u.id) AS total_reports,
           (SELECT COUNT(*) FROM bout_reviews r WHERE r.reviewee_id = u.id AND r.no_show) AS no_show_count,
           (SELECT ROUND(AVG(r.sportsmanship)::numeric, 1)::float8 FROM bout_reviews r
            WHERE r.reviewee_id = u.id) AS rating_avg,
           (SELECT COUNT(r.sportsmanship) FROM bout_reviews r WHERE r.reviewee_id = u.id) AS rating_count,
           (SELECT COUNT(*) FROM matches m WHERE m.user_a = u.id OR m.user_b = u.id) AS matches_count
    FROM users u";

const USER_FILTER: &str = "
    WHERE ($1::text IS NULL OR u.display_name ILIKE $1 OR u.email ILIKE $1 OR u.id::text = $2)
      AND CASE $3
            WHEN 'banned' THEN u.banned_at IS NOT NULL
            WHEN 'verified' THEN u.verified_at IS NOT NULL
            WHEN 'reported' THEN EXISTS (SELECT 1 FROM reports r WHERE r.reported_id = u.id AND r.status = 'open')
            WHEN 'unreliable' THEN (SELECT COUNT(*) FROM bout_reviews r WHERE r.reviewee_id = u.id AND r.no_show) >= 2
            ELSE true
          END";

fn like_pattern(q: Option<&str>) -> Option<String> {
    q.map(str::trim).filter(|q| !q.is_empty()).map(|q| {
        format!("%{}%", q.replace('\\', "\\\\").replace('%', "\\%").replace('_', "\\_"))
    })
}

pub async fn search_users<'e, E>(
    ex: E,
    q: Option<&str>,
    filter: &str,
    limit: i64,
    offset: i64,
) -> AppResult<(Vec<AdminUser>, i64)>
where
    E: PgExecutor<'e> + Copy,
{
    let pattern = like_pattern(q);
    let exact = q.map(str::trim).unwrap_or_default();
    let items = sqlx::query_as::<_, AdminUser>(&format!(
        "{USER_SELECT} {USER_FILTER} ORDER BY u.created_at DESC LIMIT $4 OFFSET $5"
    ))
    .bind(&pattern)
    .bind(exact)
    .bind(filter)
    .bind(limit)
    .bind(offset)
    .fetch_all(ex)
    .await?;
    let total = sqlx::query_scalar::<_, i64>(&format!("SELECT COUNT(*) FROM users u {USER_FILTER}"))
        .bind(&pattern)
        .bind(exact)
        .bind(filter)
        .fetch_one(ex)
        .await?;
    Ok((items, total))
}

pub async fn get_user<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<Option<AdminUser>> {
    Ok(sqlx::query_as::<_, AdminUser>(&format!("{USER_SELECT} WHERE u.id = $1"))
        .bind(id)
        .fetch_optional(ex)
        .await?)
}

/// Khoá: trả về false nếu đã bị khoá từ trước.
pub async fn ban<'e>(ex: impl PgExecutor<'e>, id: Uuid, reason: &str) -> AppResult<bool> {
    let r = sqlx::query("UPDATE users SET banned_at = now(), ban_reason = $2 WHERE id = $1 AND banned_at IS NULL")
        .bind(id)
        .bind(reason)
        .execute(ex)
        .await?;
    Ok(r.rows_affected() > 0)
}

pub async fn unban<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<bool> {
    let r = sqlx::query("UPDATE users SET banned_at = NULL, ban_reason = NULL WHERE id = $1 AND banned_at IS NOT NULL")
        .bind(id)
        .execute(ex)
        .await?;
    Ok(r.rows_affected() > 0)
}

/// Huỷ các trận chưa diễn ra của một người (khi bị khoá). Trả về (bout_id, đối thủ).
pub async fn cancel_open_bouts<'e>(ex: impl PgExecutor<'e>, user: Uuid) -> AppResult<Vec<(Uuid, Uuid)>> {
    Ok(sqlx::query_as::<_, (Uuid, Uuid)>(
        "UPDATE bouts b SET status = 'cancelled', updated_at = now()
         FROM matches m
         WHERE m.id = b.match_id AND (m.user_a = $1 OR m.user_b = $1)
           AND b.status IN ('proposed', 'accepted')
         RETURNING b.id, CASE WHEN m.user_a = $1 THEN m.user_b ELSE m.user_a END",
    )
    .bind(user)
    .fetch_all(ex)
    .await?)
}

/// Đối thủ trong các kèo còn mở (để báo client gỡ kèo khỏi danh sách).
pub async fn open_matches<'e>(ex: impl PgExecutor<'e>, user: Uuid) -> AppResult<Vec<(Uuid, Uuid)>> {
    Ok(sqlx::query_as::<_, (Uuid, Uuid)>(
        "SELECT id, CASE WHEN user_a = $1 THEN user_b ELSE user_a END
         FROM matches WHERE (user_a = $1 OR user_b = $1) AND unmatched_at IS NULL",
    )
    .bind(user)
    .fetch_all(ex)
    .await?)
}

// ───────────── Xác minh ─────────────

const VERIFICATION_SELECT: &str = "
    SELECT v.id, v.user_id, u.display_name, u.email, u.photos, v.pose, v.status, v.note,
           v.created_at, v.reviewed_at,
           (SELECT COUNT(*) FROM verifications p
            WHERE p.user_id = v.user_id AND p.status = 'rejected' AND p.created_at < v.created_at)
             AS previous_rejections
    FROM verifications v JOIN users u ON u.id = v.user_id";

pub async fn verifications<'e>(ex: impl PgExecutor<'e>, status: &str, limit: i64) -> AppResult<Vec<AdminVerification>> {
    // Đang chờ: cũ nhất trước (xếp hàng); đã duyệt: mới nhất trước.
    let order = if status == "pending" { "v.created_at" } else { "v.reviewed_at DESC NULLS LAST" };
    Ok(sqlx::query_as::<_, AdminVerification>(&format!(
        "{VERIFICATION_SELECT} WHERE v.status = $1 ORDER BY {order} LIMIT $2"
    ))
    .bind(status)
    .bind(limit)
    .fetch_all(ex)
    .await?)
}

pub async fn verifications_of<'e>(ex: impl PgExecutor<'e>, user: Uuid) -> AppResult<Vec<AdminVerification>> {
    Ok(sqlx::query_as::<_, AdminVerification>(&format!(
        "{VERIFICATION_SELECT} WHERE v.user_id = $1 ORDER BY v.created_at DESC LIMIT 10"
    ))
    .bind(user)
    .fetch_all(ex)
    .await?)
}

pub async fn selfie_path<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<Option<String>> {
    Ok(sqlx::query_scalar::<_, String>("SELECT selfie_path FROM verifications WHERE id = $1")
        .bind(id)
        .fetch_optional(ex)
        .await?)
}

// ───────────── Báo cáo ─────────────

const REPORT_SELECT: &str = "
    SELECT r.id, r.reason, r.status, r.created_at, r.resolved_at, r.resolution_note,
           rp.id AS reporter_id, rp.display_name AS reporter_name, rp.photos[1] AS reporter_photo,
           rd.id AS reported_id, rd.display_name AS reported_name, rd.email AS reported_email,
           rd.photos[1] AS reported_photo, rd.verified_at IS NOT NULL AS reported_verified,
           rd.banned_at IS NOT NULL AS reported_banned,
           (SELECT COUNT(*) FROM reports o WHERE o.reported_id = rd.id AND o.status = 'open')
             AS reported_open_reports
    FROM reports r
    JOIN users rp ON rp.id = r.reporter_id
    JOIN users rd ON rd.id = r.reported_id";

pub async fn reports<'e>(ex: impl PgExecutor<'e>, status: &str, limit: i64) -> AppResult<Vec<AdminReport>> {
    // Đang mở: người bị báo cáo nhiều nhất lên trước.
    let order = if status == "open" {
        "reported_open_reports DESC, r.created_at"
    } else {
        "r.resolved_at DESC NULLS LAST"
    };
    Ok(sqlx::query_as::<_, AdminReport>(&format!(
        "{REPORT_SELECT} WHERE r.status = $1 ORDER BY {order} LIMIT $2"
    ))
    .bind(status)
    .bind(limit)
    .fetch_all(ex)
    .await?)
}

pub async fn reports_against<'e>(ex: impl PgExecutor<'e>, user: Uuid) -> AppResult<Vec<AdminReport>> {
    Ok(sqlx::query_as::<_, AdminReport>(&format!(
        "{REPORT_SELECT} WHERE r.reported_id = $1 ORDER BY r.created_at DESC LIMIT 30"
    ))
    .bind(user)
    .fetch_all(ex)
    .await?)
}

pub async fn get_report<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<Option<AdminReport>> {
    Ok(sqlx::query_as::<_, AdminReport>(&format!("{REPORT_SELECT} WHERE r.id = $1"))
        .bind(id)
        .fetch_optional(ex)
        .await?)
}

/// Đóng một báo cáo đang mở. false nếu đã đóng từ trước.
pub async fn resolve_report<'e>(ex: impl PgExecutor<'e>, id: Uuid, status: &str, note: Option<&str>) -> AppResult<bool> {
    let r = sqlx::query(
        "UPDATE reports SET status = $2, resolution_note = $3, resolved_at = now()
         WHERE id = $1 AND status = 'open'",
    )
    .bind(id)
    .bind(status)
    .bind(note)
    .execute(ex)
    .await?;
    Ok(r.rows_affected() > 0)
}

/// Đóng mọi báo cáo đang mở nhắm vào một người (khi người đó bị khoá).
pub async fn action_reports_against<'e>(ex: impl PgExecutor<'e>, user: Uuid, note: &str) -> AppResult<u64> {
    let r = sqlx::query(
        "UPDATE reports SET status = 'actioned', resolution_note = $2, resolved_at = now()
         WHERE reported_id = $1 AND status = 'open'",
    )
    .bind(user)
    .bind(note)
    .execute(ex)
    .await?;
    Ok(r.rows_affected())
}

// ───────────── Trận ─────────────

const BOUT_SELECT: &str = "
    SELECT b.id, b.match_id, b.discipline, b.venue, b.scheduled_at, b.status,
           b.a_report, b.b_report, b.winner_id, b.is_draw, b.a_elo_delta, b.b_elo_delta,
           ua.id AS user_a, ua.display_name AS a_name, ua.photos[1] AS a_photo, ua.elo AS a_elo,
           ub.id AS user_b, ub.display_name AS b_name, ub.photos[1] AS b_photo, ub.elo AS b_elo,
           b.updated_at
    FROM bouts b
    JOIN matches m ON m.id = b.match_id
    JOIN users ua ON ua.id = m.user_a
    JOIN users ub ON ub.id = m.user_b";

pub async fn bouts_by_status<'e>(ex: impl PgExecutor<'e>, status: &str, limit: i64) -> AppResult<Vec<AdminBout>> {
    Ok(sqlx::query_as::<_, AdminBout>(&format!(
        "{BOUT_SELECT} WHERE b.status = $1 ORDER BY b.updated_at DESC LIMIT $2"
    ))
    .bind(status)
    .bind(limit)
    .fetch_all(ex)
    .await?)
}

pub async fn bouts_of<'e>(ex: impl PgExecutor<'e>, user: Uuid) -> AppResult<Vec<AdminBout>> {
    Ok(sqlx::query_as::<_, AdminBout>(&format!(
        "{BOUT_SELECT} WHERE m.user_a = $1 OR m.user_b = $1 ORDER BY b.scheduled_at DESC LIMIT 20"
    ))
    .bind(user)
    .fetch_all(ex)
    .await?)
}

// ───────────── Phòng tập ─────────────

const GYM_SELECT: &str = "
    SELECT g.id, g.name, g.address, g.city, g.disciplines, g.has_supervisor, g.open_hours,
           ST_Y(g.location::geometry) AS lat, ST_X(g.location::geometry) AS lng,
           NULL::float8 AS distance_km
    FROM gyms g";

pub async fn gyms<'e>(ex: impl PgExecutor<'e>, q: Option<&str>) -> AppResult<Vec<Gym>> {
    Ok(sqlx::query_as::<_, Gym>(&format!(
        "{GYM_SELECT}
         WHERE $1::text IS NULL OR g.name ILIKE $1 OR g.address ILIKE $1 OR g.city ILIKE $1
         ORDER BY g.city, g.name"
    ))
    .bind(like_pattern(q))
    .fetch_all(ex)
    .await?)
}

pub async fn insert_gym<'e>(ex: impl PgExecutor<'e>, g: &GymInput) -> AppResult<Gym> {
    Ok(sqlx::query_as::<_, Gym>(&format!(
        "WITH g AS (
            INSERT INTO gyms (name, address, city, disciplines, has_supervisor, open_hours, location)
            VALUES ($1, $2, $3, $4, $5, $6, ST_SetSRID(ST_MakePoint($8, $7), 4326)::geography)
            RETURNING *)
         {}",
        GYM_SELECT.replace("FROM gyms g", "FROM g")
    ))
    .bind(&g.name)
    .bind(&g.address)
    .bind(&g.city)
    .bind(&g.disciplines)
    .bind(g.has_supervisor)
    .bind(&g.open_hours)
    .bind(g.lat)
    .bind(g.lng)
    .fetch_one(ex)
    .await?)
}

pub async fn update_gym<'e>(ex: impl PgExecutor<'e>, id: Uuid, g: &GymInput) -> AppResult<Option<Gym>> {
    Ok(sqlx::query_as::<_, Gym>(&format!(
        "WITH g AS (
            UPDATE gyms SET name = $2, address = $3, city = $4, disciplines = $5, has_supervisor = $6,
                            open_hours = $7, location = ST_SetSRID(ST_MakePoint($9, $8), 4326)::geography
            WHERE id = $1
            RETURNING *)
         {}",
        GYM_SELECT.replace("FROM gyms g", "FROM g")
    ))
    .bind(id)
    .bind(&g.name)
    .bind(&g.address)
    .bind(&g.city)
    .bind(&g.disciplines)
    .bind(g.has_supervisor)
    .bind(&g.open_hours)
    .bind(g.lat)
    .bind(g.lng)
    .fetch_optional(ex)
    .await?)
}

/// Xoá phòng tập; trận đã hẹn ở đó giữ nguyên tên địa điểm (gym_id thành NULL).
pub async fn delete_gym<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<Option<String>> {
    Ok(sqlx::query_scalar::<_, String>("DELETE FROM gyms WHERE id = $1 RETURNING name")
        .bind(id)
        .fetch_optional(ex)
        .await?)
}

// ───────────── Nhật ký ─────────────

pub async fn log<'e>(
    ex: impl PgExecutor<'e>,
    admin_id: Option<Uuid>,
    admin: &str,
    action: &str,
    target_type: &str,
    target_id: Option<Uuid>,
    detail: &str,
) -> AppResult<()> {
    sqlx::query(
        "INSERT INTO admin_actions (admin_id, admin_name, action, target_type, target_id, detail)
         VALUES ($1, $2, $3, $4, $5, $6)",
    )
    .bind(admin_id)
    .bind(admin)
    .bind(action)
    .bind(target_type)
    .bind(target_id)
    .bind(detail)
    .execute(ex)
    .await?;
    Ok(())
}

pub async fn audit<'e>(ex: impl PgExecutor<'e>, limit: i64) -> AppResult<Vec<AdminAction>> {
    Ok(sqlx::query_as::<_, AdminAction>(
        "SELECT a.id, a.admin_name, a.action, a.target_type, a.target_id,
                CASE a.target_type
                    WHEN 'user' THEN (SELECT display_name FROM users WHERE id = a.target_id)
                    WHEN 'gym' THEN (SELECT name FROM gyms WHERE id = a.target_id)
                    WHEN 'admin' THEN (SELECT name FROM admins WHERE id = a.target_id)
                END AS target_name,
                a.detail, a.created_at
         FROM admin_actions a ORDER BY a.created_at DESC LIMIT $1",
    )
    .bind(limit)
    .fetch_all(ex)
    .await?)
}
