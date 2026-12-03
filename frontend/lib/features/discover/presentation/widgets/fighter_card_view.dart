import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/config/env.dart';
import '../../../../core/constants/fight_labels.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/apple/glass.dart';
import '../../../../core/widgets/apple/tag.dart';
import '../../../../core/widgets/fighter_avatar.dart';
import '../../../../core/widgets/trust_badges.dart';
import '../../domain/fighter_card.dart';

/// Chỉ số hiển thị của một võ sĩ. Bỏ qua chỉ số chưa khai báo
/// để thẻ không đầy dấu "—".
List<(String, String)> fighterMetrics(FighterCard f) => [
      if (f.weightKg != null) ('Cân nặng', '${f.weightKg!.toStringAsFixed(0)} kg'),
      if (f.heightCm != null) ('Chiều cao', '${f.heightCm} cm'),
      ('Thành tích', f.record),
      ('Trình độ', FightLabels.skill(f.skillLevel)),
    ];

/// Thẻ võ sĩ: ảnh/gradient tràn viền, thông tin trên tấm kính tối phía dưới.
class FighterCardView extends StatelessWidget {
  const FighterCardView({super.key, required this.fighter, this.onInfo});

  final FighterCard fighter;

  /// Mở hồ sơ đầy đủ. null = thẻ phía sau, không tương tác.
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    final photo = fighter.photos.isNotEmpty ? fighter.photos.first : null;
    final radius = BorderRadius.circular(AppRadius.xl);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: AppShadow.floating(context.isDark)),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(gradient: FighterAvatar.gradientFor(fighter.id)),
              child: photo != null
                  ? Image.network(Env.media(photo)!, fit: BoxFit.cover, errorBuilder: (_, _, _) => _Monogram(fighter))
                  : _Monogram(fighter),
            ),
            // Lớp tối dần ở đáy để kính và chữ luôn đủ tương phản, kể cả trên ảnh sáng.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.45, 1],
                  colors: [Color(0x00000000), Color(0x59000000)],
                ),
              ),
            ),
            Positioned(
              top: AppSpace.md + 2,
              left: AppSpace.md + 2,
              right: AppSpace.md + 2,
              child: Row(
                children: [
                  if (fighter.challengedMe)
                    const AppTag(
                      icon: CupertinoIcons.bolt_fill,
                      label: 'Thách đấu bạn',
                      color: AppColors.challenge,
                      style: AppTagStyle.glass,
                      large: true,
                    ),
                  const Spacer(),
                  AppTag(
                    icon: CupertinoIcons.rosette,
                    label: '${fighter.elo} · ${FightLabels.rank(fighter.elo)}',
                    color: AppColors.gold,
                    style: AppTagStyle.glass,
                    large: true,
                  ),
                ],
              ),
            ),
            Positioned(
              left: AppSpace.sm + 2,
              right: AppSpace.sm + 2,
              bottom: AppSpace.sm + 2,
              child: Glass(
                tint: const Color(0xFF141416),
                opacity: 0.55,
                blur: 26,
                border: Border.all(color: Colors.white.withValues(alpha: 0.12), width: 0.5),
                borderRadius: BorderRadius.circular(AppRadius.xl - AppSpace.sm - 2),
                padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md + 2, AppSpace.sm, AppSpace.lg),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: Colors.white),
                  child: _Info(fighter: fighter, onInfo: onInfo),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Monogram extends StatelessWidget {
  const _Monogram(this.fighter);
  final FighterCard fighter;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: const Alignment(0, -0.45),
      child: Text(
        FighterAvatar.initials(fighter.displayName),
        style: TextStyle(
          fontFamily: AppleType.family,
          fontSize: 128,
          fontWeight: FontWeight.w800,
          letterSpacing: -6,
          color: Colors.white.withValues(alpha: 0.28),
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.fighter, this.onInfo});
  final FighterCard fighter;
  final VoidCallback? onInfo;

  static const _dim = Color(0xD9FFFFFF);

  @override
  Widget build(BuildContext context) {
    final f = fighter;
    final t = context.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: f.displayName, style: t.headlineMedium!.copyWith(color: Colors.white)),
                      if (f.verified)
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(padding: EdgeInsets.only(left: AppSpace.xs + 2), child: VerifiedBadge(size: 20, onDark: true)),
                        ),
                      if (f.premium)
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(padding: EdgeInsets.only(left: AppSpace.xs), child: PremiumBadge(size: 20, onDark: true)),
                        ),
                      if (f.age != null)
                        TextSpan(
                          text: '  ${f.age}',
                          style: t.titleLarge!.copyWith(color: _dim, fontWeight: FontWeight.w400),
                        ),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (f.distanceKm != null || f.reputation.hasRating || f.reputation.unreliable)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.xxs),
                      child: Row(children: [
                        if (f.distanceKm != null) ...[
                          const Icon(CupertinoIcons.location_fill, size: 13, color: _dim),
                          const SizedBox(width: AppSpace.xs),
                          Text('Cách ${f.distanceKm!.toStringAsFixed(1)} km',
                              style: t.bodySmall!.copyWith(color: _dim).tabular),
                          const SizedBox(width: AppSpace.md),
                        ],
                        ReputationLabel(reputation: f.reputation, color: _dim),
                      ]),
                    ),
                ],
              ),
            ),
            if (onInfo != null)
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size.square(AppSize.minTap),
                onPressed: onInfo,
                child: const Icon(CupertinoIcons.info_circle_fill, color: _dim, size: AppSize.iconLg - 2),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.md),
        Padding(
          padding: const EdgeInsets.only(right: AppSpace.sm),
          child: Row(
            children: [
              for (final (label, value) in fighterMetrics(f)) _Metric(label: label, value: value),
            ],
          ),
        ),
        if (f.disciplines.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          Wrap(
            spacing: AppSpace.xs + 2,
            runSpacing: AppSpace.xs + 2,
            children: [
              for (final d in f.disciplines.take(3))
                AppTag(label: FightLabels.discipline(d), color: const Color(0xFFFFFFFF)),
              if (f.disciplines.length > 3) AppTag(label: '+${f.disciplines.length - 3}', color: const Color(0xFFFFFFFF)),
            ],
          ),
        ],
        if (f.bio.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm + 2),
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.sm),
            child: Text(f.bio, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodyMedium!.copyWith(color: _dim)),
          ),
        ],
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.text.labelSmall!.copyWith(color: Colors.white.withValues(alpha: 0.68))),
          const SizedBox(height: AppSpace.xxs),
          // Thu nhỏ chữ cho vừa cột thay vì cắt ("Chuyên nghiệp" trên điện thoại hẹp).
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: context.text.titleSmall!.copyWith(color: Colors.white).tabular,
            ),
          ),
        ],
      ),
    );
  }
}
