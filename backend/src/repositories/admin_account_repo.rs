//! SQL cho tài khoản quản trị, phiên đăng nhập, bước 2FA và mã khôi phục.
use chrono::{DateTime, Utc};
use sqlx::PgExecutor;
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::admin_account::{AdminAccount, AdminIdentity, AdminProfile, AdminRow, AdminSession, Challenge},
};

/// Sai mật khẩu / mã 2FA quá số lần này thì tạm khoá tài khoản.
pub const MAX_FAILED: i32 = 5;
pub const LOCK_MINUTES: i32 = 15;

const ROW_COLS: &str = "id, email, name, role, password_hash, totp_secret, totp_last_step,
                        locked_until, disabled_at";

pub async fn count_all<'e>(ex: impl PgExecutor<'e>) -> AppResult<i64> {
    Ok(sqlx::query_scalar("SELECT count(*) FROM admins").fetch_one(ex).await?)
}

pub async fn find<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<Option<AdminRow>> {
    Ok(sqlx::query_as(&format!("SELECT {ROW_COLS} FROM admins WHERE id = $1"))
        .bind(id)
        .fetch_optional(ex)
        .await?)
}

pub async fn find_by_email<'e>(ex: impl PgExecutor<'e>, email: &str) -> AppResult<Option<AdminRow>> {
    Ok(sqlx::query_as(&format!("SELECT {ROW_COLS} FROM admins WHERE lower(email) = lower($1)"))
        .bind(email)
        .fetch_optional(ex)
        .await?)
}

/// Lời mời còn hạn (tài khoản chưa bị vô hiệu hoá).
pub async fn find_by_invite<'e>(ex: impl PgExecutor<'e>, invite_hash: &str) -> AppResult<Option<AdminRow>> {
    Ok(sqlx::query_as(&format!(
        "SELECT {ROW_COLS} FROM admins
         WHERE invite_hash = $1 AND invite_expires_at > now() AND disabled_at IS NULL"
    ))
    .bind(invite_hash)
    .fetch_optional(ex)
    .await?)
}

/// Ghi một lần nhập sai. Trả về thời điểm mở khoá nếu lần này làm tài khoản bị tạm khoá.
pub async fn record_failure<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<Option<DateTime<Utc>>> {
    let locked: Option<DateTime<Utc>> = sqlx::query_scalar(
        "UPDATE admins SET
             locked_until = CASE WHEN failed_attempts + 1 >= $2
                                 THEN now() + make_interval(mins => $3) ELSE locked_until END,
             failed_attempts = CASE WHEN failed_attempts + 1 >= $2 THEN 0 ELSE failed_attempts + 1 END
         WHERE id = $1
         RETURNING CASE WHEN failed_attempts = 0 AND locked_until > now() THEN locked_until END",
    )
    .bind(id)
    .bind(MAX_FAILED)
    .bind(LOCK_MINUTES)
    .fetch_optional(ex)
    .await?
    .flatten();
    Ok(locked)
}

pub async fn record_login<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<()> {
    sqlx::query("UPDATE admins SET failed_attempts = 0, locked_until = NULL, last_login_at = now() WHERE id = $1")
        .bind(id)
        .execute(ex)
        .await?;
    Ok(())
}

/// Xoá bộ đếm nhập sai và trạng thái khoá.
pub async fn unlock<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<()> {
    sqlx::query("UPDATE admins SET failed_attempts = 0, locked_until = NULL WHERE id = $1")
        .bind(id)
        .execute(ex)
        .await?;
    Ok(())
}

/// Đánh dấu bước TOTP đã dùng. false = mã này (hoặc mã mới hơn) đã được dùng rồi.
pub async fn consume_totp_step<'e>(ex: impl PgExecutor<'e>, id: Uuid, step: i64) -> AppResult<bool> {
    let r = sqlx::query("UPDATE admins SET totp_last_step = $2 WHERE id = $1 AND totp_last_step < $2")
        .bind(id)
        .bind(step)
        .execute(ex)
        .await?;
    Ok(r.rows_affected() == 1)
}

// ───────────── Mã khôi phục ─────────────

pub async fn use_recovery_code<'e>(ex: impl PgExecutor<'e>, id: Uuid, code_hash: &str) -> AppResult<bool> {
    let r = sqlx::query(
        "UPDATE admin_recovery_codes SET used_at = now()
         WHERE admin_id = $1 AND code_hash = $2 AND used_at IS NULL",
    )
    .bind(id)
    .bind(code_hash)
    .execute(ex)
    .await?;
    Ok(r.rows_affected() == 1)
}

