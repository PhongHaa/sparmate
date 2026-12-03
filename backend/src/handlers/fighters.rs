use axum::{
    extract::{Path, Query, State},
    Json,
};
use serde::Deserialize;
use uuid::Uuid;

use crate::{
    auth::AuthUser,
    error::AppResult,
    models::{
        gym::{Gym, GymsQuery},
        leaderboard::{BoutHistoryItem, Leaderboard, LeaderboardQuery},
        user::FighterCard,
    },
    services::{fighter_service, gym_service},
    state::AppState,
};

#[derive(Deserialize)]
pub struct LimitQuery {
    limit: Option<i64>,
}

pub async fn card(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<FighterCard>> {
    Ok(Json(fighter_service::card(&state, me, id).await?))
}

pub async fn history(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Path(id): Path<Uuid>,
    Query(q): Query<LimitQuery>,
) -> AppResult<Json<Vec<BoutHistoryItem>>> {
    Ok(Json(fighter_service::history(&state, me, id, q.limit).await?))
}

pub async fn leaderboard(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Query(q): Query<LeaderboardQuery>,
) -> AppResult<Json<Leaderboard>> {
    Ok(Json(fighter_service::leaderboard(&state, me, q).await?))
}

pub async fn gyms(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Query(q): Query<GymsQuery>,
) -> AppResult<Json<Vec<Gym>>> {
    Ok(Json(gym_service::search(&state, me, q).await?))
}
