import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/realtime/realtime_service.dart';
import '../data/matches_repository.dart';
import '../domain/bout.dart';

/// Các trận đấu tập đã hẹn trong một kèo.
class BoutsController extends AutoDisposeFamilyAsyncNotifier<List<Bout>, String> {
  MatchesRepository get _repo => ref.read(matchesRepositoryProvider);

  @override
  Future<List<Bout>> build(String matchId) async {
    final sub = ref.read(realtimeServiceProvider).events.listen((event) {
      if (event.type != 'bout_updated') return;
      final bout = Bout.fromJson(event.data);
      if (bout.matchId == matchId) _upsert(bout);
    });
    ref.onDispose(sub.cancel);
    return _repo.bouts(matchId);
  }

  Future<void> propose({
    required String discipline,
    required String venue,
    String? gymId,
    required DateTime scheduledAt,
    required int rounds,
    required int roundMinutes,
  }) async {
    _upsert(await _repo.proposeBout(
      arg,
      discipline: discipline,
      venue: venue,
      gymId: gymId,
      scheduledAt: scheduledAt,
      rounds: rounds,
      roundMinutes: roundMinutes,
    ));
  }

  Future<void> respond(String boutId, {required bool accept}) async =>
      _upsert(await _repo.respondBout(boutId, accept: accept));

  Future<void> cancel(String boutId) async => _upsert(await _repo.cancelBout(boutId));

  Future<void> reportResult(String boutId, {String? winnerId}) async =>
      _upsert(await _repo.reportResult(boutId, winnerId: winnerId));

  Future<void> review(
    String boutId, {
    required bool noShow,
    int? sportsmanship,
    bool? punctual,
    String comment = '',
  }) async =>
      _upsert(await _repo.reviewBout(
        boutId,
        noShow: noShow,
        sportsmanship: sportsmanship,
        punctual: punctual,
        comment: comment,
      ));

  void _upsert(Bout bout) {
    final current = [...?state.valueOrNull];
    final i = current.indexWhere((b) => b.id == bout.id);
    if (i >= 0) {
      current[i] = bout;
    } else {
      current.insert(0, bout);
    }
    current.sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
    state = AsyncData(current);
  }
}

final boutsControllerProvider = AsyncNotifierProvider.autoDispose
    .family<BoutsController, List<Bout>, String>(BoutsController.new);
