//! Hồ sơ công khai, lịch sử trận, bảng xếp hạng.
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::{
        leaderboard::{BoutHistoryItem, Leaderboard, LeaderboardQuery},
        user::{ensure_in, FighterCard, DISCIPLINES},
    },
    repositories::{block_repo, bout_repo, user_repo},
    state::AppState,
};

pub async fn card(state: &AppState, me: Uuid, target: Uuid) -> AppResult<FighterCard> {
    user_repo::public_card(&state.db, me, target)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy võ sĩ"))
}

pub async fn history(
    state: &AppState,
    me: Uuid,
    target: Uuid,
    limit: Option<i64>,
) -> AppResult<Vec<BoutHistoryItem>> {
    if me != target && block_repo::either(&state.db, me, target).await? {
        return Err(AppError::not_found("Không tìm thấy võ sĩ"));
    }
    bout_repo::history(&state.db, target, limit.unwrap_or(20).clamp(1, 100)).await
}

pub async fn leaderboard(state: &AppState, me: Uuid, q: LeaderboardQuery) -> AppResult<Leaderboard> {
    let nearby = match q.scope.as_deref() {
        None | Some("all") => false,
        Some("nearby") => true,
        Some(_) => return Err(AppError::bad_request("Phạm vi không hợp lệ")),
    };
    let discipline = q.discipline.as_deref().filter(|d| !d.is_empty());
    if let Some(d) = discipline {
        ensure_in(d, DISCIPLINES, "Môn võ không hợp lệ")?;
    }
    let limit = q.limit.unwrap_or(50).clamp(1, 100);
    let (entries, me_entry) = user_repo::leaderboard(&state.db, me, discipline, nearby, limit).await?;
    Ok(Leaderboard { entries, me: me_entry })
}
