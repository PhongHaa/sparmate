//! Tài khoản quản trị: đăng nhập 2 bước (mật khẩu → mã TOTP), lời mời, mã khôi phục,
//! phiên đăng nhập và quản lý quản trị viên (chỉ owner).
//!
//! Luật bảo mật:
//! - 2FA bắt buộc: tài khoản chỉ dùng được sau khi quét mã QR và nhập đúng mã đầu tiên.
//! - Sai mật khẩu / mã 5 lần liền → tạm khoá 15 phút. Mỗi IP tối đa 30 lần thử / 15 phút.
//! - Mã TOTP chỉ dùng được một lần; mã khôi phục dùng một lần.
//! - Token phiên, token mời, challenge, mã khôi phục chỉ lưu SHA-256.
//! - Phiên hết hạn sau 12 giờ, hoặc 30 phút không thao tác.
use chrono::Utc;
use tokio::sync::OnceCell;
use uuid::Uuid;

use crate::{
    auth::{password, tokens, totp},
    error::{AppError, AppResult},
    models::admin_account::{
        AdminAccount, AdminIdentity, AdminProfile, AdminRow, AdminSession, ChallengeResponse,
        ChangePasswordRequest, CreateAdminRequest, EnrollResponse, InviteInfo, InviteLink, LoginRequest,
        SessionResponse, UpdateAdminRequest, VerifyRequest, ROLES,
    },
    repositories::{admin_account_repo as repo, admin_repo},
    state::AppState,
};

pub const SESSION_HOURS: i32 = 12;
pub const IDLE_MINUTES: i32 = 30;
pub const INVITE_HOURS: i32 = 72;
const LOGIN_CHALLENGE_SECONDS: i64 = 5 * 60;
const ENROLL_CHALLENGE_SECONDS: i64 = 15 * 60;
const MAX_CHALLENGE_ATTEMPTS: i32 = 5;
const RECOVERY_CODE_COUNT: usize = 10;
const ISSUER: &str = "SparMate Admin";

const BAD_CREDENTIALS: &str = "Email hoặc mật khẩu không đúng";
const CHALLENGE_EXPIRED: &str = "Phiên đăng nhập đã hết hạn. Đăng nhập lại từ đầu.";
const BAD_CODE: &str = "Mã xác thực không đúng";

/// IP + trình duyệt của request, ghi vào phiên đăng nhập.
#[derive(Debug, Clone, Default)]
pub struct ClientInfo {
    pub ip: Option<String>,
    pub user_agent: Option<String>,
}

impl ClientInfo {
    fn rate_key(&self) -> String {
        self.ip.clone().unwrap_or_else(|| "unknown".into())
    }
}

enum CodeKind {
    Totp,
    Recovery,
}

// ───────────── Tiện ích ─────────────

fn rate_limit(state: &AppState, client: &ClientInfo) -> AppResult<()> {
    state.admin_limiter.hit(&client.rate_key()).map_err(|wait| {
        AppError::TooManyRequests(format!("Thử quá nhiều lần. Thử lại sau {} phút.", wait.div_ceil(60)))
    })
}

fn locked_error(minutes: i64) -> AppError {
    AppError::TooManyRequests(format!(
        "Tài khoản tạm khoá do nhập sai nhiều lần. Thử lại sau {} phút.",
        minutes.max(1)
    ))
}

fn ensure_not_locked(row: &AdminRow) -> AppResult<()> {
    match row.locked_until {
        Some(until) if until > Utc::now() => Err(locked_error(((until - Utc::now()).num_seconds() + 59) / 60)),
        _ => Ok(()),
    }
}

/// Hash mẫu để thời gian trả lời như nhau dù email có tồn tại hay không.
async fn dummy_hash() -> &'static str {
    static HASH: OnceCell<String> = OnceCell::const_new();
    HASH.get_or_init(|| async { password::hash("khong-phai-mat-khau-that".into()).await.unwrap_or_default() })
        .await
}

