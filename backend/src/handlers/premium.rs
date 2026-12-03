use axum::{extract::State, Json};

use crate::{
    auth::AuthUser,
    error::AppResult,
    models::premium::{AutoRenewRequest, LikesResponse, PremiumOverview, PremiumStatus, PurchaseRequest},
    services::premium_service,
    state::AppState,
};

pub async fn overview(State(state): State<AppState>, AuthUser(me): AuthUser) -> AppResult<Json<PremiumOverview>> {
    Ok(Json(premium_service::overview(&state, me).await?))
}

pub async fn purchase(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Json(req): Json<PurchaseRequest>,
) -> AppResult<Json<PremiumStatus>> {
    Ok(Json(premium_service::purchase(&state, me, req).await?))
}

pub async fn auto_renew(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Json(req): Json<AutoRenewRequest>,
) -> AppResult<Json<PremiumStatus>> {
    Ok(Json(premium_service::set_auto_renew(&state, me, req.enabled).await?))
}

pub async fn likes(State(state): State<AppState>, AuthUser(me): AuthUser) -> AppResult<Json<LikesResponse>> {
    Ok(Json(premium_service::likes(&state, me).await?))
}