pub async fn delete_recovery_codes<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<()> {
    sqlx::query("DELETE FROM admin_recovery_codes WHERE admin_id = $1")
        .bind(id)
        .execute(ex)
        .await?;
    Ok(())
}

pub async fn insert_recovery_codes<'e>(ex: impl PgExecutor<'e>, id: Uuid, hashes: &[String]) -> AppResult<()> {
    sqlx::query("INSERT INTO admin_recovery_codes (admin_id, code_hash) SELECT $1, unnest($2::text[])")
        .bind(id)
        .bind(hashes)
        .execute(ex)
        .await?;
    Ok(())
}

// ───────────── Bước trung gian (challenge) ─────────────

pub async fn create_challenge<'e>(
    ex: impl PgExecutor<'e>,
    token_hash: &str,
    admin_id: Uuid,
    purpose: &str,
    totp_secret: Option<&str>,
    password_hash: Option<&str>,
    ttl_seconds: i64,
) -> AppResult<()> {
    sqlx::query(
        "INSERT INTO admin_challenges (token_hash, admin_id, purpose, totp_secret, password_hash, expires_at)
         VALUES ($1, $2, $3, $4, $5, now() + make_interval(secs => $6))",
    )
    .bind(token_hash)
    .bind(admin_id)
    .bind(purpose)
    .bind(totp_secret)
    .bind(password_hash)
    .bind(ttl_seconds as f64)
    .execute(ex)
    .await?;
    Ok(())
}

/// Lấy challenge còn hạn và tăng số lần thử (mỗi lần gọi là một lần nhập mã).
pub async fn take_attempt<'e>(ex: impl PgExecutor<'e>, token_hash: &str, purpose: &str) -> AppResult<Option<Challenge>> {
    Ok(sqlx::query_as(
        "UPDATE admin_challenges SET attempts = attempts + 1
         WHERE token_hash = $1 AND purpose = $2 AND expires_at > now()
         RETURNING admin_id, totp_secret, password_hash, attempts",
    )
    .bind(token_hash)
    .bind(purpose)
    .fetch_optional(ex)
    .await?)
}

pub async fn delete_challenge<'e>(ex: impl PgExecutor<'e>, token_hash: &str) -> AppResult<()> {
    sqlx::query("DELETE FROM admin_challenges WHERE token_hash = $1")
        .bind(token_hash)
        .execute(ex)
        .await?;
    Ok(())
}

pub async fn delete_challenges_of<'e>(ex: impl PgExecutor<'e>, admin_id: Uuid) -> AppResult<()> {
    sqlx::query("DELETE FROM admin_challenges WHERE admin_id = $1")
        .bind(admin_id)
        .execute(ex)
        .await?;
    Ok(())
}

/// Dọn phiên / challenge đã hết hạn quá 1 ngày.
pub async fn purge_expired<'e>(ex: impl PgExecutor<'e>) -> AppResult<()> {
    sqlx::query(
        "WITH c AS (DELETE FROM admin_challenges WHERE expires_at < now())
         DELETE FROM admin_sessions
         WHERE expires_at < now() - interval '1 day' OR revoked_at < now() - interval '1 day'",
    )
    .execute(ex)
    .await?;
    Ok(())
}

// ───────────── Phiên đăng nhập ─────────────

pub async fn create_session<'e>(
    ex: impl PgExecutor<'e>,
    admin_id: Uuid,
    token_hash: &str,
    ip: Option<&str>,
    user_agent: Option<&str>,
    ttl_hours: i32,
) -> AppResult<DateTime<Utc>> {
    Ok(sqlx::query_scalar(
        "INSERT INTO admin_sessions (admin_id, token_hash, ip, user_agent, expires_at)
         VALUES ($1, $2, $3, $4, now() + make_interval(hours => $5))
         RETURNING expires_at",
    )
    .bind(admin_id)
    .bind(token_hash)
    .bind(ip)
    .bind(user_agent)
    .bind(ttl_hours)
    .fetch_one(ex)
    .await?)
}

