use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

use super::user::FighterCard;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Deserialize, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum SwipeAction {
    /// Quẹt phải: "Chiến"
    Fight,
    /// Quẹt trái: "Né"
    Dodge,
    /// Quẹt lên: "Thách đấu" (giới hạn mỗi ngày)
    Challenge,
}

impl SwipeAction {
    pub fn parse(s: &str) -> Option<Self> {
        match s {
            "fight" => Some(SwipeAction::Fight),
            "dodge" => Some(SwipeAction::Dodge),
            "challenge" => Some(SwipeAction::Challenge),
            _ => None,
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            SwipeAction::Fight => "fight",
            SwipeAction::Dodge => "dodge",
            SwipeAction::Challenge => "challenge",
        }
    }
}

#[derive(Debug, Deserialize)]
pub struct DiscoverQuery {
    pub limit: Option<i64>,
}

#[derive(Debug, Deserialize)]
pub struct SwipeRequest {
    pub target_id: Uuid,
    pub action: SwipeAction,
}

#[derive(Debug, Serialize)]
pub struct SwipeResponse {
    pub matched: bool,
    pub match_id: Option<Uuid>,
    pub opponent: Option<FighterCard>,
    /// Hạn mức thách đấu sau lượt quẹt này, để app cập nhật ngay không cần gọi thêm.
    pub challenges: ChallengeQuota,
}

/// Hạn mức thách đấu theo cửa sổ trượt 24h.
#[derive(Debug, Clone, Copy, Serialize)]
pub struct ChallengeQuota {
    pub limit: i64,
    pub used: i64,
    pub remaining: i64,
    /// Thời điểm lượt cũ nhất trong cửa sổ hết hạn, tức lúc có thêm 1 lượt. None nếu chưa dùng lượt nào.
    pub next_reset_at: Option<DateTime<Utc>>,
}

/// Kết quả hoàn tác: thẻ võ sĩ để đặt lại lên đầu chồng thẻ.
#[derive(Debug, Serialize)]
pub struct UndoResponse {
    pub action: SwipeAction,
    pub fighter: FighterCard,
    pub challenges: ChallengeQuota,
}

/// Một dòng trong danh sách kèo, kèm tin nhắn cuối.
#[derive(Debug, Serialize, FromRow)]
pub struct MatchSummary {
    pub id: Uuid,
    pub created_at: DateTime<Utc>,
    pub opponent_id: Uuid,
    pub opponent_name: String,
    pub opponent_photo: Option<String>,
    pub opponent_elo: i32,
    pub last_message: Option<String>,
    pub last_message_at: Option<DateTime<Utc>>,
    pub last_sender_id: Option<Uuid>,
}

/// Hai người trong một kèo (user_a < user_b).
#[derive(Debug, Clone, Copy, FromRow)]
pub struct MatchParticipants {
    pub id: Uuid,
    pub user_a: Uuid,
    pub user_b: Uuid,
    pub unmatched_at: Option<DateTime<Utc>>,
}

impl MatchParticipants {
    pub fn contains(&self, user: Uuid) -> bool {
        self.user_a == user || self.user_b == user
    }

    pub fn other(&self, user: Uuid) -> Uuid {
        if self.user_a == user {
            self.user_b
        } else {
            self.user_a
        }
    }

    pub fn is_active(&self) -> bool {
        self.unmatched_at.is_none()
    }
}

#[derive(Debug, Deserialize)]
pub struct ReportRequest {
    pub reason: String,
}
