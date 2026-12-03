import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'tokens.dart';

export 'tokens.dart';

/// Bảng màu ngữ nghĩa. Mỗi màu mang đúng một nghĩa, không dùng lẫn:
/// - [brand]: nhận diện + hành động chính (nút chính, tab đang chọn, "Chiến").
/// - [danger]: hành động phá huỷ / lỗi (huỷ kèo, đăng xuất, báo cáo).
/// - [success] / [warning] / [info]: trạng thái (thắng, chờ, hoà).
/// Đều là [CupertinoDynamicColor] nên tự đổi sáng/tối; luôn vẽ qua `context.resolve(...)`.
class AppColors {
  AppColors._();

  /// Đỏ cam "găng đấm". Đạt 4.6:1 trên nền trắng, 5:1 trên thẻ tối.
  static const brand = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFD93A14),
    darkColor: Color(0xFFF5552A),
  );

  /// Nền có chữ/icon trắng phía trên (nút chính, bong bóng tin của mình, thanh tab).
  /// Giữ cùng một độ đậm ở cả hai chế độ để chữ trắng luôn đạt 4.6:1.
  static const brandFill = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFD93A14),
    darkColor: Color(0xFFD93A14),
  );

  /// Màu tô điểm tương tác (chữ link, icon, con trỏ). Chính là [brand].
  static const accent = brand;

  // --- Trạng thái ---
  static const danger = CupertinoColors.systemRed;
  static const success = CupertinoColors.systemGreen;
  static const warning = CupertinoColors.systemOrange;
  static const info = CupertinoColors.systemBlue;

  // --- Ba hành động quẹt: nút, con dấu và phím tắt dùng chung màu ---
  static const fight = brand;
  static const dodge = CupertinoColors.systemGrey;
  static const challenge = CupertinoColors.systemTeal;

  // --- Phụ ---
  static const gold = CupertinoColors.systemYellow;
  static const ember = warning;
  static const indigo = CupertinoColors.systemIndigo;

  static const label = CupertinoColors.label;
  static const secondaryLabel = CupertinoColors.secondaryLabel;
  static const tertiaryLabel = CupertinoColors.tertiaryLabel;
  static const separator = CupertinoColors.separator;
  static const groupedBackground = CupertinoColors.systemGroupedBackground;
  static const card = CupertinoColors.secondarySystemGroupedBackground;
  static const background = CupertinoColors.systemBackground;
  static const fill = CupertinoColors.tertiarySystemFill;
  static const secondaryFill = CupertinoColors.secondarySystemFill;

  /// Bong bóng tin nhắn của đối phương (systemGray5 / systemGray6 tối)
  static const incomingBubble = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFE9E9EB),
    darkColor: Color(0xFF26252A),
  );

  /// Nền sidebar kiểu macOS
  static const sidebar = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFE8E8ED),
    darkColor: Color(0xFF232326),
  );

  static const brandGradient = LinearGradient(
    colors: [Color(0xFFFF8A1F), Color(0xFFE5361B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

extension TextStyleX on TextStyle {
  /// Chữ số cùng độ rộng, dùng cho Elo, thống kê, giờ để số không nhảy.
  TextStyle get tabular => copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

extension AppleContext on BuildContext {
  Color resolve(Color color) => CupertinoDynamicColor.resolve(color, this);
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  TextTheme get text => Theme.of(this).textTheme;
}

/// Thang chữ Apple (SF) ánh xạ vào TextTheme của Material:
/// headlineLarge = Large Title 34, headlineMedium = Title 1 28, headlineSmall = Title 2 22,
/// titleLarge = Title 3 20, titleMedium = Headline 17, bodyLarge = Body 17,
/// bodyMedium = Subheadline 15, bodySmall = Footnote 13, labelSmall = Caption 12.
class AppleType {
  AppleType._();

  static const family = 'Inter';

  static TextStyle _s(double size, FontWeight weight, double tracking, [double height = 1.25]) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: weight,
        letterSpacing: tracking,
        height: height,
      );

  static TextTheme textTheme(Color color) => TextTheme(
        displayLarge: _s(48, FontWeight.w800, -1.4, 1.1),
        displayMedium: _s(40, FontWeight.w800, -1.2, 1.1),
        displaySmall: _s(36, FontWeight.w700, -1.0, 1.1),
        headlineLarge: _s(34, FontWeight.w700, -0.9, 1.15),
        headlineMedium: _s(28, FontWeight.w700, -0.7, 1.2),
        headlineSmall: _s(22, FontWeight.w700, -0.5),
        titleLarge: _s(20, FontWeight.w600, -0.45),
        titleMedium: _s(17, FontWeight.w600, -0.4),
        titleSmall: _s(15, FontWeight.w600, -0.25),
        bodyLarge: _s(17, FontWeight.w400, -0.4, 1.3),
        bodyMedium: _s(15, FontWeight.w400, -0.25, 1.3),
        bodySmall: _s(13, FontWeight.w400, -0.1, 1.3),
        labelLarge: _s(17, FontWeight.w600, -0.4),
        labelMedium: _s(13, FontWeight.w500, -0.1),
        labelSmall: _s(12, FontWeight.w500, 0),
      ).apply(bodyColor: color, displayColor: color);

  static CupertinoTextThemeData cupertino(Color accent) {
    const d = CupertinoTextThemeData();
    TextStyle f(TextStyle s, [double? tracking]) =>
        s.copyWith(fontFamily: family, letterSpacing: tracking ?? s.letterSpacing);
    return CupertinoTextThemeData(
      primaryColor: accent,
      textStyle: f(d.textStyle, -0.4),
      actionTextStyle: f(d.actionTextStyle, -0.4).copyWith(color: accent),
      tabLabelTextStyle: f(d.tabLabelTextStyle, 0),
      navTitleTextStyle: f(d.navTitleTextStyle, -0.4),
      navLargeTitleTextStyle: f(d.navLargeTitleTextStyle, -0.9),
      navActionTextStyle: f(d.navActionTextStyle, -0.4).copyWith(color: accent),
      pickerTextStyle: f(d.pickerTextStyle, -0.4),
      dateTimePickerTextStyle: f(d.dateTimePickerTextStyle, -0.4),
    );
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static Color _r(CupertinoDynamicColor c, Brightness b) => b == Brightness.dark ? c.darkColor : c.color;

  static ThemeData _build(Brightness b) {
    final accent = _r(AppColors.accent, b);
    final label = _r(AppColors.label, b);
    final secondaryLabel = _r(AppColors.secondaryLabel, b);
    final background = _r(AppColors.groupedBackground, b);
    final card = _r(AppColors.card, b);
    final separator = _r(AppColors.separator, b);

    final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: b).copyWith(
      primary: accent,
      onPrimary: Colors.white,
      secondary: _r(AppColors.ember, b),
      surface: card,
      onSurface: label,
      onSurfaceVariant: secondaryLabel,
      surfaceContainerHighest: _r(AppColors.fill, b),
      outline: separator,
      outlineVariant: separator,
      error: _r(AppColors.danger, b),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      fontFamily: AppleType.family,
      textTheme: AppleType.textTheme(label),
      scaffoldBackgroundColor: background,
      splashFactory: NoSplash.splashFactory,
      highlightColor: label.withValues(alpha: 0.06),
      hoverColor: label.withValues(alpha: 0.04),
      dividerTheme: DividerThemeData(color: separator, thickness: 0.5, space: 0.5),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shadowColor: Colors.black.withValues(alpha: 0.25),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        textStyle: AppleType.textTheme(label).bodyLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: _r(AppColors.tertiaryLabel, b),
        dragHandleSize: const Size(36, 5),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(AppRadius.xs)),
        textStyle: TextStyle(fontFamily: AppleType.family, fontSize: 12, color: label),
      ),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: b,
        primaryColor: accent,
        scaffoldBackgroundColor: background,
        barBackgroundColor: b == Brightness.dark ? const Color(0xB81D1D1F) : const Color(0xC7F9F9F9),
        textTheme: AppleType.cupertino(accent),
      ),
    );
  }
}
