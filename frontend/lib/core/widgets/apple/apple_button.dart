import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

enum AppleButtonKind { filled, tinted, gray, plain }

/// Nút chuẩn của app. Luôn dạng viên thuốc (bo tròn hoàn toàn), chữ semibold.
/// - filled: hành động chính, tối đa 1 nút/màn.
/// - tinted: hành động phụ nổi bật.
/// - gray: hành động phụ trung tính.
/// - plain: hành động phụ nhẹ nhất (chỉ chữ).
/// Cao 50 (thường) hoặc 34 (small). `destructive` đổi sang màu [AppColors.danger].
class AppleButton extends StatelessWidget {
  const AppleButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = AppleButtonKind.filled,
    this.icon,
    this.color,
    this.loading = false,
    this.expand = true,
    this.small = false,
    this.destructive = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppleButtonKind kind;
  final IconData? icon;
  final Color? color;
  final bool loading;
  final bool expand;
  final bool small;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(destructive ? AppColors.danger : (color ?? AppColors.accent));
    // Nút tô đặc màu thương hiệu dùng brandFill để chữ trắng đủ tương phản ở chế độ tối.
    final fill = destructive || color != null ? accent : context.resolve(AppColors.brandFill);
    final (bg, fg) = switch (kind) {
      AppleButtonKind.filled => (fill, Colors.white),
      AppleButtonKind.tinted => (accent.withValues(alpha: context.isDark ? 0.24 : 0.14), accent),
      AppleButtonKind.gray => (context.resolve(AppColors.fill), accent),
      AppleButtonKind.plain => (Colors.transparent, accent),
    };
    final enabled = onPressed != null && !loading;
    final textStyle = (small ? context.text.titleSmall : context.text.labelLarge)!.copyWith(color: fg);

    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          CupertinoActivityIndicator(color: fg, radius: small ? 7 : 9)
        else ...[
          if (icon != null) ...[Icon(icon, size: small ? AppSize.iconSm : 19, color: fg), const SizedBox(width: AppSpace.xs + 2)],
          Flexible(child: Text(label, style: textStyle, overflow: TextOverflow.ellipsis)),
        ],
      ],
    );

    final button = Opacity(
      opacity: enabled || loading ? 1 : 0.4,
      child: CupertinoButton(
        padding: EdgeInsets.symmetric(horizontal: small ? AppSpace.md + 2 : AppSpace.xl),
        minimumSize: Size(small ? 34 : 50, small ? 34 : 50),
        color: kind == AppleButtonKind.plain ? null : bg,
        disabledColor: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onPressed: enabled ? onPressed : null,
        child: child,
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Nút icon tròn nhỏ trên thanh điều hướng / toolbar.
class AppleIconButton extends StatelessWidget {
  const AppleIconButton({super.key, required this.icon, required this.onPressed, this.tooltip, this.color});

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final button = CupertinoButton(
      padding: const EdgeInsets.all(AppSpace.xs + 2),
      minimumSize: const Size.square(AppSize.minTap),
      onPressed: onPressed,
      child: Icon(icon, size: 23, color: context.resolve(color ?? AppColors.accent)),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
