import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/config/env.dart';
import '../../../../core/constants/fight_labels.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/apple/alerts.dart';
import '../../../../core/widgets/apple/grouped.dart';
import '../../../../core/widgets/apple/tag.dart';
import '../../../../core/widgets/apple/toast.dart';
import '../../../../core/widgets/fighter_avatar.dart';
import '../../../../core/widgets/trust_badges.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../leaderboard/data/fighters_repository.dart';
import '../../../leaderboard/domain/leaderboard.dart';
import '../../../matches/application/matches_controller.dart';
import '../../../safety/data/safety_repository.dart';
import '../../application/discover_controller.dart';
import '../../domain/fighter_card.dart';
import 'fighter_card_view.dart';
import 'swipe_action_button.dart';

/// Hồ sơ đầy đủ của một võ sĩ ở Đấu trường. Trả về hành động người dùng chọn, hoặc null nếu chỉ đóng.
Future<SwipeAction?> showFighterDetail(BuildContext context, FighterCard fighter) =>
    _showSheet<SwipeAction>(context, _FighterDetail(fighter: fighter, swipeActions: true));

/// Hồ sơ công khai (từ bảng xếp hạng, lịch sử trận, kèo): không có nút quẹt.
Future<void> showFighterProfile(BuildContext context, String userId) =>
    _showSheet<void>(context, _RemoteFighterDetail(userId: userId));

Future<T?> _showSheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => FractionallySizedBox(heightFactor: 0.9, child: child),
    );

class _RemoteFighterDetail extends ConsumerWidget {
  const _RemoteFighterDetail({required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(fighterCardProvider(userId)).when(
          data: (f) => _FighterDetail(fighter: f, swipeActions: false),
          loading: () => const Center(child: CupertinoActivityIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.xxl),
              child: Text(e.toString(), textAlign: TextAlign.center, style: context.text.bodyMedium),
            ),
          ),
        );
  }
}

class _FighterDetail extends ConsumerWidget {
  const _FighterDetail({required this.fighter, required this.swipeActions});
  final FighterCard fighter;
  final bool swipeActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fighter;
    final secondary = context.resolve(AppColors.secondaryLabel);
    final isMe = ref.watch(currentUserIdProvider) == f.id;
    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _Hero(fighter: f)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(0, AppSpace.xl, 0, AppSpace.lg),
                sliver: SliverList.list(children: [
                  if (f.bio.isNotEmpty)
                    GroupedSection(
                      header: 'Giới thiệu',
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(AppSpace.lg),
                          child: Text(f.bio, style: context.text.bodyLarge),
                        ),
                      ],
                    ),
                  _TrustSection(fighter: f),
                  GroupedSection(
                    header: 'Chỉ số',
                    children: [
                      for (final (label, value) in fighterMetrics(f)) GroupedRow(title: label, value: value),
                      GroupedRow(title: 'Tấn đứng', value: FightLabels.stance(f.stance)),
                    ],
                  ),
                  if (f.disciplines.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.xxl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, 7),
                            child: Text('MÔN VÕ', style: context.text.bodySmall!.copyWith(color: secondary, letterSpacing: 0.2)),
                          ),
                          Wrap(
                            spacing: AppSpace.sm,
                            runSpacing: AppSpace.sm,
                            children: [
                              for (final d in f.disciplines)
                                AppTag(label: FightLabels.discipline(d), color: AppColors.accent, large: true),
                            ],
                          ),
                        ],
                      ),
                    ),
                  _HistorySection(fighterId: f.id),
                  if (!isMe) _SafetySection(fighter: f),
                ]),
              ),
            ],
          ),
        ),
        if (swipeActions) _ActionBar(),
      ],
    );
  }
}

/// Đầu trang: album ảnh (chạm hai bên để chuyển), tên, tuổi, khoảng cách, Elo.
class _Hero extends StatefulWidget {
  const _Hero({required this.fighter});
  final FighterCard fighter;

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  var _page = 0;

