use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

/// Tư thế yêu cầu trong ảnh selfie, để chống dùng ảnh có sẵn.
pub const POSES: &[&str] = &[
    "Giơ hai ngón tay chữ V cạnh mặt",
    "Nắm tay đưa lên ngang cằm như thủ thế",
    "Chạm ngón trỏ vào chóp mũi",
    "Giơ ngón cái lên cạnh má",
    "Đặt bàn tay mở lên trán như chào",
];

#[derive(Debug, Clone, Serialize, FromRow)]
pub struct Verification {
    pub id: Uuid,
    pub user_id: Uuid,
    pub pose: String,
    pub status: String,
    pub note: Option<String>,
    pub created_at: DateTime<Utc>,
    pub reviewed_at: Option<DateTime<Utc>>,
}

#[derive(Debug, Serialize)]
pub struct VerificationState {
    /// Tư thế cần làm cho lần gửi tiếp theo
    pub pose: String,
    pub latest: Option<Verification>,
}

#[derive(Debug, Deserialize)]
pub struct ReviewVerificationRequest {
    pub approve: bool,
    pub note: Option<String>,
}
