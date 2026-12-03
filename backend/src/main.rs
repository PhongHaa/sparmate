mod auth;
mod config;
mod error;
mod handlers;
mod models;
mod realtime;
mod repositories;
mod routes;
mod services;
mod state;

use std::net::SocketAddr;

use sqlx::postgres::PgPoolOptions;
use tracing_subscriber::EnvFilter;

use crate::{config::Config, state::AppState};

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    dotenvy::dotenv().ok();
    tracing_subscriber::fmt()
        .with_env_filter(
            EnvFilter::try_from_default_env().unwrap_or_else(|_| "info,tower_http=info".into()),
        )
        .init();

    let config = Config::from_env()?;

    let db = PgPoolOptions::new()
        .max_connections(config.db_max_connections)
        .connect(&config.database_url)
        .await?;
    sqlx::migrate!("./migrations").run(&db).await?;
    tracing::info!("Đã chạy migrations");

    let bind_addr = config.bind_addr.clone();
    let state = AppState::new(db, config);

    // Dòng lệnh: `dam-nhau-api admin-invite <email> [tên]` → in link mời rồi thoát.
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.first().map(String::as_str) == Some("admin-invite") {
        return admin_invite_cli(&state, &args[1..]).await;
    }

    services::media::ensure_dirs(&state.config.upload_dir).await?;
    if !services::admin_auth_service::has_any_admin(&state).await? {
        tracing::info!(
            "Chưa có tài khoản quản trị. Tạo chủ sở hữu: docker compose exec api dam-nhau-api admin-invite <email> [tên]"
        );
    }
    services::notification_service::spawn_reminders(state.clone());
    let app = routes::router(state);

    let listener = tokio::net::TcpListener::bind(&bind_addr).await?;
    tracing::info!("SparMate API đang chạy tại http://{bind_addr}");
    // ConnectInfo: lấy IP để giới hạn số lần thử đăng nhập trang quản trị.
    axum::serve(listener, app.into_make_service_with_connect_info::<SocketAddr>())
        .with_graceful_shutdown(shutdown_signal())
        .await?;
    Ok(())
}

async fn admin_invite_cli(state: &AppState, args: &[String]) -> anyhow::Result<()> {
    let Some(email) = args.first() else {
        anyhow::bail!("Cách dùng: dam-nhau-api admin-invite <email> [tên hiển thị]");
    };
    let name = (args.len() > 1).then(|| args[1..].join(" "));
    let link = services::admin_auth_service::cli_invite_owner(state, email, name.as_deref())
        .await
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    let expires = link.invite_expires_at.with_timezone(&chrono::FixedOffset::east_opt(7 * 3600).expect("UTC+7"));
    println!("\nLink thiết lập tài khoản chủ sở hữu cho {email} (hết hạn {}):", expires.format("%H:%M %d/%m/%Y"));
    println!("{}/admin/#/invite/{}\n", state.config.public_url, link.invite_token);
    println!("Mở link, đặt mật khẩu và quét mã QR bằng app xác thực (Google Authenticator, 1Password…).");
    println!("Nếu email đã có tài khoản: mật khẩu, 2FA và mọi phiên cũ của tài khoản đó vừa bị xoá.");
    Ok(())
}

async fn shutdown_signal() {
    let _ = tokio::signal::ctrl_c().await;
    tracing::info!("Đang tắt server...");
}
