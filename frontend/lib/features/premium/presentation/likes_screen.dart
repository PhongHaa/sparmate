import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/constants/fight_labels.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/apple_button.dart';
import '../../../core/widgets/apple/large_title.dart';
import '../../../core/widgets/apple/toast.dart';
import '../../../core/widgets/fighter_avatar.dart';
import '../../../core/widgets/trust_badges.dart';
import '../../auth/application/auth_controller.dart';
import '../../discover/application/discover_controller.dart';
import '../../discover/data/discover_repository.dart';
import '../../discover/domain/fighter_card.dart';
import '../../discover/presentation/widgets/fighter_detail_sheet.dart';
import '../../discover/presentation/widgets/match_dialog.dart';
import '../../home/home_state.dart';
import '../../matches/application/matches_controller.dart';
import '../application/premium_controller.dart';
import '../domain/premium.dart';

/// "Ai đã Chiến bạn": Premium thấy danh sách và chiến lại ngay; bản thường chỉ thấy số lượng.
class LikesScreen extends ConsumerWidget {
  const LikesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final likes = ref.watch(likesProvider);
    final bg = context.resolve(AppColors.groupedBackground);
    return Scaffold(
      backgroundColor: bg,
      appBar: CupertinoNavigationBar(
        transitionBetweenRoutes: false,
        backgroundColor: bg.withValues(alpha: 0.85),
        border: null,
        middle: const Text('Ai đã Chiến bạn'),
      ),
      body: likes.when(
        loading: () => const Center(child: CupertinoActivityIndicator()),
        error: (e, _) =>
            EmptyState(icon: CupertinoIcons.wifi_exclamationmark, title: 'Không tải được', message: e.toString()),
        data: (r) => RefreshIndicator.adaptive(
          onRefresh: () => ref.refresh(likesProvider.future),
          child: r.locked ? _Locked(count: r.count) : _Grid(result: r),
        ),
      ),
    );
  }
}

/// Bản thường: ô ảnh bị khoá + lời mời nâng cấp. Server không gửi danh sách nên không có gì để lộ.
class _Locked extends StatelessWidget {
  const _Locked({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final secondary = context.resolve(AppColors.secondaryLabel);
    final tiles = count.clamp(4, 6);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, AppSpace.lg, 16, MediaQuery.paddingOf(context).bottom + AppSpace.xxl),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Text(
                  count == 0 ? 'Chưa có ai Chiến bạn' : '$count võ sĩ đã Chiến bạn',
                  textAlign: TextAlign.center,
                  style: context.text.headlineSmall,
                ),
                const SizedBox(height: AppSpace.xs + 2),
                Text(
                  count == 0
                      ? 'Khi có người quẹt Chiến hoặc Thách đấu bạn, Premium cho bạn biết đó là ai.'
                      : 'Nâng cấp Premium để xem họ là ai. Chiến lại là thành kèo ngay.',
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium!.copyWith(color: secondary),
                ),
                const SizedBox(height: AppSpace.xl),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: AppSpace.sm,
                  crossAxisSpacing: AppSpace.sm,
                  childAspectRatio: 0.78,
                  children: [for (var i = 0; i < tiles; i++) _LockedTile(seed: i)],
                ),
                const SizedBox(height: AppSpace.xxl),
                AppleButton(
                  label: 'Xem với Premium',
                  icon: CupertinoIcons.star_circle_fill,
                  onPressed: () => openPremium(context),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LockedTile extends StatelessWidget {
  const _LockedTile({required this.seed});
  final int seed;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppRadius.md),
    child: DecoratedBox(
      decoration: BoxDecoration(gradient: FighterAvatar.gradientFor('locked-$seed')),
      child: Center(
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black.withValues(alpha: 0.22)),
          child: const Icon(CupertinoIcons.lock_fill, size: 17, color: Colors.white),
        ),
      ),
    ),
  );
}

class _Grid extends ConsumerWidget {
  const _Grid({required this.result});
  final LikesResult result;

