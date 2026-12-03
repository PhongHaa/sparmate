# SparMate

<img src="frontend/assets/brand/sparmate-icon-rounded.svg" width="72" alt="Logo SparMate: hai găng chạm nhau">

> Trước đây tên là "Đấm Nhau". Mã nguồn vẫn giữ các định danh cũ (package `dam_nhau`, bundle id
> `vn.damnhau`, crate `dam-nhau-api`, database `damnhau`) để không phải cài lại app và dữ liệu.
> Logo gốc dạng SVG ở `frontend/assets/brand/`.

App ghép cặp **đối thủ đấu tập** (sparring) theo kiểu quẹt thẻ:
quẹt phải = **CHIẾN**, trái = **NÉ**, lên = **THÁCH ĐẤU**. Hai bên cùng "chiến" thì thành **kèo**,
nhắn tin, **hẹn trận** ở phòng tập, đấu xong mỗi bên tự báo kết quả. Kết quả hai bên khớp nhau thì
hệ thống cộng/trừ **Elo**.

| Tầng | Công nghệ |
|---|---|
| Mobile (FE) | Flutter 3.38 · Riverpod · go_router · Dio · WebSocket |
| API (BE) | Rust · Axum 0.8 · SQLx 0.8 · JWT · Argon2id |
| Dữ liệu | PostgreSQL 16 + PostGIS |
| Realtime | WebSocket (`/ws`) đẩy kèo mới, tin nhắn, cập nhật trận |

## Cấu trúc thư mục

```
Đấm nhau/
├── docker-compose.yml          # PostGIS + API
├── backend/                    # Rust
│   ├── migrations/0001_init.sql
│   ├── seed/seed.sql           # 50 võ sĩ mẫu ở TP.HCM / Hà Nội / Đà Nẵng
│   └── src/
│       ├── main.rs  config.rs  error.rs  state.rs  routes.rs
│       ├── auth/            # JWT, Argon2, extractor AuthUser
│       ├── models/          # struct DB + DTO request/response
│       ├── repositories/    # chỉ chứa SQL
│       ├── services/        # nghiệp vụ: ghép kèo, hẹn trận, Elo, báo cáo
│       ├── handlers/        # HTTP mỏng: parse -> gọi service -> JSON
│       └── realtime/        # Hub WebSocket + sự kiện
└── frontend/                   # Flutter
    └── lib/
        ├── core/            # config, api client, token, realtime, theme, router
        └── features/
            ├── auth/        # data / application / presentation
            ├── discover/    # Đấu trường: chồng thẻ quẹt
            ├── matches/     # Kèo, chat, hẹn trận
            ├── onboarding/  # Màn chào lần đầu + thiết lập hồ sơ 4 bước
            ├── profile/     # Hồ sơ võ sĩ, vị trí, bộ lọc
            └── home/        # Bottom navigation
```

Luồng gọi một chiều: **handler → service → repository → DB**. FE chia theo feature, mỗi feature có
`domain` (model), `data` (repository gọi API), `application` (Riverpod controller), `presentation` (UI).

## Vì sao chọn PostgreSQL + PostGIS

- **Dữ liệu quan hệ chặt**: swipe → kèo → tin nhắn → trận → Elo. Cần khoá ngoại, ràng buộc unique,
  transaction. NoSQL thì phải tự giữ những thứ này.
- **Ghép kèo không bị race**: hai người quẹt phải nhau cùng lúc thì `pg_advisory_xact_lock` theo cặp
  vẫn tạo đúng một kèo. `CHECK (user_a < user_b) + UNIQUE` chặn kèo trùng.
- **"Đối thủ quanh đây" nhanh**: cột `GEOGRAPHY(POINT)` + chỉ mục GIST, `ST_DWithin` lọc bán kính,
  không phải quét toàn bảng.
- **Chốt kết quả trận an toàn**: `SELECT … FOR UPDATE` khoá trận và hai võ sĩ (theo thứ tự cố định
  để tránh deadlock) khi cập nhật Elo.
- Khi lớn hơn có thể thêm **Redis** cho pub/sub WebSocket giữa nhiều instance và giới hạn tốc độ,
  **S3/R2** cho ảnh. Schema hiện tại không phải đổi.

