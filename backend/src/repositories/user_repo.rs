use sqlx::PgExecutor;
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::{
        leaderboard::LeaderboardEntry,
        user::{FighterCard, MyProfile, UpdateProfileRequest},
    },
};

const MY_PROFILE_COLUMNS: &str = "
    id, email, display_name, bio, birth_year, weight_kg, height_cm, stance,
    disciplines, skill_level, photos, elo, wins, losses, draws,
    ST_Y(location::geometry) AS lat, ST_X(location::geometry) AS lng,
    max_distance_km, weight_tolerance_kg,
    pref_disciplines, pref_skill_levels, pref_age_min, pref_age_max,
    verified_at IS NOT NULL AS verified,
    premium_until,
    (SELECT v.status FROM verifications v WHERE v.user_id = users.id
     ORDER BY v.created_at DESC LIMIT 1) AS verification_status,
    (SELECT ROUND(AVG(r.sportsmanship)::numeric, 1)::float8 FROM bout_reviews r
     WHERE r.reviewee_id = users.id) AS rating_avg,
    (SELECT COUNT(r.sportsmanship) FROM bout_reviews r WHERE r.reviewee_id = users.id) AS rating_count,
    (SELECT COUNT(*) FROM bout_reviews r WHERE r.reviewee_id = users.id AND r.no_show) AS no_show_count,
    created_at";

/// Thẻ đối thủ nhìn từ góc của `me` ($1): tính khoảng cách & cờ "đã thách đấu mình".
const FIGHTER_CARD_SELECT: &str = "
    SELECT u.id, u.display_name, u.bio,
           (EXTRACT(YEAR FROM now())::int - u.birth_year) AS age,
           u.weight_kg, u.height_cm, u.stance, u.disciplines, u.skill_level, u.photos,
           u.elo, u.wins, u.losses, u.draws,
           CASE WHEN u.location IS NULL OR me.location IS NULL THEN NULL
                ELSE ST_Distance(u.location, me.location) / 1000.0 END AS distance_km,
           EXISTS (SELECT 1 FROM swipes s
                   WHERE s.swiper_id = u.id AND s.target_id = me.id
                     AND s.action = 'challenge') AS challenged_me,
           u.verified_at IS NOT NULL AS verified,
           COALESCE(u.premium_until > now(), FALSE) AS premium,
           rv.rating_avg, rv.rating_count, rv.no_show_count
    FROM users u
    CROSS JOIN (SELECT id, location, weight_kg, elo, max_distance_km, weight_tolerance_kg,
                       pref_disciplines, pref_skill_levels, pref_age_min, pref_age_max
                FROM users WHERE id = $1) me
    CROSS JOIN LATERAL (
        SELECT ROUND(AVG(r.sportsmanship)::numeric, 1)::float8 AS rating_avg,
               COUNT(r.sportsmanship) AS rating_count,
               COUNT(*) FILTER (WHERE r.no_show) AS no_show_count
        FROM bout_reviews r WHERE r.reviewee_id = u.id) rv";

/// Hai người không chặn nhau (theo cả hai chiều). Dùng alias `u` và `me`.
const NOT_BLOCKED: &str = "
    NOT EXISTS (SELECT 1 FROM blocks b
                WHERE (b.blocker_id = me.id AND b.blocked_id = u.id)
                   OR (b.blocker_id = u.id AND b.blocked_id = me.id))";

pub async fn create<'e>(
    ex: impl PgExecutor<'e>,
    email: &str,
    password_hash: &str,
    display_name: &str,
) -> AppResult<MyProfile> {
    let sql = format!(
        "INSERT INTO users (email, password_hash, display_name) VALUES ($1, $2, $3)
         RETURNING {MY_PROFILE_COLUMNS}"
    );
    sqlx::query_as::<_, MyProfile>(&sql)
        .bind(email)
        .bind(password_hash)
        .bind(display_name)
        .fetch_one(ex)
        .await
        .map_err(|e| match &e {
            sqlx::Error::Database(db) if db.is_unique_violation() => {
                AppError::Conflict("Email đã được sử dụng".into())
            }
            _ => e.into(),
        })
}

