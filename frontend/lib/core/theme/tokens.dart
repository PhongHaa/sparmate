import 'package:flutter/material.dart';

/// Design tokens của SparMate. Mọi khoảng cách, bo góc, bóng đổ và chuyển động
/// trong UI lấy từ đây. Không viết số trực tiếp trong widget.

/// Khoảng cách theo lưới 4pt.
class AppSpace {
  AppSpace._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Lề ngang chuẩn của màn hình.
  static const double gutter = lg;
}

/// Bo góc. Quy tắc lồng nhau: bo trong = bo ngoài − khoảng đệm.
class AppRadius {
  AppRadius._();

  /// Badge, ô biểu tượng nhỏ.
  static const double xs = 6;

  /// Ô ngày, chip vuông, tooltip.
  static const double sm = 10;

  /// Nhóm danh sách, ô nhập, menu.
  static const double md = 14;

  /// Thẻ nội dung (thẻ trận, panel).
  static const double lg = 20;

  /// Thẻ võ sĩ, bottom sheet, cửa sổ.
  static const double xl = 28;

  /// Nút, chip, thanh điều hướng: luôn bo tròn hoàn toàn.
  static const double pill = 999;

  static BorderRadius all(double r) => BorderRadius.circular(r);
}

/// Ba mức nổi. Bóng nhạt ở nền sáng, đậm hơn ở nền tối để vẫn tách lớp.
class AppShadow {
  AppShadow._();

  /// Thẻ nằm trên nền (thẻ trận, nút tròn).
  static List<BoxShadow> raised(bool dark) => [
        BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.32 : 0.06), blurRadius: 12, offset: const Offset(0, 4)),
      ];

  /// Vật thể nổi hẳn lên (thẻ võ sĩ, thanh điều hướng nổi).
  static List<BoxShadow> floating(bool dark) => [
        BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.5 : 0.14), blurRadius: 28, offset: const Offset(0, 12)),
        BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.2 : 0.04), blurRadius: 4, offset: const Offset(0, 1)),
      ];

  /// Hào quang màu cho nút hành động chính.
  static List<BoxShadow> glow(Color color) => [
        BoxShadow(color: color.withValues(alpha: 0.38), blurRadius: 20, offset: const Offset(0, 8)),
      ];
}

/// Chuyển động: 3 tốc độ, 3 đường cong. Nhanh cho phản hồi chạm,
/// vừa cho thay đổi trạng thái, chậm cho chuyển cảnh.
class AppMotion {
  AppMotion._();

  static const fast = Duration(milliseconds: 150);
  static const base = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 400);

  /// Vào/ra thông thường.
  static const standard = Curves.easeOutCubic;

  /// Vật thể bay đi (quẹt thẻ).
  static const exit = Curves.easeInCubic;

  /// Bật lại vị trí cũ, có nảy nhẹ.
  static const spring = Curves.easeOutBack;

  /// Tỉ lệ thu nhỏ khi nhấn giữ.
  static const pressScale = 0.94;
}

/// Kích thước chạm tối thiểu và kích thước icon.
class AppSize {
  AppSize._();

  /// Vùng chạm tối thiểu theo HIG.
  static const double minTap = 44;

  static const double iconSm = 16;
  static const double iconMd = 22;
  static const double iconLg = 28;
}