## Chạy backend

Cần Docker.

```bash
docker compose up -d --build                     # PostGIS :5434 + API :8080
curl localhost:8080/health                       # {"status":"ok"}

# Nạp 50 võ sĩ mẫu (sau khi API đã migrate):
docker compose exec -T db psql -U damnhau -d damnhau < backend/seed/seed.sql
# Phòng tập, lịch sử trận, đánh giá, võ sĩ đã xác minh (chạy sau seed.sql):
docker compose exec -T db psql -U damnhau -d damnhau < backend/seed/seed_extras.sql
```

**Dịch vụ chưa nối (bản dev):**

- **Email quên mật khẩu**: chưa gửi mail thật, mã 6 số được ghi vào log:
  `docker compose logs api | grep mailer`
- **Push khi app ở nền**: thông báo đã lưu và đẩy realtime trong app, server có sẵn bảng `devices`
  và `POST /me/devices`. Hiện `deliver_push` chỉ ghi log. Muốn gửi thật cần APNs key (.p8) hoặc
  project Firebase.
Ảnh selfie xác minh lưu ở volume `uploads` (thư mục `verifications/`), không phục vụ công khai.
Ảnh hồ sơ phục vụ ở `/uploads/...`.

## Trang quản trị

Mở **http://localhost:8080/admin**. Mỗi quản trị viên có tài khoản riêng: email + mật khẩu, rồi mã
6 số từ app xác thực (Google Authenticator, Microsoft Authenticator, 1Password…). 2FA là bắt buộc.

**Tạo chủ sở hữu đầu tiên** (in ra link thiết lập, dùng một lần, hết hạn sau 72 giờ):

```bash
docker compose exec api dam-nhau-api admin-invite ban@congty.vn "Tên của bạn"
```

Mở link → đặt mật khẩu (≥ 12 ký tự) → quét mã QR → nhập mã đầu tiên → lưu 10 mã khôi phục. Sau đó
mời thêm người ở trang **Quản trị viên**. Lệnh trên cũng là cách cứu hộ khi mọi chủ sở hữu mất điện
thoại: chạy lại với email đã có thì tài khoản đó bị xoá mật khẩu, 2FA, phiên cũ và nhận link mới.
Link in ra theo `PUBLIC_URL` (mặc định `http://localhost:8080`).

| Vai trò | Quyền |
|---|---|
| Chủ sở hữu (`owner`) | Mọi việc kiểm duyệt + mời, sửa vai trò, vô hiệu hoá, mở khoá, đặt lại 2FA của quản trị viên khác |
| Kiểm duyệt viên (`moderator`) | Xác minh, báo cáo, tranh chấp, người dùng, phòng tập, nhật ký |

Bảo mật đăng nhập:

- Đăng nhập 2 bước: đúng mật khẩu mới được nhập mã. Email sai hay mật khẩu sai đều báo cùng một câu.
- Sai mật khẩu hoặc mã 5 lần liền → tạm khoá 15 phút (chủ sở hữu mở khoá được). Mỗi IP tối đa 30
  lần thử / 15 phút (đặt `TRUST_PROXY=1` nếu API đứng sau reverse proxy để lấy IP thật).
- Mã TOTP dùng một lần (không dùng lại được mã vừa nhập); mã khôi phục dùng một lần.
- Phiên hết hạn sau 12 giờ hoặc 30 phút không thao tác. Token phiên, link mời, mã khôi phục chỉ
  lưu bản băm SHA-256; mật khẩu băm Argon2id.
- Đổi mật khẩu, tạo mã khôi phục mới phải nhập mã 6 số; đổi thiết bị phải nhập mật khẩu. Đổi mật
  khẩu / thiết bị thì các phiên khác bị đăng xuất.
- Trang **Tài khoản**: đổi mật khẩu, chuyển 2FA sang điện thoại mới, tạo lại mã khôi phục, xem và
  đăng xuất từng phiên.
- Mọi lần đăng nhập, tạm khoá, mời, đặt lại… đều vào **Nhật ký** (tab "Tài khoản quản trị").

