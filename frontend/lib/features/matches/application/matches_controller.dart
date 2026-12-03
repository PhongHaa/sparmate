import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/matches_repository.dart';
import '../domain/match_summary.dart';

/// Danh sách kèo. HomeShell sẽ invalidate khi có sự kiện realtime.
final matchesProvider = FutureProvider<List<MatchSummary>>(
  (ref) => ref.watch(matchesRepositoryProvider).list(),
);
