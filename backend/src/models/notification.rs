use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

/// Loại thông báo, để app chọn icon và nơi mở khi bấm.
pub mod kind {
    pub const MATCH: &str = "match";
    pub const BOUT_PROPOSED: &str = "bout_proposed";
    pub const BOUT_ACCEPTED: &str = "bout_accepted";
    pub const BOUT_DECLINED: &str = "bout_declined";
    pub const BOUT_CANCELLED: &str = "bout_cancelled";
    pub const BOUT_RESULT: &str = "bout_result";
    pub const BOUT_REMINDER: &str = "bout_reminder";
    pub const REVIEW: &str = "review";
    pub const VERIFICATION: &str = "verification";
}

#[derive(Debug, Clone, Serialize, FromRow)]
pub struct Notification {
    pub id: Uuid,
    pub kind: String,
    pub title: String,
    pub body: String,
    pub match_id: Option<Uuid>,
    pub bout_id: Option<Uuid>,
    pub actor_id: Option<Uuid>,
    pub actor_name: Option<String>,
    pub actor_photo: Option<String>,
    pub read_at: Option<DateTime<Utc>>,
    pub created_at: DateTime<Utc>,
}

/// Thông báo cần tạo (chưa có id).
#[derive(Debug, Clone)]
pub struct NewNotification {
    pub user_id: Uuid,
    pub kind: &'static str,
    pub title: String,
    pub body: String,
    pub match_id: Option<Uuid>,
    pub bout_id: Option<Uuid>,
    pub actor_id: Option<Uuid>,
}

#[derive(Debug, Serialize)]
pub struct NotificationPage {
    pub items: Vec<Notification>,
    pub unread: i64,
}

#[derive(Debug, Deserialize)]
pub struct NotificationsQuery {
    pub before: Option<DateTime<Utc>>,
    pub limit: Option<i64>,
}

#[derive(Debug, Deserialize)]
pub struct RegisterDeviceRequest {
    pub token: String,
    pub platform: String,
}
