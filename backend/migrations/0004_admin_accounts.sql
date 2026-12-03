-- 0004: tài khoản quản trị riêng, bắt buộc xác thực 2 lớp (TOTP), thay cho ADMIN_TOKEN dùng chung.

CREATE TABLE admins (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email             TEXT NOT NULL,
    name              TEXT NOT NULL,
    -- owner: toàn quyền, quản lý quản trị viên khác. moderator: mọi việc kiểm duyệt.
    role              TEXT NOT NULL DEFAULT 'moderator' CHECK (role IN ('owner', 'moderator')),
    -- NULL cho tới khi người được mời tự đặt mật khẩu + 2FA qua link mời.
    password_hash     TEXT,
    totp_secret       TEXT,
    -- Bước thời gian (30s) của mã TOTP dùng gần nhất: không cho dùng lại cùng một mã.
    totp_last_step    BIGINT NOT NULL DEFAULT 0,
    failed_attempts   INT NOT NULL DEFAULT 0,
    locked_until      TIMESTAMPTZ,
    invite_hash       TEXT UNIQUE,
    invite_expires_at TIMESTAMPTZ,
    disabled_at       TIMESTAMPTZ,
    created_by        UUID REFERENCES admins (id) ON DELETE SET NULL,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    last_login_at     TIMESTAMPTZ
);
CREATE UNIQUE INDEX admins_email_idx ON admins (lower(email));

-- Phiên đăng nhập: chỉ lưu SHA-256 của token. Hết hạn khi rảnh 30 phút hoặc sau 12 giờ.
CREATE TABLE admin_sessions (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    admin_id     UUID NOT NULL REFERENCES admins (id) ON DELETE CASCADE,
    token_hash   TEXT NOT NULL UNIQUE,
    ip           TEXT,
    user_agent   TEXT,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at   TIMESTAMPTZ NOT NULL,
    revoked_at   TIMESTAMPTZ
);
CREATE INDEX admin_sessions_admin_idx ON admin_sessions (admin_id);

-- Bước trung gian vài phút: đã đúng mật khẩu, chờ mã 2FA (login)
-- hoặc đang quét mã QR, chưa xác nhận (enroll: giữ secret + mật khẩu mới tới khi nhập đúng mã).
CREATE TABLE admin_challenges (
    token_hash    TEXT PRIMARY KEY,
    admin_id      UUID NOT NULL REFERENCES admins (id) ON DELETE CASCADE,
    purpose       TEXT NOT NULL CHECK (purpose IN ('login', 'enroll', 'reenroll')),
    totp_secret   TEXT,
    password_hash TEXT,
    attempts      INT NOT NULL DEFAULT 0,
    expires_at    TIMESTAMPTZ NOT NULL
);
CREATE INDEX admin_challenges_admin_idx ON admin_challenges (admin_id);

-- Mã khôi phục dùng một lần khi mất điện thoại (lưu SHA-256).
CREATE TABLE admin_recovery_codes (
    admin_id  UUID NOT NULL REFERENCES admins (id) ON DELETE CASCADE,
    code_hash TEXT NOT NULL,
    used_at   TIMESTAMPTZ,
    PRIMARY KEY (admin_id, code_hash)
);

-- Nhật ký gắn với tài khoản thật (giữ admin_name để đọc được cả khi tài khoản bị xoá).
ALTER TABLE admin_actions
    ADD COLUMN admin_id UUID REFERENCES admins (id) ON DELETE SET NULL;
