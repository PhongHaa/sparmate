use axum::{
    extract::{Path, State},
    http::StatusCode,
    Json,
};
use uuid::Uuid;

use crate::{
    auth::AuthUser,
    error::AppResult,
    models::{matching::ReportRequest, safety::BlockedUser},
    services::safety_service,
    state::AppState,
};

pub async fn report(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(target): Path<Uuid>,
    Json(req): Json<ReportRequest>,
) -> AppResult<StatusCode> {
    safety_service::report(&state, me, target, req.reason).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn block(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(target): Path<Uuid>,
) -> AppResult<StatusCode> {
    safety_service::block(&state, me, target).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn unblock(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(target): Path<Uuid>,
) -> AppResult<StatusCode> {
    safety_service::unblock(&state, me, target).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn blocked(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
) -> AppResult<Json<Vec<BlockedUser>>> {
    Ok(Json(safety_service::blocked(&state, me).await?))
}
