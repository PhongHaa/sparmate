import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/fighter_card.dart';

/// Ba nút quyết định, theo thứ bậc thị giác:
/// Chiến (chính, tô màu thương hiệu, to nhất) > Né (phụ) > Thách đấu (đặc biệt, nhỏ, có hạn mức/ngày).
/// Nút Hoàn tác nhỏ nhất, đứng ngoài cùng bên trái, chỉ sáng khi có lượt để hoàn tác.
class SwipeActionRow extends StatelessWidget {
  const SwipeActionRow({
    super.key,
    required this.onAction,
    this.showShortcuts = false,
    this.compact = false,
    this.showUndo = false,
    this.onUndo,
    this.challengesLeft,
  });

  final ValueChanged<SwipeAction> onAction;

  /// Hiện phím tắt ← ↑ → ⌘Z (màn hình rộng có bàn phím).
  final bool showShortcuts;

  /// Bản nhỏ hơn cho sheet.
  final bool compact;

  /// Có hiện nút Hoàn tác không. [onUndo] null = hiện nhưng mờ.
  final bool showUndo;
  final VoidCallback? onUndo;

  /// Số lượt thách đấu còn lại. null = chưa biết (không hiện số).
  final int? challengesLeft;

  @override
  Widget build(BuildContext context) {
    final k = compact ? 0.86 : 1.0;
    final gap = (compact ? AppSpace.xl : AppSpace.xxl) - (showUndo ? AppSpace.xs : 0);
    final locked = challengesLeft == 0;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (showUndo) ...[
          _SwipeActionButton(
            icon: CupertinoIcons.arrow_uturn_left,
            color: AppColors.warning,
            size: 42 * k,
            label: 'Hoàn tác',
            shortcut: showShortcuts ? '⌘Z' : null,
            onTap: onUndo,
          ),
          SizedBox(width: gap),
        ],
        _SwipeActionButton(
          icon: CupertinoIcons.xmark,
          color: AppColors.dodge,
          size: 58 * k,
          label: 'Né',
          shortcut: showShortcuts ? '←' : null,
          onTap: () => onAction(SwipeAction.dodge),
        ),
        SizedBox(width: gap),
        _SwipeActionButton(
          icon: CupertinoIcons.bolt_fill,
          color: AppColors.challenge,
          size: 46 * k,
          label: locked ? 'Hết lượt' : 'Thách đấu',
          shortcut: showShortcuts ? '↑' : null,
          badge: challengesLeft,
          // Hết lượt vẫn bấm được để nhận lời giải thích, nhưng trông như bị khoá.
          dimmed: locked,
          onTap: () => onAction(SwipeAction.challenge),
        ),
        SizedBox(width: gap),
        _SwipeActionButton(
          icon: CupertinoIcons.flame_fill,
          color: AppColors.fight,
          size: 68 * k,
          label: 'Chiến',
          shortcut: showShortcuts ? '→' : null,
          primary: true,
          onTap: () => onAction(SwipeAction.fight),
        ),
      ],
    );
  }
}

class _SwipeActionButton extends StatefulWidget {
  const _SwipeActionButton({
    required this.icon,
    required this.color,
    required this.size,
    required this.label,
    required this.onTap,
    this.shortcut,
    this.primary = false,
    this.badge,
    this.dimmed = false,
  });

  final IconData icon;
  final Color color;
  final double size;
  final String label;
  final String? shortcut;
  final bool primary;

  /// Số nhỏ ở góc nút (số lượt còn lại).
  final int? badge;

  /// Trông như bị khoá nhưng vẫn bấm được.
  final bool dimmed;

  /// null = vô hiệu hoá.
  final VoidCallback? onTap;

  @override
  State<_SwipeActionButton> createState() => _SwipeActionButtonState();
}

class _SwipeActionButtonState extends State<_SwipeActionButton> {
  var _pressed = false;
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final faded = !enabled || widget.dimmed;
    final color = faded ? context.resolve(AppColors.tertiaryLabel) : context.resolve(widget.color);
    final dark = context.isDark;
    final decoration = widget.primary
        ? BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.brandGradient,
            boxShadow: AppShadow.glow(color),
          )
        : BoxDecoration(
            shape: BoxShape.circle,
            color: context.resolve(AppColors.card),
            border: Border.all(color: context.resolve(AppColors.separator), width: 0.5),
            boxShadow: AppShadow.raised(dark),
          );

    final labelStyle = context.text.labelMedium!.copyWith(
      color: widget.primary
          ? color
          : context.resolve(faded ? AppColors.tertiaryLabel : AppColors.secondaryLabel),
      fontWeight: widget.primary ? FontWeight.w700 : FontWeight.w500,
    );

    Widget circle = Container(
      width: widget.size,
      height: widget.size,
      decoration: decoration,
      child: Icon(
        widget.icon,
        color: widget.primary ? Colors.white : color,
        size: widget.size * (widget.primary ? 0.46 : 0.42),
      ),
    );
    if (widget.badge != null) {
      final badgeColor = widget.badge! > 0 ? context.resolve(widget.color) : context.resolve(AppColors.dodge);
      circle = Stack(
        clipBehavior: Clip.none,
        children: [
          circle,
          Positioned(
            top: -AppSpace.xs,
            right: -AppSpace.xs,
            child: Container(
              constraints: const BoxConstraints(minWidth: 20),
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + 1),
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: context.resolve(AppColors.groupedBackground), width: 2),
              ),
              alignment: Alignment.center,
              child: Text(
                '${widget.badge}',
                style: context.text.labelSmall!.copyWith(color: Colors.white, fontWeight: FontWeight.w700, height: 1).tabular,
              ),
            ),
          ),
        ],
      );
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.badge == null ? widget.label : '${widget.label}, còn ${widget.badge} lượt',
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          onTapUp: enabled
              ? (_) {
                  setState(() => _pressed = false);
                  HapticFeedback.lightImpact();
                  widget.onTap!();
                }
              : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: _pressed ? AppMotion.pressScale : (_hover && enabled ? 1.05 : 1),
                duration: AppMotion.fast,
                curve: AppMotion.standard,
                child: AnimatedOpacity(
                  duration: AppMotion.fast,
                  opacity: enabled ? 1 : 0.5,
                  child: circle,
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.label, style: labelStyle),
                  if (widget.shortcut != null) ...[
                    const SizedBox(width: AppSpace.xs + 2),
                    _Keycap(widget.shortcut!),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Phím tắt dạng phím bấm nhỏ, như trong menu macOS.
class _Keycap extends StatelessWidget {
  const _Keycap(this.key_);
  final String key_;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: 1),
      decoration: BoxDecoration(
        color: context.resolve(AppColors.fill),
        borderRadius: BorderRadius.circular(AppRadius.xs - 2),
        border: Border.all(color: context.resolve(AppColors.separator), width: 0.5),
      ),
      child: Text(
        key_,
        textAlign: TextAlign.center,
        style: context.text.labelSmall!.copyWith(color: context.resolve(AppColors.secondaryLabel), height: 1.3),
      ),
    );
  }
}