pub async fn find_credentials<'e>(
    ex: impl PgExecutor<'e>,
    email: &str,
) -> AppResult<Option<(Uuid, String)>> {
    Ok(
        sqlx::query_as::<_, (Uuid, String)>("SELECT id, password_hash FROM users WHERE email = $1")
            .bind(email)
            .fetch_optional(ex)
            .await?,
    )
}

/// Tài khoản còn tồn tại và không bị khoá.
pub async fn is_active<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<bool> {
    Ok(sqlx::query_scalar::<_, bool>("SELECT banned_at IS NULL FROM users WHERE id = $1")
        .bind(id)
        .fetch_optional(ex)
        .await?
        .unwrap_or(false))
}

/// Lý do khoá (None = không bị khoá).
pub async fn ban_reason<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<Option<String>> {
    Ok(sqlx::query_as::<_, (Option<chrono::DateTime<chrono::Utc>>, Option<String>)>(
        "SELECT banned_at, ban_reason FROM users WHERE id = $1",
    )
    .bind(id)
    .fetch_optional(ex)
    .await?
    .and_then(|(at, reason)| at.map(|_| reason.unwrap_or_default())))
}

/// Có tài khoản với id này không (kể cả đang bị khoá).
pub async fn exists_any<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<bool> {
    Ok(sqlx::query_scalar::<_, bool>("SELECT EXISTS (SELECT 1 FROM users WHERE id = $1)")
        .bind(id)
        .fetch_one(ex)
        .await?)
}

/// Có tài khoản đang hoạt động (không bị khoá) với id này không.
pub async fn exists<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<bool> {
    Ok(
        sqlx::query_scalar::<_, bool>("SELECT EXISTS (SELECT 1 FROM users WHERE id = $1 AND banned_at IS NULL)")
            .bind(id)
            .fetch_one(ex)
            .await?,
    )
}

pub async fn get_profile<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<Option<MyProfile>> {
    let sql = format!("SELECT {MY_PROFILE_COLUMNS} FROM users WHERE id = $1");
    Ok(sqlx::query_as::<_, MyProfile>(&sql)
        .bind(id)
        .fetch_optional(ex)
        .await?)
}

pub async fn update_profile<'e>(
    ex: impl PgExecutor<'e>,
    id: Uuid,
    req: &UpdateProfileRequest,
) -> AppResult<MyProfile> {
    let sql = format!(
        "UPDATE users SET
            display_name        = COALESCE($2, display_name),
            bio                 = COALESCE($3, bio),
            birth_year          = COALESCE($4, birth_year),
            weight_kg           = COALESCE($5, weight_kg),
            height_cm           = COALESCE($6, height_cm),
            stance              = COALESCE($7, stance),
            disciplines         = COALESCE($8, disciplines),
            skill_level         = COALESCE($9, skill_level),
            photos              = COALESCE($10, photos),
            max_distance_km     = COALESCE($11, max_distance_km),
            weight_tolerance_kg = COALESCE($12, weight_tolerance_kg),
            pref_disciplines    = COALESCE($13, pref_disciplines),
            pref_skill_levels   = COALESCE($14, pref_skill_levels),
            pref_age_min        = COALESCE($15, pref_age_min),
            pref_age_max        = COALESCE($16, pref_age_max),
            updated_at          = now()
         WHERE id = $1
         RETURNING {MY_PROFILE_COLUMNS}"
    );
    sqlx::query_as::<_, MyProfile>(&sql)
        .bind(id)
        .bind(&req.display_name)
        .bind(&req.bio)
        .bind(req.birth_year)
        .bind(req.weight_kg)
        .bind(req.height_cm)
        .bind(&req.stance)
        .bind(&req.disciplines)
        .bind(&req.skill_level)
        .bind(&req.photos)
        .bind(req.max_distance_km)
        .bind(req.weight_tolerance_kg)
        .bind(&req.pref_disciplines)
        .bind(&req.pref_skill_levels)
        .bind(req.pref_age_min)
        .bind(req.pref_age_max)
        .fetch_optional(ex)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy người dùng"))
}

