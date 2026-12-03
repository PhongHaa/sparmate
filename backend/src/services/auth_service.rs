use chrono::{Duration, Utc};
use uuid::Uuid;

use crate::{
    auth::{jwt, password, tokens},
    error::{AppError, AppResult},
    models::{
        auth::{AuthResponse, LoginRequest, RegisterRequest, ResetPasswordRequest, TokenPair},
        user::validate_display_name,
    },
    repositories::{token_repo, user_repo},
    state::AppState,
};

/// Mã đặt lại mật khẩu: sống 15 phút, sai 5 lần thì phải xin mã mới, tối đa 3 mã mỗi giờ.
const RESET_CODE_TTL_MINUTES: i64 = 15;
const RESET_MAX_ATTEMPTS: i32 = 5;
const RESET_MAX_PER_HOUR: i64 = 3;

pub async fn register(state: &AppState, req: RegisterRequest) -> AppResult<AuthResponse> {
    let email = normalize_email(&req.email)?;
    let display_name = req.display_name.trim().to_string();
    validate_display_name(&display_name)?;
    validate_password(&req.password)?;

    let hash = password::hash(req.password).await?;
    let user = user_repo::create(&state.db, &email, &hash, &display_name).await?;
    let pair = issue_pair(state, user.id).await?;
    Ok(AuthResponse { token: pair.token, refresh_token: pair.refresh_token, user })
}

pub async fn login(state: &AppState, req: LoginRequest) -> AppResult<AuthResponse> {
    let email = normalize_email(&req.email)?;
    let invalid = || AppError::BadRequest("Email hoặc mật khẩu không đúng".into());

    let (user_id, hash) = user_repo::find_credentials(&state.db, &email)
        .await?
        .ok_or_else(invalid)?;
    if !password::verify(req.password, hash).await? {
        return Err(invalid());
    }
    ensure_not_banned(state, user_id).await?;
    signed_in(state, user_id).await
}

/// Đổi refresh token lấy cặp token mới (xoay vòng: token cũ hết hiệu lực ngay).
///
/// Nếu một token đã thu hồi bị dùng lại, coi như bị lộ: thu hồi mọi phiên của người đó.
pub async fn refresh(state: &AppState, refresh_token: &str) -> AppResult<TokenPair> {
    let hash = tokens::sha256_hex(refresh_token.trim());
    let mut tx = state.db.begin().await?;
    let row = token_repo::find_refresh_for_update(&mut *tx, &hash)
        .await?
        .ok_or(AppError::Unauthorized)?;

    if row.revoked_at.is_some() {
        token_repo::revoke_all(&mut *tx, row.user_id).await?;
        tx.commit().await?;
        tracing::warn!(user_id = %row.user_id, "Refresh token bị dùng lại, đã thu hồi mọi phiên");
        return Err(AppError::Unauthorized);
    }
    if row.expires_at <= Utc::now() {
        return Err(AppError::Unauthorized);
    }

    if !user_repo::is_active(&mut *tx, row.user_id).await? {
        return Err(AppError::Unauthorized);
    }
    token_repo::revoke(&mut *tx, row.id).await?;
    let pair = issue_pair_in(&mut tx, state, row.user_id).await?;
    tx.commit().await?;
    Ok(pair)
}

pub async fn logout(state: &AppState, refresh_token: &str) -> AppResult<()> {
    token_repo::revoke_by_hash(&state.db, &tokens::sha256_hex(refresh_token.trim())).await
}

/// Gửi mã 6 số qua email. Luôn trả về thành công để không lộ email nào đã đăng ký.
///
/// Chưa nối dịch vụ email: mã được ghi vào log server (target `mailer`).
pub async fn forgot_password(state: &AppState, email: &str) -> AppResult<()> {
    let Ok(email) = normalize_email(email) else { return Ok(()) };
    let Some(user_id) = user_repo::find_id_by_email(&state.db, &email).await? else {
        return Ok(());
    };
    let recent = token_repo::count_resets_since(&state.db, user_id, Utc::now() - Duration::hours(1)).await?;
    if recent >= RESET_MAX_PER_HOUR {
        return Err(AppError::TooManyRequests(
            "Bạn đã xin quá nhiều mã. Thử lại sau ít phút nhé".into(),
        ));
    }

    let code = tokens::six_digit_code();
    let expires = Utc::now() + Duration::minutes(RESET_CODE_TTL_MINUTES);
    token_repo::insert_reset(&state.db, user_id, &reset_hash(user_id, &code), expires).await?;
    tracing::info!(
        target: "mailer",
        to = %email,
        "[DEV] Mã đặt lại mật khẩu SparMate: {code} (hết hạn sau {RESET_CODE_TTL_MINUTES} phút)"
    );
    Ok(())
}

