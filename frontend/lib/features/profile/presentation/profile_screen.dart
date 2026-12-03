import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/fight_labels.dart';
import '../../../core/config/env.dart';
import '../../../core/location/location_service.dart';
import '../../../core/media/pick_image.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/alerts.dart';
import '../../../core/widgets/apple/apple_field.dart';
import '../../../core/widgets/apple/grouped.dart';
import '../../../core/widgets/apple/sliver_nav_bar.dart';
import '../../../core/widgets/apple/toast.dart';
import '../../../core/widgets/fighter_avatar.dart';
import '../../../core/widgets/trust_badges.dart';
import '../../auth/application/auth_controller.dart';
import '../../discover/application/discover_controller.dart';
import '../../discover/presentation/widgets/filters_sheet.dart';
import '../../premium/application/premium_controller.dart';
import '../data/profile_repository.dart';
import '../domain/my_profile.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authControllerProvider).valueOrNull;
    if (profile == null) return const Center(child: CupertinoActivityIndicator());
    return _ProfileForm(key: ValueKey(profile.id), profile: profile);
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({super.key, required this.profile});
  final MyProfile profile;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final _name = TextEditingController(text: widget.profile.displayName);
  late final _bio = TextEditingController(text: widget.profile.bio);
  late final _birthYear = TextEditingController(text: widget.profile.birthYear?.toString() ?? '');
  late final _weight = TextEditingController(text: widget.profile.weightKg?.toStringAsFixed(0) ?? '');
  late final _height = TextEditingController(text: widget.profile.heightCm?.toString() ?? '');
  late String _stance = widget.profile.stance ?? 'orthodox';
  late String _skill = widget.profile.skillLevel;
  late final Set<String> _disciplines = {...widget.profile.disciplines};
  var _saving = false;
  var _locating = false;

  @override
  void dispose() {
    for (final c in [_name, _bio, _birthYear, _weight, _height]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final updated = await ref.read(profileRepositoryProvider).update({
        'display_name': _name.text.trim(),
        'bio': _bio.text.trim(),
        'birth_year': ?int.tryParse(_birthYear.text),
        'weight_kg': ?double.tryParse(_weight.text),
        'height_cm': ?int.tryParse(_height.text),
        'stance': _stance,
        'skill_level': _skill,
        'disciplines': _disciplines.toList(),
      });
      ref.read(authControllerProvider.notifier).setProfile(updated);
      ref.invalidate(discoverControllerProvider);
      if (mounted) showToast(context, 'Đã lưu hồ sơ');
    } catch (e) {
      if (mounted) showErrorToast(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _updateLocation() async {
    setState(() => _locating = true);
    try {
      final pos = await currentPosition();
      final updated = await ref.read(profileRepositoryProvider).updateLocation(pos.latitude, pos.longitude);
      ref.read(authControllerProvider.notifier).setProfile(updated);
      ref.invalidate(discoverControllerProvider);
      if (mounted) showToast(context, 'Đã cập nhật vị trí', icon: CupertinoIcons.location_fill);
    } catch (e) {
      if (mounted) showErrorToast(context, e);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _logout() async {
    final ok = await showAppleConfirm(
      context,
      title: 'Đăng xuất?',
      message: 'Bạn sẽ cần đăng nhập lại để tiếp tục tìm kèo.',
      confirmLabel: 'Đăng xuất',
      destructive: true,
    );
    if (ok) await ref.read(authControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(authControllerProvider).valueOrNull ?? widget.profile;
    final accent = context.resolve(AppColors.accent);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          AppleSliverNavBar(
            title: 'Hồ sơ',
            trailing: _saving
                ? const Padding(padding: EdgeInsets.all(12), child: CupertinoActivityIndicator())
                : CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    onPressed: _save,
                    child: Text('Lưu', style: context.text.titleMedium!.copyWith(color: accent)),
                  ),
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _IdentityCard(profile: p),

                _PremiumCard(profile: p),

                _PhotosSection(photos: p.photos),

                GroupedSection(
                  header: 'An toàn & tin cậy',
                  separatorInset: 58,
                  children: [
                    GroupedRow(
                      icon: CupertinoIcons.checkmark_seal_fill,
                      iconColor: AppColors.info,
                      title: 'Xác minh danh tính',
                      value: switch ((p.verified, p.verificationStatus)) {
                        (true, _) => 'Đã xác minh',
                        (_, 'pending') => 'Đang chờ duyệt',
                        (_, 'rejected') => 'Chưa đạt',
                        _ => 'Chưa xác minh',
                      },
                      chevron: true,
                      onTap: () => context.push('/verification'),
                    ),
                    GroupedRow(
                      icon: CupertinoIcons.slider_horizontal_3,
                      iconColor: AppColors.indigo,
                      title: 'Bộ lọc đối thủ',
                      value: '${p.maxDistanceKm} km · ±${p.weightToleranceKg.round()} kg'
                          '${p.activeFilterCount > 0 ? ' · +${p.activeFilterCount}' : ''}',
                      chevron: true,
                      onTap: () => showMatchFilters(context),
                    ),
                    GroupedRow(
                      icon: CupertinoIcons.hand_raised_fill,
                      iconColor: AppColors.dodge,
                      title: 'Đã chặn',
                      chevron: true,
                      onTap: () => context.push('/blocked'),
                    ),
                  ],
                ),

                GroupedSection(
                  header: 'Vị trí',
                  footer: 'Chỉ hiển thị khoảng cách cho người khác, không bao giờ lộ toạ độ chính xác.',
                  separatorInset: 58,
                  children: [
                    GroupedRow(
                      icon: CupertinoIcons.location_fill,
                      iconColor: AppColors.info,
                      title: p.hasLocation ? 'Đã bật vị trí' : 'Chưa có vị trí',
                      subtitle: p.hasLocation
                          ? '${p.lat!.toStringAsFixed(3)}, ${p.lng!.toStringAsFixed(3)}'
                          : 'Cập nhật để thấy đối thủ trong bán kính',
                      trailing: _locating
                          ? const CupertinoActivityIndicator()
                          : CupertinoButton(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 32),
                              onPressed: _updateLocation,
                              child: Text('Cập nhật', style: context.text.bodyLarge!.copyWith(color: accent)),
                            ),
                    ),
                  ],
                ),

                GroupedSection(
                  header: 'Thông tin võ sĩ',
                  children: [
                    GroupedFieldRow(label: 'Biệt danh', controller: _name, placeholder: 'Bắt buộc'),
                    GroupedFieldRow(label: 'Năm sinh', controller: _birthYear, placeholder: 'VD: 1998', keyboardType: TextInputType.number),
                    GroupedFieldRow(label: 'Cân nặng', controller: _weight, placeholder: '—', keyboardType: TextInputType.number, suffix: 'kg'),
                    GroupedFieldRow(label: 'Chiều cao', controller: _height, placeholder: '—', keyboardType: TextInputType.number, suffix: 'cm'),
                  ],
                ),

                GroupedSection(
                  header: 'Giới thiệu',
                  footer: 'Lối đánh, lịch tập, phòng tập quen. Tối đa 500 ký tự.',
                  children: [
                    AppleTextField(controller: _bio, plain: true, placeholder: 'Viết vài dòng về bạn…', minLines: 3, maxLines: 6, maxLength: 500),
                  ],
                ),

                GroupedSection(
                  header: 'Thế đứng',
                  footer: FightLabels.stance(_stance),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: CupertinoSlidingSegmentedControl<String>(
                        groupValue: _stance,
                        onValueChanged: (v) => setState(() => _stance = v ?? _stance),
                        children: const {
                          'orthodox': Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Thuận')),
                          'southpaw': Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Nghịch')),
                          'switch': Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Đổi tấn')),
                        },
                      ),
                    ),
                  ],
                ),

                GroupedSection(
                  header: 'Trình độ',
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: CupertinoSlidingSegmentedControl<String>(
                        groupValue: _skill,
                        onValueChanged: (v) => setState(() => _skill = v ?? _skill),
                        children: {
                          for (final e in FightLabels.skillLevels.entries)
                            e.key: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(e.value)),
                        },
                      ),
                    ),
                  ],
                ),

                GroupedSection(
                  header: 'Môn võ',
                  footer: _disciplines.isEmpty ? 'Chọn ít nhất một môn để được ghép chính xác hơn.' : 'Đã chọn ${_disciplines.length} môn.',
                  children: [
                    for (final e in FightLabels.disciplines.entries)
                      GroupedRow(
                        title: e.value,
                        onTap: () => setState(() =>
                            _disciplines.contains(e.key) ? _disciplines.remove(e.key) : _disciplines.add(e.key)),
                        trailing: _disciplines.contains(e.key)
                            ? Icon(CupertinoIcons.checkmark_alt, color: accent, size: 22)
                            : const SizedBox(height: 22),
                      ),
                  ],
                ),

                GroupedSection(
                  separatorInset: 58,
                  children: [
                    GroupedRow(
                      icon: CupertinoIcons.gear_alt_fill,
                      iconColor: CupertinoColors.systemGrey,
                      title: 'Cài đặt',
                      subtitle: 'Mật khẩu, giao diện, điều khoản',
                      chevron: true,
                      onTap: () => context.push('/settings'),
                    ),
                  ],
                ),

                GroupedSection(
                  children: [
                    GroupedRow(title: 'Đăng xuất', titleColor: AppColors.accent, center: true, onTap: _logout),
                  ],
                ),

                Padding(
                  padding: EdgeInsets.fromLTRB(32, 0, 32, MediaQuery.paddingOf(context).bottom + 24),
                  child: Text(
                    'SparMate ${Env.appVersion} · Chỉ đấu tập tự nguyện, có đồ bảo hộ và người giám sát.',
                    textAlign: TextAlign.center,
                    style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.tertiaryLabel)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lối vào gói Premium: banner gradient khi chưa có, dòng trạng thái khi đang dùng.
class _PremiumCard extends StatelessWidget {
  const _PremiumCard({required this.profile});
  final MyProfile profile;

  @override
  Widget build(BuildContext context) {
    final until = profile.premiumUntil;
    if (profile.isPremium && until != null) {
      return GroupedSection(
        separatorInset: 58,
        children: [
          GroupedRow(
            icon: CupertinoIcons.star_circle_fill,
            iconColor: PremiumBadge.gold,
            title: 'SparMate Premium',
            subtitle: 'Hiệu lực đến ${DateFormat('dd/MM/yyyy').format(until)}',
            chevron: true,
            onTap: () => openPremium(context),
          ),
        ],
      );
    }
    final white = Colors.white;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      child: Material(
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(gradient: AppColors.brandGradient),
          child: InkWell(
            onTap: () => openPremium(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: white),
                  child: const Icon(CupertinoIcons.star_circle_fill, color: PremiumBadge.gold, size: 32),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Nâng cấp Premium', style: context.text.titleMedium!.copyWith(color: white)),
                    const SizedBox(height: 1),
                    Text(
                      'Xem ai đã Chiến bạn, thêm lượt Thách đấu, hoàn tác thoải mái.',
                      style: context.text.bodySmall!.copyWith(color: white.withValues(alpha: 0.88)),
                    ),
                  ]),
                ),
                Icon(CupertinoIcons.chevron_forward, size: 17, color: white.withValues(alpha: 0.8)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Thẻ nhận diện ở đầu trang, giống thẻ Apple ID trong Settings.
class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.profile});
  final MyProfile profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final secondary = context.resolve(AppColors.secondaryLabel);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      child: Column(
        children: [
          FighterAvatar(seed: p.id, name: p.displayName, photoUrl: p.photos.firstOrNull, radius: 46),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(child: Text(p.displayName, style: context.text.headlineSmall, textAlign: TextAlign.center)),
            if (p.verified) ...[const SizedBox(width: AppSpace.xs + 2), const VerifiedBadge(size: 22)],
            if (p.isPremium) ...[const SizedBox(width: AppSpace.xs), const PremiumBadge(size: 22)],
          ]),
          const SizedBox(height: 2),
          Text(p.email, style: context.text.bodySmall!.copyWith(color: secondary)),
          if (p.reputation.hasRating || p.reputation.noShowCount > 0) ...[
            const SizedBox(height: AppSpace.xs + 2),
            ReputationLabel(reputation: p.reputation, color: secondary),
          ],
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(color: context.resolve(AppColors.card), borderRadius: BorderRadius.circular(AppRadius.md)),
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  _Stat(value: '${p.elo}', label: FightLabels.rank(p.elo), color: AppColors.gold),
                  const _VDivider(),
                  _Stat(value: '${p.wins}', label: 'Thắng', color: AppColors.success),
                  const _VDivider(),
                  _Stat(value: '${p.losses}', label: 'Thua', color: AppColors.danger),
                  const _VDivider(),
                  _Stat(value: '${p.draws}', label: 'Hoà', color: AppColors.dodge),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VDivider extends StatelessWidget {
  const _VDivider();

  @override
  Widget build(BuildContext context) => Container(width: 0.5, color: context.resolve(AppColors.separator));
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color});
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(value, style: context.text.titleLarge!.copyWith(color: context.resolve(color), fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(label, style: context.text.labelSmall!.copyWith(color: context.resolve(AppColors.secondaryLabel))),
        ]),
      );
}

