-- Dữ liệu mẫu cho các chức năng: phòng tập, lịch sử trận, đánh giá uy tín, võ sĩ đã xác minh.
-- Chạy SAU seed.sql (chạy lại nhiều lần không tạo trùng):
--   docker compose exec -T db psql -U damnhau -d damnhau < backend/seed/seed_extras.sql
--
-- Tên và địa chỉ phòng tập là HƯ CẤU, chỉ để thử chức năng chọn phòng tập.

-- ============ Phòng tập ============
INSERT INTO gyms (name, address, city, disciplines, has_supervisor, open_hours, location)
SELECT * FROM (VALUES
  ('Lò Võ Bến Nghé', '12 Đường Số 3, Quận 1', 'TP.HCM', '{boxing,kickboxing}'::text[], true, '06:00–21:00',
   ST_SetSRID(ST_MakePoint(106.7032, 10.7755), 4326)::geography),
  ('CLB Muay Thái Kênh Nhiêu Lộc', '45 Đường Số 9, Quận 3', 'TP.HCM', '{muay_thai,kickboxing}', true, '07:00–22:00',
   ST_SetSRID(ST_MakePoint(106.6845, 10.7889), 4326)::geography),
  ('Võ Đường Thảo Điền', '8 Đường Số 12, TP. Thủ Đức', 'TP.HCM', '{mma,bjj,wrestling}', true, '06:30–21:30',
   ST_SetSRID(ST_MakePoint(106.7341, 10.8031), 4326)::geography),
  ('Nhà Thi Đấu Phú Nhuận (mẫu)', '120 Đường Số 5, Phú Nhuận', 'TP.HCM', '{boxing,taekwondo,karate,vovinam}', true, '05:30–21:00',
   ST_SetSRID(ST_MakePoint(106.6789, 10.7995), 4326)::geography),
  ('Phòng Tập Vật Gò Vấp', '33 Đường Số 18, Gò Vấp', 'TP.HCM', '{wrestling,judo,bjj}', true, '16:00–21:30',
   ST_SetSRID(ST_MakePoint(106.6662, 10.8386), 4326)::geography),
  ('CLB Karate Sông Sài Gòn', '7 Đường Số 2, Bình Thạnh', 'TP.HCM', '{karate,kickboxing}', true, '06:00–20:00',
   ST_SetSRID(ST_MakePoint(106.7125, 10.8045), 4326)::geography),
  ('Lò Boxing Phú Mỹ Hưng', '19 Đường Số 21, Quận 7', 'TP.HCM', '{boxing,mma}', true, '06:00–22:00',
   ST_SetSRID(ST_MakePoint(106.7204, 10.7297), 4326)::geography),
  ('Vovinam Tân Bình', '56 Đường Số 4, Tân Bình', 'TP.HCM', '{vovinam,taekwondo}', true, '17:00–21:00',
   ST_SetSRID(ST_MakePoint(106.6521, 10.8015), 4326)::geography),
  ('Sân Tập Tự Do Quận 10', '88 Đường Số 6, Quận 10', 'TP.HCM', '{boxing,muay_thai}', false, '08:00–20:00',
   ST_SetSRID(ST_MakePoint(106.6667, 10.7725), 4326)::geography),
  ('Võ Đường Hồ Tây', '21 Ngõ Số 5, Tây Hồ', 'Hà Nội', '{boxing,muay_thai,mma}', true, '06:00–21:30',
   ST_SetSRID(ST_MakePoint(105.8235, 21.0597), 4326)::geography),
  ('CLB Judo Hoàn Kiếm', '3 Ngõ Số 8, Hoàn Kiếm', 'Hà Nội', '{judo,wrestling,bjj}', true, '17:00–21:00',
   ST_SetSRID(ST_MakePoint(105.8521, 21.0285), 4326)::geography),
  ('Lò Võ Sông Hàn', '15 Đường Số 1, Hải Châu', 'Đà Nẵng', '{boxing,kickboxing,karate}', true, '06:00–21:00',
   ST_SetSRID(ST_MakePoint(108.2232, 16.0614), 4326)::geography)
) AS g(name, address, city, disciplines, has_supervisor, open_hours, location)
WHERE NOT EXISTS (SELECT 1 FROM gyms);

-- ============ Võ sĩ đã xác minh ============
UPDATE users SET verified_at = now() - interval '20 days'
WHERE verified_at IS NULL AND email IN (
  'tuan.tay.sat@seed.dam', 'linh.goi.lon@seed.dam', 'hung.vat@seed.dam', 'duc.karate@seed.dam',
  'ngoc.mma@seed.dam', 'vy.muaythai@seed.dam', 'minh.bjj@seed.dam', 'khang.kyokushin@seed.dam',
  'hieu.hn@seed.dam', 'tri.dn@seed.dam');

-- ============ Lịch sử trận + đánh giá ============
-- (người A, người B, môn, số ngày trước, kết quả 'a'|'b'|'d', Elo A, Elo B, sao A chấm B, sao B chấm A)
DO $$
DECLARE
  r RECORD;
  ua UUID; ub UUID; mid UUID; bid UUID; gid UUID;
