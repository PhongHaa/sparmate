use anyhow::Context;

use crate::models::premium::PaymentMode;

#[derive(Debug, Clone)]
pub struct Config {
    pub database_url: String,
    pub db_max_connections: u32,
    pub jwt_secret: String,
    /// Access token (JWT) sống ngắn; app tự gia hạn bằng refresh token.
    pub access_ttl_minutes: i64,
    pub refresh_ttl_days: i64,
    /// Thư mục lưu ảnh tải lên: `photos/` phục vụ công khai tại `/uploads`, `verifications/` thì không.
    pub upload_dir: String,
    /// Địa chỉ công khai của API, dùng để in link mời quản trị viên từ dòng lệnh.
    pub public_url: String,
    /// Lấy IP người dùng từ `X-Forwarded-For` (chỉ bật khi API đứng sau reverse proxy tin cậy).
    pub trust_proxy: bool,
    /// Thư mục chứa trang quản trị tĩnh, phục vụ tại `/admin`.
    pub admin_ui_dir: String,
    pub bind_addr: String,
    /// Số lượt "thách đấu" (super like) tối đa mỗi 24 giờ
    pub daily_challenge_limit: i64,
    /// Hạn mức thách đấu mỗi 24 giờ khi có Premium
    pub premium_challenge_limit: i64,
    /// `PAYMENT_MODE=sandbox` bật thanh toán giả lập (không trừ tiền). Mặc định tắt bán gói.
    pub payment_mode: PaymentMode,
}

impl Config {
    pub fn from_env() -> anyhow::Result<Self> {
        let jwt_secret = std::env::var("JWT_SECRET").context("Thiếu biến môi trường JWT_SECRET")?;
        anyhow::ensure!(jwt_secret.len() >= 16, "JWT_SECRET phải dài ít nhất 16 ký tự");

        Ok(Self {
            database_url: std::env::var("DATABASE_URL")
                .context("Thiếu biến môi trường DATABASE_URL")?,
            db_max_connections: parse_or("DB_MAX_CONNECTIONS", 10),
            jwt_secret,
            access_ttl_minutes: parse_or("ACCESS_TTL_MINUTES", 60),
            refresh_ttl_days: parse_or("REFRESH_TTL_DAYS", 30),
            upload_dir: std::env::var("UPLOAD_DIR").unwrap_or_else(|_| "./uploads".into()),
            public_url: std::env::var("PUBLIC_URL")
                .map(|u| u.trim_end_matches('/').to_owned())
                .unwrap_or_else(|_| "http://localhost:8080".into()),
            trust_proxy: matches!(std::env::var("TRUST_PROXY").as_deref(), Ok("1" | "true")),
            admin_ui_dir: std::env::var("ADMIN_UI_DIR").unwrap_or_else(|_| "./admin".into()),
            bind_addr: std::env::var("BIND_ADDR").unwrap_or_else(|_| "0.0.0.0:8080".into()),
            daily_challenge_limit: parse_or("DAILY_CHALLENGE_LIMIT", 3),
            premium_challenge_limit: parse_or("PREMIUM_CHALLENGE_LIMIT", 10),
            payment_mode: match std::env::var("PAYMENT_MODE").as_deref() {
                Ok("sandbox") => PaymentMode::Sandbox,
                _ => PaymentMode::Disabled,
            },
        })
    }
}

fn parse_or<T: std::str::FromStr>(key: &str, default: T) -> T {
    std::env::var(key)
        .ok()
        .and_then(|v| v.parse().ok())
        .unwrap_or(default)
}
