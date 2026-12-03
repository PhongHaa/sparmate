import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/fight_labels.dart';
import '../../core/layout.dart';
import '../../core/realtime/realtime_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/apple/app_icon.dart';
import '../../core/widgets/apple/glass.dart';
import '../../core/widgets/apple/large_title.dart';
import '../../core/widgets/apple/pill_nav_bar.dart';
import '../../core/widgets/apple/toast.dart';
import '../../core/widgets/fighter_avatar.dart';
import '../auth/application/auth_controller.dart';
import '../discover/presentation/discover_screen.dart';
import '../leaderboard/presentation/leaderboard_screen.dart';
import '../matches/application/matches_controller.dart';
import '../matches/presentation/chat_screen.dart';
import '../matches/presentation/matches_screen.dart';
import '../notifications/application/notifications_controller.dart';
import '../notifications/domain/app_notification.dart';
import '../profile/data/profile_repository.dart';
import '../profile/presentation/profile_screen.dart';
import 'home_state.dart';

class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(realtimeEventsProvider, (_, next) {
      final event = next.valueOrNull;
      if (event == null) return;
      switch (event.type) {
        case 'new_match':
          ref.invalidate(matchesProvider);
          final name = (event.data['opponent'] as Map?)?['display_name'] ?? 'Ai đó';
          showToast(context, 'Kèo mới với $name!', icon: CupertinoIcons.flame_fill);
        case 'unmatched':
          ref.invalidate(matchesProvider);
          if (ref.read(selectedMatchProvider) == event.data['match_id']) {
            ref.read(selectedMatchProvider.notifier).state = null;
          }
        case 'new_message':
          ref.invalidate(matchesProvider);
        case 'notification':
          final n = AppNotification.fromJson(event.data);
          ref.read(notificationsProvider.notifier).push(n);
          if (n.kind == 'verification') {
            // Kết quả xác minh đổi dấu tích trên hồ sơ: tải lại hồ sơ.
            ref.read(profileRepositoryProvider).me().then(
                  (p) => ref.read(authControllerProvider.notifier).setProfile(p),
                  onError: (_) {},
                );
          }
          // Kèo mới đã có toast riêng ở trên.
          if (n.kind != 'match') {
            final (icon, color) = n.visual;
            showToast(context, n.body, icon: icon, color: color);
          }
      }
    });

    return context.isWide ? const _WideLayout() : const _CompactLayout();
  }
}

int _newMatchCount(WidgetRef ref) =>
    ref.watch(matchesProvider).valueOrNull?.where((m) => !m.hasMessages).length ?? 0;

// ───────────────────────── iPhone / cửa sổ hẹp ─────────────────────────

