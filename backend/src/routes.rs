use axum::{
    extract::{DefaultBodyLimit, Request},
    http::{header, HeaderValue},
    middleware::{self, Next},
    response::Response,
    routing::{delete, get, post, put},
    Router,
};
use tower_http::{cors::CorsLayer, services::ServeDir, trace::TraceLayer};

use crate::{
    handlers::{
        admin, admin_auth, auth, bouts, discover, fighters, health, matches, notifications, premium, profile, safety,
        verification, ws,
    },
    services::media,
    state::AppState,
};

/// Ảnh 8MB + phần đầu multipart.
const UPLOAD_BODY_LIMIT: usize = media::MAX_IMAGE_BYTES + 64 * 1024;

pub fn router(state: AppState) -> Router {
    // Tải ảnh: nới giới hạn body riêng cho hai route này.
    let uploads = Router::new()
        .route("/me/photos", post(profile::upload_photo))
        .route(
            "/me/verification",
            get(verification::state_for).post(verification::submit),
        )
        .layer(DefaultBodyLimit::max(UPLOAD_BODY_LIMIT));

    let api = Router::new()
        // Xác thực
        .route("/auth/register", post(auth::register))
        .route("/auth/login", post(auth::login))
        .route("/auth/refresh", post(auth::refresh))
        .route("/auth/logout", post(auth::logout))
        .route("/auth/password/forgot", post(auth::forgot_password))
        .route("/auth/password/reset", post(auth::reset_password))
        // Hồ sơ của tôi
        .route(
            "/me",
            get(profile::me).patch(profile::update).delete(profile::delete_account),
        )
        .route("/me/location", put(profile::update_location))
        .route("/me/blocks", get(safety::blocked))
        .route("/me/devices", post(notifications::register_device))
        .route("/me/devices/{token}", delete(notifications::unregister_device))
        // Đấu trường: tìm đối thủ + quẹt
        .route("/discover", get(discover::list))
        .route("/swipes", post(discover::swipe))
        .route("/swipes/last", delete(discover::undo))
        .route("/me/challenges", get(discover::challenges))
        .route("/me/likes", get(premium::likes))
        // Gói Premium
        .route("/premium", get(premium::overview))
        .route("/premium/purchase", post(premium::purchase))
        .route("/premium/auto-renew", put(premium::auto_renew))
        // Võ sĩ: hồ sơ công khai, lịch sử trận, bảng xếp hạng
        .route("/users/{id}", get(fighters::card))
        .route("/users/{id}/bouts", get(fighters::history))
        .route("/leaderboard", get(fighters::leaderboard))
        .route("/gyms", get(fighters::gyms))
        // Kèo + chat
        .route("/matches", get(matches::list))
        .route("/matches/{id}", delete(matches::unmatch))
        .route(
            "/matches/{id}/messages",
            get(matches::messages).post(matches::send_message),
        )
        // Trận đấu tập
        .route("/matches/{id}/bouts", get(bouts::list).post(bouts::propose))
        .route("/bouts/{id}/respond", post(bouts::respond))
        .route("/bouts/{id}/cancel", post(bouts::cancel))
        .route("/bouts/{id}/result", post(bouts::report_result))
        .route("/bouts/{id}/review", post(bouts::review))
        // Thông báo
        .route("/notifications", get(notifications::list))
        .route("/notifications/read", post(notifications::read_all))
        .route("/notifications/{id}/read", post(notifications::read_one))
        // An toàn
        .route("/users/{id}/report", post(safety::report))
        .route("/users/{id}/block", post(safety::block).delete(safety::unblock))
        // Quản trị: đăng nhập 2 bước + lời mời (không cần phiên)
        .route("/admin/auth/login", post(admin_auth::login))
        .route("/admin/auth/verify", post(admin_auth::verify))
        .route("/admin/auth/invite", post(admin_auth::invite_info))
        .route("/admin/auth/invite/start", post(admin_auth::invite_start))
        .route("/admin/auth/invite/finish", post(admin_auth::invite_finish))
        // Quản trị: tài khoản của tôi
        .route("/admin/auth/logout", post(admin_auth::logout))
        .route("/admin/session", get(admin_auth::session))
        .route("/admin/me/sessions", get(admin_auth::sessions))
        .route("/admin/me/sessions/{id}", delete(admin_auth::revoke_session))
        .route("/admin/me/sessions/revoke-others", post(admin_auth::revoke_other_sessions))
        .route("/admin/me/password", post(admin_auth::change_password))
        .route("/admin/me/recovery-codes", post(admin_auth::recovery_codes))
        .route("/admin/me/2fa/start", post(admin_auth::reenroll_start))
        .route("/admin/me/2fa/finish", post(admin_auth::reenroll_finish))
        // Quản trị: quản trị viên (chỉ owner)
        .route("/admin/admins", get(admin_auth::admins).post(admin_auth::create_admin))
        .route("/admin/admins/{id}", axum::routing::patch(admin_auth::update_admin))
        .route("/admin/admins/{id}/disable", post(admin_auth::disable_admin))
        .route("/admin/admins/{id}/enable", post(admin_auth::enable_admin))
        .route("/admin/admins/{id}/unlock", post(admin_auth::unlock_admin))
        .route("/admin/admins/{id}/reset", post(admin_auth::reset_admin))
        // Quản trị: kiểm duyệt (cần phiên đăng nhập quản trị)
        .route("/admin/stats", get(admin::stats))
        .route("/admin/users", get(admin::users))
        .route("/admin/users/{id}", get(admin::user))
        .route("/admin/users/{id}/ban", post(admin::ban))
        .route("/admin/users/{id}/unban", post(admin::unban))
        .route("/admin/users/{id}/unverify", post(admin::unverify))
        .route("/admin/verifications", get(admin::verifications))
        .route("/admin/verifications/{id}/selfie", get(admin::selfie))
        .route("/admin/verifications/{id}/review", post(admin::review_verification))
        .route("/admin/reports", get(admin::reports))
        .route("/admin/reports/{id}/resolve", post(admin::resolve_report))
        .route("/admin/bouts", get(admin::bouts))
        .route("/admin/bouts/{id}/resolve", post(admin::resolve_bout))
        .route("/admin/gyms", get(admin::gyms).post(admin::create_gym))
        .route("/admin/gyms/{id}", axum::routing::patch(admin::update_gym).delete(admin::delete_gym))
        .route("/admin/audit", get(admin::audit))
        .merge(uploads);

    let photos = ServeDir::new(media::dir(&state, media::PHOTOS_DIR));
    // Trang quản trị (HTML/JS tĩnh). Dữ liệu vẫn phải qua /api/admin với phiên đăng nhập + 2FA.
    let admin_ui = Router::new()
        .fallback_service(ServeDir::new(&state.config.admin_ui_dir).append_index_html_on_directories(true))
        .layer(middleware::from_fn(admin_ui_headers));

    Router::new()
        .route("/health", get(health::health))
        .route("/ws", get(ws::handler))
        .nest("/api", api)
        .nest_service("/uploads", photos)
        .nest_service("/admin", admin_ui)
        .layer(CorsLayer::permissive())
        .layer(TraceLayer::new_for_http())
        .with_state(state)
}

/// Trang quản trị: không cho nhúng iframe, CSP chặt, không lộ URL (token mời nằm sau `#`).
/// index.html luôn hỏi lại máy chủ; file trong /assets có hash trong tên nên cache lâu.
async fn admin_ui_headers(req: Request, next: Next) -> Response {
    let hashed_asset = req.uri().path().starts_with("/assets/");
    let mut res = next.run(req).await;
    let cache = if hashed_asset && res.status().is_success() {
        "public, max-age=31536000, immutable"
    } else {
        "no-cache"
    };
    let h = res.headers_mut();
    h.insert(header::CACHE_CONTROL, HeaderValue::from_static(cache));
    h.insert(header::X_FRAME_OPTIONS, HeaderValue::from_static("DENY"));
    h.insert(header::X_CONTENT_TYPE_OPTIONS, HeaderValue::from_static("nosniff"));
    h.insert(header::REFERRER_POLICY, HeaderValue::from_static("no-referrer"));
    h.insert(
        header::CONTENT_SECURITY_POLICY,
        HeaderValue::from_static(
            "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; \
             img-src 'self' blob: data:; connect-src 'self'; object-src 'none'; \
             base-uri 'none'; form-action 'self'; frame-ancestors 'none'",
        ),
    );
    res
}
