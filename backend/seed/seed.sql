-- Dữ liệu mẫu cho môi trường dev. Chạy SAU khi server đã migrate:
--   docker compose exec -T db psql -U damnhau -d damnhau < backend/seed/seed.sql
-- Tài khoản seed không đăng nhập được (password_hash không hợp lệ), chỉ để làm đối thủ.

INSERT INTO users (email, password_hash, display_name, bio, birth_year, weight_kg, height_cm,
                   stance, disciplines, skill_level, elo, wins, losses, draws, location)
VALUES
  ('tuan.tay.sat@seed.dam', 'seed', 'Tuấn Tay Sắt', 'Boxing 5 năm, thích đấu tập nhẹ nhàng sáng Chủ nhật. Có găng 16oz dư.',
   1995, 68, 172, 'orthodox', '{boxing}', 'amateur', 1260, 12, 5, 1,
   ST_SetSRID(ST_MakePoint(106.7009, 10.7769), 4326)::geography),
  ('linh.goi.lon@seed.dam', 'seed', 'Linh Gối Lốc', 'Muay Thái, clinch là nhà. Tìm bạn tập 3 hiệp x 3 phút.',
   1998, 57, 163, 'southpaw', '{muay_thai,kickboxing}', 'amateur', 1310, 9, 2, 0,
   ST_SetSRID(ST_MakePoint(106.6602, 10.7626), 4326)::geography),
  ('hung.vat@seed.dam', 'seed', 'Hùng "Vật Ngửa"', 'Đô vật + BJJ. Đứng thì thua, nằm thì thắng.',
   1992, 82, 178, 'orthodox', '{wrestling,bjj,mma}', 'pro', 1480, 25, 6, 2,
   ST_SetSRID(ST_MakePoint(106.7218, 10.8012), 4326)::geography),
  ('mai.vovinam@seed.dam', 'seed', 'Mai Vovinam', 'Đòn chân kẹp cổ là đặc sản. Võ Việt muôn năm!',
   2000, 52, 158, 'switch', '{vovinam,taekwondo}', 'amateur', 1220, 6, 4, 1,
   ST_SetSRID(ST_MakePoint(106.6297, 10.8231), 4326)::geography),
  ('khoa.newbie@seed.dam', 'seed', 'Khoa Mới Tập', 'Mới tập boxing 3 tháng, cần người đấu nhẹ để học hỏi. Không đấm mặt nha 🙏',
   2002, 65, 170, 'orthodox', '{boxing}', 'beginner', 1150, 1, 3, 0,
   ST_SetSRID(ST_MakePoint(106.6881, 10.7884), 4326)::geography),
  ('duc.karate@seed.dam', 'seed', 'Đức Karate', 'Đai đen Karate Kyokushin. Thích full contact có bảo hộ.',
   1990, 75, 176, 'orthodox', '{karate,kickboxing}', 'pro', 1405, 18, 7, 3,
   ST_SetSRID(ST_MakePoint(106.7443, 10.7712), 4326)::geography),
  ('ngoc.mma@seed.dam', 'seed', 'Ngọc MMA', 'Tập MMA tại Q.7, cần partner vật đứng.',
   1997, 60, 165, 'southpaw', '{mma,bjj}', 'amateur', 1290, 8, 3, 0,
   ST_SetSRID(ST_MakePoint(106.7219, 10.7297), 4326)::geography),
  ('bao.judo@seed.dam', 'seed', 'Bảo Judo', 'Quật ngã là nghệ thuật. Tìm bạn randori cuối tuần.',
   1994, 90, 183, 'orthodox', '{judo,wrestling}', 'amateur', 1275, 10, 6, 1,
   ST_SetSRID(ST_MakePoint(106.6667, 10.8001), 4326)::geography),
  ('an.kick@seed.dam', 'seed', 'An Kickboxer', 'Hà Nội. Sparring kỹ thuật, tôn trọng bạn tập.',
   1996, 70, 174, 'orthodox', '{kickboxing,boxing}', 'amateur', 1240, 7, 5, 2,
   ST_SetSRID(ST_MakePoint(105.8542, 21.0285), 4326)::geography),
  ('trang.tkd@seed.dam', 'seed', 'Trang Taekwondo', 'Hà Nội. Đá vòng cầu 360 độ, đang luyện thêm boxing.',
   1999, 55, 167, 'switch', '{taekwondo,boxing}', 'beginner', 1180, 2, 2, 0,
   ST_SetSRID(ST_MakePoint(105.8412, 21.0245), 4326)::geography)
