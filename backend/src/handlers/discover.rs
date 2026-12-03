use axum::{
    extract::{Query, State},
    Json,
};

use crate::{
    auth::AuthUser,
    error::AppResult,
    models::{
        matching::{ChallengeQuota, DiscoverQuery, SwipeRequest, SwipeResponse, UndoResponse},
        user::FighterCard,
    },
    services::matching_service,
    state::AppState,
};

pub async fn list(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Query(q): Query<DiscoverQuery>,
) -> AppResult<Json<Vec<FighterCard>>> {
    Ok(Json(matching_service::discover(&state, me, q.limit).await?))
}

pub async fn swipe(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Json(req): Json<SwipeRequest>,
) -> AppResult<Json<SwipeResponse>> {
    Ok(Json(matching_service::swipe(&state, me, req).await?))
}

pub async fn undo(State(state): State<AppState>, AuthUser(me): AuthUser) -> AppResult<Json<UndoResponse>> {
    Ok(Json(matching_service::undo_last(&state, me).await?))
}

pub async fn challenges(State(state): State<AppState>, AuthUser(me): AuthUser) -> AppResult<Json<ChallengeQuota>> {
    Ok(Json(matching_service::challenge_quota(&state, me).await?))
}
