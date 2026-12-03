//! Tầng truy cập dữ liệu: chỉ chứa SQL, không chứa luật nghiệp vụ.
//! Mọi hàm nhận `PgExecutor` để dùng được cả với pool lẫn transaction.
pub mod admin_account_repo;
pub mod admin_repo;
pub mod block_repo;
pub mod bout_repo;
pub mod gym_repo;
pub mod match_repo;
pub mod message_repo;
pub mod notification_repo;
pub mod premium_repo;
pub mod report_repo;
pub mod review_repo;
pub mod swipe_repo;
pub mod token_repo;
pub mod user_repo;
pub mod verification_repo;
