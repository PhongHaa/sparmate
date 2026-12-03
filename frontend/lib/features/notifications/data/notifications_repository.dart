import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/app_notification.dart';

class NotificationsRepository {
  NotificationsRepository(this._api);
  final ApiClient _api;

  Future<({List<AppNotification> items, int unread})> list({DateTime? before}) async {
    final data = await _api.get('/notifications', query: {
      'limit': 30,
      if (before != null) 'before': before.toUtc().toIso8601String(),
    }) as Map<String, dynamic>;
    return (
      items: (data['items'] as List).map((e) => AppNotification.fromJson(e as Map<String, dynamic>)).toList(),
      unread: data['unread'] as int,
    );
  }

  /// Trả về số chưa đọc còn lại.
  Future<int> markRead(String id) async =>
      ((await _api.post('/notifications/$id/read')) as Map<String, dynamic>)['unread'] as int;

  Future<int> markAllRead() async =>
      ((await _api.post('/notifications/read')) as Map<String, dynamic>)['unread'] as int;
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(apiClientProvider)),
);
