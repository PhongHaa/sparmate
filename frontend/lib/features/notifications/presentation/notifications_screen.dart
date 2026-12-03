import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/layout.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/large_title.dart';
import '../../../core/widgets/fighter_avatar.dart';
import '../../home/home_state.dart';
import '../application/notifications_controller.dart';
import '../domain/app_notification.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  void _open(BuildContext context, WidgetRef ref, AppNotification n) {
    ref.read(notificationsProvider.notifier).markRead(n.id);
    if (n.kind == 'verification') {
      context.pushReplacement('/verification');
    } else if (n.matchId != null) {
      // Màn rộng: đóng trang này rồi chọn kèo trong split view; màn hẹp: thay bằng trang chat.
      if (context.isWide) {
        context.pop();
        openMatch(context, ref, n.matchId!);
      } else {
        context.pushReplacement('/chat/${n.matchId}');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationsProvider);
    final unread = ref.watch(unreadNotificationsProvider);
    final accent = context.resolve(AppColors.accent);

    return Scaffold(
      backgroundColor: context.resolve(AppColors.background),
      appBar: CupertinoNavigationBar(
        transitionBetweenRoutes: false,
        backgroundColor: context.resolve(AppColors.background).withValues(alpha: 0.85),
        border: Border(bottom: BorderSide(color: context.resolve(AppColors.separator), width: 0.5)),
        middle: const Text('Thông báo'),
        trailing: unread == 0
            ? null
            : CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
                onPressed: () => ref.read(notificationsProvider.notifier).markAllRead(),
                child: Text('Đọc tất cả', style: context.text.bodyLarge!.copyWith(color: accent)),
              ),
      ),
      body: state.when(
        loading: () => const Center(child: CupertinoActivityIndicator()),
        error: (e, _) => EmptyState(
          icon: CupertinoIcons.wifi_exclamationmark,
          title: 'Không tải được thông báo',
          message: e.toString(),
          action: CupertinoButton(onPressed: () => ref.invalidate(notificationsProvider), child: const Text('Thử lại')),
        ),
        data: (s) => s.items.isEmpty
            ? const EmptyState(
                icon: CupertinoIcons.bell,
                title: 'Chưa có thông báo',
                message: 'Kèo mới, lời mời đấu, nhắc lịch và kết quả trận sẽ hiện ở đây.',
              )
            : RefreshIndicator.adaptive(
                onRefresh: () => ref.refresh(notificationsProvider.future),
                child: ListView.separated(
                  padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + AppSpace.lg),
                  itemCount: s.items.length,
                  separatorBuilder: (_, _) => Padding(
                    padding: const EdgeInsets.only(left: 76),
                    child: Container(height: 0.5, color: context.resolve(AppColors.separator)),
                  ),
                  itemBuilder: (_, i) => _NotificationTile(
                    n: s.items[i],
                    onTap: () => _open(context, ref, s.items[i]),
                  ),
                ),
              ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.n, required this.onTap});
  final AppNotification n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = n.visual;
    final c = context.resolve(color);
    final secondary = context.resolve(AppColors.secondaryLabel);
    final avatar = n.actorId == null
        ? Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: c.withValues(alpha: 0.16), shape: BoxShape.circle),
            child: Icon(icon, color: c, size: 24),
          )
        : Stack(clipBehavior: Clip.none, children: [
            FighterAvatar(seed: n.actorId!, name: n.actorName ?? '?', photoUrl: n.actorPhoto, radius: 24),
            // Biểu tượng loại thông báo gắn ở góc avatar, như Messages/Instagram.
            Positioned(
              right: -3,
              bottom: -3,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.resolve(AppColors.background), width: 2),
                ),
                child: Icon(icon, size: 11, color: Colors.white),
              ),
            ),
          ]);

    return Material(
      color: n.unread ? context.resolve(AppColors.accent).withValues(alpha: context.isDark ? 0.08 : 0.04) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.md),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            avatar,
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(
                      n.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyLarge!.copyWith(fontWeight: n.unread ? FontWeight.w600 : FontWeight.w500),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Text(relativeTime(n.createdAt), style: context.text.labelSmall!.copyWith(color: secondary)),
                ]),
                const SizedBox(height: 2),
                Text(n.body, maxLines: 3, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium!.copyWith(color: secondary)),
              ]),
            ),
            SizedBox(
              width: 18,
              child: n.unread
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6, left: 8),
                      child: Container(width: 9, height: 9, decoration: BoxDecoration(color: context.resolve(AppColors.info), shape: BoxShape.circle)),
                    )
                  : null,
            ),
          ]),
        ),
      ),
    );
  }
}

/// "Vừa xong", "5 phút", "3 giờ", "Hôm qua", "4 ngày", "12/03".
String relativeTime(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'Vừa xong';
  if (d.inHours < 1) return '${d.inMinutes} phút';
  if (d.inDays < 1) return '${d.inHours} giờ';
  if (d.inDays == 1) return 'Hôm qua';
  if (d.inDays < 7) return '${d.inDays} ngày';
  return DateFormat('dd/MM').format(t);
}
