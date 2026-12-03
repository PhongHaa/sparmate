import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Vật liệu "vibrancy" của macOS: làm mờ nội dung phía sau + phủ màu trong mờ + viền mảnh.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    this.blur = 30,
    this.opacity,
    this.tint,
    this.border,
    this.padding,
    this.shadow = false,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final double blur;
  final double? opacity;

  /// Ép màu phủ (vd. luôn tối khi đặt trên ảnh). Mặc định theo sáng/tối.
  final Color? tint;

  /// null = viền mảnh mặc định; truyền `Border()` để bỏ viền.
  final BoxBorder? border;
  final EdgeInsetsGeometry? padding;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final dark = tint == null ? context.isDark : tint!.computeLuminance() < 0.5;
    final base = tint ?? (dark ? const Color(0xFF1E1E20) : const Color(0xFFF7F7F8));
    final edge = (dark ? Colors.white : Colors.black).withValues(alpha: dark ? 0.12 : 0.07);

    Widget content = ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: base.withValues(alpha: opacity ?? (dark ? 0.62 : 0.72)),
            borderRadius: borderRadius,
            border: border ?? Border.all(color: edge, width: 0.5),
          ),
          child: padding == null ? child : Padding(padding: padding!, child: child),
        ),
      ),
    );

    if (shadow) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.45 : 0.14), blurRadius: 30, offset: const Offset(0, 12)),
          ],
        ),
        child: content,
      );
    }
    return content;
  }
}

/// Hình nền mềm kiểu hình nền macOS: vài khối màu lớn được làm nhoè.
class Wallpaper extends StatelessWidget {
  const Wallpaper({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final base = dark ? const Color(0xFF120B10) : const Color(0xFFFFF3EE);
    final blobs = dark
        ? const [Color(0xFF7A1020), Color(0xFF8A3A00), Color(0xFF3A1458)]
        : const [Color(0xFFFFB3A8), Color(0xFFFFD199), Color(0xFFF7B8D9)];
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: base),
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 90, sigmaY: 90, tileMode: TileMode.decal),
          child: Stack(
            children: [
              _blob(const Alignment(-1.1, -1.0), 520, blobs[0]),
              _blob(const Alignment(1.2, -0.2), 480, blobs[1]),
              _blob(const Alignment(-0.3, 1.2), 560, blobs[2]),
            ],
          ),
        ),
        child,
      ],
    );
  }

  Widget _blob(Alignment a, double size, Color color) => Align(
        alignment: a,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      );
}
