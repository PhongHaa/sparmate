import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/fight_labels.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/apple/apple_button.dart';
import '../../../../core/widgets/apple/grouped.dart';
import '../../../../core/widgets/apple/select_chip.dart';
import '../../../../core/widgets/apple/toast.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../profile/domain/my_profile.dart';
import '../../application/discover_controller.dart';

/// Bộ lọc ghép đối thủ. Lưu thẳng vào hồ sơ rồi tải lại Đấu trường.
Future<void> showMatchFilters(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 600),
      backgroundColor: context.resolve(AppColors.groupedBackground),
      builder: (_) => const _FiltersSheet(),
    );

const _ageFloor = 18.0;
const _ageCeil = 80.0;

class _FiltersSheet extends ConsumerStatefulWidget {
  const _FiltersSheet();

  @override
  ConsumerState<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends ConsumerState<_FiltersSheet> {
  late final MyProfile _p = ref.read(authControllerProvider).valueOrNull!;
  late double _distance = _p.maxDistanceKm.toDouble().clamp(1, 200);
  late double _weight = _p.weightToleranceKg.clamp(0, 40).toDouble();
  late final Set<String> _disciplines = {..._p.prefDisciplines};
  late final Set<String> _skills = {..._p.prefSkillLevels};
  late RangeValues _age = RangeValues(
    (_p.prefAgeMin ?? 18).toDouble().clamp(_ageFloor, _ageCeil),
    (_p.prefAgeMax ?? 80).toDouble().clamp(_ageFloor, _ageCeil),
  );
  var _saving = false;

  void _toggle(Set<String> set, String v) => setState(() => set.contains(v) ? set.remove(v) : set.add(v));

  void _reset() => setState(() {
        _distance = 25;
        _weight = 10;
        _disciplines.clear();
        _skills.clear();
        _age = const RangeValues(_ageFloor, _ageCeil);
      });

  Future<void> _apply() async {
    setState(() => _saving = true);
    try {
      final updated = await ref.read(profileRepositoryProvider).update({
        'max_distance_km': _distance.round(),
        'weight_tolerance_kg': _weight.roundToDouble(),
        'pref_disciplines': _disciplines.toList(),
        'pref_skill_levels': _skills.toList(),
        'pref_age_min': _age.start.round(),
        'pref_age_max': _age.end.round(),
      });
      ref.read(authControllerProvider.notifier).setProfile(updated);
      ref.invalidate(discoverControllerProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        showErrorToast(context, e);
        setState(() => _saving = false);
      }
    }
  }

  String get _ageLabel {
    final lo = _age.start.round(), hi = _age.end.round();
    if (lo <= _ageFloor && hi >= _ageCeil) return 'Mọi độ tuổi';
    if (hi >= _ageCeil) return 'Từ $lo tuổi';
    return '$lo – $hi tuổi';
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    final secondary = context.resolve(AppColors.secondaryLabel);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Thanh tiêu đề sheet: Đặt lại · Bộ lọc · Xong
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.md, AppSpace.sm, 0),
          child: Row(children: [
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              onPressed: _saving ? null : _reset,
              child: Text('Đặt lại', style: context.text.bodyLarge!.copyWith(color: accent)),
            ),
            Expanded(child: Text('Bộ lọc', textAlign: TextAlign.center, style: context.text.titleMedium)),
            const SizedBox(width: 84),
          ]),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              GroupedSection(
                header: 'Khoảng cách & cân nặng',
                separatorInset: 58,
                children: [
                  _SliderRow(
                    icon: CupertinoIcons.scope,
                    color: AppColors.indigo,
                    title: 'Bán kính',
                    value: '${_distance.round()} km',
                    child: CupertinoSlider(value: _distance, min: 1, max: 200, activeColor: accent, onChanged: (v) => setState(() => _distance = v)),
                  ),
                  _SliderRow(
                    icon: CupertinoIcons.gauge,
                    color: AppColors.ember,
                    title: 'Chênh lệch cân nặng',
                    value: '±${_weight.round()} kg',
                    child: CupertinoSlider(
                      value: _weight,
                      min: 0,
                      max: 40,
                      divisions: 40,
                      activeColor: accent,
                      onChanged: (v) => setState(() => _weight = v),
                    ),
                  ),
                ],
              ),
              GroupedSection(
                header: 'Tuổi đối thủ',
                footer: 'Người chưa ghi năm sinh vẫn hiện khi bạn không giới hạn tuổi.',
                children: [
                  _SliderRow(
                    icon: CupertinoIcons.person_2_fill,
                    color: AppColors.success,
                    title: 'Độ tuổi',
                    value: _ageLabel,
                    child: RangeSlider(
                      values: _age,
                      min: _ageFloor,
                      max: _ageCeil,
                      divisions: (_ageCeil - _ageFloor).round(),
                      activeColor: accent,
                      inactiveColor: context.resolve(AppColors.secondaryFill),
                      onChanged: (v) => setState(() => _age = v),
                    ),
                  ),
                ],
              ),
              _ChipSection(
                header: 'Môn võ',
                footer: _disciplines.isEmpty ? 'Không chọn = mọi môn.' : 'Chỉ hiện người tập ít nhất một môn đã chọn.',
                options: FightLabels.disciplines,
                selected: _disciplines,
                onToggle: (v) => _toggle(_disciplines, v),
              ),
              _ChipSection(
                header: 'Trình độ',
                footer: _skills.isEmpty ? 'Không chọn = mọi trình độ.' : null,
                options: FightLabels.skillLevels,
                selected: _skills,
                onToggle: (v) => _toggle(_skills, v),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                child: Text(
                  'Võ sĩ hay bỏ kèo sẽ bị đẩy xuống cuối, võ sĩ đã xác minh được ưu tiên.',
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall!.copyWith(color: secondary),
                ),
              ),
            ]),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.md),
            child: AppleButton(label: 'Áp dụng', loading: _saving, onPressed: _apply),
          ),
        ),
      ],
    );
  }
}

class _ChipSection extends StatelessWidget {
  const _ChipSection({
    required this.header,
    required this.options,
    required this.selected,
    required this.onToggle,
    this.footer,
  });

  final String header;
  final String? footer;
  final Map<String, String> options;
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) => GroupedSection(
        header: header,
        footer: footer,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                for (final e in options.entries)
                  SelectChip(label: e.value, selected: selected.contains(e.key), onTap: () => onToggle(e.key)),
              ],
            ),
          ),
        ],
      );
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({required this.icon, required this.color, required this.title, required this.value, required this.child});

  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.xs),
        child: Column(children: [
          Row(children: [
            IconTile(icon: icon, color: color),
            const SizedBox(width: AppSpace.md),
            Expanded(child: Text(title, style: context.text.bodyLarge)),
            Text(value, style: context.text.bodyLarge!.copyWith(color: context.resolve(AppColors.secondaryLabel)).tabular),
          ]),
          Padding(
            padding: const EdgeInsets.only(left: 34),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ]),
      );
}
