//! Tầng nghiệp vụ: kiểm tra quyền, luật chơi, transaction, đẩy sự kiện realtime.
pub mod admin_auth_service;
pub mod admin_service;
pub mod auth_service;
pub mod bout_service;
pub mod chat_service;
pub mod elo;
pub mod fighter_service;
pub mod gym_service;
pub mod matching_service;
pub mod media;
pub mod notification_service;
pub mod premium_service;
pub mod profile_service;
pub mod safety_service;
pub mod verification_service;

use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::matching::MatchParticipants,
    repositories::match_repo,
    state::AppState,
};

/// Lấy kèo và đảm bảo `me` là một trong hai bên.
pub(crate) async fn load_match_for(
    state: &AppState,
    match_id: Uuid,
    me: Uuid,
) -> AppResult<MatchParticipants> {
    let m = match_repo::participants(&state.db, match_id)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy kèo"))?;
    if !m.contains(me) {
        return Err(AppError::Forbidden);
    }
    Ok(m)
}
