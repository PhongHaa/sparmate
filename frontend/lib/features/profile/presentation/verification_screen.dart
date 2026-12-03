import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/media/pick_image.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/apple_button.dart';
import '../../../core/widgets/apple/grouped.dart';
import '../../../core/widgets/apple/large_title.dart';
import '../../../core/widgets/apple/toast.dart';
import '../../auth/application/auth_controller.dart';
import '../data/profile_repository.dart';

final verificationProvider = FutureProvider.autoDispose<VerificationState>(
  (ref) => ref.watch(profileRepositoryProvider).verification(),
);

/// Xác minh danh tính: selfie làm theo tư thế ngẫu nhiên, người duyệt so với ảnh hồ sơ.
class VerificationScreen extends ConsumerStatefulWidget {
  const VerificationScreen({super.key});

  @override
  ConsumerState<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends ConsumerState<VerificationScreen> {
  PickedImage? _selfie;
  var _sending = false;

  Future<void> _pick({required bool camera}) async {
    try {
      final img = await pickImage(camera: camera, front: true);
      if (img != null) setState(() => _selfie = img);
    } catch (e) {
      if (mounted) showErrorToast(context, e);
    }
  }

  Future<void> _submit(String pose) async {
    final img = _selfie;
    if (img == null) return;
    setState(() => _sending = true);
    try {
      await ref.read(profileRepositoryProvider).submitVerification(pose, img.bytes, img.filename);
      final me = await ref.read(profileRepositoryProvider).me();
      ref.read(authControllerProvider.notifier).setProfile(me);
      ref.invalidate(verificationProvider);
      setState(() => _selfie = null);
      if (mounted) showToast(context, 'Đã gửi. Thường được duyệt trong 24 giờ.', icon: CupertinoIcons.paperplane_fill);
    } catch (e) {
      if (mounted) showErrorToast(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final verified = ref.watch(authControllerProvider.select((p) => p.valueOrNull?.verified ?? false));
    final hasPhoto = ref.watch(authControllerProvider.select((p) => p.valueOrNull?.photos.isNotEmpty ?? false));
    final state = ref.watch(verificationProvider);

    return Scaffold(
      backgroundColor: context.resolve(AppColors.groupedBackground),
      appBar: CupertinoNavigationBar(
        transitionBetweenRoutes: false,
        backgroundColor: context.resolve(AppColors.groupedBackground).withValues(alpha: 0.85),
        border: null,
        middle: const Text('Xác minh danh tính'),
      ),
      body: state.when(
        loading: () => const Center(child: CupertinoActivityIndicator()),
        error: (e, _) => EmptyState(
          icon: CupertinoIcons.wifi_exclamationmark,
          title: 'Không tải được',
          message: e.toString(),
          action: CupertinoButton(onPressed: () => ref.invalidate(verificationProvider), child: const Text('Thử lại')),
        ),
        data: (s) {
          final latest = s.latest;
          if (verified) {
            return _StatusView(
              icon: CupertinoIcons.checkmark_seal_fill,
              color: AppColors.info,
              title: 'Bạn đã được xác minh',
              message: 'Dấu tích xanh hiện cạnh tên bạn. Đối thủ yên tâm hơn và bạn được ưu tiên trong Đấu trường.',
            );
          }
          if (latest?.status == 'pending') {
            return _StatusView(
              icon: CupertinoIcons.hourglass,
              color: AppColors.warning,
              title: 'Đang chờ duyệt',
              message: 'Gửi lúc ${DateFormat('HH:mm dd/MM').format(latest!.createdAt)}. '
                  'Bạn sẽ nhận thông báo khi có kết quả, thường trong 24 giờ.',
            );
          }
          return _SubmitView(
            pose: s.pose,
            rejectedNote: latest?.status == 'rejected' ? (latest!.note ?? 'Ảnh chưa đạt yêu cầu.') : null,
            hasProfilePhoto: hasPhoto,
            selfie: _selfie,
            sending: _sending,
            onPick: _pick,
            onSubmit: () => _submit(s.pose),
          );
        },
      ),
    );
  }
}

class _StatusView extends StatelessWidget {
  const _StatusView({required this.icon, required this.color, required this.title, required this.message});
  final IconData icon;
  final Color color;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xxl),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 64, color: context.resolve(color)),
            const SizedBox(height: AppSpace.lg),
            Text(title, style: context.text.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
            ),
          ]),
        ),
      );
}