BEGIN
  IF EXISTS (SELECT 1 FROM bouts b JOIN users u ON u.id = b.proposer_id WHERE u.email LIKE '%@seed.dam') THEN
    RETURN;
  END IF;

  FOR r IN SELECT * FROM (VALUES
    ('tuan.tay.sat@seed.dam', 'khoa.newbie@seed.dam', 'boxing',    40, 'a',  6,  -6, 5, 5),
    ('tuan.tay.sat@seed.dam', 'long.jab@seed.dam',    'boxing',    26, 'd',  0,   0, 4, 5),
    ('tuan.tay.sat@seed.dam', 'nhi.boxing@seed.dam',  'boxing',    12, 'b', -18, 18, 5, 4),
    ('linh.goi.lon@seed.dam', 'vy.muaythai@seed.dam', 'muay_thai', 33, 'a',  15, -15, 5, 5),
    ('linh.goi.lon@seed.dam', 'an.kick@seed.dam',     'kickboxing',18, 'a',  12, -12, 4, 5),
    ('hung.vat@seed.dam',     'minh.bjj@seed.dam',    'bjj',       21, 'a',  9,  -9, 5, 4),
    ('hung.vat@seed.dam',     'kien.mma@seed.dam',    'mma',        9, 'a',  7,  -7, 3, 5),
    ('duc.karate@seed.dam',   'dat.karate@seed.dam',  'karate',    15, 'b', -20, 20, 5, 5),
    ('ngoc.mma@seed.dam',     'kien.mma@seed.dam',    'mma',       28, 'd',  1,  -1, 5, 4),
    ('mai.vovinam@seed.dam',  'hoa.vovinam@seed.dam', 'vovinam',    6, 'a',  16, -16, 5, 5)
  ) AS t(a_email, b_email, discipline, days_ago, result, da, db, a_rates_b, b_rates_a)
  LOOP
    SELECT id INTO ua FROM users WHERE email = r.a_email;
    SELECT id INTO ub FROM users WHERE email = r.b_email;
    CONTINUE WHEN ua IS NULL OR ub IS NULL;

    INSERT INTO matches (user_a, user_b, created_at)
    VALUES (LEAST(ua, ub), GREATEST(ua, ub), now() - make_interval(days => r.days_ago + 3))
    ON CONFLICT (user_a, user_b) DO UPDATE SET user_a = EXCLUDED.user_a
    RETURNING id INTO mid;

    SELECT id INTO gid FROM gyms WHERE r.discipline = ANY (disciplines) ORDER BY name LIMIT 1;

    -- a_elo_delta / b_elo_delta tính theo user_a / user_b của kèo (UUID nhỏ hơn là A).
    INSERT INTO bouts (match_id, proposer_id, discipline, venue, gym_id, scheduled_at, rounds, round_minutes,
                       status, a_report, b_report, winner_id, is_draw, a_elo_delta, b_elo_delta)
    VALUES (
      mid, ua, r.discipline,
      COALESCE((SELECT name || ' · ' || address FROM gyms WHERE id = gid), 'Phòng tập quen'),
      gid, now() - make_interval(days => r.days_ago), 3, 3, 'completed',
      CASE r.result WHEN 'd' THEN 'draw' ELSE (CASE WHEN (r.result = 'a') = (ua < ub) THEN 'a_win' ELSE 'b_win' END) END,
      CASE r.result WHEN 'd' THEN 'draw' ELSE (CASE WHEN (r.result = 'a') = (ua < ub) THEN 'a_win' ELSE 'b_win' END) END,
      CASE r.result WHEN 'a' THEN ua WHEN 'b' THEN ub END,
      r.result = 'd',
      CASE WHEN ua < ub THEN r.da ELSE r.db END,
      CASE WHEN ua < ub THEN r.db ELSE r.da END)
    RETURNING id INTO bid;

    INSERT INTO bout_reviews (bout_id, reviewer_id, reviewee_id, sportsmanship, punctual, comment)
    VALUES (bid, ua, ub, r.a_rates_b, true, 'Đánh đẹp, biết kiểm soát lực.'),
           (bid, ub, ua, r.b_rates_a, true, 'Đúng giờ, đồ bảo hộ đầy đủ.');
  END LOOP;

  -- Một võ sĩ hay bỏ kèo, để thấy cảnh báo uy tín.
  SELECT id INTO ua FROM users WHERE email = 'binh.chill@seed.dam';
  SELECT id INTO ub FROM users WHERE email = 'son.hook@seed.dam';
  IF ua IS NOT NULL AND ub IS NOT NULL THEN
    INSERT INTO matches (user_a, user_b) VALUES (LEAST(ua, ub), GREATEST(ua, ub))
    ON CONFLICT (user_a, user_b) DO UPDATE SET user_a = EXCLUDED.user_a RETURNING id INTO mid;
    FOR i IN 1..2 LOOP
      INSERT INTO bouts (match_id, proposer_id, discipline, venue, scheduled_at, rounds, round_minutes, status)
      VALUES (mid, ub, 'boxing', 'Phòng tập quen', now() - make_interval(days => 10 * i), 3, 3, 'cancelled')
      RETURNING id INTO bid;
      INSERT INTO bout_reviews (bout_id, reviewer_id, reviewee_id, no_show)
      VALUES (bid, ub, ua, true);
    END LOOP;
  END IF;
END $$;
