<div align="center">

<img src="frontend/assets/brand/sparmate-icon-rounded.svg" width="104" alt="Logo SparMate: hai găng chạm nhau">

# SparMate

**Tìm bạn đấu tập quanh bạn.** Quẹt thẻ, chốt kèo, hẹn trận ở phòng tập, leo bảng Elo.

[![Flutter](https://img.shields.io/badge/Flutter-3.38-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Rust](https://img.shields.io/badge/Rust-Axum_0.8-000000?logo=rust&logoColor=white)](https://github.com/tokio-rs/axum)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL_16-PostGIS-4169E1?logo=postgresql&logoColor=white)](https://postgis.net)
[![React](https://img.shields.io/badge/Admin-React_19_·_Ant_Design-61DAFB?logo=react&logoColor=black)](backend/admin-web)
[![Docker](https://img.shields.io/badge/Docker_Compose-ready-2496ED?logo=docker&logoColor=white)](docker-compose.yml)

[Tính năng](#tính-năng) · [Chạy thử](#chạy-thử-trong-3-bước) · [Kiến trúc](#kiến-trúc) · [API](#api) · [Quản trị](#trang-quản-trị) · [Premium](#gói-premium)

<br>

<img src="docs/screenshots/discover.png" width="23%" alt="Đấu trường: chồng thẻ võ sĩ để quẹt">&nbsp;
<img src="docs/screenshots/leaderboard.png" width="23%" alt="Bảng xếp hạng Elo với bục top 3">&nbsp;
<img src="docs/screenshots/premium.png" width="23%" alt="Trang SparMate Premium">&nbsp;
<img src="docs/screenshots/discover-dark.png" width="23%" alt="Đấu trường ở giao diện tối">

</div>

---

## SparMate là gì?

App ghép cặp **đối thủ đấu tập** (sparring) cho người tập võ, theo kiểu quẹt thẻ:

| Cử chỉ | Hành động | Ý nghĩa |
|:---:|:---:|---|
| 👉 quẹt phải | **CHIẾN** | Muốn đấu với người này |
| 👈 quẹt trái | **NÉ** | Bỏ qua |
| 👆 quẹt lên | **THÁCH ĐẤU** | Được ưu tiên hiện trước ở phía bên kia (3 lượt/ngày) |

Hai bên cùng Chiến thì thành **kèo**. Hai người nhắn tin, **hẹn trận** ở một phòng tập, đấu xong mỗi
bên tự báo kết quả. Hai bản báo khớp nhau thì hệ thống cộng/trừ **Elo**, lệch nhau thì thành tranh
chấp cho quản trị viên xử lý.

## Tính năng

**Cho võ sĩ**

- 🥊 **Đấu trường**: thẻ võ sĩ trong bán kính bạn chọn, lọc theo môn, cân nặng, trình độ. Hoàn tác lượt quẹt gần nhất.
- 💬 **Kèo & chat realtime** qua WebSocket, kèm hộp thông báo trong app.
- 📅 **Hẹn trận** ở phòng tập trong danh bạ: số hiệp, thời lượng, giờ đấu; server nhắc lịch 2 giờ trước.
- 🏆 **Bảng xếp hạng Elo** toàn quốc hoặc gần tôi, lọc theo môn, có bục top 3.
- ✅ **Xác minh danh tính** bằng selfie theo tư thế yêu cầu, quản trị viên duyệt tay.
- 🛡️ **An toàn**: đánh giá fair-play sau trận, báo vắng mặt, báo cáo, chặn hai chiều, cảnh báo người hay bỏ kèo.
- ⭐ **Premium**: xem ai đã Chiến bạn, 10 lượt Thách đấu/ngày, hoàn tác không giới hạn, huy hiệu vàng.
- ⚙️ **Cài đặt**: đổi mật khẩu, giao diện Sáng / Tối / Tự động, điều khoản và chính sách đọc ngay trong app.

**Cho người vận hành**

- 🔐 **Trang quản trị** riêng (React + Ant Design), mỗi người một tài khoản, **2FA bắt buộc**.
- 🧾 Hàng chờ xác minh, báo cáo, tranh chấp; quản lý người dùng, phòng tập; nhật ký mọi thao tác.

**Nền tảng**: iOS, Android và Web từ cùng một mã Flutter. Trên màn hình rộng app chuyển sang bố cục
thanh bên kiểu macOS, có phím tắt cho từng nút quẹt.

<div align="center">
<img src="docs/screenshots/desktop.png" width="88%" alt="SparMate trên màn hình rộng, có thanh bên">
</div>

## Chạy thử trong 3 bước

Cần **Docker** và **Flutter 3.38+**.

```bash
# 1. Database + API (PostGIS :5434, API :8080). Migration tự chạy khi API khởi động.
docker compose up -d --build
curl localhost:8080/health                                   # {"status":"ok"}

# 2. Dữ liệu mẫu: 50 võ sĩ ở TP.HCM / Hà Nội / Đà Nẵng, phòng tập, lịch sử trận
docker compose exec -T db psql -U damnhau -d damnhau < backend/seed/seed.sql
docker compose exec -T db psql -U damnhau -d damnhau < backend/seed/seed_extras.sql

# 3. App
cd frontend && flutter pub get
flutter run                     # Android emulator tự trỏ 10.0.2.2:8080, iOS simulator trỏ localhost
flutter run -d chrome           # hoặc chạy trên web
```

Máy thật thì trỏ về IP LAN của máy chạy API:
`flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080`

**Thấy kèo đầu tiên trong một phút:**

1. Đăng ký tài khoản trong app.
2. Chạy lại `seed.sql`: 10 võ sĩ mẫu đầu tiên sẽ quẹt phải sẵn mọi tài khoản thật, số còn lại khoảng một nửa.
3. Vào **Đấu trường**, quẹt phải một người là thành kèo ngay. Mở **Kèo** để chat, bấm 🥊 để hẹn trận.

> [!TIP]
> Chưa cập nhật vị trí thì app bỏ qua lọc khoảng cách nên thấy đủ võ sĩ mẫu. Bấm "Cập nhật vị trí"
> ở Hồ sơ thì chỉ còn đối thủ trong bán kính đã chọn (mặc định 25 km).

> [!NOTE]
> Bản dev chưa nối email và push thật. Mã 6 số quên mật khẩu được ghi vào log
> (`docker compose logs api | grep mailer`); push nền mới chỉ ghi log, thông báo trong app vẫn chạy realtime.

## Kiến trúc

```mermaid
flowchart LR
    subgraph Clients
        A["📱 App Flutter<br/>iOS · Android · Web"]
        B["🖥️ Trang quản trị<br/>React + Ant Design"]
    end
    subgraph API["API Rust (Axum)"]
        H[handlers] --> S[services] --> R[repositories]
        WS[WebSocket hub]
    end
    A -- "REST /api + JWT" --> H
    A <-- "/ws realtime" --> WS
    B -- "/api/admin + phiên 2FA" --> H
    R --> DB[("PostgreSQL 16<br/>+ PostGIS")]
    S -.-> U[("uploads/<br/>ảnh hồ sơ, selfie")]
```

| Tầng | Công nghệ |
|---|---|
| App | Flutter 3.38 · Riverpod · go_router · Dio · WebSocket · giao diện theo Apple HIG, sáng/tối |
| API | Rust · Axum 0.8 · SQLx 0.8 · JWT (access 60 phút, refresh 30 ngày xoay vòng) · Argon2id |
| Dữ liệu | PostgreSQL 16 + PostGIS, migration SQL thuần |
| Quản trị | React 19 · TypeScript · Ant Design 6 · Vite, build ra thư mục tĩnh do API phục vụ |
| Realtime | WebSocket `/ws`: kèo mới, tin nhắn, cập nhật trận, thông báo |

Luồng gọi một chiều **handler → service → repository → DB**. App chia theo feature, mỗi feature có
`domain` (model), `data` (gọi API), `application` (controller Riverpod) và `presentation` (UI).

<details>
<summary><b>Cấu trúc thư mục</b></summary>

```
.
├── docker-compose.yml           # PostGIS + API
├── docs/screenshots/            # ảnh trong README
├── backend/                     # Rust
│   ├── migrations/              # 0001_init … 0005_premium, chạy tự động khi khởi động
│   ├── seed/                    # seed.sql (50 võ sĩ), seed_extras.sql (phòng tập, trận, đánh giá)
│   ├── admin-web/               # mã nguồn trang quản trị (React + Vite)
│   └── src/
│       ├── main.rs  config.rs  error.rs  state.rs  routes.rs
│       ├── auth/                # JWT, Argon2, extractor AuthUser
│       ├── models/              # struct DB + DTO request/response
│       ├── repositories/        # chỉ chứa SQL
│       ├── services/            # nghiệp vụ: ghép kèo, hẹn trận, Elo, Premium, kiểm duyệt
│       ├── handlers/            # HTTP mỏng: parse → gọi service → JSON
│       └── realtime/            # hub WebSocket + sự kiện
└── frontend/                    # Flutter
    ├── assets/brand/            # logo SVG
    └── lib/
        ├── core/                # config, api client, realtime, theme, router, widget dùng chung
        └── features/
            ├── auth/            # đăng nhập, đăng ký, quên mật khẩu
            ├── onboarding/      # màn chào + thiết lập hồ sơ
            ├── discover/        # Đấu trường: chồng thẻ quẹt
            ├── matches/         # kèo, chat, hẹn trận
            ├── gyms/            # danh bạ phòng tập
            ├── leaderboard/     # bảng xếp hạng Elo
            ├── profile/         # hồ sơ võ sĩ, ảnh, bộ lọc
            ├── safety/          # xác minh, chặn, báo cáo
            ├── notifications/   # hộp thông báo
            ├── premium/         # trang mua gói, "Ai đã Chiến bạn"
            ├── settings/        # cài đặt, giao diện
            ├── legal/           # điều khoản, quyền riêng tư, an toàn, cộng đồng
            └── home/            # tab bar / thanh bên
```

</details>

<details>
<summary><b>Vì sao chọn PostgreSQL + PostGIS</b></summary>

- **Dữ liệu quan hệ chặt**: swipe → kèo → tin nhắn → trận → Elo cần khoá ngoại, ràng buộc unique và
  transaction. Dùng NoSQL thì phải tự giữ những thứ này.
- **Ghép kèo không bị race**: hai người quẹt phải nhau cùng lúc thì `pg_advisory_xact_lock` theo cặp
  vẫn chỉ tạo một kèo. `CHECK (user_a < user_b)` + `UNIQUE` chặn kèo trùng.
- **"Đối thủ quanh đây" nhanh**: cột `GEOGRAPHY(POINT)` + chỉ mục GIST, `ST_DWithin` lọc bán kính
  mà không quét toàn bảng.
- **Chốt kết quả an toàn**: `SELECT … FOR UPDATE` khoá trận và hai võ sĩ (theo thứ tự cố định để
  tránh deadlock) khi cập nhật Elo.
- Khi lớn hơn có thể thêm **Redis** cho pub/sub WebSocket giữa nhiều instance và giới hạn tốc độ,
  **S3/R2** cho ảnh, mà không phải đổi schema.

</details>

<details>
<summary><b>Chạy API ngoài Docker</b></summary>

Cần cài Rust.

```bash
docker compose up -d db
cd backend && cp .env.example .env && cargo run
cargo test                                       # unit test Elo + JWT
```

Ảnh hồ sơ phục vụ ở `/uploads/...`. Ảnh selfie xác minh lưu trong `uploads/verifications/` và không
phục vụ công khai.

</details>

## Luật chơi

- **Thách đấu**: 3 lượt / 24 giờ (`DAILY_CHALLENGE_LIMIT`), Premium 10 lượt (`PREMIUM_CHALLENGE_LIMIT`).
- **Hoàn tác** lượt quẹt gần nhất: bản thường trong 10 phút, Premium không giới hạn. Đã thành kèo thì không hoàn tác được.
- **Hẹn trận**: trước ít nhất 30 phút, trong vòng 90 ngày, 1–12 hiệp, mỗi hiệp 1–10 phút.
- **Kết quả**: chỉ báo được sau giờ đấu. Hai bên khớp nhau → trận `completed`, Elo cập nhật (K = 32).
  Lệch nhau → trận `disputed`, hai bên báo lại hoặc quản trị viên chốt.
- **Uy tín**: sau trận mỗi bên đánh giá bên kia một lần (sao fair-play, đúng giờ). Trận quá giờ chưa
  chốt thì được báo **đối thủ không đến**: trận bị huỷ, người bỏ kèo bị trừ uy tín. Bỏ kèo từ 2 lần
  trở lên sẽ có cảnh báo trên thẻ và bị đẩy xuống cuối Đấu trường.
- **Chặn / báo cáo** một người thì hai bên bị ẩn khỏi nhau và kèo đang có bị huỷ. Gỡ chặn trong Hồ sơ.

> [!IMPORTANT]
> SparMate chỉ dùng để ghép **đấu tập tự nguyện** giữa người từ 18 tuổi, tại phòng tập hoặc sân đấu,
> có đồ bảo hộ và người giám sát. Người dùng phải đồng ý điều này khi đăng ký. Trước khi phát hành thật
> nên có điều khoản miễn trừ trách nhiệm do luật sư soạn và danh sách phòng tập đối tác.

## Gói Premium

**79.000đ/tháng** hoặc **599.000đ/năm** (tiết kiệm 37%). Giá đặt ở
[`backend/src/models/premium.rs`](backend/src/models/premium.rs). Mua thêm khi còn hạn thì thời gian
được cộng nối tiếp.

| Quyền lợi | Bản thường | Premium |
|---|:---:|:---:|
| Lượt Thách đấu mỗi ngày | 3 | 10 |
| Xem ai đã Chiến bạn | chỉ thấy số lượng | thấy hồ sơ, Chiến lại là thành kèo |
| Hoàn tác lượt quẹt | trong 10 phút | không giới hạn |
| Huy hiệu ⭐ trên thẻ và bảng xếp hạng | | ✓ |

Danh sách "Ai đã Chiến bạn" được chặn ở server: tài khoản thường chỉ nhận `count`, không có dữ liệu
nào để lộ ra từ app. API trả **402** kèm `"code": "premium_required"` để app mở trang mua gói.

<details>
<summary><b>Thanh toán: chế độ thử nghiệm và cách nối App Store / Google Play</b></summary>

- `PAYMENT_MODE=sandbox` (đang bật trong `docker-compose.yml`): bấm mua là có gói ngay, **không trừ
  tiền**, không tự gia hạn. Bỏ biến này thì server từ chối bán gói và app hiện "Sắp mở bán".
- Bán thật trên iOS/Android phải dùng In-App Purchase:
  1. Tạo gói tự gia hạn `sparmate.premium.monthly` và `sparmate.premium.yearly` trên App Store Connect
     và Google Play Console.
  2. App: thêm `in_app_purchase`, mua qua cửa hàng rồi gửi biên lai lên `/premium/purchase` với
     `provider: app_store | google_play`.
  3. Server: xác thực biên lai trong `premium_service::verify_receipt` (App Store Server API /
     Google Play Developer API), nhận thông báo gia hạn / hoàn tiền từ cửa hàng để cập nhật
     `subscriptions` và `users.premium_until`.

</details>

## Trang quản trị

Mở **http://localhost:8080/admin**. Mỗi quản trị viên đăng nhập bằng email + mật khẩu, rồi mã 6 số
từ app xác thực (Google Authenticator, Microsoft Authenticator, 1Password…).

**Tạo chủ sở hữu đầu tiên**: lệnh dưới in ra link thiết lập dùng một lần, hết hạn sau 72 giờ.

```bash
docker compose exec api dam-nhau-api admin-invite ban@congty.vn "Tên của bạn"
```

Mở link → đặt mật khẩu (≥ 12 ký tự) → quét mã QR → nhập mã đầu tiên → lưu 10 mã khôi phục. Sau đó
mời thêm người ở trang **Quản trị viên**. Đây cũng là cách cứu hộ khi mọi chủ sở hữu mất điện thoại:
chạy lại với email đã có thì tài khoản đó bị xoá mật khẩu, 2FA, phiên cũ và nhận link mới. Link in ra
theo `PUBLIC_URL` (mặc định `http://localhost:8080`).

| Vai trò | Quyền |
|---|---|
| Chủ sở hữu (`owner`) | Mọi việc kiểm duyệt, cộng thêm mời, đổi vai trò, vô hiệu hoá, mở khoá, đặt lại 2FA của quản trị viên khác |
| Kiểm duyệt viên (`moderator`) | Xác minh, báo cáo, tranh chấp, người dùng, phòng tập, nhật ký |

<details>
<summary><b>Các trang trong khu quản trị</b></summary>

| Trang | Làm được gì |
|---|---|
| Tổng quan | Số hàng chờ, người dùng, kèo, trận; biểu đồ đăng ký và trận đã đấu 14 ngày |
| Xác minh | Selfie đặt cạnh ảnh hồ sơ và tư thế yêu cầu. Duyệt, hoặc từ chối kèm lý do gửi người dùng |
| Báo cáo | Người bị báo cáo nhiều nhất lên đầu. Bỏ qua, hoặc khoá tài khoản |
| Tranh chấp | Trận báo lệch hoặc quá giờ chưa chốt. Chốt thắng/hoà (cập nhật Elo) hoặc huỷ trận |
| Người dùng | Tìm theo tên/email/ID; lọc bị báo cáo, hay bỏ kèo, đã xác minh, đã khoá. Khoá, mở khoá, gỡ xác minh |
| Phòng tập | Thêm, sửa, xoá phòng tập trong danh bạ |
| Nhật ký | Ai làm gì, lúc nào; tách thao tác kiểm duyệt và hoạt động tài khoản quản trị |
| Quản trị viên | (Chủ sở hữu) mời bằng link, đổi vai trò, vô hiệu hoá, mở khoá, đặt lại mật khẩu + 2FA |
| Tài khoản | Đổi mật khẩu, đổi điện thoại 2FA, mã khôi phục, phiên đăng nhập |

**Khoá tài khoản** sẽ đăng xuất mọi thiết bị (token cũ bị từ chối ngay), ngắt realtime, huỷ trận sắp
tới (đối thủ nhận thông báo), đóng các báo cáo đang mở về người đó và ẩn họ khỏi Đấu trường, bảng xếp
hạng, hồ sơ công khai, danh sách kèo. Người bị khoá đăng nhập sẽ thấy lý do. Mở khoá thì mọi thứ hiện
lại, trừ trận đã huỷ.

</details>

<details>
<summary><b>Bảo mật đăng nhập quản trị</b></summary>

- Đăng nhập 2 bước: đúng mật khẩu mới được nhập mã. Sai email hay sai mật khẩu đều báo cùng một câu.
- Sai mật khẩu hoặc mã 5 lần liền → tạm khoá 15 phút (chủ sở hữu mở khoá được). Mỗi IP tối đa 30 lần
  thử / 15 phút (đặt `TRUST_PROXY=1` nếu API đứng sau reverse proxy để lấy IP thật).
- Mã TOTP không dùng lại được; mã khôi phục dùng một lần.
- Phiên hết hạn sau 12 giờ hoặc 30 phút không thao tác. Token phiên, link mời, mã khôi phục chỉ lưu
  bản băm SHA-256; mật khẩu băm Argon2id.
- Đổi mật khẩu hay tạo mã khôi phục mới phải nhập mã 6 số; đổi thiết bị phải nhập mật khẩu. Sau khi
  đổi, các phiên khác bị đăng xuất.
- Mọi lần đăng nhập, tạm khoá, mời, đặt lại… đều vào **Nhật ký**.
- `/admin` gửi kèm CSP chặt, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`. `index.html`
  không cache; file trong `/admin/assets` (tên có hash) cache 1 năm.

> [!WARNING]
> Trước khi lên production: chạy HTTPS, đặt `PUBLIC_URL` đúng tên miền, và nên đặt `/admin` +
> `/api/admin` sau VPN hoặc giới hạn IP. Bộ đếm giới hạn IP nằm trong RAM: chạy nhiều bản API thì
> chuyển sang Redis.

</details>

<details>
<summary><b>Phát triển trang quản trị</b></summary>

Mã nguồn ở `backend/admin-web/`, build ra `backend/admin/`; API phục vụ thư mục đó tại `/admin`
(Docker dev mount sẵn, image production tự build trong Dockerfile).

```bash
cd backend/admin-web
npm install
npm run dev     # http://localhost:5173/admin/ — tự tải lại, gọi API qua proxy tới :8080
npm run build   # kiểm tra kiểu + build ra backend/admin
```

</details>

## API

Tất cả nằm dưới `/api` và cần `Authorization: Bearer <jwt>` (trừ đăng ký, đăng nhập). Lỗi trả về dạng
`{"error": "thông báo tiếng Việt"}`.

<details>
<summary><b>Xem toàn bộ endpoint</b></summary>

**Xác thực**

| Method | Path | Mô tả |
|---|---|---|
| POST | `/auth/register` | `{email, password, display_name}` → `{token, refresh_token, user}` |
| POST | `/auth/login` | `{email, password}` → `{token, refresh_token, user}` |
| POST | `/auth/refresh` | `{refresh_token}` → cặp token mới (xoay vòng; dùng lại token cũ = thu hồi mọi phiên) |
| POST | `/auth/logout` | `{refresh_token}` |
| POST | `/auth/password/forgot` | `{email}`: gửi mã 6 số (15 phút, tối đa 3 mã/giờ) |
| POST | `/auth/password/reset` | `{email, code, new_password}` → đăng nhập luôn, đăng xuất máy khác |

**Hồ sơ & an toàn**

| Method | Path | Mô tả |
|---|---|---|
| GET / PATCH / DELETE | `/me` | Xem / sửa hồ sơ (gồm bộ lọc `pref_*`) / xoá tài khoản `{password}` |
| PUT | `/me/location` | `{lat, lng}` |
| POST | `/me/photos` | Multipart `file` (jpg/png/webp ≤ 8MB), tối đa 6 ảnh |
| GET / POST | `/me/verification` | Tư thế cần làm + trạng thái / gửi selfie (multipart `file`, `pose`) |
| GET | `/me/blocks` | Danh sách đã chặn |
| POST / DELETE | `/users/{id}/block` | Chặn / gỡ chặn |
| POST | `/users/{id}/report` | `{reason}`: báo cáo, chặn hai chiều, huỷ kèo |
| GET | `/users/{id}` · `/users/{id}/bouts` | Hồ sơ công khai · lịch sử trận |
| POST / DELETE | `/me/devices` · `/me/devices/{token}` | Đăng ký token push |

**Ghép kèo & trận đấu**

| Method | Path | Mô tả |
|---|---|---|
| GET | `/discover?limit=20` | Đối thủ trong bán kính, hợp cân nặng và bộ lọc; ưu tiên người đã thách đấu mình và đã xác minh, đẩy người hay bỏ kèo xuống cuối |
| POST | `/swipes` | `{target_id, action: fight\|dodge\|challenge}` → `{matched, match_id, opponent}` |
| GET | `/matches` | Danh sách kèo kèm tin nhắn cuối |
| DELETE | `/matches/{id}` | Huỷ kèo |
| GET / POST | `/matches/{id}/messages` | Đọc (`?before=&limit=`) / gửi tin |
| GET / POST | `/matches/{id}/bouts` | Xem / hẹn trận `{discipline, gym_id?, venue?, scheduled_at, rounds, round_minutes}` |
| POST | `/bouts/{id}/respond` | `{accept: bool}` (chỉ người được mời) |
| POST | `/bouts/{id}/cancel` | Huỷ trận |
| POST | `/bouts/{id}/result` | `{winner_id: uuid \| null}` (null = hoà) |
| POST | `/bouts/{id}/review` | `{no_show, sportsmanship 1-5, punctual, comment}` |
| GET | `/leaderboard?scope=all\|nearby&discipline=` | Bảng xếp hạng Elo + hạng của tôi |
| GET | `/gyms?q=&discipline=` | Danh bạ phòng tập, gần nhất trước |
| GET | `/notifications` | `{items, unread}` |
| POST | `/notifications/read` · `/notifications/{id}/read` | Đánh dấu đã đọc |

**Premium**

| Method | Path | Mô tả |
|---|---|---|
| GET | `/me/likes` | Ai đã Chiến / Thách đấu mình mà mình chưa quẹt lại: `{count, locked, fighters}` |
| GET | `/premium` | Bảng giá, chế độ thanh toán, trạng thái gói |
| POST | `/premium/purchase` | `{plan: monthly\|yearly, provider: sandbox\|app_store\|google_play, receipt?}` |
| PUT | `/premium/auto-renew` | `{enabled}` |

**Quản trị & realtime**

| Method | Path | Mô tả |
|---|---|---|
| POST | `/admin/auth/login`, `/admin/auth/verify` | Mật khẩu → mã 2FA → token phiên |
| POST | `/admin/auth/invite`, `…/invite/start`, `…/invite/finish` | Nhận lời mời: đặt mật khẩu, bật 2FA |
| * | `/admin/*` | Cần `Authorization: Bearer <token phiên quản trị>` |
| GET | `/ws?token=<jwt>` | WebSocket: `new_match`, `new_message`, `bout_updated`, `unmatched`, `notification` |

</details>

## Lộ trình

- [x] Quẹt thẻ, kèo, chat realtime, hẹn trận, Elo
- [x] Xác minh danh tính, đánh giá, báo cáo, chặn
- [x] Trang quản trị với 2FA bắt buộc
- [x] Premium với thanh toán thử nghiệm
- [ ] Thanh toán thật qua App Store / Google Play
- [ ] Push thật (APNs / FCM) và gửi email (SES, Resend…)
- [ ] Đăng nhập Google / Apple; passkey cho trang quản trị
- [ ] Lưu ảnh lên S3/R2, Redis pub/sub để chạy nhiều instance API
- [ ] Integration test với `sqlx::test` + Postgres trong CI

## Ghi chú

Dự án trước đây tên là "Đấm Nhau". Mã nguồn vẫn giữ các định danh cũ (package `dam_nhau`, bundle id
`vn.damnhau`, crate `dam-nhau-api`, database `damnhau`) để không phải cài lại app và dữ liệu.
