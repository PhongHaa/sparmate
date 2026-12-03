import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/large_title.dart';
import '../../../core/widgets/apple/sliver_nav_bar.dart';
import '../../../core/widgets/fighter_avatar.dart';
import '../../auth/application/auth_controller.dart';
import '../../home/home_state.dart';
import '../../premium/application/premium_controller.dart';
import '../application/matches_controller.dart';
import '../domain/match_summary.dart';

/// Danh sách kèo. Ở split view truyền [onSelect] + [selectedId] để tô sáng dòng đang mở.
class MatchesScreen extends ConsumerWidget {
  const MatchesScreen({super.key, this.selectedId, this.onSelect});

  final String? selectedId;
  final ValueChanged<MatchSummary>? onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matches = ref.watch(matchesProvider);
    final me = ref.watch(currentUserIdProvider);
    final likes = ref.watch(likesProvider).valueOrNull?.count ?? 0;
    void open(MatchSummary m) =>
        onSelect != null ? onSelect!(m) : openMatch(context, ref, m.id, extra: m);

    return Scaffold(
      backgroundColor: context.resolve(onSelect != null ? AppColors.background : AppColors.groupedBackground),
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          AppleSliverNavBar(
            title: 'Kèo',
            background: context.resolve(onSelect != null ? AppColors.background : AppColors.groupedBackground),
            trailing: IconButton(
              tooltip: 'Làm mới',
              onPressed: () {
                ref.invalidate(matchesProvider);
                ref.invalidate(likesProvider);
              },
              icon: Icon(CupertinoIcons.arrow_clockwise, size: 21, color: context.resolve(AppColors.accent)),
            ),
          ),
          CupertinoSliverRefreshControl(onRefresh: () {
            ref.invalidate(likesProvider);
            return ref.refresh(matchesProvider.future);
          }),
          ...matches.when(
            loading: () => [
              const SliverFillRemaining(child: Center(child: CupertinoActivityIndicator())),
            ],
            error: (e, _) => [
              SliverFillRemaining(
                child: EmptyState(icon: CupertinoIcons.wifi_slash, title: 'Không tải được kèo', message: e.toString()),
              ),
            ],
            data: (list) {
              if (list.isEmpty && likes == 0) {
                return [
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: CupertinoIcons.flame,
                      title: 'Chưa có kèo nào',
                      message: 'Ra Đấu trường và quẹt phải những võ sĩ bạn muốn so găng.',
                    ),
                  ),
                ];
              }
              final fresh = list.where((m) => !m.hasMessages).toList();
              final talking = list.where((m) => m.hasMessages).toList();
              return [
                if (fresh.isNotEmpty || likes > 0) ...[
                  const _Header('Kèo mới'),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 104,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        // Ô "Đã Chiến bạn" đứng đầu hàng, như ô Likes của các app hẹn hò.
                        itemCount: fresh.length + (likes > 0 ? 1 : 0),
                        separatorBuilder: (_, _) => const SizedBox(width: 14),
                        itemBuilder: (_, i) {
                          if (likes > 0 && i == 0) return _LikesBubble(count: likes, onTap: () => context.push('/likes'));
                          final m = fresh[i - (likes > 0 ? 1 : 0)];
                          return _NewMatchBubble(match: m, selected: m.id == selectedId, onTap: () => open(m));
                        },
                      ),
                    ),
                  ),
                ],
                if (talking.isNotEmpty) ...[
                  const _Header('Tin nhắn'),
                  SliverList.builder(
                    itemCount: talking.length,
                    itemBuilder: (_, i) => _ConversationRow(
                      match: talking[i],
                      meId: me,
                      selected: talking[i].id == selectedId,
                      showDivider: i < talking.length - 1,
                      onTap: () => open(talking[i]),
                    ),
                  ),
                ],
                if (talking.isEmpty)
                  // Chỉ có kèo mới: thay khoảng trống bằng gợi ý bước tiếp theo.
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: CupertinoIcons.chat_bubble_2,
                      title: 'Chưa có cuộc trò chuyện',
                      message: 'Chạm vào một kèo mới ở trên để gửi lời chào và hẹn trận đấu tập.',
                    ),
                  )
                else
                  SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 24)),
              ];
            },
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: Text(
            text.toUpperCase(),
            style: context.text.bodySmall!.copyWith(
              color: context.resolve(AppColors.secondaryLabel),
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ),
      );
}

/// "N võ sĩ đã Chiến bạn": vòng vàng, mở trang Ai đã Chiến bạn.
class _LikesBubble extends StatelessWidget {
  const _LikesBubble({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$count võ sĩ đã Chiến bạn',
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: SizedBox(
            width: 70,
            child: Column(children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [Color(0xFFFFD25A), Color(0xFFFFB800), Color(0xFFFF8A1F)]),
                ),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: context.resolve(AppColors.background)),
                  child: Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFFB800), Color(0xFFE5361B)],
                      ),
                    ),
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: context.text.titleMedium!.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Đã Chiến',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: context.text.labelMedium!.copyWith(fontWeight: FontWeight.w600),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _NewMatchBubble extends StatelessWidget {
  const _NewMatchBubble({required this.match, required this.selected, required this.onTap});
  final MatchSummary match;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: SizedBox(
          width: 70,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: selected ? null : AppColors.brandGradient,
                  color: selected ? context.resolve(AppColors.brandFill) : null,
                ),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: context.resolve(AppColors.background)),
                  child: FighterAvatar(
                    seed: match.opponentId,
                    name: match.opponentName,
                    photoUrl: match.opponentPhoto,
                    radius: 28,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                match.opponentName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: context.text.labelMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConversationRow extends StatelessWidget {
  const _ConversationRow({
    required this.match,
    required this.meId,
    required this.selected,
    required this.showDivider,
    required this.onTap,
  });

  final MatchSummary match;
  final String? meId;
  final bool selected;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Dòng đang chọn: nền màu nhấn, chữ trắng — như source list của macOS
    final fg = selected ? Colors.white : null;
    final secondary = selected ? Colors.white70 : context.resolve(AppColors.secondaryLabel);
    final mine = match.lastSenderId == meId;
    final time = match.lastMessageAt;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Material(
        color: selected ? context.resolve(AppColors.brandFill) : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
            child: Row(
              children: [
                FighterAvatar(seed: match.opponentId, name: match.opponentName, photoUrl: match.opponentPhoto, radius: 25),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      border: showDivider && !selected
                          ? Border(bottom: BorderSide(color: context.resolve(AppColors.separator), width: 0.5))
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text(
                              match.opponentName,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleMedium!.copyWith(color: fg),
                            ),
                          ),
                          if (time != null)
                            Text(_formatTime(time), style: context.text.bodySmall!.copyWith(color: secondary)),
                          Icon(CupertinoIcons.chevron_forward, size: 14, color: secondary),
                        ]),
                        const SizedBox(height: 2),
                        Text(
                          '${mine ? 'Bạn: ' : ''}${match.lastMessage ?? ''}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodyMedium!.copyWith(color: secondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatTime(DateTime t) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    if (day == today) return DateFormat('HH:mm').format(t);
    if (today.difference(day).inDays == 1) return 'Hôm qua';
    return DateFormat('dd/MM').format(t);
  }
}
