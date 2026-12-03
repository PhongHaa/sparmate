import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/alerts.dart';
import '../../../core/widgets/apple/apple_button.dart';
import '../../../core/widgets/apple/glass.dart';
import '../../../core/widgets/apple/toast.dart';
import '../../../core/widgets/fighter_avatar.dart';
import '../../auth/application/auth_controller.dart';
import '../../discover/presentation/widgets/fighter_detail_sheet.dart';
import '../../safety/data/safety_repository.dart';
import '../application/bouts_controller.dart';
import '../application/chat_controller.dart';
import '../application/matches_controller.dart';
import '../data/matches_repository.dart';
import '../domain/bout.dart';
import '../domain/chat_message.dart';
import '../domain/match_summary.dart';
import 'widgets/bout_card.dart';
import 'widgets/propose_bout_sheet.dart';
import 'widgets/review_sheet.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.matchId, this.initial, this.embedded = false, this.onClosed});

  final String matchId;
  final MatchSummary? initial;

  /// true khi nằm trong split view (không có nút quay lại).
  final bool embedded;

  /// Gọi khi kèo bị huỷ/báo cáo để đóng hội thoại.
  final VoidCallback? onClosed;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();
  var _sending = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) {
        ref.read(chatControllerProvider(widget.matchId).notifier).loadOlder();
      }
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  MatchSummary? get _match {
    if (widget.initial != null) return widget.initial;
    for (final m in ref.watch(matchesProvider).valueOrNull ?? const <MatchSummary>[]) {
      if (m.id == widget.matchId) return m;
    }
    return null;
  }

  BoutsController get _bouts => ref.read(boutsControllerProvider(widget.matchId).notifier);

  Future<void> _run(Future<void> Function() action, {String? success}) async {
    try {
      await action();
      if (success != null && mounted) showToast(context, success);
    } catch (e) {
      if (mounted) showErrorToast(context, e);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    await _run(() async {
      await ref.read(chatControllerProvider(widget.matchId).notifier).send(text);
      _input.clear();
      ref.invalidate(matchesProvider);
    });
    if (mounted) {
      setState(() => _sending = false);
      _focus.requestFocus();
    }
  }

  Future<void> _proposeBout() async {
    final p = await showProposeBoutSheet(context);
    if (p == null) return;
    await _run(
      () => _bouts.propose(
        discipline: p.discipline,
        venue: p.venue,
        gymId: p.gymId,
        scheduledAt: p.scheduledAt,
        rounds: p.rounds,
        roundMinutes: p.roundMinutes,
      ),
      success: 'Đã gửi lời mời đấu tập',
    );
  }

  Future<void> _review(Bout b, MatchSummary match) async {
    final input = await showReviewSheet(
      context,
      opponentName: match.opponentName,
      allowNoShow: b.status != BoutStatus.completed,
    );
    if (input == null) return;
    await _run(
      () => _bouts.review(
        b.id,
        noShow: input.noShow,
        sportsmanship: input.sportsmanship,
        punctual: input.punctual,
        comment: input.comment,
      ),
      success: input.noShow ? 'Đã ghi nhận đối thủ không đến' : 'Cảm ơn bạn đã đánh giá',
    );
  }

  Future<void> _menu(String action, MatchSummary match) async {
    final repo = ref.read(matchesRepositoryProvider);
    if (action == 'profile') {
      await showFighterProfile(context, match.opponentId);
      return;
    }
    if (action == 'unmatch') {
      final ok = await showAppleConfirm(
        context,
        title: 'Huỷ kèo với ${match.opponentName}?',
        message: 'Hai bạn sẽ không thể nhắn tin hay hẹn trận với nhau nữa.',
        confirmLabel: 'Huỷ kèo',
        destructive: true,
      );
      if (!ok) return;
      await _run(() => repo.unmatch(widget.matchId), success: 'Đã huỷ kèo');
    } else if (action == 'block') {
      final ok = await showAppleConfirm(
        context,
        title: 'Chặn ${match.opponentName}?',
        message: 'Kèo sẽ bị huỷ, hai bạn không thấy nhau trong Đấu trường nữa. Bạn có thể gỡ chặn trong Hồ sơ.',
        confirmLabel: 'Chặn',
        destructive: true,
      );
      if (!ok) return;
      await _run(() => ref.read(safetyRepositoryProvider).block(match.opponentId), success: 'Đã chặn ${match.opponentName}');
    } else {
      final reason = await showApplePrompt(
        context,
        title: 'Báo cáo ${match.opponentName}',
        message: 'Người này sẽ bị chặn và kèo bị huỷ. Đội ngũ sẽ xem xét báo cáo.',
        placeholder: 'Đánh quá tay, lời lẽ xúc phạm, hẹn đánh ngoài đường…',
        confirmLabel: 'Báo cáo',
      );
      if (reason == null) return;
      await _run(() => repo.reportUser(match.opponentId, reason), success: 'Đã báo cáo và chặn');
    }
    ref.invalidate(matchesProvider);
    if (!mounted) return;
    if (widget.onClosed != null) {
      widget.onClosed!();
    } else {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserIdProvider) ?? '';
    final match = _match;
    final messages = ref.watch(chatControllerProvider(widget.matchId));
    final bouts = ref.watch(boutsControllerProvider(widget.matchId)).valueOrNull ?? const <Bout>[];
    final pinned = bouts
        .where((b) => b.isOpen || b.status == BoutStatus.disputed || b.status == BoutStatus.completed)
        .take(2)
        .toList();
    final secondary = context.resolve(AppColors.secondaryLabel);

    return Scaffold(
      backgroundColor: context.resolve(AppColors.background),
      appBar: CupertinoNavigationBar(
        transitionBetweenRoutes: false,
        automaticallyImplyLeading: !widget.embedded,
        backgroundColor: context.resolve(AppColors.background).withValues(alpha: 0.85),
        border: Border(bottom: BorderSide(color: context.resolve(AppColors.separator), width: 0.5)),
        middle: match == null
            ? const Text('Kèo')
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showFighterProfile(context, match.opponentId),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                FighterAvatar(seed: match.opponentId, name: match.opponentName, photoUrl: match.opponentPhoto, radius: 15),
                const SizedBox(width: 8),
                Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(match.opponentName, style: context.text.titleSmall),
                  Text('Elo ${match.opponentElo}', style: context.text.labelSmall!.copyWith(color: secondary).tabular),
                ]),
              ]),
              ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (match != null)
            PopupMenuButton<String>(
              tooltip: 'Tuỳ chọn',
              position: PopupMenuPosition.under,
              icon: Icon(CupertinoIcons.ellipsis_circle, size: 23, color: context.resolve(AppColors.accent)),
              onSelected: (v) => _menu(v, match),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'profile',
                  child: Row(children: [
                    const Icon(CupertinoIcons.person_crop_circle, size: 18),
                    const SizedBox(width: 10),
                    Text('Xem hồ sơ', style: context.text.bodyMedium),
                  ]),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'unmatch',
                  child: Row(children: [
                    const Icon(CupertinoIcons.xmark_circle, size: 18),
                    const SizedBox(width: 10),
                    Text('Huỷ kèo', style: context.text.bodyMedium),
                  ]),
                ),
                PopupMenuItem(
                  value: 'block',
                  child: Row(children: [
                    const Icon(CupertinoIcons.hand_raised, size: 18),
                    const SizedBox(width: 10),
                    Text('Chặn', style: context.text.bodyMedium),
                  ]),
                ),
                PopupMenuItem(
                  value: 'report',
                  child: Row(children: [
                    Icon(CupertinoIcons.exclamationmark_shield, size: 18, color: context.resolve(AppColors.danger)),
                    const SizedBox(width: 10),
                    Text('Báo cáo & chặn', style: context.text.bodyMedium!.copyWith(color: context.resolve(AppColors.danger))),
                  ]),
                ),
              ],
            ),
        ]),
      ),
      body: Column(
        children: [
          if (match != null)
            for (final b in pinned)
              BoutCard(
                bout: b,
                meId: me,
                opponentId: match.opponentId,
                opponentName: match.opponentName,
                onRespond: (accept) => _run(
                  () => _bouts.respond(b.id, accept: accept),
                  success: accept ? 'Đã nhận kèo' : 'Đã từ chối',
                ),
                onCancel: () => _run(() => _bouts.cancel(b.id), success: 'Đã huỷ trận'),
                onReport: (winner) => _run(() => _bouts.reportResult(b.id, winnerId: winner), success: 'Đã gửi kết quả'),
                onReview: () => _review(b, match),
              ),
          Expanded(
            child: messages.when(
              loading: () => const Center(child: CupertinoActivityIndicator()),
              error: (e, _) => Center(child: Text(e.toString())),
              data: (list) => list.isEmpty
                  ? _EmptyChat(match: match, onProposeBout: pinned.isEmpty ? _proposeBout : null)
                  : ListView.builder(
                      controller: _scroll,
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final index = list.length - 1 - i;
                        final msg = list[index];
                        final prev = index > 0 ? list[index - 1] : null;
                        final next = index < list.length - 1 ? list[index + 1] : null;
                        final showTime = prev == null || msg.createdAt.difference(prev.createdAt).inMinutes >= 15;
                        final lastInGroup = next == null ||
                            next.senderId != msg.senderId ||
                            next.createdAt.difference(msg.createdAt).inMinutes >= 15;
                        return Column(children: [
                          if (showTime) _TimeSeparator(time: msg.createdAt),
                          _Bubble(message: msg, mine: msg.senderId == me, tail: lastInGroup),
                        ]);
                      },
                    ),
            ),
          ),
          _Composer(
            controller: _input,
            focusNode: _focus,
            sending: _sending,
            onSend: _send,
            onAddBout: _proposeBout,
          ),
        ],
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.match, this.onProposeBout});
  final MatchSummary? match;

  /// Gợi ý bước tiếp theo khi chưa có trận nào.
  final VoidCallback? onProposeBout;

  @override
  Widget build(BuildContext context) {
    final m = match;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (m != null) FighterAvatar(seed: m.opponentId, name: m.opponentName, photoUrl: m.opponentPhoto, radius: 44),
          const SizedBox(height: 14),
          Text(m == null ? 'Kèo mới' : 'Bạn và ${m.opponentName} đã chốt kèo', style: context.text.titleMedium, textAlign: TextAlign.center),
          if (m != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                DateFormat('dd/MM/yyyy').format(m.createdAt),
                style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
              ),
            ),
          const SizedBox(height: 10),
          Text(
            'Gửi lời khiêu chiến đầu tiên: hỏi môn sở trường, hạng cân và phòng tập quen.',
            textAlign: TextAlign.center,
            style: context.text.bodyMedium!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
          ),
          if (onProposeBout != null) ...[
            const SizedBox(height: AppSpace.xl),
            AppleButton(
              label: 'Hẹn trận đấu tập',
              icon: CupertinoIcons.calendar_badge_plus,
              kind: AppleButtonKind.tinted,
              expand: false,
              small: true,
              onPressed: onProposeBout,
            ),
          ],
        ]),
      ),
    );
  }
}

