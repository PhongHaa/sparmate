import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/apple/apple_button.dart';
import '../../../../core/widgets/apple/apple_field.dart';
import '../../../../core/widgets/apple/grouped.dart';

class ReviewInput {
  const ReviewInput({required this.noShow, this.sportsmanship, this.punctual, this.comment = ''});
  final bool noShow;
  final int? sportsmanship;
  final bool? punctual;
  final String comment;
}

/// Đánh giá đối thủ sau trận. [allowNoShow]: trận đã qua giờ mà chưa chốt kết quả,
/// cho phép báo "đối thủ không đến".
Future<ReviewInput?> showReviewSheet(BuildContext context, {required String opponentName, required bool allowNoShow}) {
  return showModalBottomSheet<ReviewInput>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _ReviewSheet(opponentName: opponentName, allowNoShow: allowNoShow),
  );
}

class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.opponentName, required this.allowNoShow});
  final String opponentName;
  final bool allowNoShow;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  var _showedUp = true;
  var _stars = 0;
  var _punctual = true;
  final _comment = TextEditingController();

  static const _starHints = ['', 'Chơi xấu, quá tay', 'Hơi nặng tay', 'Bình thường', 'Đánh đẹp', 'Tuyệt vời, rất fair-play'];

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  bool get _valid => !_showedUp || _stars > 0;

  void _submit() => Navigator.of(context).pop(_showedUp
      ? ReviewInput(noShow: false, sportsmanship: _stars, punctual: _punctual, comment: _comment.text.trim())
      : ReviewInput(noShow: true, comment: _comment.text.trim()));

  @override
  Widget build(BuildContext context) {
    final secondary = context.resolve(AppColors.secondaryLabel);
    final gold = context.resolve(AppColors.gold);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(0, AppSpace.xl, 0, AppSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Đánh giá ${widget.opponentName}', textAlign: TextAlign.center, style: context.text.titleLarge),
            const SizedBox(height: AppSpace.xs),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl),
              child: Text(
                'Đánh giá giúp cộng đồng biết ai đấu tập an toàn, đúng hẹn. Đối thủ thấy điểm của bạn nhưng không thấy nhận xét.',
                textAlign: TextAlign.center,
                style: context.text.bodySmall!.copyWith(color: secondary),
              ),
            ),
            const SizedBox(height: AppSpace.xl),
            if (widget.allowNoShow)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.xl),
                child: CupertinoSlidingSegmentedControl<bool>(
                  groupValue: _showedUp,
                  onValueChanged: (v) => setState(() => _showedUp = v ?? true),
                  children: const {
                    true: Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Đối thủ đã đến')),
                    false: Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Không đến')),
                  },
                ),
              ),
            if (_showedUp) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= 5; i++)
                    Semantics(
                      button: true,
                      label: '$i sao',
                      child: CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                        minimumSize: const Size.square(AppSize.minTap),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setState(() => _stars = i);
                        },
                        child: AnimatedScale(
                          scale: i == _stars ? 1.15 : 1,
                          duration: AppMotion.fast,
                          child: Icon(
                            i <= _stars ? CupertinoIcons.star_fill : CupertinoIcons.star,
                            size: 38,
                            color: i <= _stars ? gold : context.resolve(AppColors.tertiaryLabel),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(
                height: 24,
                child: Center(
                  child: Text(
                    _stars == 0 ? 'Chấm điểm fair-play' : _starHints[_stars],
                    style: context.text.bodyMedium!.copyWith(color: _stars == 0 ? secondary : context.resolve(AppColors.label), fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              GroupedSection(
                children: [
                  GroupedRow(
                    icon: CupertinoIcons.clock_fill,
                    iconColor: AppColors.info,
                    title: 'Đến đúng giờ',
                    trailing: CupertinoSwitch(
                      value: _punctual,
                      activeTrackColor: context.resolve(AppColors.success),
                      onChanged: (v) => setState(() => _punctual = v),
                    ),
                  ),
                ],
              ),
            ] else
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.xl),
                child: Text(
                  'Trận sẽ bị huỷ và ${widget.opponentName} bị ghi một lần bỏ kèo. Chỉ báo khi chắc chắn đối thủ không đến.',
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium!.copyWith(color: context.resolve(AppColors.warning)),
                ),
              ),
            GroupedSection(
              header: 'Nhận xét (không bắt buộc)',
              children: [
                AppleTextField(
                  controller: _comment,
                  plain: true,
                  placeholder: _showedUp ? 'Kiểm soát lực tốt, đồ bảo hộ đầy đủ…' : 'Đã chờ 30 phút, không liên lạc được…',
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 500,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
              child: AppleButton(
                label: _showedUp ? 'Gửi đánh giá' : 'Báo không đến',
                destructive: !_showedUp,
                onPressed: _valid ? _submit : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
