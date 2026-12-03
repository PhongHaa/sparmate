import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/fight_labels.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/large_title.dart';
import '../../../core/widgets/apple/select_chip.dart';
import '../../../core/widgets/fighter_avatar.dart';
import '../../../core/widgets/trust_badges.dart';
import '../../auth/application/auth_controller.dart';
import '../../discover/presentation/widgets/fighter_detail_sheet.dart';
import '../data/fighters_repository.dart';
import '../domain/leaderboard.dart';

class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(leaderboardFilterProvider);
    final board = ref.watch(leaderboardProvider);
    final meId = ref.watch(currentUserIdProvider);
    final hasLocation = ref.watch(authControllerProvider.select((p) => p.valueOrNull?.hasLocation ?? false));
    void setFilter(LeaderboardFilter f) => ref.read(leaderboardFilterProvider.notifier).state = f;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          LargeTitleHeader(
            title: 'Xếp hạng',
            subtitle: filter.discipline == null ? 'Elo toàn môn' : 'Elo · ${FightLabels.discipline(filter.discipline!)}',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.sm),
            child: SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<bool>(
                groupValue: filter.nearby,
                onValueChanged: (v) => setFilter((nearby: v ?? false, discipline: filter.discipline)),
                children: const {
                  false: Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Toàn quốc')),
                  true: Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Gần tôi')),
                },
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.xs),
              children: [
                SelectChip(
                  label: 'Tất cả',
                  selected: filter.discipline == null,
                  onTap: () => setFilter((nearby: filter.nearby, discipline: null)),
                ),
                for (final e in FightLabels.disciplines.entries) ...[
                  const SizedBox(width: AppSpace.sm),
                  SelectChip(
                    label: e.value,
                    selected: filter.discipline == e.key,
                    onTap: () => setFilter((nearby: filter.nearby, discipline: filter.discipline == e.key ? null : e.key)),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: board.when(
              skipLoadingOnRefresh: false,
              loading: () => const Center(child: CupertinoActivityIndicator()),
              error: (e, _) => EmptyState(
                icon: CupertinoIcons.wifi_exclamationmark,
                title: 'Không tải được bảng xếp hạng',
                message: e.toString(),
                action: CupertinoButton(onPressed: () => ref.invalidate(leaderboardProvider), child: const Text('Thử lại')),
              ),
              data: (lb) {
                if (lb.entries.isEmpty) {
                  return EmptyState(
                    icon: CupertinoIcons.chart_bar_alt_fill,
                    title: 'Chưa có ai trên bảng',
                    message: filter.nearby && !hasLocation
                        ? 'Bật vị trí trong Hồ sơ để xem võ sĩ quanh bạn.'
                        : 'Chưa có võ sĩ nào đấu trận chính thức ở mục này.',
                  );
                }
                final podium = lb.entries.length >= 3 ? lb.entries.take(3).toList() : const <LeaderboardEntry>[];
                final rest = lb.entries.skip(podium.length).toList();
                final meVisible = lb.me != null && lb.entries.any((e) => e.id == meId);
                return Stack(children: [
                  RefreshIndicator.adaptive(
                    onRefresh: () => ref.refresh(leaderboardProvider.future),
                    child: ListView(
                      padding: EdgeInsets.only(bottom: bottom + (meVisible ? AppSpace.lg : 88)),
                      children: [
                        if (podium.isNotEmpty) _Podium(entries: podium, meId: meId, showDistance: filter.nearby),
                        if (rest.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                            decoration: BoxDecoration(
                              color: context.resolve(AppColors.card),
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(children: [
                              for (var i = 0; i < rest.length; i++) ...[
                                if (i > 0)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 100),
                                    child: Container(height: 0.5, color: context.resolve(AppColors.separator)),
                                  ),
                                _RankRow(entry: rest[i], isMe: rest[i].id == meId, showDistance: filter.nearby),
                              ],
                            ]),
                          ),
                      ],
                    ),
                  ),
                  if (!meVisible)
                    Positioned(
                      left: AppSpace.lg,
                      right: AppSpace.lg,
                      bottom: bottom + AppSpace.sm,
                      child: _MyRankBar(me: lb.me),
                    ),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}

String _subtitle(LeaderboardEntry e, bool showDistance) => [
      e.record,
      if (e.disciplines.isNotEmpty) FightLabels.discipline(e.disciplines.first),
      if (showDistance && e.distanceKm != null) '${e.distanceKm!.toStringAsFixed(1)} km',
    ].join(' · ');

/// Dòng dưới bục: khoảng cách xuống dòng riêng để "km" không bị gãy lẻ.
String _podiumMeta(LeaderboardEntry e, bool showDistance) {
  final head = [e.record, if (e.disciplines.isNotEmpty) FightLabels.discipline(e.disciplines.first)].join(' · ');
  return showDistance && e.distanceKm != null ? '$head\n${e.distanceKm!.toStringAsFixed(1)} km' : head;
}

/// Top 3 kiểu bục trao giải: hạng 2 · hạng 1 (cao nhất) · hạng 3.
class _Podium extends StatelessWidget {
  const _Podium({required this.entries, required this.meId, required this.showDistance});
  final List<LeaderboardEntry> entries;
  final String? meId;
  final bool showDistance;

  static const _medals = [Color(0xFFF5B700), Color(0xFFA7B1BC), Color(0xFFCD7F4A)];

  @override
  Widget build(BuildContext context) {
    Widget place(int i, double avatar, double block) {
      final e = entries[i];
      final medal = _medals[i];
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => showFighterProfile(context, e.id),
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: medal, width: 2.5)),
                child: FighterAvatar(seed: e.id, name: e.displayName, photoUrl: e.photo, radius: avatar),
              ),
              Positioned(
                bottom: -10,
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: medal,
                    shape: BoxShape.circle,
                    border: Border.all(color: context.resolve(AppColors.background), width: 2),
                  ),
                  child: Text('${e.rank}', style: context.text.labelMedium!.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
            const SizedBox(height: AppSpace.lg),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: Text(
                  e.id == meId ? 'Bạn' : e.displayName,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall!.copyWith(height: 1.2),
                ),
              ),
              if (e.verified) ...[const SizedBox(width: 3), const VerifiedBadge(size: 14)],
              if (e.premium) ...[const SizedBox(width: 2), const PremiumBadge(size: 14)],
            ]),
            Text(
              '${e.elo}',
              style: context.text.titleMedium!.copyWith(color: context.resolve(AppColors.accent), fontWeight: FontWeight.w800).tabular,
            ),
            const SizedBox(height: AppSpace.sm),
            Container(
              height: block,
              margin: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [medal.withValues(alpha: 0.35), medal.withValues(alpha: 0.08)],
                ),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sm)),
              ),
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text(
                _podiumMeta(e, showDistance),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: context.text.labelSmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
              ),
            ),
          ]),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.lg),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        place(1, 30, 56),
        place(0, 38, 80),
        place(2, 30, 40),
      ]),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.entry, required this.isMe, required this.showDistance});
  final LeaderboardEntry entry;
  final bool isMe;
  final bool showDistance;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final accent = context.resolve(AppColors.accent);
    return Material(
      color: isMe ? accent.withValues(alpha: context.isDark ? 0.18 : 0.08) : Colors.transparent,
      child: InkWell(
        onTap: () => showFighterProfile(context, e.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md - 2),
          child: Row(children: [
            SizedBox(
              width: 32,
              child: Text(
                '${e.rank}',
                textAlign: TextAlign.center,
                style: context.text.titleSmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)).tabular,
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            FighterAvatar(seed: e.id, name: e.displayName, photoUrl: e.photo, radius: 20),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(
                      isMe ? '${e.displayName} (bạn)' : e.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyLarge!.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (e.verified) ...[const SizedBox(width: 4), const VerifiedBadge(size: 15)],
                  if (e.premium) ...[const SizedBox(width: 3), const PremiumBadge(size: 15)],
                ]),
                Text(
                  _subtitle(e, showDistance),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
                ),
              ]),
            ),
            Text('${e.elo}', style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.w700).tabular),
          ]),
        ),
      ),
    );
  }
}

