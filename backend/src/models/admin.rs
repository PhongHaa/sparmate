//! Dữ liệu cho trang quản trị. Chỉ trả về qua `/api/admin/*` (cần phiên đăng nhập quản trị + 2FA).
use chrono::{DateTime, NaiveDate, Utc};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

// ───────────── Tổng quan ─────────────

#[derive(Debug, Serialize, FromRow)]
pub struct StatCounts {
    pub users_total: i64,
    pub users_new_7d: i64,
    pub users_verified: i64,
    pub users_banned: i64,
    pub matches_total: i64,
    pub matches_7d: i64,
    pub messages_7d: i64,
    pub bouts_completed: i64,
    pub bouts_upcoming: i64,
    pub pending_verifications: i64,
    pub open_reports: i64,
    pub disputed_bouts: i64,
    pub gyms: i64,
}

#[derive(Debug, Serialize, FromRow)]
pub struct DayCount {
    pub day: NaiveDate,
    pub count: i64,
}

#[derive(Debug, Serialize)]
pub struct AdminStats {
    #[serde(flatten)]
    pub counts: StatCounts,
    /// 14 ngày gần nhất, đủ cả ngày bằng 0
    pub signups_by_day: Vec<DayCount>,
    pub bouts_by_day: Vec<DayCount>,
}

// ───────────── Người dùng ─────────────

#[derive(Debug, Serialize, FromRow)]
pub struct AdminUser {
    pub id: Uuid,
    pub email: String,
    pub display_name: String,
    pub bio: String,
    pub birth_year: Option<i32>,
    pub weight_kg: Option<f64>,
    pub disciplines: Vec<String>,
    pub skill_level: String,
    pub photos: Vec<String>,
    pub elo: i32,
    pub wins: i32,
    pub losses: i32,
    pub draws: i32,
    pub verified: bool,
    pub banned_at: Option<DateTime<Utc>>,
    pub ban_reason: Option<String>,
    pub created_at: DateTime<Utc>,
    pub open_reports: i64,
    pub total_reports: i64,
    pub no_show_count: i64,
    pub rating_avg: Option<f64>,
    pub rating_count: i64,
    pub matches_count: i64,
}

#[derive(Debug, Deserialize)]
pub struct AdminUsersQuery {
    pub q: Option<String>,
    /// all | banned | verified | reported | unreliable
    pub filter: Option<String>,
    pub limit: Option<i64>,
    pub offset: Option<i64>,
}

#[derive(Debug, Serialize)]
pub struct AdminUserPage {
    pub items: Vec<AdminUser>,
    pub total: i64,
}

#[derive(Debug, Serialize)]
pub struct AdminUserDetail {
    pub user: AdminUser,
    pub reports_against: Vec<AdminReport>,
    pub bouts: Vec<AdminBout>,
    pub verifications: Vec<AdminVerification>,
}

#[derive(Debug, Deserialize)]
pub struct BanRequest {
    pub reason: String,
}

// ───────────── Xác minh ─────────────

#[derive(Debug, Serialize, FromRow)]
pub struct AdminVerification {
    pub id: Uuid,
    pub user_id: Uuid,
    pub display_name: String,
    pub email: String,
    pub photos: Vec<String>,
    pub pose: String,
    pub status: String,
    pub note: Option<String>,
    pub created_at: DateTime<Utc>,
    pub reviewed_at: Option<DateTime<Utc>>,
    /// Số lần bị từ chối trước đó
    pub previous_rejections: i64,
}

// ───────────── Báo cáo ─────────────

#[derive(Debug, Serialize, FromRow)]
pub struct AdminReport {
    pub id: Uuid,
    pub reason: String,
    pub status: String,
    pub created_at: DateTime<Utc>,
    pub resolved_at: Option<DateTime<Utc>>,
    pub resolution_note: Option<String>,
    pub reporter_id: Uuid,
    pub reporter_name: String,
    pub reporter_photo: Option<String>,
    pub reported_id: Uuid,
    pub reported_name: String,
    pub reported_email: String,
    pub reported_photo: Option<String>,
    pub reported_verified: bool,
    pub reported_banned: bool,
    /// Tổng số báo cáo đang mở nhắm vào người bị báo cáo
    pub reported_open_reports: i64,
}

#[derive(Debug, Deserialize)]
pub struct StatusQuery {
    pub status: Option<String>,
}

#[derive(Debug, Deserialize)]
pub struct ResolveReportRequest {
    /// dismiss | ban
    pub action: String,
    pub note: Option<String>,
}

// ───────────── Trận / tranh chấp ─────────────

#[derive(Debug, Serialize, FromRow)]
pub struct AdminBout {
    pub id: Uuid,
    pub match_id: Uuid,
    pub discipline: String,
    pub venue: String,
    pub scheduled_at: DateTime<Utc>,
    pub status: String,
    pub a_report: Option<String>,
    pub b_report: Option<String>,
    pub winner_id: Option<Uuid>,
    pub is_draw: bool,
    pub a_elo_delta: Option<i32>,
    pub b_elo_delta: Option<i32>,
    pub user_a: Uuid,
    pub a_name: String,
    pub a_photo: Option<String>,
    pub a_elo: i32,
    pub user_b: Uuid,
    pub b_name: String,
    pub b_photo: Option<String>,
    pub b_elo: i32,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Deserialize)]
pub struct ResolveBoutRequest {
    /// a_win | b_win | draw | cancel
    pub outcome: String,
    pub note: Option<String>,
}

// ───────────── Phòng tập ─────────────

#[derive(Debug, Deserialize)]
pub struct GymInput {
    pub name: String,
    pub address: String,
    pub city: String,
    #[serde(default)]
    pub disciplines: Vec<String>,
    #[serde(default = "yes")]
    pub has_supervisor: bool,
    #[serde(default)]
    pub open_hours: String,
    pub lat: f64,
    pub lng: f64,
}

fn yes() -> bool {
    true
}

// ───────────── Nhật ký ─────────────

#[derive(Debug, Serialize, FromRow)]
pub struct AdminAction {
    pub id: Uuid,
    pub admin_name: String,
    pub action: String,
    pub target_type: String,
    pub target_id: Option<Uuid>,
    /// Tên người dùng / phòng tập hiện tại (None nếu đã bị xoá)
    pub target_name: Option<String>,
    pub detail: String,
    pub created_at: DateTime<Utc>,
}

#[derive(Debug, Deserialize)]
pub struct AuditQuery {
    pub limit: Option<i64>,
}
