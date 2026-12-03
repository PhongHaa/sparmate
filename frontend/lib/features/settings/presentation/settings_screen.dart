import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/settings/theme_mode.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/alerts.dart';
import '../../../core/widgets/apple/app_icon.dart';
import '../../../core/widgets/apple/grouped.dart';
import '../../../core/widgets/apple/toast.dart';
import '../../../core/widgets/fighter_avatar.dart';
import '../../../core/widgets/trust_badges.dart';
import '../../auth/application/auth_controller.dart';
import '../../legal/legal_documents.dart';
import '../../legal/legal_screen.dart';
import '../../premium/application/premium_controller.dart';
import 'change_password_sheet.dart';

/// Cài đặt: tài khoản, giao diện, điều khoản & chính sách, đăng xuất / xoá tài khoản.
/// Những gì thuộc về hồ sơ võ sĩ (xác minh, bộ lọc, đã chặn) vẫn nằm ở tab Hồ sơ.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showAppleConfirm(
      context,
      title: 'Đăng xuất?',
      message: 'Bạn sẽ cần đăng nhập lại để tiếp tục tìm kèo.',
      confirmLabel: 'Đăng xuất',
      destructive: true,
    );
    if (ok) await ref.read(authControllerProvider.notifier).logout();
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref, String email) async {
    final ok = await showAppleConfirm(
      context,
      title: 'Xoá tài khoản?',
      message: 'Hồ sơ, ảnh, kèo, tin nhắn và lịch sử trận sẽ bị xoá vĩnh viễn. Không thể hoàn tác.',
      confirmLabel: 'Tiếp tục',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final password = await showApplePrompt(
      context,
      title: 'Nhập mật khẩu',
      message: 'Xác nhận lần cuối để xoá tài khoản $email.',
      placeholder: 'Mật khẩu',
      confirmLabel: 'Xoá vĩnh viễn',
      password: true,
      destructive: true,
    );
    if (password == null) return;
    try {
      await ref.read(authControllerProvider.notifier).deleteAccount(password);
    } catch (e) {
      if (context.mounted) showErrorToast(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(authControllerProvider).valueOrNull;
    final mode = ref.watch(themeModeProvider);
    final bg = context.resolve(AppColors.groupedBackground);
    final secondary = context.resolve(AppColors.secondaryLabel);

    return Scaffold(
      backgroundColor: bg,
      appBar: CupertinoNavigationBar(
        transitionBetweenRoutes: false,
        backgroundColor: bg.withValues(alpha: 0.85),
        border: null,
        middle: const Text('Cài đặt'),
      ),
      body: p == null
          ? const Center(child: CupertinoActivityIndicator())
          : ListView(
              padding: EdgeInsets.only(top: AppSpace.lg, bottom: MediaQuery.paddingOf(context).bottom + AppSpace.xxl),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GroupedSection(
                          header: 'Tài khoản',
                          separatorInset: 58,
                          children: [
                            // Thẻ tài khoản: ảnh, tên, email.
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
                              child: Row(
                                children: [
                                  FighterAvatar(
                                    seed: p.id,
                                    name: p.displayName,
                                    photoUrl: p.photos.firstOrNull,
                                    radius: 22,
                                  ),
                                  const SizedBox(width: AppSpace.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.displayName,
                                          style: context.text.titleMedium,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          p.email,
                                          style: context.text.bodySmall!.copyWith(color: secondary),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GroupedRow(
                              icon: CupertinoIcons.lock_fill,
                              iconColor: CupertinoColors.systemGrey,
                              title: 'Đổi mật khẩu',
                              chevron: true,
                              onTap: () => showChangePasswordSheet(context),
                            ),
                            GroupedRow(
                              icon: CupertinoIcons.star_circle_fill,
                              iconColor: PremiumBadge.gold,
                              title: 'SparMate Premium',
                              value: p.isPremium ? 'Đang dùng' : 'Nâng cấp',
                              chevron: true,
                              onTap: () => openPremium(context),
                            ),
                          ],
                        ),

                        GroupedSection(
                          header: 'Giao diện',
                          footer: 'Tự động: đổi theo chế độ Sáng / Tối của thiết bị.',
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(AppSpace.md),
                              child: CupertinoSlidingSegmentedControl<ThemeMode>(
                                groupValue: mode,
                                onValueChanged: (m) {
                                  if (m != null) ref.read(themeModeProvider.notifier).set(m);
                                },
                                children: const {
                                  ThemeMode.system: _Segment(
                                    icon: CupertinoIcons.circle_lefthalf_fill,
                                    label: 'Tự động',
                                  ),
                                  ThemeMode.light: _Segment(icon: CupertinoIcons.sun_max_fill, label: 'Sáng'),
                                  ThemeMode.dark: _Segment(icon: CupertinoIcons.moon_fill, label: 'Tối'),
                                },
                              ),
                            ),
                          ],
                        ),

                        GroupedSection(
                          header: 'Điều khoản & chính sách',
                          separatorInset: 58,
                          children: [
                            for (final d in LegalDoc.all)
                              GroupedRow(
                                icon: d.icon,
                                iconColor: d.color,
                                title: d.title,
                                chevron: true,
                                onTap: () => openLegal(context, d.slug),
                              ),
                          ],
                        ),

                        GroupedSection(
                          children: [
                            GroupedRow(
                              title: 'Đăng xuất',
                              titleColor: AppColors.accent,
                              center: true,
                              onTap: () => _logout(context, ref),
                            ),
                          ],
                        ),

                        GroupedSection(
                          footer: 'Xoá vĩnh viễn hồ sơ, ảnh, kèo và tin nhắn. Không thể khôi phục.',
                          children: [
                            GroupedRow(
                              title: 'Xoá tài khoản',
                              titleColor: AppColors.danger,
                              center: true,
                              onTap: () => _deleteAccount(context, ref, p.email),
                            ),
                          ],
                        ),

                        // Chân trang: biểu tượng + phiên bản.
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxxl),
                          child: Column(
                            children: [
                              const AppIconMark(size: 36),
                              const SizedBox(height: AppSpace.sm),
                              Text(
                                'SparMate ${Env.appVersion}',
                                style: context.text.titleSmall!.copyWith(color: secondary),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Chỉ đấu tập tự nguyện, có đồ bảo hộ và người giám sát.',
                                textAlign: TextAlign.center,
                                style: context.text.bodySmall!.copyWith(
                                  color: context.resolve(AppColors.tertiaryLabel),
                                ),
                              ),
                            ],
                          ),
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

class _Segment extends StatelessWidget {
  const _Segment({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15), const SizedBox(width: 6), Text(label)]),
  );
}
