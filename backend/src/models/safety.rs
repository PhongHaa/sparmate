use chrono::{DateTime, Utc};
use serde::Serialize;
use sqlx::FromRow;
use uuid::Uuid;

/// Một người trong danh sách đã chặn.
#[derive(Debug, Serialize, FromRow)]
pub struct BlockedUser {
    pub id: Uuid,
    pub display_name: String,
    pub photo: Option<String>,
    pub blocked_at: DateTime<Utc>,
}
