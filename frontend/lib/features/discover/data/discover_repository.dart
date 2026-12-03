import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/fighter_card.dart';

class DiscoverRepository {
  DiscoverRepository(this._api);
  final ApiClient _api;

  Future<List<FighterCard>> fetch({int limit = 20}) async {
    final data = await _api.get('/discover', query: {'limit': limit}) as List;
    return data.map((e) => FighterCard.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<SwipeResult> swipe(String targetId, SwipeAction action) async {
    final data = await _api.post('/swipes', {'target_id': targetId, 'action': action.wire});
    return SwipeResult.fromJson(data as Map<String, dynamic>);
  }

  /// Hoàn tác lượt quẹt gần nhất.
  Future<UndoResult> undo() async =>
      UndoResult.fromJson(await _api.delete('/swipes/last') as Map<String, dynamic>);

  Future<ChallengeQuota> challenges() async =>
      ChallengeQuota.fromJson(await _api.get('/me/challenges') as Map<String, dynamic>);
}

final discoverRepositoryProvider = Provider<DiscoverRepository>(
  (ref) => DiscoverRepository(ref.watch(apiClientProvider)),
);
