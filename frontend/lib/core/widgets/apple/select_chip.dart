import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Chip chọn nhiều kiểu "token" của macOS: viền mảnh khi tắt, nền accent khi bật.
class SelectChip extends StatelessWidget {
  const SelectChip({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs + 3),
          decoration: BoxDecoration(
            color: selected ? accent.withValues(alpha: context.isDark ? 0.3 : 0.14) : context.resolve(AppColors.card),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: selected ? accent : context.resolve(AppColors.separator), width: selected ? 1.2 : 0.8),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (selected) ...[
              Icon(CupertinoIcons.checkmark_alt, size: 14, color: accent),
              const SizedBox(width: AppSpace.xs),
            ],
            Text(
              label,
              style: context.text.bodyMedium!.copyWith(
                color: selected ? accent : context.resolve(AppColors.label),
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Nút icon trên thanh tiêu đề, có chấm số (badge) góc trên phải.
class BadgeIconButton extends StatelessWidget {
  const BadgeIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.count = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final int count;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: count > 0 ? '$tooltip ($count)' : tooltip,
      onPressed: onPressed,
      icon: Badge(
        isLabelVisible: count > 0,
        backgroundColor: context.resolve(AppColors.danger),
        label: Text(count > 99 ? '99+' : '$count'),
        child: Icon(icon, color: context.resolve(AppColors.accent)),
      ),
    );
  }
}
