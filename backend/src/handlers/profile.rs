use axum::{
    extract::{Multipart, State},
    http::StatusCode,
    Json,
};

use crate::{
    auth::AuthUser,
    error::{AppError, AppResult},
    handlers::upload,
    models::{
        auth::DeleteAccountRequest,
        user::{MyProfile, UpdateLocationRequest, UpdateProfileRequest},
    },
    services::profile_service,
    state::AppState,
};

pub async fn me(State(state): State<AppState>, AuthUser(me): AuthUser) -> AppResult<Json<MyProfile>> {
    Ok(Json(profile_service::me(&state, me).await?))
}

pub async fn update(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Json(req): Json<UpdateProfileRequest>,
) -> AppResult<Json<MyProfile>> {
    Ok(Json(profile_service::update(&state, me, req).await?))
}

pub async fn update_location(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Json(req): Json<UpdateLocationRequest>,
) -> AppResult<Json<MyProfile>> {
    Ok(Json(profile_service::update_location(&state, me, req).await?))
}

/// `POST /me/photos` (multipart, trường `file`): thêm ảnh vào cuối album.
pub async fn upload_photo(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    multipart: Multipart,
) -> AppResult<(StatusCode, Json<MyProfile>)> {
    let form = upload::read(multipart).await?;
    let bytes = form.file.ok_or_else(|| AppError::bad_request("Chưa chọn ảnh"))?;
    let profile = profile_service::upload_photo(&state, me, &bytes).await?;
    Ok((StatusCode::CREATED, Json(profile)))
}

/// `DELETE /me` với `{ "password": "..." }`: xoá vĩnh viễn tài khoản.
pub async fn delete_account(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    Json(req): Json<DeleteAccountRequest>,
) -> AppResult<StatusCode> {
    profile_service::delete_account(&state, me, req.password).await?;
    Ok(StatusCode::NO_CONTENT)
}