pub async fn update_location<'e>(
    ex: impl PgExecutor<'e>,
    id: Uuid,
    lat: f64,
    lng: f64,
) -> AppResult<MyProfile> {
    let sql = format!(
        "UPDATE users SET
            location = ST_SetSRID(ST_MakePoint($2, $3), 4326)::geography,
            last_active_at = now()
         WHERE id = $1
         RETURNING {MY_PROFILE_COLUMNS}"
    );
    sqlx::query_as::<_, MyProfile>(&sql)
        .bind(id)
        .bind(lng)
        .bind(lat)
        .fetch_optional(ex)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy người dùng"))
}

pub async fn fighter_card<'e>(
    ex: impl PgExecutor<'e>,
    viewer: Uuid,
    target: Uuid,
) -> AppResult<Option<FighterCard>> {
    let sql = format!("{FIGHTER_CARD_SELECT} WHERE u.id = $2");
    Ok(sqlx::query_as::<_, FighterCard>(&sql)
        .bind(viewer)
        .bind(target)
        .fetch_optional(ex)
        .await?)
}

/// Gợi ý đối thủ:
/// - trong bán kính `max_distance_km` (nếu cả hai có vị trí) — dùng chỉ mục GIST
/// - cân nặng chênh lệch trong `weight_tolerance_kg`
/// - đúng bộ lọc môn võ / trình độ / độ tuổi (mảng rỗng, NULL = không lọc)
/// - chưa quẹt, không chặn nhau hai chiều
/// - ưu tiên người đã thách đấu mình, rồi tới Elo gần + khoảng cách gần;
///   người hay bỏ kèo bị đẩy xuống, người đã xác minh được đẩy lên nhẹ
pub async fn discover<'e>(
    ex: impl PgExecutor<'e>,
    me: Uuid,
    limit: i64,
) -> AppResult<Vec<FighterCard>> {
    let sql = format!(
        "{FIGHTER_CARD_SELECT}
        WHERE u.id <> me.id
          AND u.banned_at IS NULL
          AND (me.location IS NULL OR u.location IS NULL
               OR ST_DWithin(u.location, me.location, me.max_distance_km * 1000.0::float8))
          AND (me.weight_kg IS NULL OR u.weight_kg IS NULL
               OR abs(u.weight_kg - me.weight_kg) <= me.weight_tolerance_kg)
          AND (cardinality(me.pref_disciplines) = 0 OR u.disciplines && me.pref_disciplines)
          AND (cardinality(me.pref_skill_levels) = 0 OR u.skill_level = ANY (me.pref_skill_levels))
          AND (me.pref_age_min IS NULL OR u.birth_year IS NULL
               OR EXTRACT(YEAR FROM now())::int - u.birth_year >= me.pref_age_min)
          AND (me.pref_age_max IS NULL OR u.birth_year IS NULL
               OR EXTRACT(YEAR FROM now())::int - u.birth_year <= me.pref_age_max)
          AND NOT EXISTS (SELECT 1 FROM swipes s
                          WHERE s.swiper_id = me.id AND s.target_id = u.id)
          AND {NOT_BLOCKED}
        ORDER BY challenged_me DESC,
                 abs(u.elo - me.elo)
                   + COALESCE(ST_Distance(u.location, me.location) / 1000.0, 0) * 5
                   + rv.no_show_count * 150
                   - CASE WHEN u.verified_at IS NULL THEN 0 ELSE 40 END ASC
        LIMIT $2"
    );
    Ok(sqlx::query_as::<_, FighterCard>(&sql)
        .bind(me)
        .bind(limit)
        .fetch_all(ex)
        .await?)
}

/// Thẻ võ sĩ xem từ hồ sơ công khai / bảng xếp hạng: ẩn nếu hai bên chặn nhau.
pub async fn public_card<'e>(
    ex: impl PgExecutor<'e>,
    viewer: Uuid,
    target: Uuid,
) -> AppResult<Option<FighterCard>> {
    let sql = format!("{FIGHTER_CARD_SELECT} WHERE u.id = $2 AND u.banned_at IS NULL AND {NOT_BLOCKED}");
    Ok(sqlx::query_as::<_, FighterCard>(&sql)
        .bind(viewer)
        .bind(target)
        .fetch_optional(ex)
        .await?)
}

