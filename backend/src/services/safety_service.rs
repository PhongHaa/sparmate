use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::safety::BlockedUser,
    realtime::WsEvent,
    repositories::{block_repo, match_repo, report_repo, swipe_repo, user_repo},
    state::AppState,
};

/// Báo cáo luôn kèm chặn: lưu báo cáo cho đội kiểm duyệt rồi chặn như bình thường.
pub async fn report(state: &AppState, me: Uuid, target: Uuid, reason: String) -> AppResult<()> {
    let reason = reason.trim();
    if reason.is_empty() || reason.chars().count() > 1000 {
        return Err(AppError::bad_request("Lý do phải từ 1 đến 1000 ký tự"));
    }
    ensure_target(state, me, target).await?;
    report_repo::insert(&state.db, me, target, reason).await?;
    block(state, me, target).await
}

/// Chặn: hai người không còn thấy nhau ở Đấu trường / bảng xếp hạng / hồ sơ,
/// kèo đang có bị huỷ và không nhắn tin được nữa.
pub async fn block(state: &AppState, me: Uuid, target: Uuid) -> AppResult<()> {
    ensure_target(state, me, target).await?;

    let mut tx = state.db.begin().await?;
    swipe_repo::lock_pair(&mut *tx, me, target).await?;
    block_repo::insert(&mut *tx, me, target).await?;
    swipe_repo::upsert(&mut *tx, me, target, "dodge").await?;
    let active = match_repo::find_between(&mut *tx, me, target)
        .await?
        .filter(|m| m.is_active());
    if let Some(m) = active {
        match_repo::unmatch(&mut *tx, m.id).await?;
    }
    tx.commit().await?;

    if let Some(m) = active {
        // Cả hai phía cùng gỡ kèo khỏi danh sách (kể cả thiết bị khác của mình).
        for user in [target, me] {
            state.hub.send(user, &WsEvent::Unmatched { match_id: m.id }).await;
        }
    }
    Ok(())
}

/// Gỡ chặn. Kèo cũ không tự khôi phục; người kia có thể xuất hiện lại ở Đấu trường.
pub async fn unblock(state: &AppState, me: Uuid, target: Uuid) -> AppResult<()> {
    let mut tx = state.db.begin().await?;
    swipe_repo::lock_pair(&mut *tx, me, target).await?;
    if !block_repo::delete(&mut *tx, me, target).await? {
        return Err(AppError::not_found("Bạn chưa chặn người này"));
    }
    swipe_repo::delete(&mut *tx, me, target).await?;
    tx.commit().await?;
    Ok(())
}

pub async fn blocked(state: &AppState, me: Uuid) -> AppResult<Vec<BlockedUser>> {
    block_repo::list(&state.db, me).await
}

async fn ensure_target(state: &AppState, me: Uuid, target: Uuid) -> AppResult<()> {
    if me == target {
        return Err(AppError::bad_request("Không thể thao tác với chính mình"));
    }
    if !user_repo::exists(&state.db, target).await? {
        return Err(AppError::not_found("Không tìm thấy võ sĩ"));
    }
    Ok(())
}
