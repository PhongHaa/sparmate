use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

#[derive(Debug, Deserialize)]
pub struct LeaderboardQuery {
    /// `all` (mặc định) hoặc `nearby` (trong bán kính tìm kiếm của mình)
    pub scope: Option<String>,
    pub discipline: Option<String>,
    pub limit: Option<i64>,
}

#[derive(Debug, Clone, Serialize, FromRow)]
pub struct LeaderboardEntry {
    pub rank: i64,
    pub id: Uuid,
    pub display_name: String,
    pub photo: Option<String>,
    pub elo: i32,
    pub wins: i32,
    pub losses: i32,
    pub draws: i32,
    pub disciplines: Vec<String>,
    pub verified: bool,
    pub premium: bool,
    pub distance_km: Option<f64>,
}

#[derive(Debug, Serialize)]
pub struct Leaderboard {
    pub entries: Vec<LeaderboardEntry>,
    /// Vị trí của chính mình trong bảng (None nếu chưa đấu trận nào / không thuộc bộ lọc)
    pub me: Option<LeaderboardEntry>,
}

/// Một trận đã chốt trong lịch sử của một võ sĩ, nhìn từ góc của võ sĩ đó.
#[derive(Debug, Serialize, FromRow)]
pub struct BoutHistoryItem {
    pub id: Uuid,
    pub scheduled_at: DateTime<Utc>,
    pub discipline: String,
    pub venue: String,
    pub opponent_id: Uuid,
    pub opponent_name: String,
    pub opponent_photo: Option<String>,
    /// win | loss | draw
    pub result: String,
    pub elo_delta: Option<i32>,
}
