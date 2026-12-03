import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

class PillNavItem {
  const PillNavItem({required this.icon, required this.activeIcon, required this.label, this.badge = 0});

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badge;
}

/// Thanh điều hướng dạng viên thuốc nổi:
/// tab đang chọn bung thành pill trắng (icon + nhãn), các tab còn lại chỉ có icon.
class PillNavBar extends StatelessWidget {
  const PillNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.color,
  });

  final List<PillNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Màu nền thanh. Mặc định là màu nhấn của app.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final barColor = context.resolve(color ?? AppColors.brandFill);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                boxShadow: [
                  ...AppShadow.glow(barColor),
                  ...AppShadow.raised(context.isDark),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  for (var i = 0; i < items.length; i++)
                    _PillTab(
                      item: items[i],
                      selected: i == currentIndex,
                      barColor: barColor,
                      onTap: () {
                        if (i != currentIndex) HapticFeedback.selectionClick();
                        onTap(i);
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillTab extends StatelessWidget {
  const _PillTab({required this.item, required this.selected, required this.barColor, required this.onTap});

  final PillNavItem item;
  final bool selected;
  final Color barColor;
  final VoidCallback onTap;

  static const _duration = AppMotion.base;
  static const _curve = AppMotion.standard;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? barColor : Colors.white.withValues(alpha: 0.85);
    Widget icon = Icon(selected ? item.activeIcon : item.icon, size: 22, color: fg);
    if (item.badge > 0) {
      icon = Badge(
        label: Text('${item.badge}'),
        backgroundColor: selected ? barColor : Colors.white,
        textColor: selected ? Colors.white : barColor,
        offset: const Offset(8, -6),
        child: icon,
      );
    }

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: AnimatedContainer(
            duration: _duration,
            curve: _curve,
            height: 44,
            padding: EdgeInsets.symmetric(horizontal: selected ? 16 : 12),
            decoration: BoxDecoration(
              color: selected ? Colors.white : Colors.white.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                AnimatedSize(
                  duration: _duration,
                  curve: _curve,
                  child: selected
                      ? Padding(
                          // Chừa chỗ cho badge để không đè lên nhãn.
                          padding: EdgeInsets.only(left: item.badge > 0 ? 16 : 8),
                          child: Text(
                            item.label,
                            maxLines: 1,
                            style: context.text.titleSmall!.copyWith(color: barColor, fontWeight: FontWeight.w700),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
