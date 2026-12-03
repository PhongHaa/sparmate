import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_controller.dart';
import '../data/notifications_repository.dart';
import '../domain/app_notification.dart';

typedef NotificationsState = ({List<AppNotification> items, int unread});

/// Hộp thông báo: tải trang đầu khi đăng nhập, nhận thêm qua WebSocket.
class NotificationsController extends AsyncNotifier<NotificationsState> {
  NotificationsRepository get _repo => ref.read(notificationsRepositoryProvider);

  @override
  Future<NotificationsState> build() async {
    if (ref.watch(currentUserIdProvider) == null) return (items: <AppNotification>[], unread: 0);
    return _repo.list();
  }

  /// Thông báo mới đến qua realtime.
  void push(AppNotification n) {
    final cur = state.valueOrNull;
    if (cur == null || cur.items.any((e) => e.id == n.id)) return;
    state = AsyncData((items: [n, ...cur.items], unread: cur.unread + (n.unread ? 1 : 0)));
  }

  Future<void> markRead(String id) async {
    final cur = state.valueOrNull;
    if (cur == null) return;
    final target = cur.items.where((e) => e.id == id).firstOrNull;
    if (target == null || !target.unread) return;
    state = AsyncData((
      items: [for (final e in cur.items) e.id == id ? e.markedRead() : e],
      unread: (cur.unread - 1).clamp(0, 1 << 30),
    ));
    try {
      final unread = await _repo.markRead(id);
      final now = state.valueOrNull;
      if (now != null) state = AsyncData((items: now.items, unread: unread));
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    final cur = state.valueOrNull;
    if (cur == null || cur.unread == 0) return;
    state = AsyncData((items: [for (final e in cur.items) e.markedRead()], unread: 0));
    try {
      await _repo.markAllRead();
    } catch (_) {
      ref.invalidateSelf();
    }
  }
}

final notificationsProvider =
    AsyncNotifierProvider<NotificationsController, NotificationsState>(NotificationsController.new);

final unreadNotificationsProvider = Provider<int>(
  (ref) => ref.watch(notificationsProvider.select((s) => s.valueOrNull?.unread ?? 0)),
);