class _CompactLayout extends ConsumerWidget {
  const _CompactLayout();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(homeTabProvider);
    final badge = _newMatchCount(ref);
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: tab.index,
        children: const [DiscoverScreen(), MatchesScreen(), LeaderboardScreen(), ProfileScreen()],
      ),
      bottomNavigationBar: PillNavBar(
        currentIndex: tab.index,
        onTap: (i) => ref.read(homeTabProvider.notifier).state = HomeTab.values[i],
        items: [
          const PillNavItem(icon: CupertinoIcons.flame, activeIcon: CupertinoIcons.flame_fill, label: 'Đấu trường'),
          PillNavItem(
            icon: CupertinoIcons.chat_bubble_2,
            activeIcon: CupertinoIcons.chat_bubble_2_fill,
            label: 'Kèo',
            badge: badge,
          ),
          const PillNavItem(
            icon: CupertinoIcons.chart_bar,
            activeIcon: CupertinoIcons.chart_bar_fill,
            label: 'Xếp hạng',
          ),
          const PillNavItem(
            icon: CupertinoIcons.person_crop_circle,
            activeIcon: CupertinoIcons.person_crop_circle_fill,
            label: 'Hồ sơ',
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── macOS / cửa sổ rộng ─────────────────────────

class _WideLayout extends ConsumerWidget {
  const _WideLayout();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(homeTabProvider);
    final separator = context.resolve(AppColors.separator);
    return Scaffold(
      body: Row(
        children: [
          const SizedBox(width: 250, child: _Sidebar()),
          Container(width: 0.5, color: separator),
          Expanded(
            child: IndexedStack(
              index: tab.index,
              children: const [
                DiscoverScreen(),
                _MatchesSplitView(),
                _CenteredPane(child: LeaderboardScreen()),
                _CenteredPane(child: ProfileScreen()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CenteredPane extends StatelessWidget {
  const _CenteredPane({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: context.resolve(AppColors.groupedBackground),
        child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: child)),
      );
}

/// Danh sách kèo bên trái + hội thoại bên phải, như app Messages trên Mac.
class _MatchesSplitView extends ConsumerWidget {
  const _MatchesSplitView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedMatchProvider);
    return Row(
      children: [
        SizedBox(
          width: 340,
          child: MatchesScreen(
            selectedId: selected,
            onSelect: (m) => ref.read(selectedMatchProvider.notifier).state = m.id,
          ),
        ),
        Container(width: 0.5, color: context.resolve(AppColors.separator)),
        Expanded(
          child: selected == null
              ? ColoredBox(
                  color: context.resolve(AppColors.background),
                  child: const EmptyState(
                    icon: CupertinoIcons.chat_bubble_2,
                    title: 'Chọn một kèo',
                    message: 'Chọn đối thủ ở danh sách bên trái để nhắn tin và hẹn trận.',
                  ),
                )
              : ChatScreen(
                  key: ValueKey(selected),
                  matchId: selected,
                  embedded: true,
                  onClosed: () => ref.read(selectedMatchProvider.notifier).state = null,
                ),
        ),
      ],
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(homeTabProvider);
    final me = ref.watch(authControllerProvider).valueOrNull;
    final badge = _newMatchCount(ref);
    void go(HomeTab t) => ref.read(homeTabProvider.notifier).state = t;

    return Glass(
      blur: 40,
      tint: context.resolve(AppColors.sidebar),
      opacity: 0.92,
      border: const Border(),
      child: SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 18, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(children: [
                  const AppIconMark(size: 30),
                  const SizedBox(width: 10),
                  Text('SparMate', style: context.text.titleMedium),
                ]),
              ),
              const SizedBox(height: 22),
              _SidebarHeading('Thi đấu'),
              _SidebarItem(
                icon: CupertinoIcons.flame,
                label: 'Đấu trường',
                selected: tab == HomeTab.discover,
                onTap: () => go(HomeTab.discover),
              ),
              _SidebarItem(
                icon: CupertinoIcons.chat_bubble_2,
                label: 'Kèo',
                badge: badge,
                selected: tab == HomeTab.matches,
                onTap: () => go(HomeTab.matches),
              ),
              _SidebarItem(
                icon: CupertinoIcons.chart_bar,
                label: 'Xếp hạng',
                selected: tab == HomeTab.leaderboard,
                onTap: () => go(HomeTab.leaderboard),
              ),
              const SizedBox(height: 14),
              _SidebarHeading('Tài khoản'),
              _SidebarItem(
                icon: CupertinoIcons.person_crop_circle,
                label: 'Hồ sơ võ sĩ',
                selected: tab == HomeTab.profile,
                onTap: () => go(HomeTab.profile),
              ),
              _SidebarItem(
                icon: CupertinoIcons.gear,
                label: 'Cài đặt',
                selected: false,
                onTap: () => context.push('/settings'),
              ),
              const Spacer(),
              if (me != null)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: context.resolve(AppColors.card).withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Row(children: [
                    FighterAvatar(seed: me.id, name: me.displayName, photoUrl: me.photos.firstOrNull, radius: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(me.displayName, style: context.text.titleSmall, overflow: TextOverflow.ellipsis),
                        Text(
                          '${FightLabels.rank(me.elo)} · ${me.elo}',
                          style: context.text.labelSmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
                        ),
                      ]),
                    ),
                  ]),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarHeading extends StatelessWidget {
  const _SidebarHeading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
        child: Text(
          text,
          style: context.text.labelSmall!.copyWith(
            color: context.resolve(AppColors.tertiaryLabel),
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: selected ? accent.withValues(alpha: context.isDark ? 0.28 : 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(children: [
              Icon(icon, size: 19, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: context.text.bodyMedium!.copyWith(fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
                ),
              ),
              if (badge > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(color: context.resolve(AppColors.secondaryFill), borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Text('$badge', style: context.text.labelSmall),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
