use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

pub mod status {
    pub const PROPOSED: &str = "proposed";
    pub const ACCEPTED: &str = "accepted";
    pub const DECLINED: &str = "declined";
    pub const CANCELLED: &str = "cancelled";
    pub const DISPUTED: &str = "disputed";
    pub const COMPLETED: &str = "completed";
}

/// Kết quả báo cáo, tương đối với user_a / user_b của kèo.
pub mod outcome {
    pub const A_WIN: &str = "a_win";
    pub const B_WIN: &str = "b_win";
    pub const DRAW: &str = "draw";
}

#[derive(Debug, Clone, Serialize, FromRow)]
pub struct Bout {
    pub id: Uuid,
    pub match_id: Uuid,
    pub proposer_id: Uuid,
    pub discipline: String,
    pub venue: String,
    pub scheduled_at: DateTime<Utc>,
    pub rounds: i32,
    pub round_minutes: i32,
    pub status: String,
    pub a_report: Option<String>,
    pub b_report: Option<String>,
    pub winner_id: Option<Uuid>,
    pub is_draw: bool,
    pub gym_id: Option<Uuid>,
    /// Elo mỗi bên được cộng/trừ khi trận chốt
    pub a_elo_delta: Option<i32>,
    pub b_elo_delta: Option<i32>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
    /// Lấy từ bảng matches để client biết mình là bên A hay B
    pub user_a: Uuid,
    pub user_b: Uuid,
    /// Mỗi bên đã gửi đánh giá đối thủ chưa
    pub a_reviewed: bool,
    pub b_reviewed: bool,
}

#[derive(Debug, Deserialize)]
pub struct ProposeBoutRequest {
    pub discipline: String,
    /// Chọn từ danh bạ phòng tập; khi có, `venue` được điền từ tên + địa chỉ phòng tập.
    pub gym_id: Option<Uuid>,
    #[serde(default)]
    pub venue: String,
    pub scheduled_at: DateTime<Utc>,
    pub rounds: i32,
    pub round_minutes: i32,
}

#[derive(Debug, Deserialize)]
pub struct RespondBoutRequest {
    pub accept: bool,
}

#[derive(Debug, Deserialize)]
pub struct ReportResultRequest {
    /// `null` = hoà
    pub winner_id: Option<Uuid>,
}

#[derive(Debug, Deserialize)]
pub struct ReviewBoutRequest {
    /// Đối thủ không đến. Khi true thì không cần chấm điểm.
    #[serde(default)]
    pub no_show: bool,
    /// Fair-play 1-5
    pub sportsmanship: Option<i32>,
    pub punctual: Option<bool>,
    #[serde(default)]
    pub comment: String,
}
