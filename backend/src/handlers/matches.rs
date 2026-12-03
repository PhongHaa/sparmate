use axum::{
    extract::{Path, Query, State},
    http::StatusCode,
    Json,
};
use uuid::Uuid;

use crate::{
    auth::AuthUser,
    error::AppResult,
    models::{
        matching::MatchSummary,
        message::{Message, MessagesQuery, SendMessageRequest},
    },
    services::chat_service,
    state::AppState,
};

pub async fn list(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
) -> AppResult<Json<Vec<MatchSummary>>> {
    Ok(Json(chat_service::list_matches(&state, me).await?))
}

pub async fn unmatch(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(match_id): Path<Uuid>,
) -> AppResult<StatusCode> {
    chat_service::unmatch(&state, me, match_id).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn messages(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(match_id): Path<Uuid>,
    Query(q): Query<MessagesQuery>,
) -> AppResult<Json<Vec<Message>>> {
    Ok(Json(
        chat_service::list_messages(&state, me, match_id, q.before, q.limit).await?,
    ))
}

pub async fn send_message(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(match_id): Path<Uuid>,
    Json(req): Json<SendMessageRequest>,
) -> AppResult<(StatusCode, Json<Message>)> {
    let msg = chat_service::send_message(&state, me, match_id, req.body).await?;
    Ok((StatusCode::CREATED, Json(msg)))
}
