import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/fight_labels.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/apple/apple_field.dart';
import '../../../../core/widgets/apple/grouped.dart';
import '../../../../core/widgets/apple/tag.dart';
import '../../../gyms/domain/gym.dart';
import '../../../gyms/presentation/gym_picker_sheet.dart';

class BoutProposal {
  const BoutProposal({
    required this.discipline,
    required this.venue,
    this.gymId,
    required this.scheduledAt,
    required this.rounds,
    required this.roundMinutes,
  });

  final String discipline;
  final String venue;

  /// Phòng tập chọn từ danh bạ (khi có, server tự điền địa điểm).
  final String? gymId;
  final DateTime scheduledAt;
  final int rounds;
  final int roundMinutes;
}

/// Sheet hẹn trận kiểu iOS/macOS: thanh "Huỷ · Tiêu đề · Gửi", nội dung là các nhóm bo góc.
Future<BoutProposal?> showProposeBoutSheet(BuildContext context, {String? defaultDiscipline}) {
  return showModalBottomSheet<BoutProposal>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _ProposeBoutSheet(defaultDiscipline: defaultDiscipline),
  );
}

class _ProposeBoutSheet extends StatefulWidget {
  const _ProposeBoutSheet({this.defaultDiscipline});
  final String? defaultDiscipline;

  @override
  State<_ProposeBoutSheet> createState() => _ProposeBoutSheetState();
}

class _ProposeBoutSheetState extends State<_ProposeBoutSheet> {
  late String _discipline = widget.defaultDiscipline ?? 'boxing';
  final _venue = TextEditingController();
  late final DateTime _min = DateTime.now().add(const Duration(minutes: 35));
  late DateTime _when = DateTime.now().add(const Duration(days: 1)).copyWith(hour: 18, minute: 0, second: 0, millisecond: 0, microsecond: 0);
  var _rounds = 3;
  var _roundMinutes = 3;

  @override
  void dispose() {
    _venue.dispose();
    super.dispose();
  }

  Gym? _gym;

  bool get _valid => _gym != null || _venue.text.trim().length >= 3;

  Future<void> _pickGym() async {
    final gym = await showGymPicker(context, discipline: _discipline);
    if (gym != null) setState(() => _gym = gym);
  }

