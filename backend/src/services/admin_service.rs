//! Nghiệp vụ trang quản trị. Mọi thao tác thay đổi dữ liệu đều ghi nhật ký `admin_actions`.
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::{
        admin::{
            AdminAction, AdminBout, AdminReport, AdminStats, AdminUserDetail, AdminUserPage,
            AdminVerification, GymInput,
        },
        gym::Gym,
        notification::{kind, NewNotification},
        user::DISCIPLINES,
        verification::Verification,
    },
    realtime::WsEvent,
    repositories::{admin_repo, token_repo, user_repo},
    services::{bout_service, media, notification_service, verification_service},
    state::AppState,
};

const LIST_LIMIT: i64 = 200;

/// Quản trị viên đang đăng nhập (từ phiên), dùng cho phân quyền và nhật ký.
pub use crate::models::admin_account::AdminIdentity as Admin;

async fn log(state: &AppState, admin: &Admin, action: &str, target_type: &str, target: Option<Uuid>, detail: &str) {
    if let Err(e) = admin_repo::log(&state.db, Some(admin.id), &admin.name, action, target_type, target, detail).await {
        tracing::error!(error = ?e, action, "Không ghi được nhật ký quản trị");
    }
}

fn clean_note(note: Option<String>) -> Option<String> {
    note.map(|n| n.trim().chars().take(500).collect::<String>()).filter(|n| !n.is_empty())
}

// ───────────── Tổng quan ─────────────

pub async fn stats(state: &AppState) -> AppResult<AdminStats> {
    Ok(AdminStats {
        counts: admin_repo::stat_counts(&state.db).await?,
        signups_by_day: admin_repo::signups_by_day(&state.db).await?,
        bouts_by_day: admin_repo::bouts_by_day(&state.db).await?,
    })
}

// ───────────── Người dùng ─────────────

pub async fn users(state: &AppState, q: Option<&str>, filter: Option<&str>, limit: Option<i64>, offset: Option<i64>) -> AppResult<AdminUserPage> {
    let filter = filter.unwrap_or("all");
    if !["all", "banned", "verified", "reported", "unreliable"].contains(&filter) {
        return Err(AppError::bad_request("Bộ lọc không hợp lệ"));
    }
    let (items, total) = admin_repo::search_users(
        &state.db,
        q,
        filter,
        limit.unwrap_or(50).clamp(1, 200),
        offset.unwrap_or(0).max(0),
    )
    .await?;
    Ok(AdminUserPage { items, total })
}

pub async fn user_detail(state: &AppState, id: Uuid) -> AppResult<AdminUserDetail> {
    let user = admin_repo::get_user(&state.db, id)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy người dùng"))?;
    Ok(AdminUserDetail {
        user,
        reports_against: admin_repo::reports_against(&state.db, id).await?,
        bouts: admin_repo::bouts_of(&state.db, id).await?,
        verifications: admin_repo::verifications_of(&state.db, id).await?,
    })
}

/// Khoá tài khoản: thu hồi phiên, ngắt realtime, huỷ trận sắp tới, đóng báo cáo đang mở,
/// ẩn khỏi Đấu trường / bảng xếp hạng / danh sách kèo của người khác.
pub async fn ban(state: &AppState, admin: &Admin, id: Uuid, reason: &str) -> AppResult<()> {
    let reason = reason.trim();
    if reason.is_empty() {
        return Err(AppError::bad_request("Nhập lý do khoá (người dùng sẽ thấy khi đăng nhập)"));
    }
    if reason.chars().count() > 300 {
        return Err(AppError::bad_request("Lý do tối đa 300 ký tự"));
    }

    let mut tx = state.db.begin().await?;
    if !admin_repo::ban(&mut *tx, id, reason).await? {
        return Err(if user_repo::exists_any(&mut *tx, id).await? {
            AppError::Conflict("Tài khoản này đã bị khoá".into())
        } else {
            AppError::not_found("Không tìm thấy người dùng")
        });
    }
    token_repo::revoke_all(&mut *tx, id).await?;
    let cancelled = admin_repo::cancel_open_bouts(&mut *tx, id).await?;
    let closed = admin_repo::action_reports_against(&mut *tx, id, &format!("Đã khoá tài khoản: {reason}")).await?;
    let matches = admin_repo::open_matches(&mut *tx, id).await?;
    tx.commit().await?;

    state.hub.disconnect(id).await;
    for (match_id, opponent) in matches {
        state.hub.send(opponent, &WsEvent::Unmatched { match_id }).await;
    }
    for (bout_id, opponent) in &cancelled {
        notification_service::notify(
            state,
            NewNotification {
                user_id: *opponent,
                kind: kind::BOUT_CANCELLED,
                title: "Trận đã bị huỷ".into(),
                body: "Đối thủ của bạn đã bị khoá tài khoản nên trận sắp tới bị huỷ.".into(),
                match_id: None,
                bout_id: Some(*bout_id),
                actor_id: None,
            },
        )
        .await;
    }
    log(
        state,
        admin,
        "user.ban",
        "user",
        Some(id),
        &format!("{reason} · huỷ {} trận, đóng {closed} báo cáo", cancelled.len()),
    )
    .await;
    Ok(())
}

