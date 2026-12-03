use axum::{
    extract::FromRequestParts,
    http::{header, request::Parts},
};
use uuid::Uuid;

use crate::{auth::jwt, error::AppError, repositories::user_repo, state::AppState};

/// Extractor: lấy user id từ header `Authorization: Bearer <token>`.
pub struct AuthUser(pub Uuid);

impl FromRequestParts<AppState> for AuthUser {
    type Rejection = AppError;

    async fn from_request_parts(parts: &mut Parts, state: &AppState) -> Result<Self, Self::Rejection> {
        let token = parts
            .headers
            .get(header::AUTHORIZATION)
            .and_then(|v| v.to_str().ok())
            .and_then(|v| v.strip_prefix("Bearer "))
            .ok_or(AppError::Unauthorized)?;

        let user_id = jwt::verify(token, &state.config.jwt_secret)?;
        // Tài khoản bị khoá hoặc đã xoá: token còn hạn cũng không dùng được nữa.
        if !user_repo::is_active(&state.db, user_id).await? {
            return Err(AppError::Unauthorized);
        }
        Ok(AuthUser(user_id))
    }
}