/// Điều kiện "người này đã Chiến / Thách đấu mình mà mình chưa quẹt lại" (alias `u`, `me`).
const LIKED_ME: &str = "
    u.id <> me.id
    AND u.banned_at IS NULL
    AND EXISTS (SELECT 1 FROM swipes s
                WHERE s.swiper_id = u.id AND s.target_id = me.id AND s.action <> 'dodge')
    AND NOT EXISTS (SELECT 1 FROM swipes s WHERE s.swiper_id = me.id AND s.target_id = u.id)";

/// Số người đã Chiến / Thách đấu mình mà mình chưa quẹt lại.
pub async fn likes_count<'e>(ex: impl PgExecutor<'e>, me: Uuid) -> AppResult<i64> {
    let sql = format!(
        "SELECT COUNT(*) FROM users u CROSS JOIN (SELECT id FROM users WHERE id = $1) me
         WHERE {LIKED_ME} AND {NOT_BLOCKED}"
    );
    Ok(sqlx::query_scalar::<_, i64>(&sql).bind(me).fetch_one(ex).await?)
}

/// Danh sách "Ai đã Chiến bạn", mới nhất trước, người thách đấu lên đầu.
pub async fn likes<'e>(ex: impl PgExecutor<'e>, me: Uuid, limit: i64) -> AppResult<Vec<FighterCard>> {
    let sql = format!(
        "{FIGHTER_CARD_SELECT}
        WHERE {LIKED_ME} AND {NOT_BLOCKED}
        ORDER BY challenged_me DESC,
                 (SELECT s.created_at FROM swipes s WHERE s.swiper_id = u.id AND s.target_id = me.id) DESC
        LIMIT $2"
    );
    Ok(sqlx::query_as::<_, FighterCard>(&sql)
        .bind(me)
        .bind(limit)
        .fetch_all(ex)
        .await?)
}

/// Tên + ảnh đầu tiên, để ghi vào thông báo.
pub async fn name_of<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<String> {
    Ok(
        sqlx::query_scalar::<_, String>("SELECT display_name FROM users WHERE id = $1")
            .bind(id)
            .fetch_optional(ex)
            .await?
            .unwrap_or_else(|| "Đối thủ".into()),
    )
}

pub async fn find_id_by_email<'e>(ex: impl PgExecutor<'e>, email: &str) -> AppResult<Option<Uuid>> {
    Ok(sqlx::query_scalar::<_, Uuid>("SELECT id FROM users WHERE email = $1")
        .bind(email)
        .fetch_optional(ex)
        .await?)
}

pub async fn password_hash<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<Option<String>> {
    Ok(sqlx::query_scalar::<_, String>("SELECT password_hash FROM users WHERE id = $1")
        .bind(id)
        .fetch_optional(ex)
        .await?)
}

pub async fn set_password<'e>(ex: impl PgExecutor<'e>, id: Uuid, hash: &str) -> AppResult<()> {
    sqlx::query("UPDATE users SET password_hash = $2, updated_at = now() WHERE id = $1")
        .bind(id)
        .bind(hash)
        .execute(ex)
        .await?;
    Ok(())
}

pub async fn photos<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<Vec<String>> {
    Ok(sqlx::query_scalar::<_, Vec<String>>("SELECT photos FROM users WHERE id = $1")
        .bind(id)
        .fetch_optional(ex)
        .await?
        .unwrap_or_default())
}

/// Thêm ảnh vào cuối album. None nếu album đã đủ `max` ảnh.
pub async fn append_photo<'e>(
    ex: impl PgExecutor<'e>,
    id: Uuid,
    path: &str,
    max: i32,
) -> AppResult<Option<MyProfile>> {
    let sql = format!(
        "UPDATE users SET photos = array_append(photos, $2), updated_at = now()
         WHERE id = $1 AND cardinality(photos) < $3
         RETURNING {MY_PROFILE_COLUMNS}"
    );
    Ok(sqlx::query_as::<_, MyProfile>(&sql)
        .bind(id)
        .bind(path)
        .bind(max)
        .fetch_optional(ex)
        .await?)
}