| Mục | Làm được gì |
|---|---|
| Tổng quan | Số hàng chờ, người dùng, kèo, trận; biểu đồ đăng ký và trận đã đấu 14 ngày |
| Xác minh | Selfie đặt cạnh ảnh hồ sơ và tư thế yêu cầu. Duyệt, hoặc từ chối kèm lý do gửi cho người dùng |
| Báo cáo | Người bị báo cáo nhiều nhất lên đầu. Bỏ qua, hoặc khoá tài khoản |
| Tranh chấp | Trận báo lệch kết quả hoặc quá giờ chưa chốt. Chốt người thắng/hoà (cập nhật Elo) hoặc huỷ trận |
| Người dùng | Tìm theo tên/email/ID, lọc bị báo cáo/hay bỏ kèo/đã xác minh/đã khoá. Trang chi tiết có trận đấu, báo cáo, lịch sử xác minh; khoá, mở khoá, gỡ xác minh |
| Phòng tập | Thêm, sửa, xoá phòng tập trong danh bạ |
| Nhật ký | Ai làm gì, lúc nào; tách thao tác kiểm duyệt và hoạt động tài khoản quản trị |
| Quản trị viên | (Chủ sở hữu) mời bằng link, đổi vai trò, vô hiệu hoá, mở khoá, đặt lại mật khẩu + 2FA |
| Tài khoản | Đổi mật khẩu, đổi điện thoại 2FA, mã khôi phục, phiên đăng nhập |

**Khoá tài khoản**: đăng xuất mọi thiết bị (token cũ bị từ chối ngay), ngắt realtime, huỷ trận sắp
tới (đối thủ nhận thông báo), đóng mọi báo cáo đang mở về người đó, ẩn khỏi Đấu trường, bảng xếp
hạng, hồ sơ công khai và danh sách kèo. Người bị khoá đăng nhập sẽ thấy lý do. Mở khoá thì mọi thứ
hiện lại, trừ trận đã huỷ.

Mã nguồn ở `backend/admin-web/` (React + TypeScript + Ant Design, build bằng Vite). Bản build ra
`backend/admin/`; API phục vụ thư mục đó tại `/admin` (Docker dev mount sẵn, image production tự build
trong Dockerfile).

```bash
cd backend/admin-web
npm install
npm run dev     # http://localhost:5173/admin/ — tự tải lại, gọi API qua proxy tới :8080
npm run build   # kiểm tra kiểu + build ra backend/admin, tải lại http://localhost:8080/admin là thấy
```

`/admin` được gửi kèm CSP chặt, `X-Frame-Options: DENY` và `Referrer-Policy: no-referrer`;
`index.html` không cache, file trong `/admin/assets` (tên có hash) cache 1 năm.

> Trước khi lên production: chạy HTTPS, đặt `PUBLIC_URL` đúng tên miền, và vẫn nên đặt `/admin` +
> `/api/admin` sau VPN hoặc giới hạn IP. Bộ đếm giới hạn IP nằm trong RAM: chạy nhiều bản API thì
> chuyển sang Redis.

Chạy API ngoài Docker (cần cài Rust):

```bash
docker compose up -d db
cd backend && cp .env.example .env && cargo run
cargo test                                       # unit test Elo + JWT
```

## Chạy app Flutter

```bash
cd frontend
flutter pub get
flutter run                                       # Android emulator tự trỏ 10.0.2.2:8080, iOS sim trỏ localhost
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080   # máy thật: dùng IP LAN của máy chạy API
```

**Thử nhanh trên máy dev:**

1. Đăng ký tài khoản trong app.
2. Chạy lại `seed.sql`. 10 võ sĩ mẫu đầu quẹt phải sẵn mọi tài khoản thật, số còn lại khoảng một nửa.
3. Vào **Đấu trường** và quẹt phải một người: kèo chốt ngay. Mở **Kèo** để chat, bấm 🥊 để hẹn trận.

> Chưa cập nhật vị trí thì app bỏ qua lọc khoảng cách, nên vẫn thấy đủ võ sĩ mẫu. Bấm "Cập nhật vị
> trí" ở Hồ sơ thì chỉ còn thấy đối thủ trong bán kính đã chọn (mặc định 25km; võ sĩ mẫu ở Q1 TP.HCM
> và Hà Nội).

## API

