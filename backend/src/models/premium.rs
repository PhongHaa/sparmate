use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

use super::user::FighterCard;

/// Một gói bán. Giá niêm yết ở đây là nguồn sự thật duy nhất: app chỉ hiển thị lại.
#[derive(Debug, Clone, Copy, Serialize)]
pub struct Plan {
    pub id: &'static str,
    pub name: &'static str,
    pub months: u32,
    pub price_vnd: i32,
    /// Mã sản phẩm trên App Store Connect / Google Play Console (khi bật thanh toán thật).
    pub store_product_id: &'static str,
}

pub const PLANS: &[Plan] = &[
    Plan {
        id: "monthly",
        name: "Premium 1 tháng",
        months: 1,
        price_vnd: 79_000,
        store_product_id: "sparmate.premium.monthly",
    },
    Plan {
        id: "yearly",
        name: "Premium 1 năm",
        months: 12,
        price_vnd: 599_000,
        store_product_id: "sparmate.premium.yearly",
    },
];

pub fn plan(id: &str) -> Option<&'static Plan> {
    PLANS.iter().find(|p| p.id == id)
}

/// Cách thu tiền đang bật trên server.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum PaymentMode {
    /// Giả lập: bấm mua là có Premium, không trừ tiền. Chỉ dùng khi phát triển / thử nghiệm.
    Sandbox,
    /// Chưa mở bán.
    Disabled,
}

/// Gói đang có hiệu lực của một người.
#[derive(Debug, Clone, Serialize, FromRow)]
pub struct Subscription {
    pub id: Uuid,
    pub plan: String,
    pub provider: String,
    pub amount_vnd: i32,
    pub starts_at: DateTime<Utc>,
    pub expires_at: DateTime<Utc>,
    pub auto_renew: bool,
    pub created_at: DateTime<Utc>,
}

#[derive(Debug, Serialize)]
pub struct PremiumStatus {
    pub active: bool,
    /// Hết hạn Premium (gồm cả các lần gia hạn nối tiếp nhau).
    pub premium_until: Option<DateTime<Utc>>,
    /// Gói mua gần nhất còn hiệu lực.
    pub current: Option<Subscription>,
}

#[derive(Debug, Serialize)]
pub struct PremiumOverview {
    pub plans: &'static [Plan],
    pub payment_mode: PaymentMode,
    pub status: PremiumStatus,
    /// Quyền lợi tính bằng số, để app hiển thị đúng với cấu hình server.
    pub free_challenge_limit: i64,
    pub premium_challenge_limit: i64,
    pub free_undo_minutes: i64,
}

#[derive(Debug, Deserialize)]
pub struct PurchaseRequest {
    pub plan: String,
    /// sandbox | app_store | google_play
    pub provider: String,
    /// Biên lai / purchase token của cửa hàng (bỏ trống với sandbox).
    pub receipt: Option<String>,
}

#[derive(Debug, Deserialize)]
pub struct AutoRenewRequest {
    pub enabled: bool,
}

/// "Ai đã Chiến bạn". Người chưa có Premium chỉ nhận số lượng, không nhận danh sách
/// (gửi ảnh rồi làm mờ ở app thì vẫn lộ dữ liệu).
#[derive(Debug, Serialize)]
pub struct LikesResponse {
    pub count: i64,
    pub locked: bool,
    pub fighters: Vec<FighterCard>,
}