pub async fn set_verified<'e>(ex: impl PgExecutor<'e>, id: Uuid, verified: bool) -> AppResult<()> {
    sqlx::query(
        "UPDATE users SET verified_at = CASE WHEN $2 THEN COALESCE(verified_at, now()) END
         WHERE id = $1",
    )
    .bind(id)
    .bind(verified)
    .execute(ex)
    .await?;
    Ok(())
}

pub async fn delete<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<()> {
    sqlx::query("DELETE FROM users WHERE id = $1")
        .bind(id)
        .execute(ex)
        .await?;
    Ok(())
}

/// Bảng xếp hạng: chỉ tính võ sĩ đã có ít nhất một trận được ghi nhận.
/// Trả về (top `limit`, vị trí của `me` nếu có trong bảng).
pub async fn leaderboard<'e, E>(
    ex: E,
    me: Uuid,
    discipline: Option<&str>,
    nearby: bool,
    limit: i64,
) -> AppResult<(Vec<LeaderboardEntry>, Option<LeaderboardEntry>)>
where
    E: PgExecutor<'e> + Copy,
{
    const BOARD: &str = "
        WITH me AS (SELECT id, location, max_distance_km FROM users WHERE id = $1),
        board AS (
            SELECT RANK() OVER (ORDER BY u.elo DESC, u.wins DESC) AS rank,
                   u.id, u.display_name, u.photos[1] AS photo, u.elo, u.wins, u.losses, u.draws,
                   u.disciplines, u.verified_at IS NOT NULL AS verified,
                   COALESCE(u.premium_until > now(), FALSE) AS premium,
                   CASE WHEN u.location IS NULL OR me.location IS NULL THEN NULL
                        ELSE ST_Distance(u.location, me.location) / 1000.0 END AS distance_km
            FROM users u CROSS JOIN me
            WHERE u.wins + u.losses + u.draws > 0
              AND u.banned_at IS NULL
              AND ($2::text IS NULL OR $2 = ANY (u.disciplines))
              AND (NOT $3 OR (me.location IS NOT NULL AND u.location IS NOT NULL
                              AND ST_DWithin(u.location, me.location, me.max_distance_km * 1000.0::float8)))
              AND NOT EXISTS (SELECT 1 FROM blocks b
                              WHERE (b.blocker_id = me.id AND b.blocked_id = u.id)
                                 OR (b.blocker_id = u.id AND b.blocked_id = me.id)))";

    let top = sqlx::query_as::<_, LeaderboardEntry>(&format!(
        "{BOARD} SELECT * FROM board ORDER BY rank, display_name LIMIT $4"
    ))
    .bind(me)
    .bind(discipline)
    .bind(nearby)
    .bind(limit)
    .fetch_all(ex)
    .await?;

    let mine = sqlx::query_as::<_, LeaderboardEntry>(&format!(
        "{BOARD} SELECT * FROM board WHERE id = $1 AND $4 > 0"
    ))
    .bind(me)
    .bind(discipline)
    .bind(nearby)
    .bind(limit)
    .fetch_optional(ex)
    .await?;

    Ok((top, mine))
}

pub async fn lock_elo<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<i32> {
    Ok(
        sqlx::query_scalar::<_, i32>("SELECT elo FROM users WHERE id = $1 FOR UPDATE")
            .bind(id)
            .fetch_one(ex)
            .await?,
    )
}

/// Cập nhật Elo và thành tích sau một trận đã xác nhận.
pub async fn apply_bout_result<'e>(
    ex: impl PgExecutor<'e>,
    id: Uuid,
    new_elo: i32,
    win: bool,
    loss: bool,
    draw: bool,
) -> AppResult<()> {
    sqlx::query(
        "UPDATE users SET
            elo = $2,
            wins = wins + $3::int,
            losses = losses + $4::int,
            draws = draws + $5::int,
            updated_at = now()
         WHERE id = $1",
    )
    .bind(id)
    .bind(new_elo)
    .bind(win as i32)
    .bind(loss as i32)
    .bind(draw as i32)
    .execute(ex)
    .await?;
    Ok(())
}