pub async fn unban(state: &AppState, admin: &Admin, id: Uuid) -> AppResult<()> {
    if !admin_repo::unban(&state.db, id).await? {
        return Err(AppError::Conflict("Tài khoản này không bị khoá".into()));
    }
    log(state, admin, "user.unban", "user", Some(id), "").await;
    Ok(())
}

pub async fn unverify(state: &AppState, admin: &Admin, id: Uuid, reason: Option<String>) -> AppResult<()> {
    let user = admin_repo::get_user(&state.db, id)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy người dùng"))?;
    if !user.verified {
        return Err(AppError::Conflict("Người này chưa được xác minh".into()));
    }
    user_repo::set_verified(&state.db, id, false).await?;
    let reason = clean_note(reason);
    log(state, admin, "user.unverify", "user", Some(id), reason.as_deref().unwrap_or("")).await;
    Ok(())
}

// ───────────── Xác minh ─────────────

pub async fn verifications(state: &AppState, status: Option<&str>) -> AppResult<Vec<AdminVerification>> {
    let status = status.unwrap_or("pending");
    if !["pending", "approved", "rejected"].contains(&status) {
        return Err(AppError::bad_request("Trạng thái không hợp lệ"));
    }
    admin_repo::verifications(&state.db, status, LIST_LIMIT).await
}

pub async fn selfie(state: &AppState, id: Uuid) -> AppResult<(Vec<u8>, &'static str)> {
    let path = admin_repo::selfie_path(&state.db, id)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy yêu cầu xác minh"))?;
    media::read_private(state, media::VERIFICATIONS_DIR, &path).await
}

pub async fn review_verification(
    state: &AppState,
    admin: &Admin,
    id: Uuid,
    approve: bool,
    note: Option<String>,
) -> AppResult<Verification> {
    let note = clean_note(note);
    let v = verification_service::review(state, id, approve, note.clone()).await?;
    log(
        state,
        admin,
        if approve { "verification.approve" } else { "verification.reject" },
        "user",
        Some(v.user_id),
        note.as_deref().unwrap_or(""),
    )
    .await;
    Ok(v)
}

// ───────────── Báo cáo ─────────────

pub async fn reports(state: &AppState, status: Option<&str>) -> AppResult<Vec<AdminReport>> {
    let status = status.unwrap_or("open");
    if !["open", "dismissed", "actioned"].contains(&status) {
        return Err(AppError::bad_request("Trạng thái không hợp lệ"));
    }
    admin_repo::reports(&state.db, status, LIST_LIMIT).await
}

/// `dismiss`: báo cáo không có cơ sở. `ban`: khoá người bị báo cáo (đóng luôn mọi báo cáo về họ).
/// Báo cáo luôn kèm chặn hai chiều nên bỏ qua báo cáo không gỡ chặn.
pub async fn resolve_report(
    state: &AppState,
    admin: &Admin,
    id: Uuid,
    action: &str,
    note: Option<String>,
) -> AppResult<()> {
    let report = admin_repo::get_report(&state.db, id)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy báo cáo"))?;
    if report.status != "open" {
        return Err(AppError::Conflict("Báo cáo này đã được xử lý".into()));
    }
    let note = clean_note(note);
    match action {
        "dismiss" => {
            admin_repo::resolve_report(&state.db, id, "dismissed", note.as_deref()).await?;
            log(state, admin, "report.dismiss", "user", Some(report.reported_id), note.as_deref().unwrap_or("")).await;
        }
        "ban" => {
            let reason = note.clone().unwrap_or_else(|| report.reason.clone());
            ban(state, admin, report.reported_id, &reason).await?;
        }
        _ => return Err(AppError::bad_request("Hành động phải là dismiss hoặc ban")),
    }
    Ok(())
}