fn validate_password(pw: &str, email: &str) -> AppResult<()> {
    let len = pw.chars().count();
    if len < 12 {
        return Err(AppError::bad_request("Mật khẩu cần ít nhất 12 ký tự"));
    }
    if len > 128 {
        return Err(AppError::bad_request("Mật khẩu tối đa 128 ký tự"));
    }
    if pw.eq_ignore_ascii_case(email) || pw.chars().all(|c| Some(c) == pw.chars().next()) {
        return Err(AppError::bad_request("Mật khẩu quá dễ đoán"));
    }
    Ok(())
}

fn clean_name(name: &str) -> AppResult<String> {
    let name = name.trim();
    if name.is_empty() || name.chars().count() > 60 {
        return Err(AppError::bad_request("Tên cần từ 1 đến 60 ký tự"));
    }
    Ok(name.to_owned())
}

fn clean_email(email: &str) -> AppResult<String> {
    let email = email.trim().to_lowercase();
    let valid = email.len() <= 254
        && !email.contains(char::is_whitespace)
        && email.split_once('@').is_some_and(|(local, domain)| !local.is_empty() && domain.contains('.'));
    if !valid {
        return Err(AppError::bad_request("Email không hợp lệ"));
    }
    Ok(email)
}

fn check_role(role: &str) -> AppResult<()> {
    if ROLES.contains(&role) {
        Ok(())
    } else {
        Err(AppError::bad_request("Vai trò phải là owner hoặc moderator"))
    }
}

fn qr_svg(data: &str) -> AppResult<String> {
    use qrcode::render::svg;
    let code = qrcode::QrCode::new(data.as_bytes()).map_err(AppError::internal)?;
    Ok(code.render::<svg::Color>().min_dimensions(200, 200).quiet_zone(true).build())
}

fn enroll_response(challenge: String, secret: &str, email: &str) -> AppResult<EnrollResponse> {
    let otpauth_url = totp::otpauth_url(secret, ISSUER, email);
    Ok(EnrollResponse {
        qr_svg: qr_svg(&otpauth_url)?,
        otpauth_url,
        // Chia nhóm 4 ký tự cho dễ gõ tay.
        secret: secret.as_bytes().chunks(4).map(|c| String::from_utf8_lossy(c).into_owned()).collect::<Vec<_>>().join(" "),
        challenge,
        expires_in: ENROLL_CHALLENGE_SECONDS,
    })
}

/// Tạo bộ mã khôi phục mới; trả về (mã gốc để hiển thị, hash để lưu).
fn new_recovery_codes() -> (Vec<String>, Vec<String>) {
    let codes: Vec<String> = (0..RECOVERY_CODE_COUNT).map(|_| tokens::recovery_code()).collect();
    let hashes = codes.iter().map(|c| tokens::sha256_hex(&tokens::normalize_recovery_code(c))).collect();
    (codes, hashes)
}

async fn audit(state: &AppState, actor: Option<(Uuid, &str)>, action: &str, target: Option<Uuid>, detail: &str) {
    let (id, name) = actor.map_or((None, "Hệ thống"), |(id, n)| (Some(id), n));
    if let Err(e) = admin_repo::log(&state.db, id, name, action, "admin", target, detail).await {
        tracing::error!(error = ?e, action, "Không ghi được nhật ký quản trị");
    }
}

/// Ghi một lần nhập sai; nếu vừa bị khoá thì ghi nhật ký và trả lỗi khoá.
async fn fail_attempt(state: &AppState, row: &AdminRow, fallback: AppError) -> AppError {
    match repo::record_failure(&state.db, row.id).await {
        Ok(Some(_)) => {
            audit(state, Some((row.id, &row.name)), "admin.lockout", Some(row.id),
                &format!("Nhập sai {} lần liền, tạm khoá {} phút", repo::MAX_FAILED, repo::LOCK_MINUTES)).await;
            locked_error(repo::LOCK_MINUTES as i64)
        }
        Ok(None) => fallback,
        Err(e) => e,
    }
}