  void _step(int delta) {
    final n = widget.fighter.photos.length;
    if (n < 2) return;
    final next = (_page + delta).clamp(0, n - 1);
    if (next != _page) {
      HapticFeedback.selectionClick();
      setState(() => _page = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.fighter;
    final photos = f.photos;
    final photo = photos.isEmpty ? null : photos[_page.clamp(0, photos.length - 1)];
    return SizedBox(
      height: photos.isEmpty ? 260 : 380,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(gradient: FighterAvatar.gradientFor(f.id)),
            child: photo == null
                ? null
                : AnimatedSwitcher(
                    duration: AppMotion.fast,
                    child: Image.network(
                      Env.media(photo)!,
                      key: ValueKey(photo),
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      errorBuilder: (_, _, _) => const SizedBox(),
                    ),
                  ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.3, 1],
                colors: [Color(0x00000000), Color(0x99000000)],
              ),
            ),
          ),
          if (photos.length > 1)
            Row(children: [
              Expanded(child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: () => _step(-1))),
              Expanded(child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: () => _step(1))),
            ]),
          // Thanh kéo + vạch chỉ trang nằm trên ảnh nên tự vẽ màu trắng.
          Positioned(
            top: AppSpace.sm,
            left: AppSpace.md,
            right: AppSpace.md,
            child: Column(children: [
              Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              if (photos.length > 1) ...[
                const SizedBox(height: AppSpace.sm),
                Row(children: [
                  for (var i = 0; i < photos.length; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: AppMotion.fast,
                        height: 3,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: i == _page ? 0.95 : 0.35),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                    ),
                ]),
              ],
            ]),
          ),
          Positioned(
            left: AppSpace.xl,
            right: AppSpace.xl,
            bottom: AppSpace.xl,
            child: IgnorePointer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
                    AppTag(
                      icon: CupertinoIcons.rosette,
                      label: '${f.elo} · ${FightLabels.rank(f.elo)}',
                      color: AppColors.gold,
                      style: AppTagStyle.glass,
                      large: true,
                    ),
                    if (f.challengedMe)
                      const AppTag(
                        icon: CupertinoIcons.bolt_fill,
                        label: 'Thách đấu bạn',
                        color: AppColors.challenge,
                        style: AppTagStyle.glass,
                        large: true,
                      ),
                  ]),
                  const SizedBox(height: AppSpace.md),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: f.displayName),
                      if (f.verified)
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: EdgeInsets.only(left: AppSpace.sm),
                            child: VerifiedBadge(size: 22, onDark: true),
                          ),
                        ),
                      if (f.premium)
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: EdgeInsets.only(left: AppSpace.xs + 2),
                            child: PremiumBadge(size: 22, onDark: true),
                          ),
                        ),
                      if (f.age != null)
                        TextSpan(
                          text: '  ${f.age}',
                          style: TextStyle(fontWeight: FontWeight.w400, color: Colors.white.withValues(alpha: 0.85)),
                        ),
                    ]),
                    style: context.text.headlineLarge!.copyWith(color: Colors.white),
                  ),
                  if (f.distanceKm != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.xs),
                      child: Text(
                        'Cách ${f.distanceKm!.toStringAsFixed(1)} km',
                        style: context.text.bodyMedium!.copyWith(color: Colors.white.withValues(alpha: 0.85)).tabular,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Uy tín: xác minh, điểm fair-play, số lần bỏ kèo.
class _TrustSection extends StatelessWidget {
  const _TrustSection({required this.fighter});
  final FighterCard fighter;

  @override
  Widget build(BuildContext context) {
    final r = fighter.reputation;
    return GroupedSection(
      header: 'Uy tín',
      footer: r.unreliable ? 'Võ sĩ này từng bị đối thủ báo không đến trận. Hãy xác nhận kỹ trước khi hẹn.' : null,
      separatorInset: 58,
      children: [
        GroupedRow(
          icon: CupertinoIcons.checkmark_seal_fill,
          iconColor: fighter.verified ? AppColors.info : AppColors.dodge,
          title: fighter.verified ? 'Đã xác minh danh tính' : 'Chưa xác minh danh tính',
        ),
        GroupedRow(
          icon: CupertinoIcons.star_fill,
          iconColor: AppColors.gold,
          title: 'Fair-play',
          value: r.hasRating ? '${r.ratingAvg!.toStringAsFixed(1)}★ · ${r.ratingCount} đánh giá' : 'Chưa có đánh giá',
        ),
        GroupedRow(
          icon: CupertinoIcons.person_crop_circle_badge_xmark,
          iconColor: r.noShowCount > 0 ? AppColors.warning : AppColors.success,
          title: 'Bỏ kèo',
          value: r.noShowCount == 0 ? 'Chưa lần nào' : '${r.noShowCount} lần',
        ),
      ],
    );
  }
}

/// Lịch sử các trận đã chốt kết quả.
class _HistorySection extends ConsumerWidget {
  const _HistorySection({required this.fighterId});
  final String fighterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(boutHistoryProvider(fighterId));
    return history.when(
      loading: () => const Padding(
        padding: EdgeInsets.only(bottom: AppSpace.xxl),
        child: Center(child: CupertinoActivityIndicator()),
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (items) => GroupedSection(
        header: 'Lịch sử trận',
        footer: items.isEmpty ? 'Chưa có trận nào được hai bên xác nhận kết quả.' : null,
        separatorInset: 62,
        children: [
          if (items.isEmpty)
            const GroupedRow(title: 'Chưa có trận'),
          for (final b in items.take(10)) _HistoryRow(item: b),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.item});
  final BoutHistoryItem item;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (item.result) {
      'win' => ('Thắng', AppColors.success),
      'loss' => ('Thua', AppColors.danger),
      _ => ('Hoà', AppColors.dodge),
    };
    final secondary = context.resolve(AppColors.secondaryLabel);
    final delta = item.eloDelta;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm + 2),
      child: Row(children: [
        FighterAvatar(seed: item.opponentId, name: item.opponentName, photoUrl: item.opponentPhoto, radius: 17),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.opponentName, style: context.text.bodyLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              '${FightLabels.discipline(item.discipline)} · ${DateFormat('dd/MM/yyyy').format(item.scheduledAt)}',
              style: context.text.bodySmall!.copyWith(color: secondary),
            ),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          AppTag(label: label, color: color),
          if (delta != null && delta != 0)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'Elo ${delta > 0 ? '+' : ''}$delta',
                style: context.text.labelSmall!.copyWith(color: secondary).tabular,
              ),
            ),
        ]),
      ]),
    );
  }
}

