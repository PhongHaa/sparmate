import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/apple/tag.dart';

/// Minh hoạ vẽ bằng widget thật của app (không dùng ảnh), để giống hệt
/// những gì người dùng sẽ thấy và tự đổi theo sáng/tối.

/// Slide 1: chồng thẻ đang được quẹt phải với con dấu "CHIẾN" + ba hướng quẹt.
class SwipeIllustration extends StatelessWidget {
  const SwipeIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      height: 270,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: -0.08,
            child: const _MiniCard(colors: [Color(0xFF64D2FF), Color(0xFF0A84FF)], initials: 'LT'),
          ),
          Transform.translate(
            offset: const Offset(34, -6),
            child: Transform.rotate(
              angle: 0.14,
              child: Stack(
                children: [
                  const _MiniCard(colors: [Color(0xFFFFB340), Color(0xFFFF7A1A)], initials: 'TS'),
                  Positioned(
                    top: 22,
                    left: 14,
                    child: Transform.rotate(
                      angle: -0.22,
                      child: _Stamp(label: 'CHIẾN', color: context.resolve(AppColors.fight)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Positioned(
            left: -6,
            bottom: 18,
            child: _GestureHint(icon: CupertinoIcons.arrow_left, label: 'Né', color: AppColors.dodge),
          ),
          const Positioned(
            top: -8,
            child: _GestureHint(icon: CupertinoIcons.arrow_up, label: 'Thách đấu', color: AppColors.challenge),
          ),
          const Positioned(
            right: -10,
            bottom: 18,
            child: _GestureHint(icon: CupertinoIcons.arrow_right, label: 'Chiến', color: AppColors.fight),
          ),
        ],
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({required this.colors, required this.initials});
  final List<Color> colors;
  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      height: 220,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: AppShadow.floating(context.isDark),
      ),
      child: Stack(
        children: [
          Center(
            child: Text(
              initials,
              style: TextStyle(
                fontFamily: AppleType.family,
                fontSize: 56,
                fontWeight: FontWeight.w800,
                letterSpacing: -3,
                color: Colors.white.withValues(alpha: 0.3),
              ),
            ),
          ),
          Positioned(
            left: AppSpace.sm,
            right: AppSpace.sm,
            bottom: AppSpace.sm,
            child: Container(
              padding: const EdgeInsets.all(AppSpace.sm + 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(AppRadius.md - 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _bar(70, 10, 0.95),
                  const SizedBox(height: 6),
                  _bar(100, 6, 0.6),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(double w, double h, double a) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: a),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
      );
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + 2, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.2),
        border: Border.all(color: color, width: 2.5),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        label,
        style: TextStyle(fontFamily: AppleType.family, fontSize: 22, fontWeight: FontWeight.w800, color: color, letterSpacing: 1),
      ),
    );
  }
}

class _GestureHint extends StatelessWidget {
  const _GestureHint({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.resolve(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - 2, vertical: 6),
      decoration: BoxDecoration(
        color: context.resolve(AppColors.card),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: AppShadow.raised(context.isDark),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: AppSpace.xs),
          Text(label, style: context.text.labelMedium!.copyWith(color: c, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// Slide 2: một đoạn chat ngắn + thẻ trận đã chốt.
class BoutIllustration extends StatelessWidget {
  const BoutIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final secondary = context.resolve(AppColors.secondaryLabel);
    final accent = context.resolve(AppColors.accent);
    return SizedBox(
      width: 290,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Bubble(text: 'Chủ nhật đấu tập 3 hiệp không?', mine: false),
          const SizedBox(height: AppSpace.xs),
          _Bubble(text: 'Chơi luôn! Mình có găng dư 🥊', mine: true),
          const SizedBox(height: AppSpace.md),
          Container(
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: BoxDecoration(
              color: context.resolve(AppColors.card),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: context.resolve(AppColors.separator), width: 0.5),
              boxShadow: AppShadow.floating(context.isDark),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: context.isDark ? 0.2 : 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Column(children: [
                    Text('CN', style: context.text.labelSmall!.copyWith(color: accent, fontWeight: FontWeight.w700)),
                    Text('8', style: context.text.titleLarge!.copyWith(color: accent, height: 1.1)),
                  ]),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Boxing · 3×3 phút', style: context.text.titleSmall),
                      const SizedBox(height: AppSpace.xxs),
                      Text('08:00 · Saigon Boxing Gym', style: context.text.bodySmall!.copyWith(color: secondary)),
                    ],
                  ),
                ),
                const AppTag(label: 'Đã chốt', color: AppColors.success),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(CupertinoIcons.arrow_up_right, size: 14, color: context.resolve(AppColors.success)),
              const SizedBox(width: AppSpace.xs),
              Text(
                'Thắng +16 Elo',
                style: context.text.labelMedium!.copyWith(color: context.resolve(AppColors.success), fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.mine});
  final String text;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md + 2, vertical: AppSpace.sm),
        decoration: BoxDecoration(
          color: mine ? context.resolve(AppColors.brandFill) : context.resolve(AppColors.incomingBubble),
          borderRadius: BorderRadius.circular(AppRadius.lg - 2),
        ),
        child: Text(
          text,
          style: context.text.bodyMedium!.copyWith(color: mine ? Colors.white : context.resolve(AppColors.label)),
        ),
      ),
    );
  }
}

/// Slide 3: khiên an toàn.
class SafetyIllustration extends StatelessWidget {
  const SafetyIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final success = context.resolve(AppColors.success);
    return SizedBox(
      width: 150,
      height: 150,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Vòng sáng trung tính để không pha màu với nền wallpaper.
          for (final (size, alpha) in [(150.0, 0.35), (116.0, 0.6)])
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.resolve(AppColors.card).withValues(alpha: alpha),
              ),
            ),
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: success,
              boxShadow: AppShadow.glow(success),
            ),
            child: const Icon(CupertinoIcons.checkmark_shield_fill, color: Colors.white, size: 44),
          ),
        ],
      ),
    );
  }
}
