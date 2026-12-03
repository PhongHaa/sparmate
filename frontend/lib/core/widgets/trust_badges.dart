import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../features/profile/domain/my_profile.dart';
import '../theme/app_theme.dart';

/// Dấu xác minh danh tính, đặt ngay sau tên.
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.size = 18, this.onDark = false});

  final double size;

  /// Trên ảnh/gradient: thêm nền trắng tròn để dấu không chìm.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(CupertinoIcons.checkmark_seal_fill, size: size, color: context.resolve(AppColors.info));
    return Semantics(
      label: 'Đã xác minh danh tính',
      child: Tooltip(
        message: 'Đã xác minh danh tính',
        child: onDark
            ? DecoratedBox(
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Padding(padding: const EdgeInsets.all(1), child: icon),
              )
            : icon,
      ),
    );
  }
}

/// Huy hiệu SparMate Premium: vương miện vàng, đặt sau tên (sau dấu xác minh nếu có).
class PremiumBadge extends StatelessWidget {
  const PremiumBadge({super.key, this.size = 18, this.onDark = false});

  final double size;
  final bool onDark;

  static const gold = Color(0xFFFFB800);

  @override
  Widget build(BuildContext context) {
    final icon = Icon(CupertinoIcons.star_circle_fill, size: size, color: gold);
    return Semantics(
      label: 'Thành viên Premium',
      child: Tooltip(
        message: 'Thành viên Premium',
        child: onDark
            ? DecoratedBox(
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Padding(padding: const EdgeInsets.all(1), child: icon),
              )
            : icon,
      ),
    );
  }
}

/// Uy tín ngắn gọn: "★ 4.8 (12)" hoặc cảnh báo "Bỏ kèo 2 lần". Không có gì thì không hiện.
class ReputationLabel extends StatelessWidget {
  const ReputationLabel({super.key, required this.reputation, this.color, this.style});

  final Reputation reputation;

  /// Màu chữ chính (vd. trắng mờ trên thẻ ảnh).
  final Color? color;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final r = reputation;
    final base = (style ?? context.text.bodySmall!).tabular;
    if (r.unreliable) {
      final warn = context.resolve(AppColors.warning);
      return Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(CupertinoIcons.exclamationmark_triangle_fill, size: 13, color: warn),
        const SizedBox(width: AppSpace.xs),
        Text('Bỏ kèo ${r.noShowCount} lần', style: base.copyWith(color: warn, fontWeight: FontWeight.w600)),
      ]);
    }
    if (!r.hasRating) return const SizedBox.shrink();
    final gold = context.resolve(AppColors.gold);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(CupertinoIcons.star_fill, size: 13, color: gold),
      const SizedBox(width: AppSpace.xs),
      Text(
        '${r.ratingAvg!.toStringAsFixed(1)} (${r.ratingCount})',
        style: base.copyWith(color: color ?? context.resolve(AppColors.secondaryLabel)),
      ),
    ]);
  }
}
