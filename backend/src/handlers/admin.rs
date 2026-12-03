//! API trang quản trị: `/api/admin/*`. Xác thực bằng phiên đăng nhập của từng quản trị viên
//! (`Authorization: Bearer <token>`, xem `admin_auth`).
use axum::{
    extract::{FromRequestParts, Path, Query, State},
    http::{header, request::Parts, StatusCode},
    response::{IntoResponse, Response},
    Json,
};
use serde::Deserialize;
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::{
        admin::{
            AdminAction, AdminBout, AdminReport, AdminStats, AdminUserDetail, AdminUserPage,
            AdminUsersQuery, AdminVerification, AuditQuery, BanRequest, GymInput, ResolveBoutRequest,
            ResolveReportRequest, StatusQuery,
        },
        gym::Gym,
        verification::{ReviewVerificationRequest, Verification},
    },
    services::{admin_auth_service, admin_service::{self, Admin}},
    state::AppState,
};

/// Request chạy nền (vd. đếm badge mỗi 30 giây) gửi kèm header này để không tính là "có thao tác":
/// phiên vẫn hết hạn khi người dùng bỏ máy quá 30 phút dù tab còn mở.
const BACKGROUND_HEADER: &str = "x-admin-background";

impl FromRequestParts<AppState> for Admin {
    type Rejection = AppError;

    async fn from_request_parts(parts: &mut Parts, state: &AppState) -> Result<Self, Self::Rejection> {
        let token = parts
            .headers
            .get(header::AUTHORIZATION)
            .and_then(|v| v.to_str().ok())
            .and_then(|v| v.strip_prefix("Bearer "))
            .map(str::trim)
            .filter(|t| !t.is_empty())
            .ok_or(AppError::Unauthorized)?;
        let touch = !parts.headers.contains_key(BACKGROUND_HEADER);
        admin_auth_service::authenticate(state, token, touch).await
    }
}

/// Chỉ chủ sở hữu (role = owner): quản lý quản trị viên.
pub struct Owner(pub Admin);

impl FromRequestParts<AppState> for Owner {
    type Rejection = AppError;

    async fn from_request_parts(parts: &mut Parts, state: &AppState) -> Result<Self, Self::Rejection> {
        let admin = Admin::from_request_parts(parts, state).await?;
        if !admin.is_owner() {
            return Err(AppError::Forbidden);
        }
        Ok(Owner(admin))
    }
}

pub async fn stats(State(state): State<AppState>, _: Admin) -> AppResult<Json<AdminStats>> {
    Ok(Json(admin_service::stats(&state).await?))
}

// ───────────── Người dùng ─────────────

pub async fn users(
    State(state): State<AppState>,
    _: Admin,
    Query(q): Query<AdminUsersQuery>,
) -> AppResult<Json<AdminUserPage>> {
    Ok(Json(admin_service::users(&state, q.q.as_deref(), q.filter.as_deref(), q.limit, q.offset).await?))
}

pub async fn user(State(state): State<AppState>, _: Admin, Path(id): Path<Uuid>) -> AppResult<Json<AdminUserDetail>> {
    Ok(Json(admin_service::user_detail(&state, id).await?))
}

pub async fn ban(
    State(state): State<AppState>,
    admin: Admin,
    Path(id): Path<Uuid>,
    Json(req): Json<BanRequest>,
) -> AppResult<StatusCode> {
    admin_service::ban(&state, &admin, id, &req.reason).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn unban(State(state): State<AppState>, admin: Admin, Path(id): Path<Uuid>) -> AppResult<StatusCode> {
    admin_service::unban(&state, &admin, id).await?;
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Deserialize, Default)]
pub struct NoteBody {
    pub note: Option<String>,
}

pub async fn unverify(
    State(state): State<AppState>,
    admin: Admin,
    Path(id): Path<Uuid>,
    body: Option<Json<NoteBody>>,
) -> AppResult<StatusCode> {
    let note = body.and_then(|Json(b)| b.note);
    admin_service::unverify(&state, &admin, id, note).await?;
    Ok(StatusCode::NO_CONTENT)
}