  void _submit() => Navigator.of(context).pop(BoutProposal(
        discipline: _discipline,
        venue: _gym != null ? '${_gym!.name} · ${_gym!.address}' : _venue.text.trim(),
        gymId: _gym?.id,
        scheduledAt: _when,
        rounds: _rounds,
        roundMinutes: _roundMinutes,
      ));

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Thanh tiêu đề sheet
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
            child: Row(children: [
              CupertinoButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Huỷ', style: context.text.bodyLarge!.copyWith(color: accent)),
              ),
              Expanded(child: Text('Hẹn trận', textAlign: TextAlign.center, style: context.text.titleMedium)),
              CupertinoButton(
                onPressed: _valid ? _submit : null,
                child: Text(
                  'Gửi',
                  style: context.text.titleMedium!.copyWith(
                    color: _valid ? accent : context.resolve(AppColors.tertiaryLabel),
                  ),
                ),
              ),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 8, bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GroupedSection(
                    header: 'Môn thi đấu',
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final e in FightLabels.disciplines.entries)
                              _Choice(
                                label: e.value,
                                selected: _discipline == e.key,
                                onTap: () => setState(() => _discipline = e.key),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  GroupedSection(
                    header: 'Địa điểm',
                    footer: _gym == null
                        ? 'Ưu tiên phòng tập có huấn luyện viên hoặc trọng tài giám sát.'
                        : _gym!.hasSupervisor
                            ? null
                            : 'Phòng tập này không có người giám sát. Hãy rủ thêm người quen đi cùng.',
                    separatorInset: 58,
                    children: [
                      if (_gym == null) ...[
                        GroupedRow(
                          icon: CupertinoIcons.building_2_fill,
                          iconColor: AppColors.accent,
                          title: 'Chọn từ danh bạ phòng tập',
                          chevron: true,
                          onTap: _pickGym,
                        ),
                        AppleTextField(
                          controller: _venue,
                          plain: true,
                          icon: CupertinoIcons.location_solid,
                          placeholder: 'Hoặc nhập địa điểm khác',
                          onChanged: (_) => setState(() {}),
                        ),
                      ] else
                        _SelectedGym(gym: _gym!, onChange: _pickGym, onClear: () => setState(() => _gym = null)),
                    ],
                  ),
                  GroupedSection(
                    header: 'Thời gian',
                    children: [
                      SizedBox(
                        height: 190,
                        child: CupertinoDatePicker(
                          initialDateTime: _when,
                          minimumDate: _min,
                          maximumDate: DateTime.now().add(const Duration(days: 89)),
                          use24hFormat: true,
                          minuteInterval: 5,
                          onDateTimeChanged: (d) => _when = d,
                        ),
                      ),
                    ],
                  ),
                  GroupedSection(
                    header: 'Thể thức',
                    children: [
                      GroupedRow(
                        title: 'Số hiệp',
                        trailing: _Stepper(value: _rounds, min: 1, max: 12, onChanged: (v) => setState(() => _rounds = v)),
                      ),
                      GroupedRow(
                        title: 'Mỗi hiệp',
                        trailing: _Stepper(
                          value: _roundMinutes,
                          min: 1,
                          max: 10,
                          suffix: ' phút',
                          onChanged: (v) => setState(() => _roundMinutes = v),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? context.resolve(AppColors.brandFill) : context.resolve(AppColors.fill),
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(
            label,
            style: context.text.labelMedium!.copyWith(
              color: selected ? Colors.white : context.resolve(AppColors.label),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Stepper "– 3 +" như UIStepper / NSStepper.
class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.min, required this.max, required this.onChanged, this.suffix = ''});
  final int value;
  final int min;
  final int max;
  final String suffix;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final fill = context.resolve(AppColors.fill);
    Widget btn(IconData icon, VoidCallback? onTap) => CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 32),
          onPressed: onTap,
          child: Icon(icon, size: 18, color: context.resolve(onTap == null ? AppColors.tertiaryLabel : AppColors.label)),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text('$value$suffix', style: context.text.bodyLarge!.copyWith(color: context.resolve(AppColors.secondaryLabel))),
      const SizedBox(width: 12),
      Container(
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.sm)),
        child: Row(children: [
          btn(CupertinoIcons.minus, value > min ? () => onChanged(value - 1) : null),
          Container(width: 0.5, height: 18, color: context.resolve(AppColors.separator)),
          btn(CupertinoIcons.plus, value < max ? () => onChanged(value + 1) : null),
        ]),
      ),
    ]);
  }
}

class _SelectedGym extends StatelessWidget {
  const _SelectedGym({required this.gym, required this.onChange, required this.onClear});
  final Gym gym;
  final VoidCallback onChange;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final secondary = context.resolve(AppColors.secondaryLabel);
    final accent = context.resolve(AppColors.accent);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.sm, AppSpace.md),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const IconTile(icon: CupertinoIcons.building_2_fill, color: AppColors.accent),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(gym.name, style: context.text.bodyLarge!.copyWith(fontWeight: FontWeight.w600)),
            Text(
              [gym.address, if (gym.distanceKm != null) '${gym.distanceKm!.toStringAsFixed(1)} km'].join(' · '),
              style: context.text.bodySmall!.copyWith(color: secondary),
            ),
            const SizedBox(height: AppSpace.xs + 2),
            gym.hasSupervisor
                ? const AppTag(icon: CupertinoIcons.checkmark_shield_fill, label: 'Có giám sát', color: AppColors.success)
                : const AppTag(icon: CupertinoIcons.exclamationmark_triangle_fill, label: 'Không có giám sát', color: AppColors.warning),
          ]),
        ),
        Column(children: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
            minimumSize: const Size(0, 32),
            onPressed: onChange,
            child: Text('Đổi', style: context.text.bodyMedium!.copyWith(color: accent)),
          ),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
            minimumSize: const Size(0, 32),
            onPressed: onClear,
            child: Text('Bỏ', style: context.text.bodyMedium!.copyWith(color: secondary)),
          ),
        ]),
      ]),
    );
  }
}