class _TimeSeparator extends StatelessWidget {
  const _TimeSeparator({required this.time});
  final DateTime time;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final sameDay = time.year == now.year && time.month == now.month && time.day == now.day;
    final label = sameDay ? 'Hôm nay ${DateFormat('HH:mm').format(time)}' : DateFormat('dd/MM, HH:mm').format(time);
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Text(
        label,
        style: context.text.labelSmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine, required this.tail});
  final ChatMessage message;
  final bool mine;
  final bool tail;

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(AppRadius.lg - 2);
    const small = Radius.circular(AppRadius.xs - 1);
    final bg = mine ? context.resolve(AppColors.brandFill) : context.resolve(AppColors.incomingBubble);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Tooltip(
        message: DateFormat('HH:mm').format(message.createdAt),
        waitDuration: const Duration(milliseconds: 600),
        child: Container(
          margin: EdgeInsets.only(top: 2, bottom: tail ? 6 : 0),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          constraints: BoxConstraints(maxWidth: (MediaQuery.sizeOf(context).width * 0.7).clamp(0, 520)),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.only(
              topLeft: r,
              topRight: r,
              bottomLeft: mine || !tail ? r : small,
              bottomRight: !mine || !tail ? r : small,
            ),
          ),
          child: Text(
            message.body,
            style: context.text.bodyLarge!.copyWith(color: mine ? Colors.white : context.resolve(AppColors.label)),
          ),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.sending,
    required this.onSend,
    required this.onAddBout,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final VoidCallback onSend;
  final VoidCallback onAddBout;

  @override
  Widget build(BuildContext context) {
    return Glass(
      border: Border(top: BorderSide(color: context.resolve(AppColors.separator), width: 0.5)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 10, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Tooltip(
                message: 'Hẹn trận',
                child: CupertinoButton(
                  padding: const EdgeInsets.all(AppSpace.xs + 2),
                  minimumSize: const Size.square(AppSize.minTap),
                  onPressed: onAddBout,
                  child: Icon(
                    CupertinoIcons.calendar_badge_plus,
                    size: AppSize.iconLg - 2,
                    color: context.resolve(AppColors.accent),
                    semanticLabel: 'Hẹn trận',
                  ),
                ),
              ),
              Expanded(
                child: ValueListenableBuilder(
                  valueListenable: controller,
                  builder: (context, value, _) => CupertinoTextField(
                    controller: controller,
                    focusNode: focusNode,
                    placeholder: 'Tin nhắn',
                    minLines: 1,
                    maxLines: 5,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSend(),
                    cursorColor: context.resolve(AppColors.accent),
                    style: context.text.bodyLarge!.copyWith(color: context.resolve(AppColors.label)),
                    placeholderStyle: context.text.bodyLarge!.copyWith(color: context.resolve(CupertinoColors.placeholderText)),
                    padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                    decoration: BoxDecoration(
                      color: context.resolve(AppColors.background),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: context.resolve(AppColors.separator)),
                    ),
                    suffix: Padding(
                      padding: const EdgeInsets.only(right: 4, bottom: 3),
                      child: AnimatedOpacity(
                        duration: AppMotion.fast,
                        opacity: value.text.trim().isEmpty ? 0 : 1,
                        child: CupertinoButton(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size.square(28),
                          onPressed: value.text.trim().isEmpty || sending ? null : onSend,
                          child: Icon(CupertinoIcons.arrow_up_circle_fill, size: AppSize.iconLg, color: context.resolve(AppColors.accent), semanticLabel: 'Gửi'),
                        ),
                      ),
                    ),
                    suffixMode: OverlayVisibilityMode.always,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