ON CONFLICT (email) DO NOTHING;

-- ---------- Thêm 40 võ sĩ ----------
-- Phần lớn ở TP.HCM, cân nặng 56-76kg để hiện ngay với tài khoản thử; một ít ở Hà Nội, Đà Nẵng.
INSERT INTO users (email, password_hash, display_name, bio, birth_year, weight_kg, height_cm,
                   stance, disciplines, skill_level, elo, wins, losses, draws, location)
VALUES
  ('long.jab@seed.dam', 'seed', 'Long Jab Nhanh', 'Jab-cross là chính. Sparring 60% lực, có mouthguard.',
   1996, 64, 171, 'orthodox', '{boxing}', 'amateur', 1235, 6, 4, 0, ST_SetSRID(ST_MakePoint(106.6953, 10.7803), 4326)::geography),
  ('vy.muaythai@seed.dam', 'seed', 'Vy Muay Thái', 'Tập ở Q.3, thích đá thấp và teep. Tối thứ 3-5 rảnh.',
   1999, 56, 162, 'orthodox', '{muay_thai}', 'amateur', 1265, 7, 3, 1, ST_SetSRID(ST_MakePoint(106.6852, 10.7835), 4326)::geography),
  ('quang.southpaw@seed.dam', 'seed', 'Quang Tay Trái', 'Southpaw chính hiệu, ai thuận tay phải vào thử nào.',
   1993, 72, 175, 'southpaw', '{boxing,kickboxing}', 'pro', 1420, 20, 6, 2, ST_SetSRID(ST_MakePoint(106.7061, 10.7942), 4326)::geography),
  ('minh.bjj@seed.dam', 'seed', 'Minh Siết Cổ', 'Đai tím BJJ. Lăn nhẹ, tap là thả ngay.',
   1991, 70, 173, 'orthodox', '{bjj}', 'pro', 1395, 16, 5, 3, ST_SetSRID(ST_MakePoint(106.6715, 10.7701), 4326)::geography),
  ('hoa.vovinam@seed.dam', 'seed', 'Hoà Đòn Chân', 'Huấn luyện viên Vovinam phong trào. Muốn thử sức với kickboxing.',
   1988, 63, 168, 'switch', '{vovinam,kickboxing}', 'pro', 1380, 22, 9, 4, ST_SetSRID(ST_MakePoint(106.6519, 10.7998), 4326)::geography),
  ('tam.newbie@seed.dam', 'seed', 'Tâm Tập Sự', 'Mới học 2 tháng, đang tìm người kiên nhẫn để tập phản xạ.',
   2003, 60, 169, 'orthodox', '{boxing,muay_thai}', 'beginner', 1140, 0, 2, 0, ST_SetSRID(ST_MakePoint(106.7142, 10.7615), 4326)::geography),
  ('son.hook@seed.dam', 'seed', 'Sơn Móc Hàm', 'Hook trái là vũ khí. Thích đấu tập theo hiệp 2 phút.',
   1995, 74, 177, 'orthodox', '{boxing}', 'amateur', 1300, 11, 6, 0, ST_SetSRID(ST_MakePoint(106.6304, 10.7587), 4326)::geography),
  ('thao.tkd@seed.dam', 'seed', 'Thảo Đá Xoay', 'Taekwondo đối kháng 8 năm, đang chuyển sang kickboxing.',
   2000, 57, 166, 'switch', '{taekwondo,kickboxing}', 'amateur', 1255, 9, 5, 0, ST_SetSRID(ST_MakePoint(106.7356, 10.8063), 4326)::geography),
  ('kien.mma@seed.dam', 'seed', 'Kiên Lồng Sắt', 'MMA nghiệp dư, mạnh vật đứng. Cần người tập chống quật.',
   1994, 76, 179, 'orthodox', '{mma,wrestling}', 'pro', 1445, 19, 4, 1, ST_SetSRID(ST_MakePoint(106.7608, 10.8452), 4326)::geography),
  ('nhi.boxing@seed.dam', 'seed', 'Nhi Găng Hồng', 'Boxing nữ, muốn tìm bạn tập cùng hạng cân. Không ngại nam nhẹ ký.',
   2001, 58, 160, 'orthodox', '{boxing}', 'amateur', 1245, 5, 3, 0, ST_SetSRID(ST_MakePoint(106.6898, 10.7570), 4326)::geography),
  ('dat.karate@seed.dam', 'seed', 'Đạt Shotokan', 'Karate điểm, nhanh và giữ khoảng cách. Muốn thử luật kickboxing.',
   1997, 66, 172, 'orthodox', '{karate}', 'amateur', 1270, 8, 4, 2, ST_SetSRID(ST_MakePoint(106.6620, 10.7451), 4326)::geography),
  ('phuong.judo@seed.dam', 'seed', 'Phương Quật Ngã', 'Judo đai nâu. Randori 5 phút, ngã đẹp là được.',
   1998, 62, 164, 'orthodox', '{judo,bjj}', 'amateur', 1285, 10, 4, 1, ST_SetSRID(ST_MakePoint(106.6990, 10.8105), 4326)::geography),
  ('hai.clinch@seed.dam', 'seed', 'Hải Ôm Cổ', 'Clinch Muay Thái, gối liên hoàn. Có bao ống quyển dư.',
   1992, 71, 174, 'orthodox', '{muay_thai,mma}', 'pro', 1410, 17, 7, 1, ST_SetSRID(ST_MakePoint(106.7275, 10.7860), 4326)::geography),
  ('lan.kick@seed.dam', 'seed', 'Lan Kickboxer', 'Tập ở Thủ Đức, sáng thứ 7 đều đặn. Hiệp 3 phút.',
   1999, 59, 165, 'orthodox', '{kickboxing}', 'amateur', 1230, 6, 5, 0, ST_SetSRID(ST_MakePoint(106.7700, 10.8500), 4326)::geography),
  ('viet.vat@seed.dam', 'seed', 'Việt Vật Cổ Truyền', 'Vật dân tộc từ nhỏ, giờ học thêm BJJ.',
   1996, 69, 170, 'orthodox', '{wrestling,bjj}', 'amateur', 1295, 12, 5, 0, ST_SetSRID(ST_MakePoint(106.6105, 10.7712), 4326)::geography),
  ('thinh.counter@seed.dam', 'seed', 'Thịnh Phản Đòn', 'Đánh phản là sở trường. Ai thích ép sân thì vào.',
   1994, 67, 173, 'southpaw', '{boxing,muay_thai}', 'amateur', 1315, 13, 6, 1, ST_SetSRID(ST_MakePoint(106.6789, 10.7929), 4326)::geography),
  ('yen.bjj@seed.dam', 'seed', 'Yến Khoá Tay', 'BJJ nữ đai xanh. Lăn nogi, ưu tiên bạn tập nữ hoặc nhẹ ký.',
   1997, 54, 158, 'orthodox', '{bjj,judo}', 'amateur', 1260, 8, 3, 2, ST_SetSRID(ST_MakePoint(106.7034, 10.7687), 4326)::geography),
  ('cuong.heavy@seed.dam', 'seed', 'Cường Hạng Nặng', 'Hạng nặng, đấm chậm nhưng chắc. Cần người cùng size.',
   1990, 95, 185, 'orthodox', '{boxing,mma}', 'pro', 1390, 15, 8, 0, ST_SetSRID(ST_MakePoint(106.6935, 10.8203), 4326)::geography),
  ('nam.newbie@seed.dam', 'seed', 'Nam Gà Mờ', 'Đi tập để giảm cân, mới 1 tháng. Nhẹ tay giùm 😅',
   2004, 75, 172, 'orthodox', '{kickboxing}', 'beginner', 1120, 0, 1, 0, ST_SetSRID(ST_MakePoint(106.6532, 10.7810), 4326)::geography),
  ('trung.footwork@seed.dam', 'seed', 'Trung Bước Chân', 'Footwork kiểu Lomachenko (đang cố). Sparring kỹ thuật.',
   1998, 61, 170, 'southpaw', '{boxing}', 'amateur', 1280, 9, 3, 1, ST_SetSRID(ST_MakePoint(106.7198, 10.7720), 4326)::geography),
  ('ha.vovinam@seed.dam', 'seed', 'Hà Kéo Chân', 'Vovinam + Judo, đòn chân kẹp là đặc sản.',
   2000, 56, 161, 'switch', '{vovinam,judo}', 'amateur', 1250, 7, 4, 0, ST_SetSRID(ST_MakePoint(106.6400, 10.8100), 4326)::geography),
  ('phat.ground@seed.dam', 'seed', 'Phát Đè Mount', 'Ground and pound (có găng MMA, nhẹ thôi).',
   1993, 77, 176, 'orthodox', '{mma,bjj,wrestling}', 'pro', 1435, 18, 5, 2, ST_SetSRID(ST_MakePoint(106.7500, 10.7900), 4326)::geography),
  ('my.taekwondo@seed.dam', 'seed', 'My Cước Pháp', 'Taekwondo đai đen 2 đẳng. Thích đá, ngại đấm.',
   2001, 53, 163, 'switch', '{taekwondo}', 'amateur', 1225, 6, 4, 0, ST_SetSRID(ST_MakePoint(106.6870, 10.8020), 4326)::geography),
  ('loc.body@seed.dam', 'seed', 'Lộc Đấm Bụng', 'Đánh thân là chính, đánh mặt là phụ. 4 hiệp x 2 phút.',
   1995, 65, 168, 'orthodox', '{boxing,kickboxing}', 'amateur', 1305, 11, 5, 1, ST_SetSRID(ST_MakePoint(106.6200, 10.7500), 4326)::geography),
  ('khang.kyokushin@seed.dam', 'seed', 'Khang Kyokushin', 'Full contact không găng tay đầu? Không, có bảo hộ đầy đủ nha.',
   1991, 73, 178, 'orthodox', '{karate}', 'pro', 1400, 21, 8, 2, ST_SetSRID(ST_MakePoint(106.7101, 10.8301), 4326)::geography),
  ('uyen.muay@seed.dam', 'seed', 'Uyên Chỏ Bay', 'Cùi chỏ không dùng khi sparring, yên tâm. Muay Thái 4 năm.',
   1996, 57, 164, 'orthodox', '{muay_thai,boxing}', 'pro', 1360, 14, 4, 1, ST_SetSRID(ST_MakePoint(106.6680, 10.7880), 4326)::geography),
  ('tien.wrestle@seed.dam', 'seed', 'Tiến Ôm Chân', 'Double leg nhanh. Tìm bạn tập sprawl.',
   1997, 68, 171, 'orthodox', '{wrestling,mma}', 'amateur', 1290, 10, 5, 0, ST_SetSRID(ST_MakePoint(106.7400, 10.7650), 4326)::geography),
  ('binh.chill@seed.dam', 'seed', 'Bình Thong Thả', 'Đi tập cho vui, đấu xong đi trà sữa.',
   1999, 70, 174, 'switch', '{kickboxing,muay_thai}', 'beginner', 1175, 2, 3, 1, ST_SetSRID(ST_MakePoint(106.6600, 10.7700), 4326)::geography),
  ('xuan.sambo@seed.dam', 'seed', 'Xuân Quật Vai', 'Từng tập Sambo, giờ chơi Judo + vật. Thích ném.',
   1994, 74, 175, 'orthodox', '{judo,wrestling}', 'amateur', 1310, 12, 6, 0, ST_SetSRID(ST_MakePoint(106.7050, 10.8150), 4326)::geography),
  ('gia.kickbox@seed.dam', 'seed', 'Gia Đá Cao', 'Đá đầu đẹp nhưng chưa trúng ai. Cần người làm bia (đùa đấy).',
   2002, 62, 175, 'orthodox', '{kickboxing,taekwondo}', 'beginner', 1190, 3, 3, 0, ST_SetSRID(ST_MakePoint(106.6950, 10.7450), 4326)::geography),
  -- Hà Nội
  ('hieu.hn@seed.dam', 'seed', 'Hiếu Cầu Giấy', 'Boxing ở Cầu Giấy, tối 2-4-6.',
   1996, 67, 172, 'orthodox', '{boxing}', 'amateur', 1270, 9, 4, 0, ST_SetSRID(ST_MakePoint(105.8019, 21.0333), 4326)::geography),
  ('thu.hn@seed.dam', 'seed', 'Thu Muay Hồ Tây', 'Muay Thái quanh Hồ Tây, sáng sớm.',
   1998, 55, 160, 'orthodox', '{muay_thai}', 'amateur', 1255, 7, 3, 0, ST_SetSRID(ST_MakePoint(105.8230, 21.0580), 4326)::geography),
  ('manh.hn@seed.dam', 'seed', 'Mạnh MMA Đống Đa', 'MMA pro, cần partner trước giải.',
   1992, 70, 174, 'southpaw', '{mma,bjj,boxing}', 'pro', 1460, 23, 5, 1, ST_SetSRID(ST_MakePoint(105.8270, 21.0180), 4326)::geography),
  ('linh.hn@seed.dam', 'seed', 'Linh Vovinam Hà Đông', 'Vovinam 10 năm, thích giao lưu võ cổ truyền.',
   1995, 60, 165, 'switch', '{vovinam}', 'pro', 1350, 15, 6, 2, ST_SetSRID(ST_MakePoint(105.7760, 20.9710), 4326)::geography),
  ('dung.hn@seed.dam', 'seed', 'Dũng Judo Ba Đình', 'Judo, cuối tuần rảnh.',
   1993, 80, 180, 'orthodox', '{judo}', 'amateur', 1280, 10, 7, 0, ST_SetSRID(ST_MakePoint(105.8340, 21.0350), 4326)::geography),
  -- Đà Nẵng
  ('tri.dn@seed.dam', 'seed', 'Trí Biển Đà Nẵng', 'Tập boxing trên bãi biển Mỹ Khê, mát lắm.',
   1997, 66, 171, 'orthodox', '{boxing,kickboxing}', 'amateur', 1265, 8, 4, 1, ST_SetSRID(ST_MakePoint(108.2470, 16.0610), 4326)::geography),
  ('ngan.dn@seed.dam', 'seed', 'Ngân Sơn Trà', 'Muay Thái + BJJ, tìm bạn tập nữ.',
   2000, 54, 159, 'orthodox', '{muay_thai,bjj}', 'amateur', 1240, 5, 2, 0, ST_SetSRID(ST_MakePoint(108.2300, 16.0720), 4326)::geography),
  ('quy.dn@seed.dam', 'seed', 'Quý Karate Hải Châu', 'Karate Kyokushin, đấu tập có bảo hộ.',
   1994, 72, 176, 'orthodox', '{karate,kickboxing}', 'pro', 1375, 17, 6, 1, ST_SetSRID(ST_MakePoint(108.2200, 16.0540), 4326)::geography),
  ('tung.dn@seed.dam', 'seed', 'Tùng Vật Liên Chiểu', 'Vật tự do, đang học MMA.',
   1998, 69, 170, 'orthodox', '{wrestling,mma}', 'beginner', 1195, 3, 4, 0, ST_SetSRID(ST_MakePoint(108.1500, 16.0700), 4326)::geography),
  ('oanh.dn@seed.dam', 'seed', 'Oanh Taekwondo', 'Taekwondo đối kháng, cần bạn tập quen đá.',
   2001, 52, 162, 'switch', '{taekwondo}', 'amateur', 1215, 4, 3, 0, ST_SetSRID(ST_MakePoint(108.2100, 16.0470), 4326)::geography)
ON CONFLICT (email) DO NOTHING;

-- Để test kèo nhanh: tài khoản seed "quẹt phải" sẵn người dùng thật.
-- 10 võ sĩ đầu luôn quẹt phải; số còn lại khoảng một nửa (cố định theo cặp) để không phải ai cũng thành kèo.
-- Chạy lại file này sau khi đăng ký tài khoản mới.
INSERT INTO swipes (swiper_id, target_id, action)
SELECT s.id, u.id, 'fight'
FROM users s CROSS JOIN users u
WHERE s.email LIKE '%@seed.dam' AND u.email NOT LIKE '%@seed.dam'
  AND (
    s.email IN ('tuan.tay.sat@seed.dam', 'linh.goi.lon@seed.dam', 'hung.vat@seed.dam', 'mai.vovinam@seed.dam',
                'khoa.newbie@seed.dam', 'duc.karate@seed.dam', 'ngoc.mma@seed.dam', 'bao.judo@seed.dam',
                'an.kick@seed.dam', 'trang.tkd@seed.dam')
    OR abs(hashtext(s.email || u.email)) % 2 = 0
  )
ON CONFLICT (swiper_id, target_id) DO NOTHING;
