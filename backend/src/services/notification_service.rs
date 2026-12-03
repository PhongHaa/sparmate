//! Thông báo: lưu vào hộp thông báo, đẩy realtime qua WebSocket và gửi push tới thiết bị.
use std::time::Duration as StdDuration;

use chrono::{DateTime, Duration, FixedOffset, Utc};
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::{
        bout::Bout,
        notification::{kind, NewNotification, NotificationPage},
    },
    realtime::WsEvent,
    repositories::{bout_repo, notification_repo, user_repo},
    state::AppState,
};

/// Nhắc trước giờ đấu bao lâu.
const REMINDER_LEAD: i64 = 2; // giờ
const PLATFORMS: &[&str] = &["ios", "android", "web", "macos"];

/// Tạo thông báo. Không bao giờ làm hỏng thao tác chính: lỗi chỉ ghi log.
pub async fn notify(state: &AppState, n: NewNotification) {
    let saved = match notification_repo::insert(&state.db, &n).await {
        Ok(saved) => saved,
        Err(e) => {
            tracing::warn!(error = ?e, kind = n.kind, "Không lưu được thông báo");
            return;
        }
    };
    state.hub.send(n.user_id, &WsEvent::Notification(saved.clone())).await;
    deliver_push(state, n.user_id, &saved.title, &saved.body).await;
}

/// Gửi push tới các thiết bị đã đăng ký.
///
/// Chưa có khoá APNs / dự án Firebase nên hiện chỉ ghi log. Khi có, thay phần log
/// bằng lời gọi APNs (HTTP/2, khoá .p8) hoặc FCM HTTP v1 cho từng token.
async fn deliver_push(state: &AppState, user_id: Uuid, title: &str, body: &str) {
    let Ok(devices) = notification_repo::devices(&state.db, user_id).await else {
        return;
    };
    if devices.is_empty() {
        return;
    }
    tracing::info!(
        target: "push",
        %user_id,
        devices = devices.len(),
        title,
        body,
        "Push (chưa cấu hình APNs/FCM, chỉ ghi log)"
    );
}

pub async fn list(
    state: &AppState,
    me: Uuid,
    before: Option<DateTime<Utc>>,
    limit: Option<i64>,
) -> AppResult<NotificationPage> {
    let limit = limit.unwrap_or(30).clamp(1, 100);
    let items = notification_repo::list(&state.db, me, before, limit).await?;
    let unread = notification_repo::unread_count(&state.db, me).await?;
    Ok(NotificationPage { items, unread })
}

pub async fn mark_read(state: &AppState, me: Uuid, id: Option<Uuid>) -> AppResult<i64> {
    notification_repo::mark_read(&state.db, me, id).await?;
    notification_repo::unread_count(&state.db, me).await
}

pub async fn register_device(state: &AppState, me: Uuid, token: &str, platform: &str) -> AppResult<()> {
    let token = token.trim();
    if token.is_empty() || token.len() > 4096 {
        return Err(AppError::bad_request("Token thiết bị không hợp lệ"));
    }
    if !PLATFORMS.contains(&platform) {
        return Err(AppError::bad_request("Nền tảng không hợp lệ"));
    }
    notification_repo::upsert_device(&state.db, me, token, platform).await
}

pub async fn unregister_device(state: &AppState, me: Uuid, token: &str) -> AppResult<()> {
    notification_repo::delete_device(&state.db, me, token).await
}

// ───────────── Nội dung thông báo ─────────────

/// Giờ Việt Nam (UTC+7) để ghi vào nội dung thông báo.
pub fn vn_time(t: DateTime<Utc>) -> String {
    let tz = FixedOffset::east_opt(7 * 3600).expect("offset hợp lệ");
    t.with_timezone(&tz).format("%H:%M %d/%m").to_string()
}

pub fn discipline_label(code: &str) -> &'static str {
    match code {
        "boxing" => "Boxing",
        "muay_thai" => "Muay Thái",
        "kickboxing" => "Kickboxing",
        "mma" => "MMA",
        "bjj" => "BJJ",
        "wrestling" => "Vật",
        "karate" => "Karate",
        "taekwondo" => "Taekwondo",
        "vovinam" => "Vovinam",
        "judo" => "Judo",
        _ => "đấu tập",
    }
}

