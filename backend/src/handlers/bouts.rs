use axum::{
    extract::{Path, State},
    http::StatusCode,
    Json,
};
use uuid::Uuid;

use crate::{
    auth::AuthUser,
    error::AppResult,
    models::bout::{Bout, ProposeBoutRequest, ReportResultRequest, RespondBoutRequest, ReviewBoutRequest},
    services::bout_service,
    state::AppState,
};

pub async fn list(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(match_id): Path<Uuid>,
) -> AppResult<Json<Vec<Bout>>> {
    Ok(Json(bout_service::list(&state, me, match_id).await?))
}

pub async fn propose(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(match_id): Path<Uuid>,
    Json(req): Json<ProposeBoutRequest>,
) -> AppResult<(StatusCode, Json<Bout>)> {
    let bout = bout_service::propose(&state, me, match_id, req).await?;
    Ok((StatusCode::CREATED, Json(bout)))
}

pub async fn respond(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(bout_id): Path<Uuid>,
    Json(req): Json<RespondBoutRequest>,
) -> AppResult<Json<Bout>> {
    Ok(Json(bout_service::respond(&state, me, bout_id, req.accept).await?))
}

pub async fn cancel(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(bout_id): Path<Uuid>,
) -> AppResult<Json<Bout>> {
    Ok(Json(bout_service::cancel(&state, me, bout_id).await?))
}

pub async fn report_result(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(bout_id): Path<Uuid>,
    Json(req): Json<ReportResultRequest>,
) -> AppResult<Json<Bout>> {
    Ok(Json(
        bout_service::report_result(&state, me, bout_id, req.winner_id).await?,
    ))
}

pub async fn review(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(bout_id): Path<Uuid>,
    Json(req): Json<ReviewBoutRequest>,
) -> AppResult<Json<Bout>> {
    Ok(Json(bout_service::review(&state, me, bout_id, req).await?))
}
