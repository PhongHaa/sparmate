-- 0002: chặn, phiên đăng nhập dài hạn, quên mật khẩu, thông báo, bộ lọc,
-- uy tín sau trận, phòng tập, lịch sử Elo, xác minh danh tính.

-- ============ Bộ lọc ghép đối thủ + xác minh ============
-- Mảng rỗng / NULL = không lọc theo tiêu chí đó.
ALTER TABLE users
    ADD COLUMN pref_disciplines  TEXT[] NOT NULL DEFAULT '{}',
    ADD COLUMN pref_skill_levels TEXT[] NOT NULL DEFAULT '{}',
    ADD COLUMN pref_age_min      INT CHECK (pref_age_min BETWEEN 18 AND 80),
    ADD COLUMN pref_age_max      INT CHECK (pref_age_max BETWEEN 18 AND 80),
    ADD COLUMN verified_at       TIMESTAMPTZ;

-- ============ Chặn ============
-- Tách khỏi `reports`: chặn không cần lý do và gỡ được. Báo cáo luôn kèm chặn.
CREATE TABLE blocks (
    blocker_id UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    blocked_id UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (blocker_id, blocked_id),
    CHECK (blocker_id <> blocked_id)
);
CREATE INDEX blocks_reverse_idx ON blocks (blocked_id, blocker_id);

-- Báo cáo cũ trước đây đã ẩn hai bên khỏi nhau: chuyển thành chặn để giữ nguyên hành vi.
INSERT INTO blocks (blocker_id, blocked_id, created_at)
SELECT reporter_id, reported_id, min(created_at)
FROM reports
WHERE reporter_id <> reported_id
GROUP BY reporter_id, reported_id
ON CONFLICT DO NOTHING;

-- ============ Phiên đăng nhập ============
-- Access token (JWT) sống ngắn; refresh token xoay vòng, chỉ lưu SHA-256.
CREATE TABLE refresh_tokens (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    token_hash  TEXT NOT NULL UNIQUE,
    expires_at  TIMESTAMPTZ NOT NULL,
    revoked_at  TIMESTAMPTZ,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX refresh_tokens_user_idx ON refresh_tokens (user_id) WHERE revoked_at IS NULL;

-- ============ Quên mật khẩu ============
CREATE TABLE password_resets (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id    UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    code_hash  TEXT NOT NULL,
    attempts   INT NOT NULL DEFAULT 0,
    expires_at TIMESTAMPTZ NOT NULL,
    used_at    TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX password_resets_user_idx ON password_resets (user_id, created_at DESC);

-- ============ Thông báo ============
-- Thiết bị nhận push (APNs / FCM token).
CREATE TABLE devices (
    token      TEXT PRIMARY KEY,
    user_id    UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    platform   TEXT NOT NULL CHECK (platform IN ('ios', 'android', 'web', 'macos')),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX devices_user_idx ON devices (user_id);

-- Hộp thông báo trong app.
CREATE TABLE notifications (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id    UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    kind       TEXT NOT NULL,
    title      TEXT NOT NULL,
    body       TEXT NOT NULL,
    match_id   UUID REFERENCES matches (id) ON DELETE CASCADE,
    bout_id    UUID REFERENCES bouts (id) ON DELETE CASCADE,
    actor_id   UUID REFERENCES users (id) ON DELETE CASCADE,
    read_at    TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX notifications_user_idx ON notifications (user_id, created_at DESC);
CREATE INDEX notifications_unread_idx ON notifications (user_id) WHERE read_at IS NULL;

-- ============ Phòng tập ============
CREATE TABLE gyms (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name           TEXT NOT NULL,
    address        TEXT NOT NULL,
    city           TEXT NOT NULL,
    disciplines    TEXT[] NOT NULL DEFAULT '{}',
    has_supervisor BOOLEAN NOT NULL DEFAULT true,
    open_hours     TEXT NOT NULL DEFAULT '',
    location       GEOGRAPHY(POINT, 4326) NOT NULL,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX gyms_location_gix ON gyms USING GIST (location);

-- ============ Trận: phòng tập, nhắc lịch, biến động Elo ============
ALTER TABLE bouts
    ADD COLUMN gym_id      UUID REFERENCES gyms (id) ON DELETE SET NULL,
    ADD COLUMN reminded_at TIMESTAMPTZ,
    ADD COLUMN a_elo_delta INT,
    ADD COLUMN b_elo_delta INT;
CREATE INDEX bouts_reminder_idx ON bouts (scheduled_at)
    WHERE status = 'accepted' AND reminded_at IS NULL;

-- ============ Uy tín sau trận ============
-- Mỗi bên đánh giá bên kia một lần mỗi trận. `no_show` = đối thủ bỏ kèo không đến.
CREATE TABLE bout_reviews (
    bout_id       UUID NOT NULL REFERENCES bouts (id) ON DELETE CASCADE,
    reviewer_id   UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    reviewee_id   UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    no_show       BOOLEAN NOT NULL DEFAULT false,
    sportsmanship INT CHECK (sportsmanship BETWEEN 1 AND 5),
    punctual      BOOLEAN,
    comment       TEXT NOT NULL DEFAULT '' CHECK (char_length(comment) <= 500),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (bout_id, reviewer_id),
    CHECK (reviewer_id <> reviewee_id),
    CHECK (no_show OR sportsmanship IS NOT NULL)
);
CREATE INDEX bout_reviews_reviewee_idx ON bout_reviews (reviewee_id);

-- ============ Xác minh danh tính ============
-- Ảnh selfie lưu ở thư mục riêng, không phục vụ công khai.
CREATE TABLE verifications (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    selfie_path TEXT NOT NULL,
    pose        TEXT NOT NULL,
    status      TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
    note        TEXT,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    reviewed_at TIMESTAMPTZ
);
CREATE INDEX verifications_user_idx ON verifications (user_id, created_at DESC);
CREATE UNIQUE INDEX verifications_one_pending_idx ON verifications (user_id) WHERE status = 'pending';