/// Báo cho `to` về một thay đổi của trận do `actor` gây ra.
pub async fn bout_event(state: &AppState, bout: &Bout, to: Uuid, actor: Uuid, k: &'static str) {
    let name = user_repo::name_of(&state.db, actor).await.unwrap_or_default();
    let what = format!("{} lúc {}", discipline_label(&bout.discipline), vn_time(bout.scheduled_at));
    let (title, body) = match k {
        kind::BOUT_PROPOSED => ("Lời mời đấu tập", format!("{name} hẹn {what} tại {}.", bout.venue)),
        kind::BOUT_ACCEPTED => ("Trận đã chốt", format!("{name} đã nhận trận {what}.")),
        kind::BOUT_DECLINED => ("Lời mời bị từ chối", format!("{name} đã từ chối trận {what}.")),
        kind::BOUT_CANCELLED => ("Trận bị huỷ", format!("{name} đã huỷ trận {what}.")),
        _ => (
            "Xác nhận kết quả",
            format!("{name} đã báo kết quả trận {what}. Báo kết quả của bạn để chốt Elo."),
        ),
    };
    notify(
        state,
        NewNotification {
            user_id: to,
            kind: k,
            title: title.into(),
            body,
            match_id: Some(bout.match_id),
            bout_id: Some(bout.id),
            actor_id: Some(actor),
        },
    )
    .await;
}

/// Trận đã chốt kết quả hoặc bị lệch kết quả: báo cả hai bên.
pub async fn bout_settled(state: &AppState, bout: &Bout) {
    for (me, other, delta) in [
        (bout.user_a, bout.user_b, bout.a_elo_delta),
        (bout.user_b, bout.user_a, bout.b_elo_delta),
    ] {
        let name = user_repo::name_of(&state.db, other).await.unwrap_or_default();
        let (title, body) = if bout.status == "completed" {
            let verdict = if bout.is_draw {
                "Hoà"
            } else if bout.winner_id == Some(me) {
                "Thắng"
            } else {
                "Thua"
            };
            let elo = delta.map(|d| format!(" · Elo {d:+}")).unwrap_or_default();
            ("Đã chốt kết quả", format!("{verdict} {name}{elo}."))
        } else {
            (
                "Kết quả không khớp",
                format!("Bạn và {name} báo kết quả khác nhau. Trao đổi rồi báo lại nhé."),
            )
        };
        notify(
            state,
            NewNotification {
                user_id: me,
                kind: kind::BOUT_RESULT,
                title: title.into(),
                body,
                match_id: Some(bout.match_id),
                bout_id: Some(bout.id),
                actor_id: Some(other),
            },
        )
        .await;
    }
}

/// Chạy nền: mỗi phút tìm trận sắp diễn ra trong 2 giờ tới và nhắc cả hai bên một lần.
pub fn spawn_reminders(state: AppState) {
    tokio::spawn(async move {
        let mut tick = tokio::time::interval(StdDuration::from_secs(60));
        loop {
            tick.tick().await;
            if let Err(e) = send_due_reminders(&state).await {
                tracing::warn!(error = ?e, "Lỗi gửi nhắc lịch đấu");
            }
        }
    });
}

async fn send_due_reminders(state: &AppState) -> AppResult<()> {
    let ids = bout_repo::take_due_reminders(&state.db, Duration::hours(REMINDER_LEAD)).await?;
    for id in ids {
        let Some(bout) = bout_repo::get(&state.db, id).await? else { continue };
        for (me, other) in [(bout.user_a, bout.user_b), (bout.user_b, bout.user_a)] {
            let name = user_repo::name_of(&state.db, other).await?;
            notify(
                state,
                NewNotification {
                    user_id: me,
                    kind: kind::BOUT_REMINDER,
                    title: "Sắp tới giờ đấu".into(),
                    body: format!(
                        "{} với {name} lúc {} tại {}. Nhớ mang đủ đồ bảo hộ!",
                        discipline_label(&bout.discipline),
                        vn_time(bout.scheduled_at),
                        bout.venue
                    ),
                    match_id: Some(bout.match_id),
                    bout_id: Some(bout.id),
                    actor_id: Some(other),
                },
            )
            .await;
        }
    }
    Ok(())
}