/// Album ảnh: tối đa 6, ảnh đầu là ảnh chính. Thay đổi lưu ngay, không cần bấm Lưu.
class _PhotosSection extends ConsumerStatefulWidget {
  const _PhotosSection({required this.photos});
  final List<String> photos;

  @override
  ConsumerState<_PhotosSection> createState() => _PhotosSectionState();
}

class _PhotosSectionState extends ConsumerState<_PhotosSection> {
  static const _max = 6;
  var _uploading = false;

  ProfileRepository get _repo => ref.read(profileRepositoryProvider);

  Future<void> _apply(Future<MyProfile> Function() action, {String? success}) async {
    try {
      final p = await action();
      ref.read(authControllerProvider.notifier).setProfile(p);
      ref.invalidate(discoverControllerProvider);
      if (success != null && mounted) showToast(context, success);
    } catch (e) {
      if (mounted) showErrorToast(context, e);
    }
  }

  Future<void> _add() async {
    final PickedImage? img;
    try {
      img = await pickImageWithSource(context);
    } catch (e) {
      if (mounted) showErrorToast(context, e);
      return;
    }
    if (img == null) return;
    setState(() => _uploading = true);
    await _apply(() => _repo.uploadPhoto(img!.bytes, img.filename), success: 'Đã thêm ảnh');
    if (mounted) setState(() => _uploading = false);
  }

