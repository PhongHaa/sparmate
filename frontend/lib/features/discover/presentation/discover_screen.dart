import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/layout.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/apple_button.dart';
import '../../../core/widgets/apple/large_title.dart';
import '../../../core/widgets/apple/select_chip.dart';
import '../../../core/widgets/apple/toast.dart';
import '../../auth/application/auth_controller.dart';
import '../../home/home_state.dart';
import '../../matches/application/matches_controller.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../premium/application/premium_controller.dart';
import '../application/discover_controller.dart';
import '../domain/fighter_card.dart';
import 'widgets/fighter_detail_sheet.dart';
import 'widgets/filters_sheet.dart';
import 'widgets/match_dialog.dart';
import 'widgets/swipe_action_button.dart';
import 'widgets/swipe_deck.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final _deckKey = GlobalKey<SwipeDeckState>();

  Future<void> _onSwiped(FighterCard card, SwipeAction action) async {
    try {
      final result = await ref.read(discoverControllerProvider.notifier).swipe(card, action);
      if (!mounted || !result.matched || result.matchId == null) return;
      ref.invalidate(matchesProvider);
      final me = ref.read(authControllerProvider).valueOrNull;
      final chat = await showMatchDialog(context, result.opponent ?? card, me: me);
      if (chat == true && mounted) openMatch(context, ref, result.matchId!);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isPremiumRequired) {
        _upsellChallenges();
      } else {
        showErrorToast(context, e);
      }
    } catch (e) {
      if (mounted) showErrorToast(context, e);
    }
  }

  /// Hết lượt Thách đấu khi chưa có Premium: mời nâng cấp thay vì chỉ báo lỗi.
  void _upsellChallenges() => showPremiumUpsell(
        context,
        title: 'Hết lượt Thách đấu',
        message: 'Bạn đã dùng hết ${ref.read(challengeQuotaProvider).valueOrNull?.limit ?? 3} lượt hôm nay. '
            'Premium có thêm lượt Thách đấu mỗi ngày, xem được ai đã Chiến bạn và hoàn tác thoải mái.',
      );

  void _refresh() => ref.read(discoverControllerProvider.notifier).refresh();

  bool get _challengeLocked => ref.read(challengeQuotaProvider).valueOrNull?.exhausted ?? false;

  /// Bấm/quẹt Thách đấu khi đã hết lượt: giải thích và cho biết lúc nào có lượt mới.
  void _explainChallengeLocked() {
    final quota = ref.read(challengeQuotaProvider).valueOrNull;
    final reset = quota?.nextResetAt;
    final String when;
    if (reset == null) {
      when = '';
    } else {
      final today = DateUtils.dateOnly(DateTime.now());
      final day = DateUtils.dateOnly(reset).difference(today).inDays;
      final time = DateFormat('HH:mm').format(reset);
      when = switch (day) {
        0 => ' Có lượt mới lúc $time hôm nay.',
        1 => ' Có lượt mới lúc $time ngày mai.',
        _ => ' Có lượt mới lúc $time ${DateFormat('dd/MM').format(reset)}.',
      };
    }
    showToast(
      context,
      'Hết ${quota?.limit ?? 3} lượt thách đấu trong 24 giờ.$when',
      icon: CupertinoIcons.bolt_slash_fill,
      color: AppColors.warning,
    );
  }

  void _act(SwipeAction action) {
    if (action == SwipeAction.challenge && _challengeLocked) {
      HapticFeedback.heavyImpact();
      ref.read(isPremiumProvider) ? _explainChallengeLocked() : _upsellChallenges();
      return;
    }
    _deckKey.currentState?.swipe(action);
  }

  /// Hoàn tác lượt quẹt gần nhất: thẻ bay ngược về theo hướng đã đi.
  Future<void> _undo() async {
    final last = ref.read(lastSwipeProvider);
    if (last == null) return;
    _deckKey.currentState?.expectReturn(last.card.id, last.action);
    try {
      await ref.read(discoverControllerProvider.notifier).undo();
      HapticFeedback.mediumImpact();
    } catch (e) {
      _deckKey.currentState?.cancelReturn();
      // Server từ chối (quá 10 phút, đã thành kèo...) thì bỏ nút để không bấm lại vô ích.
      // Riêng quá hạn hoàn tác của bản thường: giữ nút, mời nâng cấp (mua xong bấm lại được).
      final premiumOnly = e is ApiException && e.isPremiumRequired;
      if (!premiumOnly) ref.read(lastSwipeProvider.notifier).state = null;
      if (!mounted) return;
      if (premiumOnly) {
        showPremiumUpsell(context, title: 'Hoàn tác với Premium', message: e.message);
      } else {
        showErrorToast(context, e);
      }
    }
  }

  /// Xem hồ sơ đầy đủ; quyết định trong sheet thì quẹt thẻ tương ứng.
  Future<void> _open(FighterCard card) async {
    final action = await showFighterDetail(context, card);
    if (action != null) _act(action);
  }

  @override
  Widget build(BuildContext context) {
    final deck = ref.watch(discoverControllerProvider);
    final count = deck.valueOrNull?.length ?? 0;
    final quota = ref.watch(challengeQuotaProvider).valueOrNull;
    final canUndo = ref.watch(lastSwipeProvider) != null;

    // Phím tắt kiểu app Mac: ← né, → chiến, ↑ thách đấu, ⌘Z hoàn tác
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _act(SwipeAction.dodge),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _act(SwipeAction.fight),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _act(SwipeAction.challenge),
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _undo,
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _undo,
        const SingleActivator(LogicalKeyboardKey.keyR, meta: true): _refresh,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                LargeTitleHeader(
                  title: 'Đấu trường',
                  subtitle: deck.isLoading ? 'Đang tìm…' : '$count võ sĩ quanh bạn',
                  actions: [
                    BadgeIconButton(
                      icon: CupertinoIcons.slider_horizontal_3,
                      tooltip: 'Bộ lọc',
                      count: ref.watch(authControllerProvider.select((p) => p.valueOrNull?.activeFilterCount ?? 0)),
                      onPressed: () => showMatchFilters(context),
                    ),
                    BadgeIconButton(
                      icon: CupertinoIcons.bell,
                      tooltip: 'Thông báo',
                      count: ref.watch(unreadNotificationsProvider),
                      onPressed: () => context.push('/notifications'),
                    ),
                    IconButton(
                      tooltip: 'Làm mới (⌘R)',
                      onPressed: _refresh,
                      icon: Icon(CupertinoIcons.arrow_clockwise, color: context.resolve(AppColors.accent)),
                    ),
                  ],
                ),
                Expanded(
                  child: deck.when(
                    loading: () => const Center(child: CupertinoActivityIndicator(radius: 14)),
                    error: (e, _) => EmptyState(
                      icon: CupertinoIcons.wifi_slash,
                      title: 'Không tải được đối thủ',
                      message: e.toString(),
                      action: AppleButton(label: 'Thử lại', expand: false, small: true, onPressed: _refresh),
                    ),
                    data: (cards) => cards.isEmpty
                        ? EmptyState(
                            icon: CupertinoIcons.person_2,
                            title: 'Hết đối thủ quanh đây',
                            message: 'Nới bộ lọc (bán kính, cân nặng, môn, tuổi) để thấy thêm võ sĩ.',
                            action: Wrap(
                              alignment: WrapAlignment.center,
                              spacing: AppSpace.sm,
                              runSpacing: AppSpace.sm,
                              children: [
                                // Lỡ né người cuối cùng thì vẫn lấy lại được.
                                if (canUndo)
                                  AppleButton(
                                    label: 'Hoàn tác',
                                    icon: CupertinoIcons.arrow_uturn_left,
                                    kind: AppleButtonKind.gray,
                                    expand: false,
                                    small: true,
                                    onPressed: _undo,
                                  ),
                                AppleButton(
                                  label: 'Mở bộ lọc',
                                  icon: CupertinoIcons.slider_horizontal_3,
                                  kind: AppleButtonKind.tinted,
                                  expand: false,
                                  small: true,
                                  onPressed: () => showMatchFilters(context),
                                ),
                              ],
                            ),
                          )
                        : _DeckArea(
                            deckKey: _deckKey,
                            cards: cards,
                            onSwiped: _onSwiped,
                            onOpen: _open,
                            onAction: _act,
                            onUndo: canUndo ? _undo : null,
                            challengesLeft: quota?.remaining,
                            onChallengeLocked: _explainChallengeLocked,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeckArea extends StatelessWidget {
  const _DeckArea({
    required this.deckKey,
    required this.cards,
    required this.onSwiped,
    required this.onOpen,
    required this.onAction,
    required this.onUndo,
    required this.challengesLeft,
    required this.onChallengeLocked,
  });
  final GlobalKey<SwipeDeckState> deckKey;
  final List<FighterCard> cards;
  final void Function(FighterCard, SwipeAction) onSwiped;
  final void Function(FighterCard) onOpen;
  final ValueChanged<SwipeAction> onAction;
  final VoidCallback? onUndo;
  final int? challengesLeft;
  final VoidCallback onChallengeLocked;

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420, maxHeight: 640),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, AppSpace.xxxl),
                  child: SwipeDeck(
                    key: deckKey,
                    cards: cards,
                    onSwiped: onSwiped,
                    onOpen: onOpen,
                    challengeLocked: challengesLeft == 0,
                    onChallengeLocked: onChallengeLocked,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(bottom: wide ? AppSpace.xl : AppSpace.md),
            child: SwipeActionRow(showShortcuts: wide, showUndo: true, onUndo: onUndo, challengesLeft: challengesLeft, onAction: onAction),
          ),
        ],
      ),
    );
  }
}