/// Kiểm tra mã 6 số (TOTP) hoặc mã khôi phục. Đánh dấu đã dùng nếu đúng.
async fn check_code(state: &AppState, row: &AdminRow, code: &str, allow_recovery: bool) -> AppResult<Option<CodeKind>> {
    let code = code.trim();
    if code.len() == 6 && code.bytes().all(|b| b.is_ascii_digit()) {
        let Some(secret) = row.totp_secret.as_deref() else { return Ok(None) };
        let Some(step) = totp::verify(secret, code, totp::now_unix(), row.totp_last_step.max(0) as u64) else {
            return Ok(None);
        };
        // Đặt có điều kiện: hai request cùng mã chạy song song thì chỉ một cái qua.
        return Ok(repo::consume_totp_step(&state.db, row.id, step as i64).await?.then_some(CodeKind::Totp));
    }
    let normalized = tokens::normalize_recovery_code(code);
    if allow_recovery && normalized.len() == 10 {
        let hash = tokens::sha256_hex(&normalized);
        return Ok(repo::use_recovery_code(&state.db, row.id, &hash).await?.then_some(CodeKind::Recovery));
    }
    Ok(None)
}

/// Xác nhận lại bằng mã TOTP trước thao tác nhạy cảm (đổi mật khẩu, tạo mã khôi phục…).
async fn require_totp(state: &AppState, admin_id: Uuid, code: &str) -> AppResult<AdminRow> {
    let row = repo::find(&state.db, admin_id).await?.ok_or(AppError::Unauthorized)?;
    ensure_not_locked(&row)?;
    match check_code(state, &row, code, false).await? {
        Some(_) => {
            // Nhập đúng thì đếm lại từ đầu: chỉ khoá khi sai liên tiếp.
            repo::unlock(&state.db, row.id).await?;
            Ok(row)
        }
        None => Err(fail_attempt(state, &row, AppError::bad_request(BAD_CODE)).await),
    }
}

async fn require_password(state: &AppState, admin_id: Uuid, pw: &str) -> AppResult<AdminRow> {
    let row = repo::find(&state.db, admin_id).await?.ok_or(AppError::Unauthorized)?;
    ensure_not_locked(&row)?;
    let ok = match row.password_hash.clone() {
        Some(hash) => password::verify(pw.to_owned(), hash).await?,
        None => false,
    };
    if ok {
        repo::unlock(&state.db, row.id).await?;
        Ok(row)
    } else {
        Err(fail_attempt(state, &row, AppError::bad_request("Mật khẩu hiện tại không đúng")).await)
    }
}

async fn new_session(
    state: &AppState,
    admin_id: Uuid,
    client: &ClientInfo,
    recovery_codes: Option<Vec<String>>,
) -> AppResult<SessionResponse> {
    let token = tokens::random_token();
    let ua = client.user_agent.as_deref().map(|u| u.chars().take(300).collect::<String>());
    let expires_at = repo::create_session(
        &state.db,
        admin_id,
        &tokens::sha256_hex(&token),
        client.ip.as_deref(),
        ua.as_deref(),
        SESSION_HOURS,
    )
    .await?;
    Ok(SessionResponse {
        token,
        expires_at,
        admin: repo::profile(&state.db, admin_id).await?,
        recovery_codes,
    })
}

// ───────────── Đăng nhập ─────────────