  Future<void> _options(int index) async {
    final photos = widget.photos;
    final action = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        actions: [
          if (index > 0)
            CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx, 'main'), child: const Text('Đặt làm ảnh chính')),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, 'remove'),
            child: const Text('Xoá ảnh'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(ctx), child: const Text('Huỷ')),
      ),
    );
    switch (action) {
      case 'main':
        await _apply(() => _repo.setPhotos([photos[index], ...photos.where((p) => p != photos[index])]));
      case 'remove':
        if (!mounted) return;
        final ok = await showAppleConfirm(
          context,
          title: 'Xoá ảnh này?',
          message: 'Ảnh sẽ bị xoá khỏi hồ sơ.',
          confirmLabel: 'Xoá',
          destructive: true,
        );
        if (ok) await _apply(() => _repo.setPhotos([...photos]..removeAt(index)), success: 'Đã xoá ảnh');
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    final canAdd = photos.length < _max;
    return GroupedSection(
      header: 'Ảnh',
      footer: photos.isEmpty
          ? 'Thêm ảnh rõ mặt để đối thủ nhận ra bạn khi gặp và để xác minh danh tính.'
          : 'Chạm vào ảnh để đặt làm ảnh chính hoặc xoá. Tối đa $_max ảnh.',
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            // Không kế thừa padding an toàn (thanh điều hướng) từ MediaQuery.
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpace.sm,
            crossAxisSpacing: AppSpace.sm,
            childAspectRatio: 3 / 4,
            children: [
              for (var i = 0; i < photos.length; i++)
                _PhotoTile(url: photos[i], main: i == 0, onTap: () => _options(i)),
              if (canAdd) _AddPhotoTile(loading: _uploading, onTap: _uploading ? null : _add),
            ],
          ),
        ),
      ],
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.url, required this.main, required this.onTap});
  final String url;
  final bool main;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: main ? 'Ảnh chính' : 'Ảnh hồ sơ',
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Stack(fit: StackFit.expand, children: [
            Image.network(
              Env.media(url)!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => ColoredBox(
                color: context.resolve(AppColors.fill),
                child: Icon(CupertinoIcons.photo, color: context.resolve(AppColors.tertiaryLabel)),
              ),
            ),
            if (main)
              Positioned(
                left: AppSpace.xs + 2,
                bottom: AppSpace.xs + 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: 2),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Text('Ảnh chính', style: context.text.labelSmall!.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({required this.loading, required this.onTap});
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    return Semantics(
      button: true,
      label: 'Thêm ảnh',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: accent.withValues(alpha: context.isDark ? 0.14 : 0.07),
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.2),
          ),
          child: Center(
            child: loading
                ? const CupertinoActivityIndicator()
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(CupertinoIcons.plus_circle_fill, color: accent, size: 28),
                    const SizedBox(height: AppSpace.xs),
                    Text('Thêm ảnh', style: context.text.labelMedium!.copyWith(color: accent, fontWeight: FontWeight.w600)),
                  ]),
          ),
        ),
      ),
    );
  }
}
