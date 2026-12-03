use chrono::{Duration, Utc};
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::{
        bout::{outcome, status, Bout, ProposeBoutRequest, ReviewBoutRequest},
        notification::{kind, NewNotification},
        user::{ensure_in, DISCIPLINES},
    },
    realtime::WsEvent,
    repositories::{block_repo, bout_repo, gym_repo, review_repo, user_repo},
    services::{
        elo::{self, Outcome},
        load_match_for,
        notification_service::{self, bout_event, bout_settled},
    },
    state::AppState,
};

pub async fn list(state: &AppState, me: Uuid, match_id: Uuid) -> AppResult<Vec<Bout>> {
    load_match_for(state, match_id, me).await?;
    bout_repo::list_for_match(&state.db, match_id).await
}

/// Hẹn một trận đấu tập tại phòng tập/sân đấu.
pub async fn propose(
    state: &AppState,
    me: Uuid,
    match_id: Uuid,
    req: ProposeBoutRequest,
) -> AppResult<Bout> {
    let m = load_match_for(state, match_id, me).await?;
    if !m.is_active() || block_repo::either(&state.db, m.user_a, m.user_b).await? {
        return Err(AppError::bad_request("Kèo này đã bị huỷ"));
    }
    ensure_in(&req.discipline, DISCIPLINES, "Môn thi đấu không hợp lệ")?;
    let venue = match req.gym_id {
        Some(gym_id) => {
            let gym = gym_repo::get(&state.db, me, gym_id)
                .await?
                .ok_or_else(|| AppError::not_found("Không tìm thấy phòng tập"))?;
            format!("{} · {}", gym.name, gym.address)
        }
        None => req.venue.trim().to_string(),
    };
    if venue.chars().count() < 3 || venue.chars().count() > 200 {
        return Err(AppError::bad_request("Địa điểm phải từ 3 đến 200 ký tự"));
    }
    let now = Utc::now();
    if req.scheduled_at < now + Duration::minutes(30) {
        return Err(AppError::bad_request("Thời gian phải cách hiện tại ít nhất 30 phút"));
    }
    if req.scheduled_at > now + Duration::days(90) {
        return Err(AppError::bad_request("Chỉ hẹn trong vòng 90 ngày"));
    }
    if !(1..=12).contains(&req.rounds) || !(1..=10).contains(&req.round_minutes) {
        return Err(AppError::bad_request("Số hiệp 1-12, mỗi hiệp 1-10 phút"));
    }

    let id = bout_repo::insert(
        &state.db,
        match_id,
        me,
        &req.discipline,
        &venue,
        req.gym_id,
        req.scheduled_at,
        req.rounds,
        req.round_minutes,
    )
    .await?;
    let bout = load(state, id).await?;
    notify(state, &bout).await;
    bout_event(state, &bout, m.other(me), me, kind::BOUT_PROPOSED).await;
    Ok(bout)
}

/// Đối thủ (không phải người đề xuất) nhận hoặc từ chối trận.
pub async fn respond(state: &AppState, me: Uuid, bout_id: Uuid, accept: bool) -> AppResult<Bout> {
    let mut tx = state.db.begin().await?;
    let bout = lock_for(&mut tx, bout_id, me).await?;
    if bout.proposer_id == me {
        return Err(AppError::bad_request("Bạn không thể tự nhận trận mình đề xuất"));
    }
    if bout.status != status::PROPOSED {
        return Err(AppError::Conflict("Trận này đã được phản hồi".into()));
    }
    let next = if accept { status::ACCEPTED } else { status::DECLINED };
    bout_repo::set_status(&mut *tx, bout_id, next).await?;
    tx.commit().await?;

    let bout = load(state, bout_id).await?;
    notify(state, &bout).await;
    let k = if accept { kind::BOUT_ACCEPTED } else { kind::BOUT_DECLINED };
    bout_event(state, &bout, bout.proposer_id, me, k).await;
    Ok(bout)
}

pub async fn cancel(state: &AppState, me: Uuid, bout_id: Uuid) -> AppResult<Bout> {
    let mut tx = state.db.begin().await?;
    let bout = lock_for(&mut tx, bout_id, me).await?;
    if bout.status != status::PROPOSED && bout.status != status::ACCEPTED {
        return Err(AppError::Conflict("Không thể huỷ trận ở trạng thái này".into()));
    }
    bout_repo::set_status(&mut *tx, bout_id, status::CANCELLED).await?;
    tx.commit().await?;

    let bout = load(state, bout_id).await?;
    notify(state, &bout).await;
    bout_event(state, &bout, other_of(&bout, me), me, kind::BOUT_CANCELLED).await;
    Ok(bout)
}