/// Bước 1: email + mật khẩu → challenge chờ mã 2FA.
pub async fn login(state: &AppState, client: &ClientInfo, req: LoginRequest) -> AppResult<ChallengeResponse> {
    rate_limit(state, client)?;
    if let Err(e) = repo::purge_expired(&state.db).await {
        tracing::warn!(error = ?e, "Không dọn được phiên quản trị hết hạn");
    }
    let row = repo::find_by_email(&state.db, req.email.trim()).await?;
    let usable = row.as_ref().filter(|r| r.disabled_at.is_none() && r.password_hash.is_some() && r.totp_secret.is_some());
    let Some(row) = usable else {
        // Vẫn băm để không lộ email nào có tài khoản qua thời gian phản hồi.
        let _ = password::verify(req.password, dummy_hash().await.to_owned()).await;
        return Err(AppError::AuthFailed(BAD_CREDENTIALS.into()));
    };
    ensure_not_locked(row)?;
    let hash = row.password_hash.clone().unwrap_or_default();
    if !password::verify(req.password, hash).await? {
        return Err(fail_attempt(state, row, AppError::AuthFailed(BAD_CREDENTIALS.into())).await);
    }
    let challenge = tokens::random_token();
    repo::create_challenge(&state.db, &tokens::sha256_hex(&challenge), row.id, "login", None, None, LOGIN_CHALLENGE_SECONDS)
        .await?;
    Ok(ChallengeResponse { challenge, expires_in: LOGIN_CHALLENGE_SECONDS })
}

/// Bước 2: mã 6 số (hoặc mã khôi phục) → phiên đăng nhập.
pub async fn verify_login(state: &AppState, client: &ClientInfo, req: VerifyRequest) -> AppResult<SessionResponse> {
    rate_limit(state, client)?;
    let ch_hash = tokens::sha256_hex(&req.challenge);
    let ch = repo::take_attempt(&state.db, &ch_hash, "login")
        .await?
        .ok_or_else(|| AppError::AuthFailed(CHALLENGE_EXPIRED.into()))?;
    let row = repo::find(&state.db, ch.admin_id).await?.filter(|r| r.disabled_at.is_none());
    let Some(row) = row.filter(|_| ch.attempts <= MAX_CHALLENGE_ATTEMPTS) else {
        repo::delete_challenge(&state.db, &ch_hash).await?;
        return Err(AppError::AuthFailed(CHALLENGE_EXPIRED.into()));
    };
    if let Err(e) = ensure_not_locked(&row) {
        repo::delete_challenge(&state.db, &ch_hash).await?;
        return Err(e);
    }
    let Some(kind) = check_code(state, &row, &req.code, true).await? else {
        let err = fail_attempt(state, &row, AppError::bad_request(BAD_CODE)).await;
        if matches!(err, AppError::TooManyRequests(_)) || ch.attempts >= MAX_CHALLENGE_ATTEMPTS {
            repo::delete_challenge(&state.db, &ch_hash).await?;
        }
        return Err(err);
    };
    repo::delete_challenge(&state.db, &ch_hash).await?;
    repo::record_login(&state.db, row.id).await?;
    let session = new_session(state, row.id, client, None).await?;
    let detail = match kind {
        CodeKind::Totp => format!("Đăng nhập từ {}", client.ip.as_deref().unwrap_or("?")),
        CodeKind::Recovery => format!(
            "Đăng nhập bằng mã khôi phục từ {} (còn {} mã)",
            client.ip.as_deref().unwrap_or("?"),
            session.admin.recovery_codes_left
        ),
    };
    audit(state, Some((row.id, &row.name)), "admin.login", Some(row.id), &detail).await;
    Ok(session)
}

/// Kiểm tra Bearer token của request. `touch` = tính là có thao tác (gia hạn thời gian rảnh).
pub async fn authenticate(state: &AppState, token: &str, touch: bool) -> AppResult<AdminIdentity> {
    repo::session_identity(&state.db, &tokens::sha256_hex(token), touch, IDLE_MINUTES)
        .await?
        .ok_or(AppError::Unauthorized)
}

pub async fn logout(state: &AppState, admin: &AdminIdentity) -> AppResult<()> {
    repo::revoke_session(&state.db, admin.id, admin.session_id).await?;
    Ok(())
}

// ───────────── Lời mời & thiết lập 2FA ─────────────

