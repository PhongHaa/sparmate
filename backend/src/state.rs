use std::{sync::Arc, time::Duration};

use sqlx::PgPool;

use crate::{auth::rate_limit::RateLimiter, config::Config, realtime::Hub};

#[derive(Clone)]
pub struct AppState {
    pub db: PgPool,
    pub config: Arc<Config>,
    pub hub: Arc<Hub>,
    /// Giới hạn số lần thử đăng nhập trang quản trị theo IP.
    pub admin_limiter: Arc<RateLimiter>,
}

impl AppState {
    pub fn new(db: PgPool, config: Config) -> Self {
        Self {
            db,
            config: Arc::new(config),
            hub: Arc::new(Hub::new()),
            admin_limiter: Arc::new(RateLimiter::new(30, Duration::from_secs(15 * 60))),
        }
    }
}