/// Mỗi bên tự báo kết quả. Hai bên khớp nhau -> chốt trận và cập nhật Elo;
/// lệch nhau -> `disputed`, hai bên có thể báo lại.
pub async fn report_result(
    state: &AppState,
    me: Uuid,
    bout_id: Uuid,
    winner_id: Option<Uuid>,
) -> AppResult<Bout> {
    let mut tx = state.db.begin().await?;
    let bout = lock_for(&mut tx, bout_id, me).await?;

    if bout.status != status::ACCEPTED && bout.status != status::DISPUTED {
        return Err(AppError::Conflict("Trận chưa được chốt hoặc đã kết thúc".into()));
    }
    if bout.scheduled_at > Utc::now() {
        return Err(AppError::bad_request("Trận chưa diễn ra"));
    }

    let reported = match winner_id {
        None => outcome::DRAW,
        Some(w) if w == bout.user_a => outcome::A_WIN,
        Some(w) if w == bout.user_b => outcome::B_WIN,
        Some(_) => return Err(AppError::bad_request("Người thắng phải là một trong hai võ sĩ")),
    };

    let (mut a_report, mut b_report) = (bout.a_report.clone(), bout.b_report.clone());
    if me == bout.user_a {
        a_report = Some(reported.to_string());
    } else {
        b_report = Some(reported.to_string());
    }

    match (a_report.as_deref(), b_report.as_deref()) {
        (Some(a), Some(b)) if a == b => {
            let result = match a {
                outcome::A_WIN => Outcome::AWins,
                outcome::B_WIN => Outcome::BWins,
                _ => Outcome::Draw,
            };
            bout_repo::set_reports(&mut *tx, bout_id, Some(a), Some(b), status::ACCEPTED).await?;
            finalize(&mut tx, &bout, result).await?;
        }
        (Some(_), Some(_)) => {
            bout_repo::set_reports(
                &mut *tx,
                bout_id,
                a_report.as_deref(),
                b_report.as_deref(),
                status::DISPUTED,
            )
            .await?;
        }
        _ => {
            bout_repo::set_reports(
                &mut *tx,
                bout_id,
                a_report.as_deref(),
                b_report.as_deref(),
                &bout.status,
            )
            .await?;
        }
    }
    tx.commit().await?;

    let bout = load(state, bout_id).await?;
    notify(state, &bout).await;
    match bout.status.as_str() {
        status::COMPLETED | status::DISPUTED => bout_settled(state, &bout).await,
        // Mới một bên báo: nhắc bên kia xác nhận.
        _ => bout_event(state, &bout, other_of(&bout, me), me, kind::BOUT_RESULT).await,
    }
    Ok(bout)
}

/// Đánh giá đối thủ sau trận (mỗi bên một lần). Báo "không đến" khi trận đã qua giờ
/// mà chưa chốt kết quả: trận bị huỷ để không treo mãi ở trạng thái chờ.
pub async fn review(
    state: &AppState,
    me: Uuid,
    bout_id: Uuid,
    req: ReviewBoutRequest,
) -> AppResult<Bout> {
    let comment = req.comment.trim();
    if comment.chars().count() > 500 {
        return Err(AppError::bad_request("Nhận xét tối đa 500 ký tự"));
    }
    let (sportsmanship, punctual) = if req.no_show {
        (None, None)
    } else {
        let score = req
            .sportsmanship
            .filter(|s| (1..=5).contains(s))
            .ok_or_else(|| AppError::bad_request("Chấm điểm fair-play từ 1 đến 5 sao"))?;
        (Some(score), req.punctual)
    };

    let mut tx = state.db.begin().await?;
    let bout = lock_for(&mut tx, bout_id, me).await?;
    let other = other_of(&bout, me);
    let started = bout.scheduled_at <= Utc::now();
    let allowed = match bout.status.as_str() {
        status::COMPLETED => !req.no_show,
        status::ACCEPTED | status::DISPUTED => started,
        _ => false,
    };
    if !allowed {
        return Err(AppError::bad_request(if req.no_show && bout.status == status::COMPLETED {
            "Trận đã chốt kết quả nên không thể báo vắng mặt"
        } else {
            "Chỉ đánh giá được sau khi trận đã diễn ra"
        }));
    }

    review_repo::insert(&mut *tx, bout_id, me, other, req.no_show, sportsmanship, punctual, comment).await?;
    if req.no_show {
        bout_repo::set_status(&mut *tx, bout_id, status::CANCELLED).await?;
    }
    tx.commit().await?;

    let bout = load(state, bout_id).await?;
    notify(state, &bout).await;

    let name = user_repo::name_of(&state.db, me).await?;
    let body = if req.no_show {
        format!("{name} báo bạn không đến trận ngày {}.", notification_service::vn_time(bout.scheduled_at))
    } else {
        format!("{name} chấm bạn {}★ fair-play.", sportsmanship.unwrap_or_default())
    };
    notification_service::notify(
        state,
        NewNotification {
            user_id: other,
            kind: kind::REVIEW,
            title: "Bạn nhận được đánh giá".into(),
            body,
            match_id: Some(bout.match_id),
            bout_id: Some(bout.id),
            actor_id: Some(me),
        },
    )
    .await;
    Ok(bout)
}

