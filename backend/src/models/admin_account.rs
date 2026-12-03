//! Tài khoản quản trị, phiên đăng nhập và các bước 2FA.
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

pub const ROLES: &[&str] = &["owner", "moderator"];

/// Bản ghi đầy đủ (chỉ dùng nội bộ: có hash mật khẩu và secret TOTP).
#[derive(Debug, sqlx::FromRow)]
pub struct AdminRow {
    pub id: Uuid,
    pub email: String,
    pub name: String,
    pub role: String,
    pub password_hash: Option<String>,
    pub totp_secret: Option<String>,
    pub totp_last_step: i64,
    pub locked_until: Option<DateTime<Utc>>,
    pub disabled_at: Option<DateTime<Utc>>,
}

/// Người đang đăng nhập (từ phiên), dùng cho phân quyền và nhật ký.
#[derive(Debug, Clone, sqlx::FromRow)]
pub struct AdminIdentity {
    pub session_id: Uuid,
    pub id: Uuid,
    pub email: String,
    pub name: String,
    pub role: String,
}

impl AdminIdentity {
    pub fn is_owner(&self) -> bool {
        self.role == "owner"
    }
}

/// Hồ sơ của chính mình.
#[derive(Debug, Serialize, sqlx::FromRow)]
pub struct AdminProfile {
    pub id: Uuid,
    pub email: String,
    pub name: String,
    pub role: String,
    pub created_at: DateTime<Utc>,
    pub last_login_at: Option<DateTime<Utc>>,
    pub recovery_codes_left: i64,
}

/// Một dòng trong danh sách quản trị viên (trang chủ sở hữu).
#[derive(Debug, Serialize, sqlx::FromRow)]
pub struct AdminAccount {
    pub id: Uuid,
    pub email: String,
    pub name: String,
    pub role: String,
    /// active | invited | disabled
    pub status: String,
    pub locked_until: Option<DateTime<Utc>>,
    pub invite_expires_at: Option<DateTime<Utc>>,
    pub created_by_name: Option<String>,
    pub created_at: DateTime<Utc>,
    pub last_login_at: Option<DateTime<Utc>>,
    pub active_sessions: i64,
}

#[derive(Debug, Serialize, sqlx::FromRow)]
pub struct AdminSession {
    pub id: Uuid,
    pub ip: Option<String>,
    pub user_agent: Option<String>,
    pub created_at: DateTime<Utc>,
    pub last_seen_at: DateTime<Utc>,
    pub expires_at: DateTime<Utc>,
    #[sqlx(default)]
    pub current: bool,
}

#[derive(Debug, sqlx::FromRow)]
pub struct Challenge {
    pub admin_id: Uuid,
    pub totp_secret: Option<String>,
    pub password_hash: Option<String>,
    pub attempts: i32,
}

// ───────────── Request / response ─────────────

#[derive(Debug, Deserialize)]
pub struct LoginRequest {
    pub email: String,
    pub password: String,
}

#[derive(Debug, Serialize)]
pub struct ChallengeResponse {
    pub challenge: String,
    pub expires_in: i64,
}

#[derive(Debug, Deserialize)]
pub struct VerifyRequest {
    pub challenge: String,
    /// 6 chữ số từ app xác thực, hoặc một mã khôi phục.
    pub code: String,
}

#[derive(Debug, Serialize)]
pub struct SessionResponse {
    pub token: String,
    pub expires_at: DateTime<Utc>,
    pub admin: AdminProfile,
    /// Chỉ có khi vừa thiết lập 2FA / tạo lại mã: hiển thị đúng một lần.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub recovery_codes: Option<Vec<String>>,
}

#[derive(Debug, Deserialize)]
pub struct InviteRequest {
    pub token: String,
}

#[derive(Debug, Serialize)]
pub struct InviteInfo {
    pub email: String,
    pub name: String,
    pub role: String,
}

#[derive(Debug, Deserialize)]
pub struct InviteStartRequest {
    pub token: String,
    pub password: String,
}

/// Bước quét mã QR.
#[derive(Debug, Serialize)]
pub struct EnrollResponse {
    pub challenge: String,
    pub secret: String,
    pub otpauth_url: String,
    /// Mã QR dạng SVG (do máy chủ tạo, không chứa dữ liệu người dùng ngoài link otpauth).
    pub qr_svg: String,
    pub expires_in: i64,
}

#[derive(Debug, Deserialize)]
pub struct ChangePasswordRequest {
    pub current_password: String,
    pub new_password: String,
    pub code: String,
}

#[derive(Debug, Deserialize)]
pub struct CodeRequest {
    pub code: String,
}

#[derive(Debug, Deserialize)]
pub struct PasswordRequest {
    pub password: String,
}

#[derive(Debug, Serialize)]
pub struct RecoveryCodesResponse {
    pub recovery_codes: Vec<String>,
}

#[derive(Debug, Deserialize)]
pub struct CreateAdminRequest {
    pub email: String,
    pub name: String,
    pub role: String,
}

#[derive(Debug, Deserialize)]
pub struct UpdateAdminRequest {
    pub name: Option<String>,
    pub role: Option<String>,
}

#[derive(Debug, Serialize)]
pub struct InviteLink {
    pub admin_id: Uuid,
    /// Token mời (chỉ trả một lần). Trang quản trị ghép thành `/admin/#/invite/<token>`.
    pub invite_token: String,
    pub invite_expires_at: DateTime<Utc>,
}