  /// Quyết định từ hồ sơ: quẹt như ở Đấu trường. Chiến / Thách đấu lại là thành kèo.
  Future<void> _open(BuildContext context, WidgetRef ref, FighterCard f) async {
    final action = await showFighterDetail(context, f);
    if (action == null || !context.mounted) return;
    try {
      final res = await ref.read(discoverRepositoryProvider).swipe(f.id, action);
      if (res.challenges != null) ref.read(challengeQuotaProvider.notifier).set(res.challenges!);
      ref.invalidate(likesProvider);
      ref.invalidate(discoverControllerProvider);
      if (!res.matched || res.matchId == null || !context.mounted) return;
      HapticFeedback.heavyImpact();
      ref.invalidate(matchesProvider);
      final me = ref.read(authControllerProvider).valueOrNull;
      final chat = await showMatchDialog(context, res.opponent ?? f, me: me);
      if (chat == true && context.mounted) openMatch(context, ref, res.matchId!);
    } on ApiException catch (e) {
      if (context.mounted) showErrorToast(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (result.fighters.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          EmptyState(
            icon: CupertinoIcons.flame,
            title: 'Chưa có ai Chiến bạn',
            message: 'Hoàn thiện hồ sơ, thêm ảnh rõ mặt và xác minh danh tính để được chú ý hơn.',
          ),
        ],
      );
    }
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(16, AppSpace.lg, 16, MediaQuery.paddingOf(context).bottom + AppSpace.xxl),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisSpacing: AppSpace.md,
        crossAxisSpacing: AppSpace.md,
        childAspectRatio: 0.72,
      ),
      itemCount: result.fighters.length,
      itemBuilder: (_, i) {
        final f = result.fighters[i];
        return _LikeTile(fighter: f, onTap: () => _open(context, ref, f));
      },
    );
  }
}

class _LikeTile extends StatelessWidget {
  const _LikeTile({required this.fighter, required this.onTap});
  final FighterCard fighter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = fighter;
    final photo = f.photos.firstOrNull;
    final white70 = Colors.white.withValues(alpha: 0.85);
    return Semantics(
      button: true,
      label: '${f.displayName}${f.challengedMe ? ', đã thách đấu bạn' : ''}',
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(gradient: FighterAvatar.gradientFor(f.id)),
                  child: photo == null
                      ? Center(
                          child: Text(
                            FighterAvatar.initials(f.displayName),
                            style: context.text.headlineLarge!.copyWith(color: Colors.white.withValues(alpha: 0.5)),
                          ),
                        )
                      : Image.network(
                          Env.media(photo)!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox(),
                        ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.45, 1],
                      colors: [Color(0x00000000), Color(0xB3000000)],
                    ),
                  ),
                ),
                if (f.challengedMe)
                  Positioned(
                    top: AppSpace.sm,
                    left: AppSpace.sm,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: context.resolve(AppColors.challenge),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(CupertinoIcons.bolt_fill, size: 11, color: Colors.white),
                          const SizedBox(width: 3),
                          Text(
                            'Thách đấu',
                            style: context.text.labelSmall!.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  left: AppSpace.md,
                  right: AppSpace.md,
                  bottom: AppSpace.md,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              f.age == null ? f.displayName : '${f.displayName}, ${f.age}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleSmall!.copyWith(color: Colors.white),
                            ),
                          ),
                          if (f.verified) ...[const SizedBox(width: 3), const VerifiedBadge(size: 14, onDark: true)],
                          if (f.premium) ...[const SizedBox(width: 3), const PremiumBadge(size: 14, onDark: true)],
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        [
                          '${f.elo}',
                          if (f.disciplines.isNotEmpty) FightLabels.discipline(f.disciplines.first),
                          if (f.distanceKm != null) '${f.distanceKm!.toStringAsFixed(f.distanceKm! < 10 ? 1 : 0)} km',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelSmall!.copyWith(color: white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
