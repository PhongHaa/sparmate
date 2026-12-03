use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::{matching::MatchSummary, message::Message},
    realtime::WsEvent,
    repositories::{block_repo, match_repo, message_repo},
    services::load_match_for,
    state::AppState,
};

pub async fn list_matches(state: &AppState, me: Uuid) -> AppResult<Vec<MatchSummary>> {
    match_repo::list_for_user(&state.db, me).await
}

pub async fn list_messages(
    state: &AppState,
    me: Uuid,
    match_id: Uuid,
    before: Option<chrono::DateTime<chrono::Utc>>,
    limit: Option<i64>,
) -> AppResult<Vec<Message>> {
    load_match_for(state, match_id, me).await?;
    let limit = limit.unwrap_or(50).clamp(1, 100);
    message_repo::list(&state.db, match_id, before, limit).await
}

pub async fn send_message(
    state: &AppState,
    me: Uuid,
    match_id: Uuid,
    body: String,
) -> AppResult<Message> {
    let m = load_match_for(state, match_id, me).await?;
    if !m.is_active() || block_repo::either(&state.db, m.user_a, m.user_b).await? {
        return Err(AppError::bad_request("Kèo này đã bị huỷ"));
    }
    let body = body.trim();
    if body.is_empty() || body.chars().count() > 2000 {
        return Err(AppError::bad_request("Tin nhắn phải từ 1 đến 2000 ký tự"));
    }

    let msg = message_repo::insert(&state.db, match_id, me, body).await?;
    let event = WsEvent::NewMessage(msg.clone());
    state.hub.send(m.other(me), &event).await;
    state.hub.send(me, &event).await; // đồng bộ các thiết bị khác của mình
    Ok(msg)
}

pub async fn unmatch(state: &AppState, me: Uuid, match_id: Uuid) -> AppResult<()> {
    let m = load_match_for(state, match_id, me).await?;
    match_repo::unmatch(&state.db, match_id).await?;
    state
        .hub
        .send(m.other(me), &WsEvent::Unmatched { match_id })
        .await;
    Ok(())
}
