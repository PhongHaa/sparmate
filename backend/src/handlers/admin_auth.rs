//! Đăng nhập trang quản trị (mật khẩu + 2FA), lời mời, tài khoản của tôi, quản lý quản trị viên.
use std::net::SocketAddr;

use axum::{
    extract::{ConnectInfo, FromRequestParts, Path, State},
    http::{header, request::Parts, StatusCode},
    Json,
};
use serde_json::{json, Value};
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    handlers::admin::Owner,
    models::admin_account::{
        AdminAccount, AdminProfile, AdminSession, ChallengeResponse, ChangePasswordRequest, CodeRequest,
        CreateAdminRequest, EnrollResponse, InviteInfo, InviteLink, InviteRequest, InviteStartRequest,
        LoginRequest, PasswordRequest, RecoveryCodesResponse, SessionResponse, UpdateAdminRequest,
        VerifyRequest,
    },
    services::{
        admin_auth_service::{self as svc, ClientInfo},
        admin_service::Admin,
    },
    state::AppState,
};

impl FromRequestParts<AppState> for ClientInfo {
    type Rejection = AppError;

    async fn from_request_parts(parts: &mut Parts, state: &AppState) -> Result<Self, Self::Rejection> {
        let forwarded = state
            .config
            .trust_proxy
            .then(|| parts.headers.get("x-forwarded-for")?.to_str().ok()?.split(',').next().map(|s| s.trim().to_owned()))
            .flatten()
            .filter(|s| !s.is_empty());
        let peer = parts.extensions.get::<ConnectInfo<SocketAddr>>().map(|c| c.0.ip().to_string());
        let user_agent = parts
            .headers
            .get(header::USER_AGENT)
            .and_then(|v| v.to_str().ok())
            .map(|s| s.chars().take(300).collect());
        Ok(ClientInfo { ip: forwarded.or(peer), user_agent })
    }
}

// ───────────── Đăng nhập ─────────────

pub async fn login(
    State(state): State<AppState>,
    client: ClientInfo,
    Json(req): Json<LoginRequest>,
) -> AppResult<Json<ChallengeResponse>> {
    Ok(Json(svc::login(&state, &client, req).await?))
}

pub async fn verify(
    State(state): State<AppState>,
    client: ClientInfo,
    Json(req): Json<VerifyRequest>,
) -> AppResult<Json<SessionResponse>> {
    Ok(Json(svc::verify_login(&state, &client, req).await?))
}

pub async fn logout(State(state): State<AppState>, admin: Admin) -> AppResult<StatusCode> {
    svc::logout(&state, &admin).await?;
    Ok(StatusCode::NO_CONTENT)
}

// ───────────── Lời mời ─────────────

pub async fn invite_info(
    State(state): State<AppState>,
    client: ClientInfo,
    Json(req): Json<InviteRequest>,
) -> AppResult<Json<InviteInfo>> {
    Ok(Json(svc::invite_info(&state, &client, &req.token).await?))
}

pub async fn invite_start(
    State(state): State<AppState>,
    client: ClientInfo,
    Json(req): Json<InviteStartRequest>,
) -> AppResult<Json<EnrollResponse>> {
    Ok(Json(svc::invite_start(&state, &client, &req.token, req.password).await?))
}

pub async fn invite_finish(
    State(state): State<AppState>,
    client: ClientInfo,
    Json(req): Json<VerifyRequest>,
) -> AppResult<Json<SessionResponse>> {
    Ok(Json(svc::invite_finish(&state, &client, req).await?))
}

// ───────────── Tài khoản của tôi ─────────────

pub async fn session(State(state): State<AppState>, admin: Admin) -> AppResult<Json<AdminProfile>> {
    Ok(Json(svc::profile(&state, &admin).await?))
}

pub async fn sessions(State(state): State<AppState>, admin: Admin) -> AppResult<Json<Vec<AdminSession>>> {
    Ok(Json(svc::sessions(&state, &admin).await?))
}

pub async fn revoke_session(
    State(state): State<AppState>,
    admin: Admin,
    Path(id): Path<Uuid>,
) -> AppResult<StatusCode> {
    svc::revoke_session(&state, &admin, id).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn revoke_other_sessions(State(state): State<AppState>, admin: Admin) -> AppResult<Json<Value>> {
    let n = svc::revoke_other_sessions(&state, &admin).await?;
    Ok(Json(json!({ "revoked": n })))
}

pub async fn change_password(
    State(state): State<AppState>,
    admin: Admin,
    Json(req): Json<ChangePasswordRequest>,
) -> AppResult<StatusCode> {
    svc::change_password(&state, &admin, req).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn recovery_codes(
    State(state): State<AppState>,
    admin: Admin,
    Json(req): Json<CodeRequest>,
) -> AppResult<Json<RecoveryCodesResponse>> {
    let recovery_codes = svc::regenerate_recovery_codes(&state, &admin, &req.code).await?;
    Ok(Json(RecoveryCodesResponse { recovery_codes }))
}

pub async fn reenroll_start(
    State(state): State<AppState>,
    admin: Admin,
    Json(req): Json<PasswordRequest>,
) -> AppResult<Json<EnrollResponse>> {
    Ok(Json(svc::reenroll_start(&state, &admin, &req.password).await?))
}

pub async fn reenroll_finish(
    State(state): State<AppState>,
    admin: Admin,
    Json(req): Json<VerifyRequest>,
) -> AppResult<StatusCode> {
    svc::reenroll_finish(&state, &admin, req).await?;
    Ok(StatusCode::NO_CONTENT)
}

// ───────────── Quản trị viên (owner) ─────────────

pub async fn admins(State(state): State<AppState>, _: Owner) -> AppResult<Json<Vec<AdminAccount>>> {
    Ok(Json(svc::list(&state).await?))
}

pub async fn create_admin(
    State(state): State<AppState>,
    Owner(owner): Owner,
    Json(req): Json<CreateAdminRequest>,
) -> AppResult<(StatusCode, Json<InviteLink>)> {
    Ok((StatusCode::CREATED, Json(svc::create(&state, &owner, req).await?)))
}

pub async fn update_admin(
    State(state): State<AppState>,
    Owner(owner): Owner,
    Path(id): Path<Uuid>,
    Json(req): Json<UpdateAdminRequest>,
) -> AppResult<StatusCode> {
    svc::update(&state, &owner, id, req).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn disable_admin(State(state): State<AppState>, Owner(owner): Owner, Path(id): Path<Uuid>) -> AppResult<StatusCode> {
    svc::set_disabled(&state, &owner, id, true).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn enable_admin(State(state): State<AppState>, Owner(owner): Owner, Path(id): Path<Uuid>) -> AppResult<StatusCode> {
    svc::set_disabled(&state, &owner, id, false).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn unlock_admin(State(state): State<AppState>, Owner(owner): Owner, Path(id): Path<Uuid>) -> AppResult<StatusCode> {
    svc::unlock(&state, &owner, id).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn reset_admin(
    State(state): State<AppState>,
    Owner(owner): Owner,
    Path(id): Path<Uuid>,
) -> AppResult<Json<InviteLink>> {
    Ok(Json(svc::reset(&state, &owner, id).await?))
}
