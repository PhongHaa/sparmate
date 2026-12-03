-- Gói SparMate Premium.
-- Mỗi lần mua / gia hạn là một dòng `subscriptions`; quyền lợi đọc nhanh từ `users.premium_until`
-- (thẻ võ sĩ, bảng xếp hạng, hạn mức thách đấu đều cần biết ai đang là Premium).

ALTER TABLE users ADD COLUMN premium_until TIMESTAMPTZ;

CREATE TABLE subscriptions (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id      UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    plan         TEXT NOT NULL CHECK (plan IN ('monthly', 'yearly')),
    -- sandbox: thanh toán giả lập để phát triển; app_store / google_play: xác thực biên lai của cửa hàng.
    provider     TEXT NOT NULL CHECK (provider IN ('sandbox', 'app_store', 'google_play')),
    -- Mã giao dịch phía cửa hàng: chống ghi nhận một biên lai hai lần.
    provider_ref TEXT NOT NULL,
    amount_vnd   INTEGER NOT NULL CHECK (amount_vnd >= 0),
    starts_at    TIMESTAMPTZ NOT NULL,
    expires_at   TIMESTAMPTZ NOT NULL CHECK (expires_at > starts_at),
    auto_renew   BOOLEAN NOT NULL DEFAULT TRUE,
    refunded_at  TIMESTAMPTZ,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (provider, provider_ref)
);
CREATE INDEX subscriptions_user_idx ON subscriptions (user_id, expires_at DESC);

