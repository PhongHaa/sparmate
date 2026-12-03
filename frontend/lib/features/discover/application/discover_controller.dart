import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_controller.dart';
import '../data/discover_repository.dart';
import '../domain/fighter_card.dart';

/// Lượt quẹt gần nhất còn hoàn tác được (chưa thành kèo).
typedef LastSwipe = ({FighterCard card, SwipeAction action});

final lastSwipeProvider = StateProvider<LastSwipe?>((ref) {
  ref.watch(currentUserIdProvider); // đổi tài khoản thì xoá
  return null;
});

/// Hạn mức thách đấu. Cập nhật từ kết quả mỗi lượt quẹt/hoàn tác, không cần gọi lại API.
class ChallengeQuotaController extends AsyncNotifier<ChallengeQuota> {
  @override
  Future<ChallengeQuota> build() {
    ref.watch(currentUserIdProvider);
    return ref.read(discoverRepositoryProvider).challenges();
  }

  void set(ChallengeQuota quota) => state = AsyncData(quota);
}

final challengeQuotaProvider =
    AsyncNotifierProvider<ChallengeQuotaController, ChallengeQuota>(ChallengeQuotaController.new);

/// Chồng thẻ đối thủ. Quẹt là optimistic: thẻ biến mất ngay, lỗi thì trả thẻ về.
class DiscoverController extends AsyncNotifier<List<FighterCard>> {
  DiscoverRepository get _repo => ref.read(discoverRepositoryProvider);
  var _fetchingMore = false;

  @override
  Future<List<FighterCard>> build() => _repo.fetch();

  Future<SwipeResult> swipe(FighterCard card, SwipeAction action) async {
    final before = state.valueOrNull ?? const <FighterCard>[];
    state = AsyncData(before.where((c) => c.id != card.id).toList());
    try {
      final result = await _repo.swipe(card.id, action);
      if (result.challenges != null) ref.read(challengeQuotaProvider.notifier).set(result.challenges!);
      // Đã thành kèo thì không cho hoàn tác (đối phương đã được báo).
      ref.read(lastSwipeProvider.notifier).state = result.matched ? null : (card: card, action: action);
      if ((state.valueOrNull?.length ?? 0) < 3) _loadMore();
      return result;
    } catch (_) {
      state = AsyncData([card, ...?state.valueOrNull]);
      if (action == SwipeAction.challenge) ref.invalidate(challengeQuotaProvider);
      rethrow;
    }
  }

  /// Hoàn tác lượt quẹt gần nhất: đặt thẻ lại lên đầu chồng.
  /// Bỏ một võ sĩ khỏi chồng thẻ mà không quẹt (vd. vừa chặn từ hồ sơ).
  void drop(String id) {
    final cur = state.valueOrNull;
    if (cur == null) return;
    state = AsyncData(cur.where((c) => c.id != id).toList());
    if (ref.read(lastSwipeProvider)?.card.id == id) ref.read(lastSwipeProvider.notifier).state = null;
  }

  Future<UndoResult> undo() async {
    final result = await _repo.undo();
    final rest = (state.valueOrNull ?? const <FighterCard>[]).where((c) => c.id != result.fighter.id);
    state = AsyncData([result.fighter, ...rest]);
    ref.read(challengeQuotaProvider.notifier).set(result.challenges);
    ref.read(lastSwipeProvider.notifier).state = null;
    return result;
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repo.fetch);
  }

  Future<void> _loadMore() async {
    if (_fetchingMore) return;
    _fetchingMore = true;
    try {
      final more = await _repo.fetch();
      final current = state.valueOrNull ?? const <FighterCard>[];
      final ids = current.map((c) => c.id).toSet();
      state = AsyncData([...current, ...more.where((c) => !ids.contains(c.id))]);
    } catch (_) {
      // Lặng lẽ bỏ qua; người dùng có thể kéo làm mới
    } finally {
      _fetchingMore = false;
    }
  }
}

final discoverControllerProvider =
    AsyncNotifierProvider<DiscoverController, List<FighterCard>>(DiscoverController.new);
