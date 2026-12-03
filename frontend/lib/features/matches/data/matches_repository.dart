import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/bout.dart';
import '../domain/chat_message.dart';
import '../domain/match_summary.dart';

class MatchesRepository {
  MatchesRepository(this._api);
  final ApiClient _api;

  Future<List<MatchSummary>> list() async {
    final data = await _api.get('/matches') as List;
    return data.map((e) => MatchSummary.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> unmatch(String matchId) => _api.delete('/matches/$matchId');

  /// Trả về theo thứ tự cũ -> mới.
  Future<List<ChatMessage>> messages(String matchId, {DateTime? before}) async {
    final data = await _api.get('/matches/$matchId/messages', query: {
      if (before != null) 'before': before.toUtc().toIso8601String(),
    }) as List;
    return data
        .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
        .toList()
        .reversed
        .toList();
  }

  Future<ChatMessage> send(String matchId, String body) async => ChatMessage.fromJson(
        await _api.post('/matches/$matchId/messages', {'body': body}) as Map<String, dynamic>,
      );

  Future<List<Bout>> bouts(String matchId) async {
    final data = await _api.get('/matches/$matchId/bouts') as List;
    return data.map((e) => Bout.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Bout> proposeBout(
    String matchId, {
    required String discipline,
    required String venue,
    String? gymId,
    required DateTime scheduledAt,
    required int rounds,
    required int roundMinutes,
  }) async =>
      Bout.fromJson(await _api.post('/matches/$matchId/bouts', {
        'discipline': discipline,
        'venue': venue,
        'gym_id': ?gymId,
        'scheduled_at': scheduledAt.toUtc().toIso8601String(),
        'rounds': rounds,
        'round_minutes': roundMinutes,
      }) as Map<String, dynamic>);

  Future<Bout> respondBout(String boutId, {required bool accept}) async =>
      Bout.fromJson(await _api.post('/bouts/$boutId/respond', {'accept': accept})
          as Map<String, dynamic>);

  Future<Bout> cancelBout(String boutId) async =>
      Bout.fromJson(await _api.post('/bouts/$boutId/cancel') as Map<String, dynamic>);

  /// [winnerId] = null nghĩa là hoà.
  Future<Bout> reportResult(String boutId, {String? winnerId}) async =>
      Bout.fromJson(await _api.post('/bouts/$boutId/result', {'winner_id': winnerId})
          as Map<String, dynamic>);

  /// Đánh giá đối thủ sau trận. [noShow] = đối thủ không đến (khi đó không chấm sao).
  Future<Bout> reviewBout(
    String boutId, {
    bool noShow = false,
    int? sportsmanship,
    bool? punctual,
    String comment = '',
  }) async =>
      Bout.fromJson(await _api.post('/bouts/$boutId/review', {
        'no_show': noShow,
        'sportsmanship': ?sportsmanship,
        'punctual': ?punctual,
        'comment': comment,
      }) as Map<String, dynamic>);

  Future<void> reportUser(String userId, String reason) =>
      _api.post('/users/$userId/report', {'reason': reason});
}

final matchesRepositoryProvider = Provider<MatchesRepository>(
  (ref) => MatchesRepository(ref.watch(apiClientProvider)),
);