/// Phiên hợp lệ: chưa thu hồi, chưa hết hạn, không rảnh quá `idle_minutes`, tài khoản còn hoạt động.
/// `touch` = cập nhật lần hoạt động cuối (request chạy nền như đếm badge thì không tính).
pub async fn session_identity<'e>(
    ex: impl PgExecutor<'e>,
    token_hash: &str,
    touch: bool,
    idle_minutes: i32,
) -> AppResult<Option<AdminIdentity>> {
    Ok(sqlx::query_as(
        "UPDATE admin_sessions s
         SET last_seen_at = CASE WHEN $2 THEN now() ELSE s.last_seen_at END
         FROM admins a
         WHERE s.token_hash = $1 AND a.id = s.admin_id
           AND s.revoked_at IS NULL AND s.expires_at > now()
           AND s.last_seen_at > now() - make_interval(mins => $3)
           AND a.disabled_at IS NULL AND a.totp_secret IS NOT NULL
         RETURNING s.id AS session_id, a.id, a.email, a.name, a.role",
    )
    .bind(token_hash)
    .bind(touch)
    .bind(idle_minutes)
    .fetch_optional(ex)
    .await?)
}

pub async fn sessions_of<'e>(ex: impl PgExecutor<'e>, admin_id: Uuid, current: Uuid) -> AppResult<Vec<AdminSession>> {
    Ok(sqlx::query_as(
        "SELECT id, ip, user_agent, created_at, last_seen_at, expires_at, (id = $2) AS current
         FROM admin_sessions
         WHERE admin_id = $1 AND revoked_at IS NULL AND expires_at > now()
           AND last_seen_at > now() - interval '30 minutes'
         ORDER BY (id = $2) DESC, last_seen_at DESC",
    )
    .bind(admin_id)
    .bind(current)
    .fetch_all(ex)
    .await?)
}

pub async fn revoke_session<'e>(ex: impl PgExecutor<'e>, admin_id: Uuid, session_id: Uuid) -> AppResult<bool> {
    let r = sqlx::query(
        "UPDATE admin_sessions SET revoked_at = now()
         WHERE id = $1 AND admin_id = $2 AND revoked_at IS NULL",
    )
    .bind(session_id)
    .bind(admin_id)
    .execute(ex)
    .await?;
    Ok(r.rows_affected() == 1)
}

/// Thu hồi mọi phiên của một quản trị viên, trừ `except` (phiên đang dùng).
pub async fn revoke_sessions<'e>(ex: impl PgExecutor<'e>, admin_id: Uuid, except: Option<Uuid>) -> AppResult<u64> {
    let r = sqlx::query(
        "UPDATE admin_sessions SET revoked_at = now()
         WHERE admin_id = $1 AND revoked_at IS NULL AND id IS DISTINCT FROM $2",
    )
    .bind(admin_id)
    .bind(except)
    .execute(ex)
    .await?;
    Ok(r.rows_affected())
}

// ───────────── Hồ sơ & danh sách ─────────────

pub async fn profile<'e>(ex: impl PgExecutor<'e>, id: Uuid) -> AppResult<AdminProfile> {
    Ok(sqlx::query_as(
        "SELECT a.id, a.email, a.name, a.role, a.created_at, a.last_login_at,
                (SELECT count(*) FROM admin_recovery_codes r WHERE r.admin_id = a.id AND r.used_at IS NULL)
                    AS recovery_codes_left
         FROM admins a WHERE a.id = $1",
    )
    .bind(id)
    .fetch_one(ex)
    .await?)
}

pub async fn list<'e>(ex: impl PgExecutor<'e>) -> AppResult<Vec<AdminAccount>> {
    Ok(sqlx::query_as(
        "SELECT a.id, a.email, a.name, a.role,
                CASE WHEN a.disabled_at IS NOT NULL THEN 'disabled'
                     WHEN a.totp_secret IS NULL THEN 'invited'
                     ELSE 'active' END AS status,
                CASE WHEN a.locked_until > now() THEN a.locked_until END AS locked_until,
                a.invite_expires_at, c.name AS created_by_name, a.created_at, a.last_login_at,
                (SELECT count(*) FROM admin_sessions s
                 WHERE s.admin_id = a.id AND s.revoked_at IS NULL AND s.expires_at > now()
                   AND s.last_seen_at > now() - interval '30 minutes') AS active_sessions
         FROM admins a LEFT JOIN admins c ON c.id = a.created_by
         ORDER BY a.disabled_at IS NOT NULL, a.role = 'moderator', a.created_at",
    )
    .fetch_all(ex)
    .await?)
}

