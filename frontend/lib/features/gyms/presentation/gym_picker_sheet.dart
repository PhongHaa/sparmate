import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/fight_labels.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/apple_field.dart';
import '../../../core/widgets/apple/tag.dart';
import '../data/gyms_repository.dart';
import '../domain/gym.dart';

/// Danh bạ phòng tập để chọn địa điểm hẹn trận. Gần nhất trước, lọc theo môn và từ khoá.
Future<Gym?> showGymPicker(BuildContext context, {String? discipline}) {
  return showModalBottomSheet<Gym>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => FractionallySizedBox(heightFactor: 0.9, child: _GymPicker(discipline: discipline)),
  );
}

class _GymPicker extends ConsumerStatefulWidget {
  const _GymPicker({this.discipline});
  final String? discipline;

  @override
  ConsumerState<_GymPicker> createState() => _GymPickerState();
}

class _GymPickerState extends ConsumerState<_GymPicker> {
  final _query = TextEditingController();
  late bool _onlyDiscipline = widget.discipline != null;
  Timer? _debounce;
  List<Gym>? _gyms;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final query = _query.text;
    final discipline = _onlyDiscipline ? widget.discipline : null;
    try {
      final gyms = await ref.read(gymsRepositoryProvider).search(query: query, discipline: discipline);
      // Bỏ kết quả cũ nếu người dùng đã gõ tiếp.
      if (!mounted || query != _query.text) return;
      setState(() {
        _gyms = gyms;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  void _onQuery(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _load);
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    final secondary = context.resolve(AppColors.secondaryLabel);
    final gyms = _gyms;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, 0),
        child: Row(children: [
          CupertinoButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Huỷ', style: context.text.bodyLarge!.copyWith(color: accent)),
          ),
          Expanded(child: Text('Chọn phòng tập', textAlign: TextAlign.center, style: context.text.titleMedium)),
          const SizedBox(width: 72),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.sm),
        child: AppleTextField(
          controller: _query,
          icon: CupertinoIcons.search,
          placeholder: 'Tên phòng tập, quận, thành phố',
          onChanged: _onQuery,
        ),
      ),
      if (widget.discipline != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter + AppSpace.xs, 0, AppSpace.gutter, AppSpace.sm),
          child: Row(children: [
            Expanded(
              child: Text(
                'Chỉ phòng có ${FightLabels.discipline(widget.discipline!)}',
                style: context.text.bodyMedium!.copyWith(color: secondary),
              ),
            ),
            CupertinoSwitch(
              value: _onlyDiscipline,
              activeTrackColor: context.resolve(AppColors.success),
              onChanged: (v) {
                setState(() => _onlyDiscipline = v);
                _load();
              },
            ),
          ]),
        ),
      Expanded(
        child: _error != null
            ? Center(child: Text(_error!, style: context.text.bodyMedium))
            : gyms == null
                ? const Center(child: CupertinoActivityIndicator())
                : gyms.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.xxl),
                          child: Text(
                            'Không tìm thấy phòng tập phù hợp. Thử bỏ bộ lọc môn hoặc đổi từ khoá.',
                            textAlign: TextAlign.center,
                            style: context.text.bodyMedium!.copyWith(color: secondary),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
                        itemCount: gyms.length,
                        separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
                        itemBuilder: (_, i) => _GymTile(gym: gyms[i], onTap: () => Navigator.of(context).pop(gyms[i])),
                      ),
      ),
    ]);
  }
}

class _GymTile extends StatelessWidget {
  const _GymTile({required this.gym, required this.onTap});
  final Gym gym;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final secondary = context.resolve(AppColors.secondaryLabel);
    return Material(
      color: context.resolve(AppColors.card),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md + 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(gym.name, style: context.text.titleSmall)),
              if (gym.distanceKm != null)
                Text(
                  '${gym.distanceKm!.toStringAsFixed(1)} km',
                  style: context.text.bodySmall!.copyWith(color: secondary).tabular,
                ),
            ]),
            const SizedBox(height: 2),
            Text('${gym.address}, ${gym.city}', style: context.text.bodySmall!.copyWith(color: secondary)),
            if (gym.openHours.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('Mở cửa ${gym.openHours}', style: context.text.bodySmall!.copyWith(color: secondary)),
              ),
            const SizedBox(height: AppSpace.sm),
            Wrap(spacing: AppSpace.xs + 2, runSpacing: AppSpace.xs + 2, children: [
              gym.hasSupervisor
                  ? const AppTag(icon: CupertinoIcons.checkmark_shield_fill, label: 'Có giám sát', color: AppColors.success)
                  : const AppTag(icon: CupertinoIcons.exclamationmark_triangle_fill, label: 'Không có giám sát', color: AppColors.warning),
              for (final d in gym.disciplines) AppTag(label: FightLabels.discipline(d)),
            ]),
          ]),
        ),
      ),
    );
  }
}