Tất cả nằm dưới `/api`, cần `Authorization: Bearer <jwt>` (trừ đăng ký và đăng nhập). Lỗi trả về
dạng `{"error": "thông báo tiếng Việt"}`. Tính năng cần Premium trả **402** kèm `"code": "premium_required"`
để app mở trang mua gói.

| Method | Path | Mô tả |
|---|---|---|
| POST | `/auth/register` | `{email, password, display_name}` → `{token, refresh_token, user}` |
| POST | `/auth/login` | `{email, password}` → `{token, refresh_token, user}` |
| POST | `/auth/refresh` | `{refresh_token}` → cặp token mới (xoay vòng; dùng lại token cũ = thu hồi mọi phiên) |
| POST | `/auth/logout` | `{refresh_token}` |
| POST | `/auth/password/forgot` | `{email}`: gửi mã 6 số (15 phút, tối đa 3 mã/giờ) |
| POST | `/auth/password/reset` | `{email, code, new_password}` → đăng nhập luôn, đăng xuất máy khác |
| GET / PATCH / DELETE | `/me` | Xem / sửa hồ sơ (gồm bộ lọc `pref_*`) / xoá tài khoản `{password}` |
| PUT | `/me/location` | `{lat, lng}` |
| POST | `/me/photos` | Multipart `file` (jpg/png/webp ≤ 8MB), tối đa 6 ảnh |
| GET / POST | `/me/verification` | Tư thế cần làm + trạng thái / gửi selfie (multipart `file`, `pose`) |
| GET | `/me/blocks` | Danh sách đã chặn |
| POST / DELETE | `/users/{id}/block` | Chặn / gỡ chặn |
| GET | `/users/{id}` · `/users/{id}/bouts` | Hồ sơ công khai · lịch sử trận |
| GET | `/leaderboard?scope=all\|nearby&discipline=` | Bảng xếp hạng Elo + hạng của tôi |
| GET | `/gyms?q=&discipline=` | Danh bạ phòng tập, gần nhất trước |
| GET | `/notifications` | Hộp thông báo `{items, unread}` |
| POST | `/notifications/read` · `/notifications/{id}/read` | Đánh dấu đã đọc |
| POST / DELETE | `/me/devices` · `/me/devices/{token}` | Đăng ký token push |
| GET | `/discover?limit=20` | Gợi ý đối thủ: trong bán kính, hợp cân nặng và bộ lọc, ưu tiên người đã thách đấu mình và người đã xác minh, đẩy người hay bỏ kèo xuống cuối |
| POST | `/swipes` | `{target_id, action: fight\|dodge\|challenge}` → `{matched, match_id, opponent}` |
| GET | `/me/likes` | Ai đã Chiến / Thách đấu mình mà mình chưa quẹt lại: `{count, locked, fighters}` (không Premium: chỉ có `count`) |
| GET | `/premium` | Bảng giá, chế độ thanh toán, trạng thái gói của tôi |
| POST | `/premium/purchase` | `{plan: monthly\|yearly, provider: sandbox\|app_store\|google_play, receipt?}` |
| PUT | `/premium/auto-renew` | `{enabled}` |
| GET | `/matches` | Danh sách kèo kèm tin nhắn cuối |
| DELETE | `/matches/{id}` | Huỷ kèo |
| GET / POST | `/matches/{id}/messages` | Đọc (`?before=&limit=`) / gửi tin |
| GET / POST | `/matches/{id}/bouts` | Xem / hẹn trận `{discipline, gym_id?, venue?, scheduled_at, rounds, round_minutes}` |
| POST | `/bouts/{id}/respond` | `{accept: bool}` (chỉ người được mời) |
| POST | `/bouts/{id}/cancel` | Huỷ trận |
| POST | `/bouts/{id}/result` | `{winner_id: uuid \| null}` (null = hoà) |
| POST | `/bouts/{id}/review` | `{no_show, sportsmanship 1-5, punctual, comment}`: đánh giá đối thủ |
| POST | `/users/{id}/report` | `{reason}`: báo cáo, chặn hai chiều, huỷ kèo |
| POST | `/admin/auth/login`, `/admin/auth/verify` | Đăng nhập trang quản trị: mật khẩu → mã 2FA → token phiên |
| POST | `/admin/auth/invite`, `…/invite/start`, `…/invite/finish` | Nhận lời mời: đặt mật khẩu, bật 2FA |
| * | `/admin/*` | API trang quản trị, cần `Authorization: Bearer <token phiên quản trị>` |
| GET | `/ws?token=<jwt>` | WebSocket: `new_match`, `new_message`, `bout_updated`, `unmatched`, `notification` |

