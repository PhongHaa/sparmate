import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout.dart';

enum HomeTab { discover, matches, leaderboard, profile }

final homeTabProvider = StateProvider<HomeTab>((ref) => HomeTab.discover);

/// Kèo đang mở trong split view (chỉ dùng ở bố cục rộng).
final selectedMatchProvider = StateProvider<String?>((ref) => null);

/// Mở một kèo: màn rộng -> chọn trong split view; màn hẹp -> đẩy trang chat.
void openMatch(BuildContext context, WidgetRef ref, String matchId, {Object? extra}) {
  if (context.isWide) {
    ref.read(homeTabProvider.notifier).state = HomeTab.matches;
    ref.read(selectedMatchProvider.notifier).state = matchId;
  } else {
    context.push('/chat/$matchId', extra: extra);
  }
}