async fn invite_row(state: &AppState, token: &str) -> AppResult<AdminRow> {
    repo::find_by_invite(&state.db, &tokens::sha256_hex(token.trim()))
        .await?
        .ok_or_else(|| AppError::not_found("Link mời không hợp lệ, đã dùng hoặc đã hết hạn. Nhờ chủ sở hữu gửi link mới."))
}

pub async fn invite_info(state: &AppState, client: &ClientInfo, token: &str) -> AppResult<InviteInfo> {
    rate_limit(state, client)?;
    let row = invite_row(state, token).await?;
    Ok(InviteInfo { email: row.email, name: row.name, role: row.role })
}

/// Đặt mật khẩu → nhận secret + mã QR. Chưa lưu gì cho tới khi nhập đúng mã đầu tiên.
pub async fn invite_start(state: &AppState, client: &ClientInfo, token: &str, pw: String) -> AppResult<EnrollResponse> {
    rate_limit(state, client)?;
    let row = invite_row(state, token).await?;
    validate_password(&pw, &row.email)?;
    let pw_hash = password::hash(pw).await?;
    let secret = totp::generate_secret();
    let challenge = tokens::random_token();
    repo::delete_challenges_of(&state.db, row.id).await?;
    repo::create_challenge(
        &state.db,
        &tokens::sha256_hex(&challenge),
        row.id,
        "enroll",
        Some(&secret),
        Some(&pw_hash),
        ENROLL_CHALLENGE_SECONDS,
    )
    .await?;
    enroll_response(challenge, &secret, &row.email)
}

/// Nhập mã đầu tiên từ app xác thực → kích hoạt tài khoản, trả mã khôi phục + phiên.
pub async fn invite_finish(state: &AppState, client: &ClientInfo, req: VerifyRequest) -> AppResult<SessionResponse> {
    rate_limit(state, client)?;
    let ch_hash = tokens::sha256_hex(&req.challenge);
    let ch = repo::take_attempt(&state.db, &ch_hash, "enroll")
        .await?
        .filter(|c| c.attempts <= MAX_CHALLENGE_ATTEMPTS)
        .ok_or_else(|| AppError::bad_request("Bước thiết lập đã hết hạn. Mở lại link mời để làm lại."))?;
    let (Some(secret), Some(pw_hash)) = (ch.totp_secret.as_deref(), ch.password_hash.as_deref()) else {
        return Err(AppError::internal("challenge thiếu dữ liệu"));
    };
    let Some(step) = totp::verify(secret, &req.code, totp::now_unix(), 0) else {
        return Err(AppError::bad_request(
            "Mã chưa đúng. Kiểm tra giờ trên điện thoại đã tự động, rồi nhập mã mới nhất.",
        ));
    };
    let (codes, hashes) = new_recovery_codes();
    let mut tx = state.db.begin().await?;
    if !repo::complete_invite(&mut *tx, ch.admin_id, pw_hash, secret, step as i64).await? {
        return Err(AppError::Conflict("Link mời đã hết hạn hoặc bị thu hồi".into()));
    }
    repo::delete_recovery_codes(&mut *tx, ch.admin_id).await?;
    repo::insert_recovery_codes(&mut *tx, ch.admin_id, &hashes).await?;
    repo::delete_challenges_of(&mut *tx, ch.admin_id).await?;
    repo::record_login(&mut *tx, ch.admin_id).await?;
    tx.commit().await?;

    let session = new_session(state, ch.admin_id, client, Some(codes)).await?;
    audit(state, Some((ch.admin_id, &session.admin.name)), "admin.setup", Some(ch.admin_id), "Đặt mật khẩu và bật 2FA").await;
    Ok(session)
}

// ───────────── Tài khoản của tôi ─────────────

pub async fn profile(state: &AppState, admin: &AdminIdentity) -> AppResult<AdminProfile> {
    repo::profile(&state.db, admin.id).await
}

pub async fn sessions(state: &AppState, admin: &AdminIdentity) -> AppResult<Vec<AdminSession>> {
    repo::sessions_of(&state.db, admin.id, admin.session_id).await
}