/// Kiểm tra mã, đặt mật khẩu mới, đăng xuất mọi thiết bị khác rồi đăng nhập luôn.
pub async fn reset_password(state: &AppState, req: ResetPasswordRequest) -> AppResult<AuthResponse> {
    let invalid = || AppError::BadRequest("Mã không đúng hoặc đã hết hạn".into());
    let email = normalize_email(&req.email)?;
    validate_password(&req.new_password)?;
    let user_id = user_repo::find_id_by_email(&state.db, &email).await?.ok_or_else(invalid)?;

    let mut tx = state.db.begin().await?;
    let reset = token_repo::active_reset_for_update(&mut *tx, user_id)
        .await?
        .ok_or_else(invalid)?;
    if reset.attempts >= RESET_MAX_ATTEMPTS {
        return Err(AppError::BadRequest("Nhập sai quá nhiều lần. Hãy xin mã mới".into()));
    }
    if reset.code_hash != reset_hash(user_id, req.code.trim()) {
        token_repo::bump_attempts(&mut *tx, reset.id).await?;
        tx.commit().await?;
        return Err(invalid());
    }

    let hash = password::hash(req.new_password).await?;
    user_repo::set_password(&mut *tx, user_id, &hash).await?;
    token_repo::mark_reset_used(&mut *tx, reset.id).await?;
    token_repo::revoke_all(&mut *tx, user_id).await?;
    tx.commit().await?;

    ensure_not_banned(state, user_id).await?;
    signed_in(state, user_id).await
}

async fn ensure_not_banned(state: &AppState, user_id: Uuid) -> AppResult<()> {
    match user_repo::ban_reason(&state.db, user_id).await? {
        None => Ok(()),
        Some(reason) if reason.trim().is_empty() => {
            Err(AppError::BannedAccount("vi phạm quy định cộng đồng".into()))
        }
        Some(reason) => Err(AppError::BannedAccount(reason)),
    }
}

/// Xác nhận mật khẩu hiện tại (trước thao tác nguy hiểm như xoá tài khoản).
pub async fn verify_password(state: &AppState, user_id: Uuid, pw: String) -> AppResult<()> {
    let hash = user_repo::password_hash(&state.db, user_id)
        .await?
        .ok_or(AppError::Unauthorized)?;
    if !password::verify(pw, hash).await? {
        return Err(AppError::bad_request("Mật khẩu không đúng"));
    }
    Ok(())
}

async fn signed_in(state: &AppState, user_id: Uuid) -> AppResult<AuthResponse> {
    let user = user_repo::get_profile(&state.db, user_id)
        .await?
        .ok_or(AppError::Unauthorized)?;
    let pair = issue_pair(state, user_id).await?;
    Ok(AuthResponse { token: pair.token, refresh_token: pair.refresh_token, user })
}

async fn issue_pair(state: &AppState, user_id: Uuid) -> AppResult<TokenPair> {
    let mut tx = state.db.begin().await?;
    let pair = issue_pair_in(&mut tx, state, user_id).await?;
    tx.commit().await?;
    Ok(pair)
}

async fn issue_pair_in(
    tx: &mut sqlx::Transaction<'_, sqlx::Postgres>,
    state: &AppState,
    user_id: Uuid,
) -> AppResult<TokenPair> {
    let token = jwt::issue(user_id, &state.config.jwt_secret, state.config.access_ttl_minutes)?;
    let refresh_token = tokens::random_token();
    let expires = Utc::now() + Duration::days(state.config.refresh_ttl_days);
    token_repo::insert_refresh(&mut **tx, user_id, &tokens::sha256_hex(&refresh_token), expires).await?;
    Ok(TokenPair { token, refresh_token })
}

/// Gắn user id vào mã trước khi băm để hai người trùng mã không trùng hash.
fn reset_hash(user_id: Uuid, code: &str) -> String {
    tokens::sha256_hex(&format!("{user_id}:{code}"))
}

fn validate_password(pw: &str) -> AppResult<()> {
    let len = pw.chars().count();
    if len < 8 {
        return Err(AppError::bad_request("Mật khẩu phải có ít nhất 8 ký tự"));
    }
    if len > 128 {
        return Err(AppError::bad_request("Mật khẩu tối đa 128 ký tự"));
    }
    Ok(())
}

fn normalize_email(raw: &str) -> AppResult<String> {
    let email = raw.trim().to_lowercase();
    let valid = email.len() <= 254
        && email
            .split_once('@')
            .is_some_and(|(local, domain)| !local.is_empty() && domain.contains('.'));
    if !valid {
        return Err(AppError::bad_request("Email không hợp lệ"));
    }
    Ok(email)
}
