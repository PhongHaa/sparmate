import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/fight_labels.dart';
import '../../../core/location/location_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/apple_button.dart';
import '../../../core/widgets/apple/grouped.dart';
import '../../../core/widgets/apple/tag.dart';
import '../../../core/widgets/apple/toast.dart';
import '../../../core/widgets/fighter_avatar.dart';
import '../../auth/application/auth_controller.dart';
import '../../discover/application/discover_controller.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/my_profile.dart';

/// Thiết lập hồ sơ sau khi đăng ký: mỗi màn một câu hỏi.
/// 0 môn võ · 1 trình độ · 2 thể hình · 3 vị trí · 4 hoàn tất.
/// Lưu hồ sơ ở bước 2 (đủ dữ liệu để ghép cặp), vị trí lưu riêng ở bước 3.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  static const _steps = 4; // không tính màn hoàn tất

  final _pages = PageController();
  var _step = 0;
  var _busy = false;

  late final Set<String> _disciplines;
  late String _skill;
  late String _stance; // '' = chưa rõ
  late int _birthYear;
  late double _weight;
  late double _height;
  late double _radius;

  @override
  void initState() {
    super.initState();
    final p = ref.read(authControllerProvider).valueOrNull;
    _disciplines = {...?p?.disciplines};
    _skill = p?.skillLevel ?? 'beginner';
    _stance = p?.stance ?? '';
    _birthYear = p?.birthYear ?? DateTime.now().year - 25;
    _weight = (p?.weightKg ?? 65).clamp(40, 150).toDouble();
    _height = (p?.heightCm ?? 170).clamp(140, 210).toDouble();
    _radius = (p?.maxDistanceKm ?? 25).clamp(5, 100).toDouble();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  MyProfile? get _me => ref.read(authControllerProvider).valueOrNull;

  bool get _canContinue => switch (_step) {
        0 => _disciplines.isNotEmpty,
        _ => true,
      };

  void _go(int step) {
    setState(() => _step = step);
    _pages.animateToPage(step, duration: AppMotion.slow, curve: AppMotion.standard);
  }

  Future<void> _guard(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) showErrorToast(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _next() async {
    if (!_canContinue || _busy) return;
    if (_step == 2) {
      await _guard(() async {
        final updated = await ref.read(profileRepositoryProvider).update({
          'disciplines': _disciplines.toList(),
          'skill_level': _skill,
          'stance': _stance.isEmpty ? null : _stance,
          'birth_year': _birthYear,
          'weight_kg': _weight.roundToDouble(),
          'height_cm': _height.round(),
        });
        ref.read(authControllerProvider.notifier).setProfile(updated);
        _go(3);
      });
      return;
    }
    _go(_step + 1);
  }

  Future<void> _enableLocation() => _guard(() async {
        final pos = await currentPosition();
        final repo = ref.read(profileRepositoryProvider);
        await repo.updateLocation(pos.latitude, pos.longitude);
        final updated = await repo.update({'max_distance_km': _radius.round()});
        ref.read(authControllerProvider.notifier).setProfile(updated);
        _go(4);
      });

  void _enterArena() {
    ref.invalidate(discoverControllerProvider);
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final done = _step >= _steps;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                _Header(
                  step: _step,
                  total: _steps,
                  onBack: _step > 0 && !done && !_busy ? () => _go(_step - 1) : null,
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _StepPage(
                        title: 'Bạn tập môn gì?',
                        subtitle: 'Chọn một hoặc nhiều môn. Đối thủ cùng môn sẽ được ưu tiên.',
                        child: _DisciplineGrid(
                          selected: _disciplines,
                          onToggle: (d) => setState(() => _disciplines.contains(d) ? _disciplines.remove(d) : _disciplines.add(d)),
                        ),
                      ),
                      _StepPage(
                        title: 'Trình độ của bạn',
                        subtitle: 'Để ghép bạn với người cùng tầm, đấu tập vui mà không ai bị bắt nạt.',
                        child: _LevelStep(
                          skill: _skill,
                          stance: _stance,
                          onSkill: (v) => setState(() => _skill = v),
                          onStance: (v) => setState(() => _stance = v),
                        ),
                      ),
                      _StepPage(
                        title: 'Thể hình',
                        subtitle: 'Dùng để ghép cùng hạng cân. Người khác chỉ thấy tuổi, không thấy năm sinh.',
                        child: _BodyStep(
                          weight: _weight,
                          height: _height,
                          birthYear: _birthYear,
                          onWeight: (v) => setState(() => _weight = v),
                          onHeight: (v) => setState(() => _height = v),
                          onBirthYear: (v) => setState(() => _birthYear = v),
                        ),
                      ),
                      _StepPage(
                        title: 'Tìm đối thủ gần bạn',
                        subtitle: 'Vị trí chỉ dùng để tính khoảng cách. Người khác không bao giờ thấy toạ độ của bạn.',
                        child: _LocationStep(radius: _radius, onRadius: (v) => setState(() => _radius = v)),
                      ),
                      _DoneStep(profile: _me),
                    ],
                  ),
                ),
                _BottomBar(
                  children: switch (_step) {
                    3 => [
                        AppleButton(
                          label: 'Cho phép truy cập vị trí',
                          icon: CupertinoIcons.location_fill,
                          loading: _busy,
                          onPressed: _enableLocation,
                        ),
                        AppleButton(label: 'Để sau', kind: AppleButtonKind.plain, onPressed: _busy ? null : () => _go(4)),
                      ],
                    4 => [AppleButton(label: 'Vào Đấu trường', icon: CupertinoIcons.flame_fill, onPressed: _enterArena)],
                    _ => [
                        AppleButton(
                          label: _step == 0 && _disciplines.isEmpty ? 'Chọn ít nhất 1 môn' : 'Tiếp tục',
                          loading: _busy,
                          onPressed: _canContinue ? _next : null,
                        ),
                      ],
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Khung chung
// ---------------------------------------------------------------------------

/// Nút quay lại + thanh tiến trình chia đoạn, mỗi đoạn một bước.
class _Header extends StatelessWidget {
  const _Header({required this.step, required this.total, required this.onBack});
  final int step;
  final int total;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final done = step >= total;
    return SizedBox(
      height: AppSize.minTap + AppSpace.md,
      child: Row(
        children: [
          SizedBox(
            width: AppSize.minTap + AppSpace.sm,
            child: AnimatedOpacity(
              duration: AppMotion.fast,
              opacity: onBack == null ? 0 : 1,
              child: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: onBack,
                child: Icon(CupertinoIcons.chevron_back, color: context.resolve(AppColors.accent), semanticLabel: 'Quay lại'),
              ),
            ),
          ),
          Expanded(
            child: AnimatedOpacity(
              duration: AppMotion.base,
              opacity: done ? 0 : 1,
              child: Semantics(
                label: 'Bước ${step + 1} trên $total',
                child: Row(
                  children: [
                    for (var i = 0; i < total; i++)
                      Expanded(
                        child: AnimatedContainer(
                          duration: AppMotion.base,
                          curve: AppMotion.standard,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                          decoration: BoxDecoration(
                            color: i <= step
                                ? context.resolve(AppColors.accent)
                                : context.resolve(AppColors.label).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: AppSize.minTap + AppSpace.sm,
            child: done
                ? null
                : Text(
                    '${step + 1}/$total',
                    textAlign: TextAlign.center,
                    style: context.text.labelMedium!.copyWith(color: context.resolve(AppColors.secondaryLabel)).tabular,
                  ),
          ),
        ],
      ),
    );
  }
}

class _StepPage extends StatelessWidget {
  const _StepPage({required this.title, required this.subtitle, required this.child});
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.lg, AppSpace.xl, AppSpace.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: context.text.headlineLarge),
          const SizedBox(height: AppSpace.sm),
          Text(subtitle, style: context.text.bodyLarge!.copyWith(color: context.resolve(AppColors.secondaryLabel))),
          const SizedBox(height: AppSpace.xxl),
          child,
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.sm, AppSpace.xl, AppSpace.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpace.xs),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Ô chọn có viền màu khi được chọn. Dùng cho môn võ và trình độ.
class _SelectableCard extends StatelessWidget {
  const _SelectableCard({required this.selected, required this.onTap, required this.child, this.multi = false});
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final bool multi;

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            padding: const EdgeInsets.all(AppSpace.md + 2),
            decoration: BoxDecoration(
              color: selected ? accent.withValues(alpha: context.isDark ? 0.16 : 0.07) : context.resolve(AppColors.card),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected ? accent : context.resolve(AppColors.separator),
                width: selected ? 1.5 : 0.5,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: child),
                const SizedBox(width: AppSpace.sm),
                Icon(
                  selected
                      ? CupertinoIcons.checkmark_circle_fill
                      : CupertinoIcons.circle,
                  size: AppSize.iconMd,
                  color: selected ? accent : context.resolve(AppColors.tertiaryLabel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bước 0: môn võ
// ---------------------------------------------------------------------------

class _DisciplineGrid extends StatelessWidget {
  const _DisciplineGrid({required this.selected, required this.onToggle});
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  /// Mô tả ngắn để người mới biết môn đó đánh thế nào.
  static const _hints = {
    'boxing': 'Chỉ dùng tay',
    'muay_thai': 'Tay, chân, gối, chỏ',
    'kickboxing': 'Đấm và đá',
    'mma': 'Đứng đòn, vật, địa chiến',
    'bjj': 'Địa chiến, khoá siết',
    'wrestling': 'Quật ngã, khống chế',
    'karate': 'Giữ khoảng cách, đòn dứt khoát',
    'taekwondo': 'Đòn chân tốc độ',
    'vovinam': 'Võ Việt, đòn chân kẹp',
    'judo': 'Ném, quật, ghì',
  };

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const gap = AppSpace.sm + 2;
      final w = (c.maxWidth - gap) / 2;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final entry in FightLabels.disciplines.entries)
                SizedBox(
                  width: w,
                  child: _SelectableCard(
                    multi: true,
                    selected: selected.contains(entry.key),
                    onTap: () => onToggle(entry.key),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(entry.value, style: context.text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: AppSpace.xxs),
                        // Mô tả tối đa 2 dòng, chiều cao cố định để các ô trong lưới đều nhau.
                        SizedBox(
                          height: 36,
                          child: Text(
                            _hints[entry.key] ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          AnimatedOpacity(
            duration: AppMotion.fast,
            opacity: selected.isEmpty ? 0 : 1,
            child: Text(
              'Đã chọn ${selected.length} môn',
              style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
            ),
          ),
        ],
      );
    });
  }
}

// ---------------------------------------------------------------------------
// Bước 1: trình độ + tấn đứng
// ---------------------------------------------------------------------------

class _LevelStep extends StatelessWidget {
  const _LevelStep({required this.skill, required this.stance, required this.onSkill, required this.onStance});
  final String skill;
  final String stance;
  final ValueChanged<String> onSkill;
  final ValueChanged<String> onStance;

  static const _levels = [
    ('beginner', CupertinoIcons.leaf_arrow_circlepath, AppColors.success, 'Dưới 1 năm, mới đấu tập vài lần'),
    ('amateur', CupertinoIcons.flame_fill, AppColors.warning, 'Tập đều, đã đấu tập hoặc thi phong trào'),
    ('pro', CupertinoIcons.rosette, AppColors.indigo, 'Thi đấu chính thức hoặc là huấn luyện viên'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (code, icon, color, hint) in _levels) ...[
          _SelectableCard(
            selected: skill == code,
            onTap: () => onSkill(code),
            child: Row(
              children: [
                IconTile(icon: icon, color: color, size: 36),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(FightLabels.skill(code), style: context.text.titleMedium),
                      const SizedBox(height: AppSpace.xxs),
                      Text(hint, style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel))),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.sm + 2),
        ],
        const SizedBox(height: AppSpace.lg),
        Padding(
          padding: const EdgeInsets.only(left: AppSpace.lg, bottom: 7),
          child: Text(
            'TẤN ĐỨNG (KHÔNG BẮT BUỘC)',
            style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel), letterSpacing: 0.2),
          ),
        ),
        CupertinoSlidingSegmentedControl<String>(
          groupValue: stance,
          onValueChanged: (v) => onStance(v ?? ''),
          children: {
            '': _seg(context, 'Chưa rõ'),
            'orthodox': _seg(context, 'Thuận'),
            'southpaw': _seg(context, 'Nghịch'),
            'switch': _seg(context, 'Đổi tấn'),
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, 7, AppSpace.lg, 0),
          child: Text(
            stance.isEmpty ? 'Có thể bổ sung sau trong Hồ sơ.' : FightLabels.stance(stance),
            style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
          ),
        ),
      ],
    );
  }

  Widget _seg(BuildContext context, String label) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Text(label, style: context.text.labelMedium),
      );
}

// ---------------------------------------------------------------------------
// Bước 2: thể hình
// ---------------------------------------------------------------------------

class _BodyStep extends StatelessWidget {
  const _BodyStep({
    required this.weight,
    required this.height,
    required this.birthYear,
    required this.onWeight,
    required this.onHeight,
    required this.onBirthYear,
  });

  final double weight;
  final double height;
  final int birthYear;
  final ValueChanged<double> onWeight;
  final ValueChanged<double> onHeight;
  final ValueChanged<int> onBirthYear;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().year;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Measure(label: 'Cân nặng', unit: 'kg', value: weight, min: 40, max: 150, onChanged: onWeight),
        const SizedBox(height: AppSpace.sm + 2),
        _Measure(label: 'Chiều cao', unit: 'cm', value: height, min: 140, max: 210, onChanged: onHeight),
        const SizedBox(height: AppSpace.sm + 2),
        _Panel(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Năm sinh', style: context.text.titleSmall),
                    const SizedBox(height: AppSpace.xxs),
                    Text(
                      '${now - birthYear} tuổi',
                      style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)).tabular,
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 120,
                height: 110,
                child: CupertinoPicker(
                  itemExtent: 34,
                  scrollController: FixedExtentScrollController(initialItem: now - 18 - birthYear),
                  onSelectedItemChanged: (i) {
                    HapticFeedback.selectionClick();
                    onBirthYear(now - 18 - i);
                  },
                  children: [
                    for (var y = now - 18; y >= now - 80; y--)
                      Center(child: Text('$y', style: context.text.titleMedium!.tabular)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md + 2, AppSpace.lg, AppSpace.md + 2),
        decoration: BoxDecoration(
          color: context.resolve(AppColors.card),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: child,
      );
}

/// Số đo: giá trị lớn + nút −/+ để chỉnh từng đơn vị + thanh trượt để chỉnh nhanh.
class _Measure extends StatelessWidget {
  const _Measure({
    required this.label,
    required this.unit,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String unit;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  void _nudge(double d) {
    HapticFeedback.selectionClick();
    onChanged((value + d).clamp(min, max));
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    return _Panel(
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(label, style: context.text.titleSmall),
              const Spacer(),
              _StepButton(icon: CupertinoIcons.minus, onTap: value > min ? () => _nudge(-1) : null),
              SizedBox(
                width: 96,
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: value.round().toString(), style: context.text.headlineMedium!.tabular),
                    TextSpan(
                      text: ' $unit',
                      style: context.text.bodyMedium!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
                    ),
                  ]),
                  textAlign: TextAlign.center,
                ),
              ),
              _StepButton(icon: CupertinoIcons.plus, onTap: value < max ? () => _nudge(1) : null),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          SizedBox(
            width: double.infinity,
            child: CupertinoSlider(
              value: value,
              min: min,
              max: max,
              divisions: (max - min).round(),
              activeColor: accent,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size.square(AppSize.minTap - 8),
      onPressed: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(color: context.resolve(AppColors.fill), shape: BoxShape.circle),
        child: Icon(icon, size: AppSize.iconSm, color: context.resolve(onTap == null ? AppColors.tertiaryLabel : AppColors.label)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bước 3: vị trí
// ---------------------------------------------------------------------------

class _LocationStep extends StatelessWidget {
  const _LocationStep({required this.radius, required this.onRadius});
  final double radius;
  final ValueChanged<double> onRadius;

  @override
  Widget build(BuildContext context) {
    final info = context.resolve(AppColors.info);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Radar: vòng tròn đồng tâm, to dần theo bán kính đang chọn.
        SizedBox(
          height: 180,
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                for (final (k, a) in [(1.0, 0.07), (0.7, 0.1), (0.42, 0.16)])
                  AnimatedContainer(
                    duration: AppMotion.base,
                    curve: AppMotion.standard,
                    width: (90 + radius * 0.9) * k,
                    height: (90 + radius * 0.9) * k,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: info.withValues(alpha: a),
                      border: Border.all(color: info.withValues(alpha: a * 2), width: 0.5),
                    ),
                  ),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: info, boxShadow: AppShadow.glow(info)),
                  child: const Icon(CupertinoIcons.location_fill, color: Colors.white, size: 24),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        _Panel(
          child: Column(
            children: [
              Row(
                children: [
                  Text('Bán kính tìm kiếm', style: context.text.titleSmall),
                  const Spacer(),
                  Text(
                    '${radius.round()} km',
                    style: context.text.titleMedium!.copyWith(color: context.resolve(AppColors.accent)).tabular,
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.xs),
              SizedBox(
                width: double.infinity,
                child: CupertinoSlider(
                  value: radius,
                  min: 5,
                  max: 100,
                  divisions: 19,
                  activeColor: context.resolve(AppColors.accent),
                  onChanged: onRadius,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, 7, AppSpace.lg, 0),
          child: Text(
            'Chưa bật vị trí thì bạn vẫn thấy võ sĩ, nhưng không lọc được theo khoảng cách.',
            style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Bước 4: hoàn tất
// ---------------------------------------------------------------------------

class _DoneStep extends StatelessWidget {
  const _DoneStep({required this.profile});
  final MyProfile? profile;

  static const _tips = [
    (CupertinoIcons.arrow_right, AppColors.fight, 'Quẹt phải để Chiến', 'Hai bên cùng Chiến là thành kèo'),
    (CupertinoIcons.arrow_up, AppColors.challenge, 'Quẹt lên để Thách đấu', '3 lượt mỗi ngày, đối thủ sẽ thấy bạn trước'),
    (CupertinoIcons.info_circle_fill, AppColors.info, 'Chạm vào thẻ', 'Xem hồ sơ đầy đủ trước khi quyết định'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = profile;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.xxl, AppSpace.xl, AppSpace.xxl),
      child: Column(
        children: [
          if (p != null)
            Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.brandGradient),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, color: context.resolve(AppColors.groupedBackground)),
                child: FighterAvatar(
                  seed: p.id,
                  name: p.displayName,
                  photoUrl: p.photos.isEmpty ? null : p.photos.first,
                  radius: 48,
                ),
              ),
            ),
          const SizedBox(height: AppSpace.xl),
          Text('Sẵn sàng lên sàn!', textAlign: TextAlign.center, style: context.text.headlineLarge),
          const SizedBox(height: AppSpace.sm),
          Text(
            'Hồ sơ của ${p?.displayName ?? 'bạn'} đã xong. Thêm ảnh và lời giới thiệu trong Hồ sơ để dễ được nhận kèo hơn.',
            textAlign: TextAlign.center,
            style: context.text.bodyLarge!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
          ),
          if (p != null) ...[
            const SizedBox(height: AppSpace.lg),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                for (final d in p.disciplines) AppTag(label: FightLabels.discipline(d), color: AppColors.accent, large: true),
                AppTag(label: FightLabels.skill(p.skillLevel), large: true),
                if (p.weightKg != null) AppTag(label: '${p.weightKg!.round()} kg', large: true),
              ],
            ),
          ],
          const SizedBox(height: AppSpace.xxl),
          GroupedSection(
            margin: EdgeInsets.zero,
            children: [
              for (final (icon, color, title, subtitle) in _tips)
                GroupedRow(title: title, subtitle: subtitle, icon: icon, iconColor: color),
            ],
          ),
        ],
      ),
    );
  }
}
