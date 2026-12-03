//! Gói Premium: bán gói, gia hạn nối tiếp, quyền lợi.
//!
//! Thanh toán hiện chỉ có chế độ `sandbox` (giả lập, không trừ tiền), bật bằng `PAYMENT_MODE=sandbox`.
//! Khi có tài khoản App Store Connect / Google Play Console: thêm bước xác thực biên lai với
//! máy chủ của cửa hàng trong `verify_receipt`, phần ghi nhận gói phía sau giữ nguyên.

use chrono::{DateTime, Months, Utc};
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::premium::{self, LikesResponse, PaymentMode, PremiumOverview, PremiumStatus, PurchaseRequest},
    repositories::{premium_repo, user_repo},
    state::AppState,
};

/// Người thường chỉ hoàn tác được lượt quẹt trong khoảng này; Premium không giới hạn.
pub const FREE_UNDO_MINUTES: i64 = 10;
const LIKES_PAGE: i64 = 100;

pub async fn is_premium(state: &AppState, me: Uuid) -> AppResult<bool> {
    premium_repo::is_premium(&state.db, me).await
}

/// Hạn mức thách đấu mỗi 24 giờ theo gói của người dùng.
pub fn challenge_limit(state: &AppState, premium: bool) -> i64 {
    if premium {
        state.config.premium_challenge_limit
    } else {
        state.config.daily_challenge_limit
    }
}

pub async fn status(state: &AppState, me: Uuid) -> AppResult<PremiumStatus> {
    let until = premium_repo::premium_until(&state.db, me).await?;
    Ok(PremiumStatus {
        active: until.is_some_and(|t| t > Utc::now()),
        premium_until: until,
        current: premium_repo::current(&state.db, me).await?,
    })
}

pub async fn overview(state: &AppState, me: Uuid) -> AppResult<PremiumOverview> {
    Ok(PremiumOverview {
        plans: premium::PLANS,
        payment_mode: state.config.payment_mode,
        status: status(state, me).await?,
        free_challenge_limit: state.config.daily_challenge_limit,
        premium_challenge_limit: state.config.premium_challenge_limit,
        free_undo_minutes: FREE_UNDO_MINUTES,
    })
}

/// Mã giao dịch đã được xác thực với nhà cung cấp thanh toán.
fn verify_receipt(state: &AppState, req: &PurchaseRequest) -> AppResult<String> {
    match (req.provider.as_str(), state.config.payment_mode) {
        ("sandbox", PaymentMode::Sandbox) => Ok(format!("sandbox-{}", Uuid::new_v4())),
        ("sandbox", PaymentMode::Disabled) => Err(AppError::Conflict("Chưa mở bán gói Premium".into())),
        ("app_store" | "google_play", _) => {
            if req.receipt.as_deref().is_none_or(str::is_empty) {
                return Err(AppError::bad_request("Thiếu biên lai thanh toán"));
            }
            // TODO khi có tài khoản cửa hàng: gọi App Store Server API / Google Play Developer API
            // để xác thực biên lai, trả về mã giao dịch gốc (originalTransactionId / orderId).
            Err(AppError::Conflict("Thanh toán qua cửa hàng ứng dụng chưa được bật trên máy chủ".into()))
        }
        _ => Err(AppError::bad_request("Phương thức thanh toán không hợp lệ")),
    }
}

/// Mua / gia hạn: gói mới nối tiếp sau hạn hiện tại (mua thêm khi còn hạn không bị mất ngày).
pub async fn purchase(state: &AppState, me: Uuid, req: PurchaseRequest) -> AppResult<PremiumStatus> {
    let plan = premium::plan(&req.plan).ok_or_else(|| AppError::bad_request("Gói không tồn tại"))?;
    let provider_ref = verify_receipt(state, &req)?;

    let mut tx = state.db.begin().await?;
    let current_until = premium_repo::lock_premium_until(&mut *tx, me).await?;
    let now = Utc::now();
    let starts_at: DateTime<Utc> = current_until.filter(|t| *t > now).unwrap_or(now);
    let expires_at = starts_at
        .checked_add_months(Months::new(plan.months))
        .ok_or_else(|| AppError::internal("Không tính được hạn gói"))?;

    premium_repo::insert(
        &mut *tx,
        me,
        plan.id,
        &req.provider,
        &provider_ref,
        plan.price_vnd,
        starts_at,
        expires_at,
    )
    .await
    .map_err(|e| match e {
        AppError::Database(sqlx::Error::Database(db)) if db.is_unique_violation() => {
            AppError::Conflict("Giao dịch này đã được ghi nhận".into())
        }
        other => other,
    })?;
    premium_repo::set_premium_until(&mut *tx, me, expires_at).await?;
    tx.commit().await?;

    tracing::info!(user_id = %me, plan = plan.id, provider = %req.provider, %expires_at, "Đã mua Premium");
    status(state, me).await
}

pub async fn set_auto_renew(state: &AppState, me: Uuid, enabled: bool) -> AppResult<PremiumStatus> {
    if premium_repo::set_auto_renew(&state.db, me, enabled).await? == 0 {
        return Err(AppError::not_found("Bạn chưa có gói Premium nào đang hiệu lực"));
    }
    status(state, me).await
}

/// "Ai đã Chiến bạn": Premium thấy danh sách, người thường chỉ thấy số lượng.
pub async fn likes(state: &AppState, me: Uuid) -> AppResult<LikesResponse> {
    let count = user_repo::likes_count(&state.db, me).await?;
    if !is_premium(state, me).await? {
        return Ok(LikesResponse { count, locked: true, fighters: vec![] });
    }
    let fighters = user_repo::likes(&state.db, me, LIKES_PAGE).await?;
    Ok(LikesResponse { count, locked: false, fighters })
}