/// Chặn / báo cáo, luôn ở cuối hồ sơ người khác.
class _SafetySection extends ConsumerWidget {
  const _SafetySection({required this.fighter});
  final FighterCard fighter;

  void _afterBlocked(BuildContext context, WidgetRef ref, String message) {
    ref.read(discoverControllerProvider.notifier).drop(fighter.id);
    ref.invalidate(matchesProvider);
    ref.invalidate(leaderboardProvider);
    Navigator.of(context).pop();
    showToast(context, message, icon: CupertinoIcons.hand_raised_fill);
  }

  Future<void> _block(BuildContext context, WidgetRef ref) async {
    final ok = await showAppleConfirm(
      context,
      title: 'Chặn ${fighter.displayName}?',
      message: 'Hai bạn sẽ không thấy nhau nữa, kèo đang có sẽ bị huỷ. Bạn có thể gỡ chặn trong Hồ sơ.',
      confirmLabel: 'Chặn',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(safetyRepositoryProvider).block(fighter.id);
      HapticFeedback.mediumImpact();
      if (context.mounted) _afterBlocked(context, ref, 'Đã chặn ${fighter.displayName}');
    } catch (e) {
      if (context.mounted) showErrorToast(context, e);
    }
  }

  Future<void> _report(BuildContext context, WidgetRef ref) async {
    final reason = await showApplePrompt(
      context,
      title: 'Báo cáo ${fighter.displayName}',
      message: 'Mô tả vấn đề (hồ sơ giả, quấy rối, bạo lực ngoài phòng tập...). Người này cũng sẽ bị chặn.',
      placeholder: 'Lý do',
      confirmLabel: 'Gửi báo cáo',
    );
    if (reason == null || !context.mounted) return;
    try {
      await ref.read(safetyRepositoryProvider).report(fighter.id, reason);
      if (context.mounted) _afterBlocked(context, ref, 'Đã gửi báo cáo và chặn ${fighter.displayName}');
    } catch (e) {
      if (context.mounted) showErrorToast(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GroupedSection(
      header: 'An toàn',
      separatorInset: 58,
      children: [
        GroupedRow(
          icon: CupertinoIcons.hand_raised_fill,
          iconColor: AppColors.danger,
          title: 'Chặn ${fighter.displayName}',
          titleColor: AppColors.danger,
          onTap: () => _block(context, ref),
        ),
        GroupedRow(
          icon: CupertinoIcons.flag_fill,
          iconColor: AppColors.warning,
          title: 'Báo cáo',
          titleColor: AppColors.danger,
          onTap: () => _report(context, ref),
        ),
      ],
    );
  }
}

/// Thanh quyết định cố định ở đáy sheet: cùng 3 nút như màn Đấu trường.
class _ActionBar extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final left = ref.watch(challengeQuotaProvider).valueOrNull?.remaining;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.resolve(AppColors.groupedBackground),
        border: Border(top: BorderSide(color: context.resolve(AppColors.separator), width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
          child: SwipeActionRow(onAction: (a) => Navigator.of(context).pop(a), compact: true, challengesLeft: left),
        ),
      ),
    );
  }
}
