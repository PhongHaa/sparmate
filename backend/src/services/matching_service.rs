use chrono::{Duration, Utc};
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::{
        matching::{ChallengeQuota, SwipeAction, SwipeRequest, SwipeResponse, UndoResponse},
        notification::{kind, NewNotification},
        user::FighterCard,
    },
    realtime::WsEvent,
    repositories::{block_repo, match_repo, premium_repo, swipe_repo, user_repo},
    services::{notification_service, premium_service},
    state::AppState,
};

/// Hạn mức thách đấu hiện tại (cửa sổ trượt 24h).
pub async fn challenge_quota(state: &AppState, me: Uuid) -> AppResult<ChallengeQuota> {
    let window = Duration::hours(24);
    let (used, oldest) = swipe_repo::challenges_since(&state.db, me, Utc::now() - window).await?;
    let limit = premium_service::challenge_limit(state, premium_service::is_premium(state, me).await?);
    Ok(ChallengeQuota {
        limit,
        used,
        remaining: (limit - used).max(0),
        next_reset_at: oldest.map(|t| t + window),
    })
}

pub async fn discover(state: &AppState, me: Uuid, limit: Option<i64>) -> AppResult<Vec<FighterCard>> {
    let limit = limit.unwrap_or(20).clamp(1, 50);
    user_repo::discover(&state.db, me, limit).await
}

/// Quẹt một đối thủ. Nếu hai bên cùng "chiến" -> tạo kèo và báo realtime cho cả hai.
pub async fn swipe(state: &AppState, me: Uuid, req: SwipeRequest) -> AppResult<SwipeResponse> {
    let target = req.target_id;
    if target == me {
        return Err(AppError::bad_request("Không thể tự đấm chính mình"));
    }
    if !user_repo::exists(&state.db, target).await?
        || block_repo::either(&state.db, me, target).await?
    {
        return Err(AppError::not_found("Không tìm thấy võ sĩ"));
    }

    let mut tx = state.db.begin().await?;
    swipe_repo::lock_pair(&mut *tx, me, target).await?;

    if req.action == SwipeAction::Challenge {
        let since = Utc::now() - Duration::hours(24);
        let (used, _) = swipe_repo::challenges_since(&mut *tx, me, since).await?;
        let premium = premium_repo::is_premium(&mut *tx, me).await?;
        let limit = premium_service::challenge_limit(state, premium);
        if used >= limit {
            if !premium {
                return Err(AppError::PremiumRequired(format!(
                    "Bạn đã dùng hết {limit} lượt thách đấu trong 24 giờ. Premium có {} lượt mỗi ngày.",
                    state.config.premium_challenge_limit
                )));
            }
            return Err(AppError::TooManyRequests(format!(
                "Bạn đã dùng hết {limit} lượt thách đấu trong 24 giờ"
            )));
        }
    }

    swipe_repo::upsert(&mut *tx, me, target, req.action.as_str()).await?;

    let match_id = if req.action != SwipeAction::Dodge
        && swipe_repo::has_positive_swipe(&mut *tx, target, me).await?
    {
        Some(match_repo::create_or_get(&mut *tx, me, target).await?)
    } else {
        None
    };

    tx.commit().await?;
    let challenges = challenge_quota(state, me).await?;

    let Some(match_id) = match_id else {
        return Ok(SwipeResponse { matched: false, match_id: None, opponent: None, challenges });
    };

    // Mỗi bên nhận thẻ của người kia (khoảng cách tính theo góc nhìn của mình)
    let opponent_for_me = user_repo::fighter_card(&state.db, me, target).await?;
    if let Some(me_for_target) = user_repo::fighter_card(&state.db, target, me).await? {
        state
            .hub
            .send(target, &WsEvent::NewMatch { match_id, opponent: me_for_target })
            .await;
    }
    // Hộp thông báo cho cả hai; người vừa quẹt thấy ngay màn hình "Thành kèo" nên chỉ lưu lại.
    for (user, other) in [(target, me), (me, target)] {
        let name = user_repo::name_of(&state.db, other).await?;
        notification_service::notify(
            state,
            NewNotification {
                user_id: user,
                kind: kind::MATCH,
                title: "Kèo mới!".into(),
                body: format!("Bạn và {name} cùng muốn chiến. Nhắn tin hẹn trận ngay."),
                match_id: Some(match_id),
                bout_id: None,
                actor_id: Some(other),
            },
        )
        .await;
    }

    Ok(SwipeResponse {
        matched: true,
        match_id: Some(match_id),
        opponent: opponent_for_me,
        challenges,
    })
}

/// Hoàn tác lượt quẹt gần nhất (người thường: trong 10 phút; Premium: không giới hạn thời gian).
/// Không hoàn tác được nếu lượt đó đã thành kèo: đối phương đã được báo, muốn rút thì huỷ kèo.
/// Hoàn tác lượt thách đấu sẽ trả lại lượt đó (bản ghi bị xoá nên không còn được đếm).
pub async fn undo_last(state: &AppState, me: Uuid) -> AppResult<UndoResponse> {
    let Some((target, action, at)) = swipe_repo::last_of(&state.db, me).await? else {
        return Err(AppError::not_found("Chưa có lượt quẹt nào để hoàn tác"));
    };
    let window = premium_service::FREE_UNDO_MINUTES;
    if at < Utc::now() - Duration::minutes(window) && !premium_service::is_premium(state, me).await? {
        return Err(AppError::PremiumRequired(format!(
            "Chỉ hoàn tác được lượt quẹt trong {window} phút gần nhất. Premium hoàn tác lúc nào cũng được."
        )));
    }
    let action = SwipeAction::parse(&action).ok_or_else(|| AppError::internal("swipe action lạ"))?;

    let mut tx = state.db.begin().await?;
    // Cùng khoá cặp với lúc quẹt: không thể vừa hoàn tác vừa có kèo được tạo song song.
    swipe_repo::lock_pair(&mut *tx, me, target).await?;
    if block_repo::either(&mut *tx, me, target).await? {
        return Err(AppError::Conflict("Bạn đã chặn người này nên không hoàn tác được".into()));
    }
    if match_repo::find_between(&mut *tx, me, target).await?.is_some_and(|m| m.is_active()) {
        return Err(AppError::Conflict(
            "Hai bạn đã thành kèo nên không hoàn tác được. Vào Kèo để huỷ kèo nếu muốn.".into(),
        ));
    }
    if !swipe_repo::delete(&mut *tx, me, target).await? {
        return Err(AppError::not_found("Lượt quẹt này đã được hoàn tác"));
    }
    tx.commit().await?;

    let fighter = user_repo::fighter_card(&state.db, me, target)
        .await?
        .ok_or_else(|| AppError::not_found("Võ sĩ này không còn khả dụng"))?;
    Ok(UndoResponse { action, fighter, challenges: challenge_quota(state, me).await? })
}