pub async fn revoke_session(state: &AppState, admin: &AdminIdentity, id: Uuid) -> AppResult<()> {
    if !repo::revoke_session(&state.db, admin.id, id).await? {
        return Err(AppError::not_found("Không tìm thấy phiên"));
    }
    Ok(())
}

pub async fn revoke_other_sessions(state: &AppState, admin: &AdminIdentity) -> AppResult<u64> {
    let n = repo::revoke_sessions(&state.db, admin.id, Some(admin.session_id)).await?;
    if n > 0 {
        audit(state, Some((admin.id, &admin.name)), "admin.sessions_revoked", Some(admin.id), &format!("Đăng xuất {n} phiên khác")).await;
    }
    Ok(n)
}

pub async fn change_password(state: &AppState, admin: &AdminIdentity, req: ChangePasswordRequest) -> AppResult<()> {
    require_password(state, admin.id, &req.current_password).await?;
    validate_password(&req.new_password, &admin.email)?;
    if req.new_password == req.current_password {
        return Err(AppError::bad_request("Mật khẩu mới phải khác mật khẩu hiện tại"));
    }
    require_totp(state, admin.id, &req.code).await?;
    let hash = password::hash(req.new_password).await?;
    repo::set_password(&state.db, admin.id, &hash).await?;
    repo::revoke_sessions(&state.db, admin.id, Some(admin.session_id)).await?;
    audit(state, Some((admin.id, &admin.name)), "admin.password", Some(admin.id), "Đổi mật khẩu, đăng xuất các phiên khác").await;
    Ok(())
}

pub async fn regenerate_recovery_codes(state: &AppState, admin: &AdminIdentity, code: &str) -> AppResult<Vec<String>> {
    require_totp(state, admin.id, code).await?;
    let (codes, hashes) = new_recovery_codes();
    let mut tx = state.db.begin().await?;
    repo::delete_recovery_codes(&mut *tx, admin.id).await?;
    repo::insert_recovery_codes(&mut *tx, admin.id, &hashes).await?;
    tx.commit().await?;
    audit(state, Some((admin.id, &admin.name)), "admin.recovery_codes", Some(admin.id), "Tạo bộ mã khôi phục mới").await;
    Ok(codes)
}

/// Đổi điện thoại: xác nhận mật khẩu → secret mới (secret cũ vẫn dùng tới khi xác nhận xong).
pub async fn reenroll_start(state: &AppState, admin: &AdminIdentity, pw: &str) -> AppResult<EnrollResponse> {
    require_password(state, admin.id, pw).await?;
    let secret = totp::generate_secret();
    let challenge = tokens::random_token();
    repo::create_challenge(
        &state.db,
        &tokens::sha256_hex(&challenge),
        admin.id,
        "reenroll",
        Some(&secret),
        None,
        ENROLL_CHALLENGE_SECONDS,
    )
    .await?;
    enroll_response(challenge, &secret, &admin.email)
}

pub async fn reenroll_finish(state: &AppState, admin: &AdminIdentity, req: VerifyRequest) -> AppResult<()> {
    let ch_hash = tokens::sha256_hex(&req.challenge);
    let ch = repo::take_attempt(&state.db, &ch_hash, "reenroll")
        .await?
        .filter(|c| c.admin_id == admin.id && c.attempts <= MAX_CHALLENGE_ATTEMPTS)
        .ok_or_else(|| AppError::bad_request("Bước thiết lập đã hết hạn. Bắt đầu lại."))?;
    let secret = ch.totp_secret.as_deref().unwrap_or_default();
    let Some(step) = totp::verify(secret, &req.code, totp::now_unix(), 0) else {
        return Err(AppError::bad_request("Mã chưa đúng. Nhập mã mới nhất trên app xác thực."));
    };
    repo::set_totp(&state.db, admin.id, secret, step as i64).await?;
    repo::delete_challenge(&state.db, &ch_hash).await?;
    repo::revoke_sessions(&state.db, admin.id, Some(admin.session_id)).await?;
    audit(state, Some((admin.id, &admin.name)), "admin.reenroll", Some(admin.id), "Chuyển 2FA sang thiết bị mới").await;
    Ok(())
}

