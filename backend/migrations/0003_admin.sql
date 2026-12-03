-- 0003: trang quản trị — khoá tài khoản, xử lý báo cáo, nhật ký thao tác.

-- Khoá tài khoản: không đăng nhập được, biến khỏi Đấu trường / bảng xếp hạng / danh sách kèo.
ALTER TABLE users
    ADD COLUMN banned_at  TIMESTAMPTZ,
    ADD COLUMN ban_reason TEXT;

-- Báo cáo: open -> dismissed (bỏ qua) | actioned (đã xử lý, thường là khoá tài khoản).
ALTER TABLE reports
    ADD COLUMN status          TEXT NOT NULL DEFAULT 'open'
                               CHECK (status IN ('open', 'dismissed', 'actioned')),
    ADD COLUMN resolved_at     TIMESTAMPTZ,
    ADD COLUMN resolution_note TEXT;
CREATE INDEX reports_open_idx ON reports (created_at) WHERE status = 'open';

-- Nhật ký: ai làm gì, lúc nào. `admin_name` do người duyệt tự khai khi đăng nhập trang quản trị.
CREATE TABLE admin_actions (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    admin_name  TEXT NOT NULL,
    action      TEXT NOT NULL,
    target_type TEXT NOT NULL,
    target_id   UUID,
    detail      TEXT NOT NULL DEFAULT '',
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX admin_actions_created_idx ON admin_actions (created_at DESC);
