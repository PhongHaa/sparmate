use axum::{
    extract::{Path, Query, State},
    http::StatusCode,
    Json,
};
use serde_json::{json, Value};
use uuid::Uuid;

use crate::{
    auth::AuthUser,
    error::AppResult,
    models::notification::{NotificationPage, NotificationsQuery, RegisterDeviceRequest},
    services::notification_service,
    state::AppState,
};

pub async fn list(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Query(q): Query<NotificationsQuery>,
) -> AppResult<Json<NotificationPage>> {
    Ok(Json(notification_service::list(&state, me, q.before, q.limit).await?))
}

pub async fn read_one(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<Value>> {
    let unread = notification_service::mark_read(&state, me, Some(id)).await?;
    Ok(Json(json!({ "unread": unread })))
}

pub async fn read_all(State(state): State<AppState>, AuthUser(me): AuthUser) -> AppResult<Json<Value>> {
    let unread = notification_service::mark_read(&state, me, None).await?;
    Ok(Json(json!({ "unread": unread })))
}

pub async fn register_device(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Json(req): Json<RegisterDeviceRequest>,
) -> AppResult<StatusCode> {
    notification_service::register_device(&state, me, &req.token, &req.platform).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn unregister_device(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(token): Path<String>,
) -> AppResult<StatusCode> {
    notification_service::unregister_device(&state, me, &token).await?;
    Ok(StatusCode::NO_CONTENT)
}
