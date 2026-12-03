import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

class BlockedUser {
  const BlockedUser({required this.id, required this.displayName, this.photo, required this.blockedAt});

  final String id;
  final String displayName;
  final String? photo;
  final DateTime blockedAt;

  factory BlockedUser.fromJson(Map<String, dynamic> j) => BlockedUser(
        id: j['id'] as String,
        displayName: j['display_name'] as String,
        photo: j['photo'] as String?,
        blockedAt: DateTime.parse(j['blocked_at'] as String).toLocal(),
      );
}

class SafetyRepository {
  SafetyRepository(this._api);
  final ApiClient _api;

  Future<void> block(String userId) => _api.post('/users/$userId/block');

  Future<void> unblock(String userId) => _api.delete('/users/$userId/block');

  /// Báo cáo luôn kèm chặn.
  Future<void> report(String userId, String reason) => _api.post('/users/$userId/report', {'reason': reason});

  Future<List<BlockedUser>> blocked() async {
    final data = await _api.get('/me/blocks') as List;
    return data.map((e) => BlockedUser.fromJson(e as Map<String, dynamic>)).toList();
  }
}

final safetyRepositoryProvider = Provider<SafetyRepository>(
  (ref) => SafetyRepository(ref.watch(apiClientProvider)),
);

final blockedUsersProvider = FutureProvider.autoDispose<List<BlockedUser>>(
  (ref) => ref.watch(safetyRepositoryProvider).blocked(),
);
