import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../discover/domain/fighter_card.dart';
import '../domain/leaderboard.dart';

class FightersRepository {
  FightersRepository(this._api);
  final ApiClient _api;

  Future<Leaderboard> leaderboard({required bool nearby, String? discipline}) async {
    final data = await _api.get('/leaderboard', query: {
      'scope': nearby ? 'nearby' : 'all',
      'discipline': ?discipline,
      'limit': 100,
    }) as Map<String, dynamic>;
    return Leaderboard(
      entries: (data['entries'] as List).map((e) => LeaderboardEntry.fromJson(e as Map<String, dynamic>)).toList(),
      me: data['me'] == null ? null : LeaderboardEntry.fromJson(data['me'] as Map<String, dynamic>),
    );
  }

  Future<FighterCard> card(String userId) async =>
      FighterCard.fromJson(await _api.get('/users/$userId') as Map<String, dynamic>);

  Future<List<BoutHistoryItem>> history(String userId) async {
    final data = await _api.get('/users/$userId/bouts', query: {'limit': 30}) as List;
    return data.map((e) => BoutHistoryItem.fromJson(e as Map<String, dynamic>)).toList();
  }
}

final fightersRepositoryProvider = Provider<FightersRepository>(
  (ref) => FightersRepository(ref.watch(apiClientProvider)),
);

/// Bộ lọc bảng xếp hạng đang chọn.
typedef LeaderboardFilter = ({bool nearby, String? discipline});

final leaderboardFilterProvider = StateProvider<LeaderboardFilter>((ref) => (nearby: false, discipline: null));

final leaderboardProvider = FutureProvider.autoDispose<Leaderboard>((ref) {
  final f = ref.watch(leaderboardFilterProvider);
  return ref.watch(fightersRepositoryProvider).leaderboard(nearby: f.nearby, discipline: f.discipline);
});

final fighterCardProvider = FutureProvider.autoDispose.family<FighterCard, String>(
  (ref, id) => ref.watch(fightersRepositoryProvider).card(id),
);

final boutHistoryProvider = FutureProvider.autoDispose.family<List<BoutHistoryItem>, String>(
  (ref, id) => ref.watch(fightersRepositoryProvider).history(id),
);
