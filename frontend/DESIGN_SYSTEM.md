# Design System — SparMate

Phong cách Apple HIG (iOS/macOS): chữ Inter, màu hệ thống, kính mờ, danh sách nhóm bo góc.
Token nằm ở `lib/core/theme/` (`tokens.dart`, `app_theme.dart`), component nằm ở `lib/core/widgets/apple/`.

**Quy tắc số 1:** không viết thẳng số hay mã màu trong widget. Dùng token. Nếu thiếu token, thêm vào `tokens.dart` trước.

## Màu

Mỗi màu mang đúng một nghĩa. Tất cả là `CupertinoDynamicColor`, luôn vẽ qua `context.resolve(...)`.

| Token | Dùng cho | Không dùng cho |
|---|---|---|
| `brand` / `accent` | Chữ link, icon tương tác, tab đang chọn, con trỏ | Nền có chữ trắng (dùng `brandFill`) |
| `brandFill` | Nền có chữ/icon trắng: nút chính, bong bóng tin của mình, thanh tab | Chữ trên nền thường |
| `brandGradient` | Nút "Chiến", icon app, viền avatar kèo mới | Nền diện tích lớn |
| `danger` | Huỷ kèo, huỷ trận, đăng xuất, báo cáo, lỗi, "Thua" | Hành động tích cực |
| `success` | Thắng, "Đã chốt", toast thành công | Hành động "Chiến" |
| `warning` | "Chờ nhận", tranh chấp, thua trận | |
| `info` | Hoà, "Đã đấu", icon cài đặt | |
| `fight` / `dodge` / `challenge` | Ba hành động quẹt: nút, con dấu, phím tắt | Trạng thái |

Tương phản (WCAG):
- `brand`: 4.6:1 trên nền trắng, 5.0:1 trên thẻ tối.
- Chữ trắng trên `brandFill`: 4.6:1 ở cả hai chế độ.

## Chữ

Font Inter, thang Apple ánh xạ vào `TextTheme`:

| Style | Cỡ | Dùng cho |
|---|---|---|
| `headlineLarge` | 34 / 700 | Large title, tên trên hồ sơ |
| `headlineMedium` | 28 / 700 | Tên trên thẻ võ sĩ |
| `titleLarge` | 20 / 600 | Số lớn (ngày, thống kê) |
| `titleMedium` | 17 / 600 | Tiêu đề thẻ, tiêu đề sheet |
| `bodyLarge` | 17 / 400 | Nội dung, tin nhắn, dòng danh sách |
| `bodyMedium` | 15 / 400 | Tiểu sử, mô tả |
| `bodySmall` | 13 / 400 | Ghi chú, footer nhóm |
| `labelMedium` | 13 / 500 | Nhãn nút phụ, tag |
| `labelSmall` | 12 / 500 | **Cỡ nhỏ nhất được phép** |

- Số (Elo, thống kê, giờ, khoảng cách) thêm `.tabular` để chữ số không nhảy.
- Không viết hoa nhãn dài có dấu. Chỉ viết hoa header nhóm (kiểu Settings).

## Khoảng cách: `AppSpace` (lưới 4pt)

`xxs 2 · xs 4 · sm 8 · md 12 · lg 16 · xl 20 · xxl 24 · xxxl 32`. Lề ngang màn hình dùng `gutter` (16).

## Bo góc: `AppRadius`

| Token | Giá trị | Dùng cho |
|---|---|---|
| `xs` | 6 | Badge, phím tắt |
| `sm` | 10 | Ô ngày, dòng chọn trong danh sách |
| `md` | 14 | Nhóm danh sách, ô nhập, menu |
| `lg` | 20 | Thẻ nội dung, hộp thoại |
| `xl` | 28 | Thẻ võ sĩ, bottom sheet |
| `pill` | 999 | **Mọi nút**, tag, chip, ô soạn tin, thanh tab |

Khi lồng nhau: bo trong = bo ngoài − khoảng đệm (vd. kính trong thẻ võ sĩ = 28 − 10).

## Độ nổi: `AppShadow`

- `raised`: thẻ trận, nút tròn phụ.
- `floating`: thẻ võ sĩ, thanh tab nổi.
- `glow(color)`: chỉ cho một hành động chính trên màn (nút "Chiến", thanh tab).

## Chuyển động: `AppMotion`

| Token | Thời lượng | Dùng cho |
|---|---|---|
| `fast` | 150ms | Phản hồi chạm, hiện/ẩn nút gửi |
| `base` | 250ms | Đổi tab, thẻ bay đi, toast |
| `slow` | 400ms | Hộp thoại "Kèo đã chốt" |

Đường cong:
- `standard` (easeOutCubic): mặc định.
- `exit` (easeInCubic): vật bay ra khỏi màn.
- `spring` (easeOutBack): thẻ bật về chỗ cũ.

Khi nhấn, nút thu về `pressScale` (0.94).

## Component

| Component | Khi nào dùng |
|---|---|
| `AppleButton` | Mọi nút có chữ. `filled` tối đa 1 nút/màn, `tinted` cho hành động phụ nổi bật, `gray` cho hành động trung tính, `plain` cho hành động hiếm (huỷ). `destructive` đổi sang `danger`. |
| `AppTag` | Nhãn nhỏ: trạng thái trận, môn võ, Elo. Dùng `tinted` trên nền thường, `glass` trên ảnh. |
| `GroupedSection` + `GroupedRow` | Danh sách cài đặt / chỉ số. |
| `Glass` | Lớp kính mờ (thanh soạn tin, panel trên ảnh). |
| `PillNavBar` | Thanh tab trên điện thoại (< 900px). Màn rộng dùng sidebar. |
| `SwipeActionRow` | Bộ ba Né / Thách đấu / Chiến, dùng ở Đấu trường và sheet hồ sơ. |
| `showToast` / `showAppleConfirm` | Phản hồi nhanh / xác nhận hành động nguy hiểm. |

## Nguyên tắc UX

1. **Thứ bậc theo tần suất.** Hành động hay dùng thì to và tô màu ("Chiến"). Hành động hiếm và nguy hiểm thì nhỏ, chỉ có chữ ("Huỷ lời mời").
2. **Một màu, một nghĩa.** Nút và con dấu của cùng một hành động dùng chung màu. Đỏ nguy hiểm không trùng với màu thương hiệu.
3. **Không hiển thị dữ liệu rỗng.** Ẩn chỉ số chưa khai báo thay vì hiện "—".
4. **Cho xem trước khi quyết định.** Chạm vào thẻ (hoặc nút ⓘ) để mở hồ sơ đầy đủ, quyết định ngay trong sheet.
5. **Gợi ý bước tiếp theo.** Màn trống luôn có một lời giải thích và một nút hành động.
6. **Vùng chạm tối thiểu 44pt** (`AppSize.minTap`). Icon-only phải có `tooltip` hoặc `semanticLabel`.
7. **Phản hồi xúc giác.** Rung nhẹ khi đổi tab, khi bấm nút quyết định, và khi kéo thẻ qua ngưỡng quẹt.
