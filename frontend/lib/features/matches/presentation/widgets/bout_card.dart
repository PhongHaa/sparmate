import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/fight_labels.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/apple/apple_button.dart';
import '../../../../core/widgets/apple/tag.dart';
import '../../domain/bout.dart';

/// Thẻ trận đấu tập, ghim phía trên hội thoại (giống thẻ sự kiện Lịch).
class BoutCard extends StatelessWidget {
  const BoutCard({
    super.key,
    required this.bout,
    required this.meId,
    required this.opponentId,
    required this.opponentName,
    required this.onRespond,
    required this.onCancel,
    required this.onReport,
    this.onReview,
  });

  final Bout bout;
  final String meId;
  final String opponentId;
  final String opponentName;
  final void Function(bool accept) onRespond;
  final VoidCallback onCancel;

  /// winnerId = null -> hoà
  final void Function(String? winnerId) onReport;

  /// Mở sheet đánh giá đối thủ (null = không cho đánh giá).
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    final b = bout;
    final secondary = context.resolve(AppColors.secondaryLabel);
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, 0),
      padding: const EdgeInsets.all(AppSpace.md + 2),
      decoration: BoxDecoration(
        color: context.resolve(AppColors.card),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: context.resolve(AppColors.separator), width: 0.5),
        boxShadow: AppShadow.raised(context.isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _DateBadge(date: b.scheduledAt),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${FightLabels.discipline(b.discipline)} · ${b.rounds}×${b.roundMinutes} phút',
                      style: context.text.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Row(children: [
                      Icon(CupertinoIcons.clock, size: 13, color: secondary),
                      const SizedBox(width: 4),
                      Text(DateFormat('HH:mm').format(b.scheduledAt), style: context.text.bodySmall!.copyWith(color: secondary).tabular),
                      const SizedBox(width: 10),
                      Icon(CupertinoIcons.location, size: 13, color: secondary),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          b.venue,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall!.copyWith(color: secondary),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
              _StatusPill(status: b.status),
            ],
          ),
          ..._actions(context),
        ],
      ),
    );
  }

  List<Widget> _actions(BuildContext context) {
    final b = bout;
    final iProposed = b.proposerId == meId;
    final myReport = b.reportOf(meId);
    final secondary = context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel));
    Widget note(String text, [Color? color]) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.sm + 2),
          child: Text(text, style: color == null ? secondary : secondary.copyWith(color: context.resolve(color))),
        );
    Widget buttons(List<Widget> children) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.md),
          child: Row(children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.sm),
              Expanded(child: children[i]),
            ],
          ]),
        );
    // Thông tin + hành động phụ (huỷ) trên cùng một dòng: huỷ là việc hiếm, không cần nút to.
    Widget noteWithAction(String text, String action, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Row(children: [
            Expanded(child: Text(text, style: secondary)),
            AppleButton(label: action, kind: AppleButtonKind.plain, small: true, expand: false, destructive: true, onPressed: onTap),
          ]),
        );

    switch (b.status) {
      case BoutStatus.proposed:
        if (iProposed) {
          return [noteWithAction('Đang chờ $opponentName nhận kèo…', 'Huỷ lời mời', onCancel)];
        }
        return [
          note('$opponentName mời bạn đấu tập.'),
          buttons([
            AppleButton(label: 'Từ chối', kind: AppleButtonKind.gray, small: true, onPressed: () => onRespond(false)),
            AppleButton(label: 'Nhận kèo', small: true, onPressed: () => onRespond(true)),
          ]),
        ];
      case BoutStatus.accepted:
      case BoutStatus.disputed:
        if (!b.hasStarted) {
          return [noteWithAction('Đã chốt. Mang găng, bảo hộ răng và đến đúng giờ nhé.', 'Huỷ trận', onCancel)];
        }
        if (myReport != null && b.status != BoutStatus.disputed) {
          return [note('Bạn đã báo kết quả. Chờ $opponentName xác nhận…')];
        }
        return [
          if (b.status == BoutStatus.disputed)
            note('Hai bên báo kết quả không khớp. Vui lòng báo lại.', AppColors.warning)
          else
            note('Trận đã diễn ra. Kết quả thế nào?'),
          buttons([
            AppleButton(label: 'Tôi thắng', kind: AppleButtonKind.tinted, color: AppColors.success, small: true, onPressed: () => onReport(meId)),
            AppleButton(label: 'Hoà', kind: AppleButtonKind.gray, color: AppColors.label, small: true, onPressed: () => onReport(null)),
            AppleButton(label: 'Đối thủ thắng', kind: AppleButtonKind.gray, color: AppColors.label, small: true, onPressed: () => onReport(opponentId)),
          ]),
          if (onReview != null && b.canReview(meId) && myReport == null)
            Align(
              alignment: Alignment.centerRight,
              child: AppleButton(
                label: '$opponentName không đến?',
                kind: AppleButtonKind.plain,
                small: true,
                expand: false,
                destructive: true,
                onPressed: onReview,
              ),
            ),
        ];
      case BoutStatus.completed:
        final delta = b.eloDeltaOf(meId);
        final elo = delta == null || delta == 0 ? '' : ' Elo ${delta > 0 ? '+' : ''}$delta.';
        final (text, color) = b.isDraw
            ? ('Hoà, tôn trọng nhau!$elo', AppColors.info)
            : b.winnerId == meId
                ? ('Bạn thắng!$elo', AppColors.success)
                : ('$opponentName thắng.$elo Lần sau phục thù!', AppColors.warning);
        if (b.reviewedBy(meId)) {
          return [note(text, color), note('Bạn đã đánh giá $opponentName. Cảm ơn bạn!')];
        }
        if (onReview == null) return [note(text, color)];
        return [
          note(text, color),
          buttons([
            AppleButton(
              label: 'Đánh giá $opponentName',
              icon: CupertinoIcons.star_fill,
              kind: AppleButtonKind.tinted,
              color: AppColors.warning,
              small: true,
              onPressed: onReview,
            ),
          ]),
        ];
      case BoutStatus.declined:
      case BoutStatus.cancelled:
        return const [];
    }
  }
}

class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.date});
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    return Container(
      width: 48,
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs + 1),
      decoration: BoxDecoration(color: accent.withValues(alpha: context.isDark ? 0.2 : 0.1), borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Column(children: [
        Text('TH${date.month}', style: context.text.labelSmall!.copyWith(color: accent, fontWeight: FontWeight.w700)),
        Text('${date.day}', style: context.text.titleLarge!.copyWith(color: accent, height: 1.1).tabular),
      ]),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final BoutStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      BoutStatus.proposed => ('Chờ nhận', AppColors.warning),
      BoutStatus.accepted => ('Đã chốt', AppColors.success),
      BoutStatus.disputed => ('Tranh chấp', AppColors.warning),
      BoutStatus.completed => ('Đã đấu', AppColors.info),
      BoutStatus.declined => ('Từ chối', AppColors.dodge),
      BoutStatus.cancelled => ('Đã huỷ', AppColors.dodge),
    };
    return AppTag(label: label, color: color);
  }
}