class _SubmitView extends StatelessWidget {
  const _SubmitView({
    required this.pose,
    required this.rejectedNote,
    required this.hasProfilePhoto,
    required this.selfie,
    required this.sending,
    required this.onPick,
    required this.onSubmit,
  });

  final String pose;
  final String? rejectedNote;
  final bool hasProfilePhoto;
  final PickedImage? selfie;
  final bool sending;
  final void Function({required bool camera}) onPick;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final secondary = context.resolve(AppColors.secondaryLabel);
    return ListView(
      padding: EdgeInsets.fromLTRB(0, AppSpace.lg, 0, MediaQuery.paddingOf(context).bottom + AppSpace.xl),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl),
          child: Column(children: [
            Icon(CupertinoIcons.checkmark_seal_fill, size: 52, color: context.resolve(AppColors.info)),
            const SizedBox(height: AppSpace.md),
            Text('Nhận dấu tích xanh', style: context.text.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.xs),
            Text(
              'Chứng minh bạn là người trong ảnh hồ sơ. Ảnh selfie chỉ dùng để duyệt, không ai khác nhìn thấy.',
              textAlign: TextAlign.center,
              style: context.text.bodyMedium!.copyWith(color: secondary),
            ),
          ]),
        ),
        const SizedBox(height: AppSpace.xl),
        if (rejectedNote != null)
          GroupedSection(
            children: [
              GroupedRow(
                icon: CupertinoIcons.xmark_octagon_fill,
                iconColor: AppColors.danger,
                title: 'Lần trước chưa được duyệt',
                subtitle: rejectedNote,
              ),
            ],
          ),
        if (!hasProfilePhoto)
          GroupedSection(
            children: const [
              GroupedRow(
                icon: CupertinoIcons.photo_fill,
                iconColor: AppColors.warning,
                title: 'Cần ảnh hồ sơ trước',
                subtitle: 'Thêm ít nhất 1 ảnh rõ mặt trong Hồ sơ để người duyệt so sánh.',
              ),
            ],
          ),
        GroupedSection(
          header: 'Làm theo tư thế này',
          footer: 'Tư thế được chọn ngẫu nhiên để chắc chắn ảnh mới chụp.',
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpace.lg),
              child: Row(children: [
                const IconTile(icon: CupertinoIcons.hand_raised_fill, color: AppColors.indigo, size: 40),
                const SizedBox(width: AppSpace.md),
                Expanded(child: Text(pose, style: context.text.titleMedium)),
              ]),
            ),
          ],
        ),
        GroupedSection(
          header: 'Ảnh selfie',
          footer: 'Nhìn thẳng, đủ sáng, không đeo kính râm hay khẩu trang.',
          children: [
            if (selfie != null)
              Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: Image.memory(Uint8List.fromList(selfie!.bytes), fit: BoxFit.cover),
                  ),
                ),
              ),
            if (canUseCamera)
              GroupedRow(
                icon: CupertinoIcons.camera_fill,
                iconColor: AppColors.accent,
                title: selfie == null ? 'Chụp selfie' : 'Chụp lại',
                chevron: true,
                onTap: () => onPick(camera: true),
              ),
            GroupedRow(
              icon: CupertinoIcons.photo_on_rectangle,
              iconColor: AppColors.info,
              title: canUseCamera ? 'Chọn ảnh vừa chụp' : (selfie == null ? 'Chọn ảnh selfie' : 'Chọn ảnh khác'),
              chevron: true,
              onTap: () => onPick(camera: false),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: AppleButton(
            label: 'Gửi xác minh',
            icon: CupertinoIcons.paperplane_fill,
            loading: sending,
            onPressed: selfie == null || !hasProfilePhoto ? null : onSubmit,
          ),
        ),
      ],
    );
  }
}
