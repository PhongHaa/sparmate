import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'glass.dart';

enum AppTagStyle {
  /// Nền màu nhạt + chữ màu. Dùng trên nền thường (trạng thái trận, môn võ).
  tinted,

  /// Kính tối + chữ trắng. Dùng trên ảnh/gradient (thẻ võ sĩ).
  glass,
}

/// Nhãn nhỏ dạng viên thuốc: trạng thái, môn võ, hạng Elo.
/// Một component duy nhất cho mọi "pill" trong app để cùng cỡ chữ, cùng bo góc.
class AppTag extends StatelessWidget {
  const AppTag({
    super.key,
    required this.label,
    this.icon,
    this.color = AppColors.secondaryLabel,
    this.style = AppTagStyle.tinted,
    this.large = false,
  });

  final String label;
  final IconData? icon;

  /// Màu ngữ nghĩa (vd. [AppColors.success]). Ở kiểu glass chỉ tô icon.
  final Color color;
  final AppTagStyle style;

  /// Cao 30 thay vì 24, dùng trên thẻ võ sĩ để dễ đọc trên ảnh.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = context.resolve(color);
    final glass = style == AppTagStyle.glass;
    final fg = glass ? Colors.white : c;
    final content = Padding(
      padding: EdgeInsets.symmetric(horizontal: large ? AppSpace.md - 2 : AppSpace.sm + 1, vertical: large ? 6 : AppSpace.xs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: large ? 14 : 12, color: c),
            const SizedBox(width: AppSpace.xs),
          ],
          Text(
            label,
            style: context.text.labelMedium!.copyWith(color: fg, fontWeight: FontWeight.w600, height: 1.2).tabular,
          ),
        ],
      ),
    );

    if (glass) {
      return Glass(
        tint: const Color(0xFF141416),
        opacity: 0.42,
        blur: 20,
        border: Border.all(color: Colors.white.withValues(alpha: 0.14), width: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: content,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.withValues(alpha: context.isDark ? 0.22 : 0.13),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: content,
    );
  }
}