// ───────────── Quản lý quản trị viên (owner) ─────────────

pub async fn list(state: &AppState) -> AppResult<Vec<AdminAccount>> {
    repo::list(&state.db).await
}

pub async fn create(state: &AppState, owner: &AdminIdentity, req: CreateAdminRequest) -> AppResult<InviteLink> {
    let email = clean_email(&req.email)?;
    let name = clean_name(&req.name)?;
    check_role(&req.role)?;
    let token = tokens::random_token();
    let (id, expires) =
        repo::insert(&state.db, &email, &name, &req.role, &tokens::sha256_hex(&token), INVITE_HOURS, Some(owner.id)).await?;
    audit(state, Some((owner.id, &owner.name)), "admin.create", Some(id), &format!("Mời {name} ({email}) làm {}", role_label(&req.role))).await;
    Ok(InviteLink { admin_id: id, invite_token: token, invite_expires_at: expires })
}

fn role_label(role: &str) -> &'static str {
    if role == "owner" { "chủ sở hữu" } else { "kiểm duyệt viên" }
}

async fn target(state: &AppState, id: Uuid) -> AppResult<AdminRow> {
    repo::find(&state.db, id).await?.ok_or_else(|| AppError::not_found("Không tìm thấy quản trị viên"))
}

fn not_self(owner: &AdminIdentity, id: Uuid, msg: &str) -> AppResult<()> {
    if owner.id == id {
        Err(AppError::bad_request(msg))
    } else {
        Ok(())
    }
}

pub async fn update(state: &AppState, owner: &AdminIdentity, id: Uuid, req: UpdateAdminRequest) -> AppResult<()> {
    let row = target(state, id).await?;
    let name = req.name.as_deref().map(clean_name).transpose()?;
    if let Some(role) = req.role.as_deref() {
        check_role(role)?;
        if role != row.role {
            // Luôn còn ít nhất một owner: owner không tự hạ quyền mình.
            not_self(owner, id, "Không thể tự đổi vai trò của mình")?;
        }
    }
    repo::update(&state.db, id, name.as_deref(), req.role.as_deref()).await?;
    let mut changes = Vec::new();
    if let Some(n) = name.as_deref().filter(|n| *n != row.name) {
        changes.push(format!("đổi tên {} → {n}", row.name));
    }
    if let Some(r) = req.role.as_deref().filter(|r| *r != row.role) {
        changes.push(format!("vai trò → {}", role_label(r)));
    }
    if !changes.is_empty() {
        audit(state, Some((owner.id, &owner.name)), "admin.update", Some(id), &changes.join(", ")).await;
    }
    Ok(())
}

pub async fn set_disabled(state: &AppState, owner: &AdminIdentity, id: Uuid, disabled: bool) -> AppResult<()> {
    not_self(owner, id, "Không thể tự vô hiệu hoá tài khoản của mình")?;
    let row = target(state, id).await?;
    if !repo::set_disabled(&state.db, id, disabled).await? {
        return Err(AppError::Conflict(if disabled { "Tài khoản đã bị vô hiệu hoá" } else { "Tài khoản đang hoạt động" }.into()));
    }
    if disabled {
        repo::revoke_sessions(&state.db, id, None).await?;
        repo::delete_challenges_of(&state.db, id).await?;
    }
    let action = if disabled { "admin.disable" } else { "admin.enable" };
    audit(state, Some((owner.id, &owner.name)), action, Some(id), &row.name).await;
    Ok(())
}

pub async fn unlock(state: &AppState, owner: &AdminIdentity, id: Uuid) -> AppResult<()> {
    let row = target(state, id).await?;
    repo::unlock(&state.db, id).await?;
    audit(state, Some((owner.id, &owner.name)), "admin.unlock", Some(id), &row.name).await;
    Ok(())
}

