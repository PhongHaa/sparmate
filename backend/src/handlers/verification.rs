use axum::{
    extract::{Multipart, State},
    http::StatusCode,
    Json,
};

use crate::{
    auth::AuthUser,
    error::{AppError, AppResult},
    handlers::upload,
    models::verification::{Verification, VerificationState},
    services::verification_service,
    state::AppState,
};

pub async fn state_for(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
) -> AppResult<Json<VerificationState>> {
    Ok(Json(verification_service::state_for(&state, me).await?))
}

/// `POST /me/verification` (multipart: `pose` + `file`).
pub async fn submit(
    State(state): State<AppState>,
    AuthUser(me): AuthUser,
    multipart: Multipart,
) -> AppResult<(StatusCode, Json<Verification>)> {
    let form = upload::read(multipart).await?;
    let bytes = form.file.ok_or_else(|| AppError::bad_request("Chưa chụp ảnh selfie"))?;
    let pose = form.fields.get("pose").map(String::as_str).unwrap_or_default();
    let v = verification_service::submit(&state, me, pose, &bytes).await?;
    Ok((StatusCode::CREATED, Json(v)))
}