/// Tạo quản trị viên ở trạng thái "đã mời". Email trùng → 409.
pub async fn insert<'e>(
    ex: impl PgExecutor<'e>,
    email: &str,
    name: &str,
    role: &str,
    invite_hash: &str,
    invite_hours: i32,
    created_by: Option<Uuid>,
) -> AppResult<(Uuid, DateTime<Utc>)> {
    sqlx::query_as(
        "INSERT INTO admins (email, name, role, invite_hash, invite_expires_at, created_by)
         VALUES ($1, $2, $3, $4, now() + make_interval(hours => $5), $6)
         RETURNING id, invite_expires_at",
    )
    .bind(email)
    .bind(name)
    .bind(role)
    .bind(invite_hash)
    .bind(invite_hours)
    .bind(created_by)
    .fetch_one(ex)
    .await
    .map_err(|e| match &e {
        sqlx::Error::Database(db) if db.is_unique_violation() => {
            AppError::Conflict("Email này đã có tài khoản quản trị".into())
        }
        _ => e.into(),
    })
}

/// Hoàn tất lời mời: lưu mật khẩu + secret TOTP, xoá token mời.
pub async fn complete_invite<'e>(
    ex: impl PgExecutor<'e>,
    id: Uuid,
    password_hash: &str,
    totp_secret: &str,
    step: i64,
) -> AppResult<bool> {
    let r = sqlx::query(
        "UPDATE admins SET password_hash = $2, totp_secret = $3, totp_last_step = $4,
                invite_hash = NULL, invite_expires_at = NULL, failed_attempts = 0, locked_until = NULL
         WHERE id = $1 AND invite_hash IS NOT NULL AND invite_expires_at > now() AND disabled_at IS NULL",
    )
    .bind(id)
    .bind(password_hash)
    .bind(totp_secret)
    .bind(step)
    .execute(ex)
    .await?;
    Ok(r.rows_affected() == 1)
}

pub async fn set_password<'e>(ex: impl PgExecutor<'e>, id: Uuid, password_hash: &str) -> AppResult<()> {
    sqlx::query("UPDATE admins SET password_hash = $2 WHERE id = $1")
        .bind(id)
        .bind(password_hash)
        .execute(ex)
        .await?;
    Ok(())
}

pub async fn set_totp<'e>(ex: impl PgExecutor<'e>, id: Uuid, secret: &str, step: i64) -> AppResult<()> {
    sqlx::query("UPDATE admins SET totp_secret = $2, totp_last_step = $3 WHERE id = $1")
        .bind(id)
        .bind(secret)
        .bind(step)
        .execute(ex)
        .await?;
    Ok(())
}

pub async fn update<'e>(ex: impl PgExecutor<'e>, id: Uuid, name: Option<&str>, role: Option<&str>) -> AppResult<bool> {
    let r = sqlx::query("UPDATE admins SET name = COALESCE($2, name), role = COALESCE($3, role) WHERE id = $1")
        .bind(id)
        .bind(name)
        .bind(role)
        .execute(ex)
        .await?;
    Ok(r.rows_affected() == 1)
}

pub async fn set_disabled<'e>(ex: impl PgExecutor<'e>, id: Uuid, disabled: bool) -> AppResult<bool> {
    let r = sqlx::query(
        "UPDATE admins SET disabled_at = CASE WHEN $2 THEN now() END
         WHERE id = $1 AND (disabled_at IS NULL) = $2",
    )
    .bind(id)
    .bind(disabled)
    .execute(ex)
    .await?;
    Ok(r.rows_affected() == 1)
}

/// Xoá mật khẩu + 2FA, cấp lời mời mới (người đó tự thiết lập lại từ đầu).
pub async fn reset_with_invite<'e>(
    ex: impl PgExecutor<'e>,
    id: Uuid,
    invite_hash: &str,
    invite_hours: i32,
    make_owner: bool,
) -> AppResult<DateTime<Utc>> {
    Ok(sqlx::query_scalar(
        "UPDATE admins SET password_hash = NULL, totp_secret = NULL, totp_last_step = 0,
                failed_attempts = 0, locked_until = NULL,
                invite_hash = $2, invite_expires_at = now() + make_interval(hours => $3),
                role = CASE WHEN $4 THEN 'owner' ELSE role END,
                disabled_at = CASE WHEN $4 THEN NULL ELSE disabled_at END
         WHERE id = $1
         RETURNING invite_expires_at",
    )
    .bind(id)
    .bind(invite_hash)
    .bind(invite_hours)
    .bind(make_owner)
    .fetch_one(ex)
    .await?)
}
