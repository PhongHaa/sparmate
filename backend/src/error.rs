use axum::{
    http::StatusCode,
    response::{IntoResponse, Response},
    Json,
};
use serde_json::json;

#[derive(Debug, thiserror::Error)]
pub enum AppError {
    #[error("{0}")]
    BadRequest(String),
    #[error("Chưa đăng nhập hoặc phiên đã hết hạn")]
    Unauthorized,
    /// Sai thông tin đăng nhập (401 kèm lời nhắn riêng).
    #[error("{0}")]
    AuthFailed(String),
    #[error("Bạn không có quyền thực hiện thao tác này")]
    Forbidden,
    #[error("{0}")]
    NotFound(String),
    #[error("{0}")]
    Conflict(String),
    #[error("{0}")]
    TooManyRequests(String),
    /// Tính năng của gói Premium (402, kèm `code: premium_required` để app mở trang mua gói).
    #[error("{0}")]
    PremiumRequired(String),
    #[error("Tài khoản đã bị khoá: {0}")]
    BannedAccount(String),
    #[error("Lỗi cơ sở dữ liệu")]
    Database(#[from] sqlx::Error),
    #[error("Lỗi máy chủ")]
    Internal(String),
}

pub type AppResult<T> = Result<T, AppError>;

impl AppError {
    pub fn bad_request(msg: impl Into<String>) -> Self {
        Self::BadRequest(msg.into())
    }

    pub fn not_found(msg: impl Into<String>) -> Self {
        Self::NotFound(msg.into())
    }

    pub fn internal(err: impl std::fmt::Display) -> Self {
        Self::Internal(err.to_string())
    }
}

impl IntoResponse for AppError {
    fn into_response(self) -> Response {
        let status = match &self {
            AppError::BadRequest(_) => StatusCode::BAD_REQUEST,
            AppError::Unauthorized | AppError::AuthFailed(_) => StatusCode::UNAUTHORIZED,
            AppError::Forbidden | AppError::BannedAccount(_) => StatusCode::FORBIDDEN,
            AppError::NotFound(_) => StatusCode::NOT_FOUND,
            AppError::Conflict(_) => StatusCode::CONFLICT,
            AppError::TooManyRequests(_) => StatusCode::TOO_MANY_REQUESTS,
            AppError::PremiumRequired(_) => StatusCode::PAYMENT_REQUIRED,
            AppError::Database(_) | AppError::Internal(_) => StatusCode::INTERNAL_SERVER_ERROR,
        };

        if status.is_server_error() {
            tracing::error!(error = ?self, "Lỗi xử lý request");
        }

        let body = match &self {
            AppError::PremiumRequired(_) => json!({ "error": self.to_string(), "code": "premium_required" }),
            _ => json!({ "error": self.to_string() }),
        };
        (status, Json(body)).into_response()
    }
}