/// Thứ hạng của tôi, ghim ở đáy khi tôi không nằm trong danh sách đang xem.
class _MyRankBar extends StatelessWidget {
  const _MyRankBar({required this.me});
  final LeaderboardEntry? me;

  @override
  Widget build(BuildContext context) {
    final secondary = context.resolve(AppColors.secondaryLabel);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
      decoration: BoxDecoration(
        color: context.resolve(AppColors.card),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: context.resolve(AppColors.separator), width: 0.5),
        boxShadow: AppShadow.raised(context.isDark),
      ),
      child: me == null
          ? Row(children: [
              Icon(CupertinoIcons.chart_bar_alt_fill, color: context.resolve(AppColors.accent)),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Text(
                  'Bạn chưa có hạng ở mục này. Đấu và chốt kết quả 1 trận để lên bảng.',
                  style: context.text.bodyMedium!.copyWith(color: secondary),
                ),
              ),
            ])
          : Row(children: [
              Text('#${me!.rank}', style: context.text.titleMedium!.copyWith(color: context.resolve(AppColors.accent), fontWeight: FontWeight.w800).tabular),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Hạng của bạn', style: context.text.bodyLarge!.copyWith(fontWeight: FontWeight.w600)),
                  Text('${me!.record} · ${FightLabels.rank(me!.elo)}', style: context.text.bodySmall!.copyWith(color: secondary)),
                ]),
              ),
              Text('${me!.elo}', style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.w700).tabular),
            ]),
    );
  }
}
