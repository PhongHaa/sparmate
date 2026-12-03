-- Đấm Nhau - schema khởi tạo
-- PostgreSQL + PostGIS: dữ liệu quan hệ chặt (swipe -> match -> chat -> trận đấu)
-- và truy vấn "đối thủ quanh đây" bằng chỉ mục không gian GIST.

CREATE EXTENSION IF NOT EXISTS postgis;

-- ============ Võ sĩ ============
CREATE TABLE users (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email               TEXT NOT NULL UNIQUE,
    password_hash       TEXT NOT NULL,
    display_name        TEXT NOT NULL,
    bio                 TEXT NOT NULL DEFAULT '',
    birth_year          INT CHECK (birth_year BETWEEN 1900 AND 2100),
    weight_kg           REAL CHECK (weight_kg BETWEEN 30 AND 250),
    height_cm           INT CHECK (height_cm BETWEEN 100 AND 250),
    stance              TEXT CHECK (stance IN ('orthodox', 'southpaw', 'switch')),
    disciplines         TEXT[] NOT NULL DEFAULT '{}',
    skill_level         TEXT NOT NULL DEFAULT 'beginner'
                        CHECK (skill_level IN ('beginner', 'amateur', 'pro')),
    photos              TEXT[] NOT NULL DEFAULT '{}',
    elo                 INT NOT NULL DEFAULT 1200,
    wins                INT NOT NULL DEFAULT 0,
    losses              INT NOT NULL DEFAULT 0,
    draws               INT NOT NULL DEFAULT 0,
    location            GEOGRAPHY(POINT, 4326),
    max_distance_km     INT NOT NULL DEFAULT 25 CHECK (max_distance_km BETWEEN 1 AND 500),
    weight_tolerance_kg REAL NOT NULL DEFAULT 10 CHECK (weight_tolerance_kg BETWEEN 0 AND 100),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    last_active_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX users_location_gix ON users USING GIST (location);
CREATE INDEX users_elo_idx ON users (elo);

-- ============ Quẹt ============
-- fight = quẹt phải (muốn đấu), dodge = quẹt trái (né), challenge = thách đấu (super like)
CREATE TABLE swipes (
    swiper_id  UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    target_id  UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    action     TEXT NOT NULL CHECK (action IN ('fight', 'dodge', 'challenge')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (swiper_id, target_id),
    CHECK (swiper_id <> target_id)
);

-- Tra "người kia đã quẹt phải mình chưa" khi tạo kèo
CREATE INDEX swipes_target_positive_idx ON swipes (target_id, swiper_id) WHERE action <> 'dodge';
-- Đếm lượt thách đấu trong 24h
CREATE INDEX swipes_challenge_idx ON swipes (swiper_id, created_at) WHERE action = 'challenge';

-- ============ Kèo (match) ============
-- Luôn lưu user_a < user_b để một cặp chỉ có đúng một kèo
CREATE TABLE matches (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_a       UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    user_b       UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    unmatched_at TIMESTAMPTZ,
    CHECK (user_a < user_b),
    UNIQUE (user_a, user_b)
);

CREATE INDEX matches_user_b_idx ON matches (user_b);

-- ============ Tin nhắn ============
CREATE TABLE messages (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    match_id   UUID NOT NULL REFERENCES matches (id) ON DELETE CASCADE,
    sender_id  UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    body       TEXT NOT NULL CHECK (char_length(body) BETWEEN 1 AND 2000),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX messages_match_created_idx ON messages (match_id, created_at DESC);

-- ============ Trận đấu tập (bout) ============
-- a_report / b_report: kết quả do từng bên tự báo. Khớp nhau -> completed + cập nhật Elo.
CREATE TABLE bouts (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    match_id      UUID NOT NULL REFERENCES matches (id) ON DELETE CASCADE,
    proposer_id   UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    discipline    TEXT NOT NULL,
    venue         TEXT NOT NULL,
    scheduled_at  TIMESTAMPTZ NOT NULL,
    rounds        INT NOT NULL CHECK (rounds BETWEEN 1 AND 12),
    round_minutes INT NOT NULL CHECK (round_minutes BETWEEN 1 AND 10),
    status        TEXT NOT NULL DEFAULT 'proposed'
                  CHECK (status IN ('proposed', 'accepted', 'declined', 'cancelled', 'disputed', 'completed')),
    a_report      TEXT CHECK (a_report IN ('a_win', 'b_win', 'draw')),
    b_report      TEXT CHECK (b_report IN ('a_win', 'b_win', 'draw')),
    winner_id     UUID REFERENCES users (id) ON DELETE SET NULL,
    is_draw       BOOLEAN NOT NULL DEFAULT false,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX bouts_match_idx ON bouts (match_id, scheduled_at DESC);

-- ============ Báo cáo / chặn ============
CREATE TABLE reports (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    reporter_id UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    reported_id UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    reason      TEXT NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX reports_pair_idx ON reports (reporter_id, reported_id);
CREATE INDEX reports_reverse_idx ON reports (reported_id, reporter_id);