/// Mất điện thoại + hết mã khôi phục: xoá mật khẩu & 2FA, gửi link mời mới.
pub async fn reset(state: &AppState, owner: &AdminIdentity, id: Uuid) -> AppResult<InviteLink> {
    not_self(owner, id, "Tự đổi thiết bị xác thực ở trang Tài khoản")?;
    let row = target(state, id).await?;
    let (token, expires) = reset_tx(state, id, false).await?;
    audit(state, Some((owner.id, &owner.name)), "admin.reset", Some(id), &format!("Đặt lại mật khẩu + 2FA của {}", row.name)).await;
    Ok(InviteLink { admin_id: id, invite_token: token, invite_expires_at: expires })
}

async fn reset_tx(state: &AppState, id: Uuid, make_owner: bool) -> AppResult<(String, chrono::DateTime<Utc>)> {
    let token = tokens::random_token();
    let mut tx = state.db.begin().await?;
    let expires = repo::reset_with_invite(&mut *tx, id, &tokens::sha256_hex(&token), INVITE_HOURS, make_owner).await?;
    repo::delete_recovery_codes(&mut *tx, id).await?;
    repo::revoke_sessions(&mut *tx, id, None).await?;
    repo::delete_challenges_of(&mut *tx, id).await?;
    tx.commit().await?;
    Ok((token, expires))
}

/// Dòng lệnh `dam-nhau-api admin-invite <email> [tên]`: tạo owner đầu tiên,
/// hoặc cứu một tài khoản khi mọi owner đều mất 2FA. Người chạy được lệnh này đã có quyền máy chủ.
pub async fn cli_invite_owner(state: &AppState, email: &str, name: Option<&str>) -> AppResult<InviteLink> {
    let email = clean_email(email)?;
    let link = match repo::find_by_email(&state.db, &email).await? {
        Some(row) => {
            if let Some(n) = name {
                repo::update(&state.db, row.id, Some(&clean_name(n)?), None).await?;
            }
            let (token, expires) = reset_tx(state, row.id, true).await?;
            audit(state, None, "admin.reset", Some(row.id), "Cấp lại quyền chủ sở hữu từ dòng lệnh máy chủ").await;
            InviteLink { admin_id: row.id, invite_token: token, invite_expires_at: expires }
        }
        None => {
            let name = clean_name(name.unwrap_or("Chủ sở hữu"))?;
            let token = tokens::random_token();
            let (id, expires) =
                repo::insert(&state.db, &email, &name, "owner", &tokens::sha256_hex(&token), INVITE_HOURS, None).await?;
            audit(state, None, "admin.create", Some(id), &format!("Tạo chủ sở hữu {name} ({email}) từ dòng lệnh máy chủ")).await;
            InviteLink { admin_id: id, invite_token: token, invite_expires_at: expires }
        }
    };
    Ok(link)
}

pub async fn has_any_admin(state: &AppState) -> AppResult<bool> {
    Ok(repo::count_all(&state.db).await? > 0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn validates_inputs() {
        assert!(validate_password("ngắn", "a@b.vn").is_err());
        assert!(validate_password("aaaaaaaaaaaaaa", "a@b.vn").is_err());
        assert!(validate_password("Đấm-nhau-2026!", "a@b.vn").is_ok());
        assert_eq!(clean_email("  Mod@DamNhau.VN ").unwrap(), "mod@damnhau.vn");
        assert!(clean_email("khong-co-a-cong").is_err());
        assert!(clean_email("a b@c.vn").is_err());
        assert!(clean_email("a@localhost").is_err());
        assert!(check_role("owner").is_ok() && check_role("root").is_err());
    }

    #[test]
    fn renders_qr() {
        let svg = qr_svg("otpauth://totp/x?secret=ABC").unwrap();
        assert!(svg.starts_with("<?xml") || svg.starts_with("<svg"));
    }
}