// ───────────── Xác minh ─────────────

pub async fn verifications(
    State(state): State<AppState>,
    _: Admin,
    Query(q): Query<StatusQuery>,
) -> AppResult<Json<Vec<AdminVerification>>> {
    Ok(Json(admin_service::verifications(&state, q.status.as_deref()).await?))
}

/// Ảnh selfie: chỉ trả qua API quản trị, không cache ở trình duyệt/proxy.
pub async fn selfie(State(state): State<AppState>, _: Admin, Path(id): Path<Uuid>) -> AppResult<Response> {
    let (bytes, mime) = admin_service::selfie(&state, id).await?;
    Ok((
        [(header::CONTENT_TYPE, mime), (header::CACHE_CONTROL, "no-store")],
        bytes,
    )
        .into_response())
}

pub async fn review_verification(
    State(state): State<AppState>,
    admin: Admin,
    Path(id): Path<Uuid>,
    Json(req): Json<ReviewVerificationRequest>,
) -> AppResult<Json<Verification>> {
    Ok(Json(admin_service::review_verification(&state, &admin, id, req.approve, req.note).await?))
}

// ───────────── Báo cáo ─────────────

pub async fn reports(
    State(state): State<AppState>,
    _: Admin,
    Query(q): Query<StatusQuery>,
) -> AppResult<Json<Vec<AdminReport>>> {
    Ok(Json(admin_service::reports(&state, q.status.as_deref()).await?))
}

pub async fn resolve_report(
    State(state): State<AppState>,
    admin: Admin,
    Path(id): Path<Uuid>,
    Json(req): Json<ResolveReportRequest>,
) -> AppResult<StatusCode> {
    admin_service::resolve_report(&state, &admin, id, &req.action, req.note).await?;
    Ok(StatusCode::NO_CONTENT)
}

// ───────────── Trận ─────────────

pub async fn bouts(
    State(state): State<AppState>,
    _: Admin,
    Query(q): Query<StatusQuery>,
) -> AppResult<Json<Vec<AdminBout>>> {
    Ok(Json(admin_service::bouts(&state, q.status.as_deref()).await?))
}

pub async fn resolve_bout(
    State(state): State<AppState>,
    admin: Admin,
    Path(id): Path<Uuid>,
    Json(req): Json<ResolveBoutRequest>,
) -> AppResult<StatusCode> {
    admin_service::resolve_bout(&state, &admin, id, &req.outcome, req.note).await?;
    Ok(StatusCode::NO_CONTENT)
}

// ───────────── Phòng tập ─────────────

#[derive(Deserialize)]
pub struct GymSearch {
    pub q: Option<String>,
}

pub async fn gyms(State(state): State<AppState>, _: Admin, Query(q): Query<GymSearch>) -> AppResult<Json<Vec<Gym>>> {
    Ok(Json(admin_service::gyms(&state, q.q.as_deref()).await?))
}

pub async fn create_gym(
    State(state): State<AppState>,
    admin: Admin,
    Json(req): Json<GymInput>,
) -> AppResult<(StatusCode, Json<Gym>)> {
    Ok((StatusCode::CREATED, Json(admin_service::create_gym(&state, &admin, req).await?)))
}

pub async fn update_gym(
    State(state): State<AppState>,
    admin: Admin,
    Path(id): Path<Uuid>,
    Json(req): Json<GymInput>,
) -> AppResult<Json<Gym>> {
    Ok(Json(admin_service::update_gym(&state, &admin, id, req).await?))
}

pub async fn delete_gym(State(state): State<AppState>, admin: Admin, Path(id): Path<Uuid>) -> AppResult<StatusCode> {
    admin_service::delete_gym(&state, &admin, id).await?;
    Ok(StatusCode::NO_CONTENT)
}

// ───────────── Nhật ký ─────────────

pub async fn audit(
    State(state): State<AppState>,
    _: Admin,
    Query(q): Query<AuditQuery>,
) -> AppResult<Json<Vec<AdminAction>>> {
    Ok(Json(admin_service::audit(&state, q.limit).await?))
}