## Luật nghiệp vụ chính

- Mỗi người có **3 lượt thách đấu / 24h** (đổi bằng `DAILY_CHALLENGE_LIMIT`), Premium có 10 lượt
  (`PREMIUM_CHALLENGE_LIMIT`).
- Hoàn tác lượt quẹt gần nhất: bản thường trong 10 phút, Premium không giới hạn. Đã thành kèo thì không hoàn tác.
- Trận phải hẹn trước ít nhất 30 phút, trong vòng 90 ngày, 1–12 hiệp, mỗi hiệp 1–10 phút.
- Chỉ báo kết quả được sau giờ thi đấu. Hai bên báo khớp nhau thì trận `completed` và Elo được cập
  nhật (K=32). Báo lệch nhau thì trận `disputed`, hai bên báo lại.
- Chặn hoặc báo cáo một người sẽ ẩn hai người khỏi nhau và huỷ kèo đang có. Gỡ chặn được trong Hồ sơ.
- Sau trận, mỗi bên đánh giá bên kia một lần (sao fair-play, đúng giờ). Trận đã qua giờ mà chưa chốt
  thì được báo **đối thủ không đến**: trận bị huỷ, người bỏ kèo bị trừ uy tín. Bỏ kèo từ 2 lần trở
  lên sẽ có cảnh báo trên thẻ và bị đẩy xuống cuối Đấu trường.
- Server tự nhắc lịch 2 giờ trước giờ đấu.
- Access token sống 60 phút, refresh token 30 ngày. App tự gia hạn.

## Gói Premium

79.000đ/tháng hoặc 599.000đ/năm (giá đặt ở `backend/src/models/premium.rs`). Quyền lợi: 10 lượt Thách
đấu/ngày, xem ai đã Chiến bạn, hoàn tác không giới hạn thời gian, huy hiệu Premium trên thẻ và bảng
xếp hạng. Mua thêm khi còn hạn thì thời gian được cộng nối tiếp.

- `PAYMENT_MODE=sandbox` (đang bật trong `docker-compose.yml`): bấm mua là có gói ngay, **không trừ
  tiền**. Bỏ biến này thì server từ chối bán gói và app hiện "Sắp mở bán".
- Bán thật trên iOS/Android bắt buộc dùng In-App Purchase. Việc cần làm khi có tài khoản cửa hàng:
  1. Tạo gói tự gia hạn `sparmate.premium.monthly` và `sparmate.premium.yearly` trên App Store Connect
     và Google Play Console.
  2. App: thêm `in_app_purchase`, mua bằng cửa hàng rồi gửi biên lai lên `/premium/purchase` với
     `provider: app_store | google_play`.
  3. Server: xác thực biên lai trong `premium_service::verify_receipt` (App Store Server API /
     Google Play Developer API), và nhận thông báo gia hạn / hoàn tiền từ cửa hàng để cập nhật
     `subscriptions` và `users.premium_until`.

## An toàn

App chỉ dùng để ghép **đấu tập tự nguyện** giữa người từ 18 tuổi, tại phòng tập/sân đấu, có đồ bảo
hộ và người giám sát. Lúc đăng ký phải đồng ý luật này. Trước khi phát hành thật nên thêm:
xác minh danh tính/tuổi, kiểm duyệt báo cáo, danh sách phòng tập đối tác và điều khoản miễn trừ
trách nhiệm do luật sư soạn.

## Việc nên làm tiếp

- Nối push thật (APNs/FCM) và dịch vụ gửi email (SES, Resend…)
- Passkey (WebAuthn) cho trang quản trị, thay hoặc bổ sung cho mã TOTP
- Lưu ảnh lên S3/R2 thay cho ổ đĩa của container
- Redis pub/sub để chạy nhiều instance API
- Đăng nhập Google/Apple
- Integration test với `sqlx::test` + Postgres trong CI
