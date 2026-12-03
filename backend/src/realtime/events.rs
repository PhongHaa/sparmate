use serde::Serialize;
use uuid::Uuid;

use crate::models::{bout::Bout, message::Message, notification::Notification, user::FighterCard};

/// Sự kiện đẩy xuống client qua WebSocket: `{ "type": "...", "data": {...} }`
#[derive(Debug, Serialize)]
#[serde(tag = "type", content = "data", rename_all = "snake_case")]
pub enum WsEvent {
    NewMatch { match_id: Uuid, opponent: FighterCard },
    NewMessage(Message),
    BoutUpdated(Bout),
    Unmatched { match_id: Uuid },
    Notification(Notification),
}