/// Ban quản trị phân xử: `a_win` | `b_win` | `draw` chốt kết quả và cập nhật Elo; `cancel` huỷ trận.
/// Chỉ áp dụng cho trận đang tranh chấp, hoặc đã chốt lịch và đã qua giờ thi đấu.
pub async fn admin_resolve(state: &AppState, bout_id: Uuid, decision: &str) -> AppResult<Bout> {
    let mut tx = state.db.begin().await?;
    let bout = bout_repo::get_for_update(&mut *tx, bout_id)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy trận đấu"))?;
    let open = bout.status == status::DISPUTED
        || (bout.status == status::ACCEPTED && bout.scheduled_at <= Utc::now());
    if !open {
        return Err(AppError::Conflict("Chỉ phân xử được trận đang tranh chấp hoặc đã qua giờ mà chưa chốt".into()));
    }

    let result = match decision {
        outcome::A_WIN => Some(Outcome::AWins),
        outcome::B_WIN => Some(Outcome::BWins),
        outcome::DRAW => Some(Outcome::Draw),
        "cancel" => None,
        _ => return Err(AppError::bad_request("Kết luận phải là a_win, b_win, draw hoặc cancel")),
    };
    match result {
        Some(r) => {
            bout_repo::set_reports(&mut *tx, bout_id, Some(decision), Some(decision), status::ACCEPTED).await?;
            finalize(&mut tx, &bout, r).await?;
        }
        None => bout_repo::set_status(&mut *tx, bout_id, status::CANCELLED).await?,
    }
    tx.commit().await?;

    let bout = load(state, bout_id).await?;
    notify(state, &bout).await;
    if result.is_some() {
        bout_settled(state, &bout).await;
    } else {
        for user in [bout.user_a, bout.user_b] {
            notification_service::notify(
                state,
                NewNotification {
                    user_id: user,
                    kind: kind::BOUT_CANCELLED,
                    title: "Trận đã bị huỷ".into(),
                    body: format!(
                        "Ban quản trị đã huỷ trận {} sau khi xem xét. Kết quả không được tính Elo.",
                        notification_service::vn_time(bout.scheduled_at)
                    ),
                    match_id: Some(bout.match_id),
                    bout_id: Some(bout.id),
                    actor_id: None,
                },
            )
            .await;
        }
    }
    Ok(bout)
}

fn other_of(bout: &Bout, me: Uuid) -> Uuid {
    if bout.user_a == me {
        bout.user_b
    } else {
        bout.user_a
    }
}

async fn finalize(
    tx: &mut sqlx::Transaction<'_, sqlx::Postgres>,
    bout: &Bout,
    result: Outcome,
) -> AppResult<()> {
    // Khoá theo thứ tự user_a < user_b để tránh deadlock
    let elo_a = user_repo::lock_elo(&mut **tx, bout.user_a).await?;
    let elo_b = user_repo::lock_elo(&mut **tx, bout.user_b).await?;
    let (new_a, new_b) = elo::update(elo_a, elo_b, result);

    let (a_win, b_win, draw) = match result {
        Outcome::AWins => (true, false, false),
        Outcome::BWins => (false, true, false),
        Outcome::Draw => (false, false, true),
    };
    user_repo::apply_bout_result(&mut **tx, bout.user_a, new_a, a_win, b_win, draw).await?;
    user_repo::apply_bout_result(&mut **tx, bout.user_b, new_b, b_win, a_win, draw).await?;

    let winner = match result {
        Outcome::AWins => Some(bout.user_a),
        Outcome::BWins => Some(bout.user_b),
        Outcome::Draw => None,
    };
    bout_repo::complete(&mut **tx, bout.id, winner, draw, new_a - elo_a, new_b - elo_b).await
}

async fn lock_for(
    tx: &mut sqlx::Transaction<'_, sqlx::Postgres>,
    bout_id: Uuid,
    me: Uuid,
) -> AppResult<Bout> {
    let bout = bout_repo::get_for_update(&mut **tx, bout_id)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy trận đấu"))?;
    if bout.user_a != me && bout.user_b != me {
        return Err(AppError::Forbidden);
    }
    Ok(bout)
}

async fn load(state: &AppState, bout_id: Uuid) -> AppResult<Bout> {
    bout_repo::get(&state.db, bout_id)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy trận đấu"))
}

async fn notify(state: &AppState, bout: &Bout) {
    let event = WsEvent::BoutUpdated(bout.clone());
    state.hub.send(bout.user_a, &event).await;
    state.hub.send(bout.user_b, &event).await;
}