// ───────────── Trận ─────────────

pub async fn bouts(state: &AppState, status: Option<&str>) -> AppResult<Vec<AdminBout>> {
    let status = status.unwrap_or("disputed");
    if !["disputed", "accepted", "completed", "cancelled", "proposed", "declined"].contains(&status) {
        return Err(AppError::bad_request("Trạng thái không hợp lệ"));
    }
    admin_repo::bouts_by_status(&state.db, status, LIST_LIMIT).await
}

pub async fn resolve_bout(state: &AppState, admin: &Admin, id: Uuid, decision: &str, note: Option<String>) -> AppResult<()> {
    let bout = bout_service::admin_resolve(state, id, decision).await?;
    let a = user_repo::name_of(&state.db, bout.user_a).await?;
    let b = user_repo::name_of(&state.db, bout.user_b).await?;
    let verdict = match decision {
        "a_win" => format!("{a} thắng {b}"),
        "b_win" => format!("{b} thắng {a}"),
        "draw" => format!("{a} hoà {b}"),
        _ => format!("Huỷ trận {a} – {b}"),
    };
    let detail = match clean_note(note) {
        Some(n) => format!("{verdict} · {n}"),
        None => verdict,
    };
    log(state, admin, "bout.resolve", "bout", Some(id), &detail).await;
    Ok(())
}

// ───────────── Phòng tập ─────────────

fn validate_gym(g: &mut GymInput) -> AppResult<()> {
    g.name = g.name.trim().to_string();
    g.address = g.address.trim().to_string();
    g.city = g.city.trim().to_string();
    g.open_hours = g.open_hours.trim().to_string();
    for (value, label) in [(&g.name, "Tên"), (&g.address, "Địa chỉ"), (&g.city, "Thành phố")] {
        let len = value.chars().count();
        if len == 0 {
            return Err(AppError::bad_request(format!("{label} không được để trống")));
        }
        if len > 120 {
            return Err(AppError::bad_request(format!("{label} tối đa 120 ký tự")));
        }
    }
    if g.open_hours.chars().count() > 60 {
        return Err(AppError::bad_request("Giờ mở cửa tối đa 60 ký tự"));
    }
    g.disciplines.sort();
    g.disciplines.dedup();
    if let Some(bad) = g.disciplines.iter().find(|d| !DISCIPLINES.contains(&d.as_str())) {
        return Err(AppError::bad_request(format!("Môn võ không hợp lệ: {bad}")));
    }
    if !(-90.0..=90.0).contains(&g.lat) || !(-180.0..=180.0).contains(&g.lng) {
        return Err(AppError::bad_request("Toạ độ không hợp lệ"));
    }
    Ok(())
}

pub async fn gyms(state: &AppState, q: Option<&str>) -> AppResult<Vec<Gym>> {
    admin_repo::gyms(&state.db, q).await
}

pub async fn create_gym(state: &AppState, admin: &Admin, mut g: GymInput) -> AppResult<Gym> {
    validate_gym(&mut g)?;
    let gym = admin_repo::insert_gym(&state.db, &g).await?;
    log(state, admin, "gym.create", "gym", Some(gym.id), &gym.name).await;
    Ok(gym)
}

pub async fn update_gym(state: &AppState, admin: &Admin, id: Uuid, mut g: GymInput) -> AppResult<Gym> {
    validate_gym(&mut g)?;
    let gym = admin_repo::update_gym(&state.db, id, &g)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy phòng tập"))?;
    log(state, admin, "gym.update", "gym", Some(id), &gym.name).await;
    Ok(gym)
}

pub async fn delete_gym(state: &AppState, admin: &Admin, id: Uuid) -> AppResult<()> {
    let name = admin_repo::delete_gym(&state.db, id)
        .await?
        .ok_or_else(|| AppError::not_found("Không tìm thấy phòng tập"))?;
    log(state, admin, "gym.delete", "gym", Some(id), &name).await;
    Ok(())
}

// ───────────── Nhật ký ─────────────

pub async fn audit(state: &AppState, limit: Option<i64>) -> AppResult<Vec<AdminAction>> {
    admin_repo::audit(&state.db, limit.unwrap_or(100).clamp(1, 500)).await
}
