import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/alerts.dart';
import '../../../core/widgets/apple/grouped.dart';
import '../../../core/widgets/apple/large_title.dart';
import '../../../core/widgets/apple/toast.dart';
import '../../../core/widgets/fighter_avatar.dart';
import '../../discover/application/discover_controller.dart';
import '../data/safety_repository.dart';

class BlockedUsersScreen extends ConsumerWidget {
  const BlockedUsersScreen({super.key});

  Future<void> _unblock(BuildContext context, WidgetRef ref, BlockedUser u) async {
    final ok = await showAppleConfirm(
      context,
      title: 'Gỡ chặn ${u.displayName}?',
      message: 'Người này có thể xuất hiện lại trong Đấu trường. Kèo cũ đã huỷ sẽ không được khôi phục.',
      confirmLabel: 'Gỡ chặn',
    );
    if (!ok) return;
    try {
      await ref.read(safetyRepositoryProvider).unblock(u.id);
      ref.invalidate(blockedUsersProvider);
      ref.invalidate(discoverControllerProvider);
      if (context.mounted) showToast(context, 'Đã gỡ chặn ${u.displayName}');
    } catch (e) {
      if (context.mounted) showErrorToast(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(blockedUsersProvider);
    return Scaffold(
      backgroundColor: context.resolve(AppColors.groupedBackground),
      appBar: CupertinoNavigationBar(
        transitionBetweenRoutes: false,
        backgroundColor: context.resolve(AppColors.groupedBackground).withValues(alpha: 0.85),
        border: null,
        middle: const Text('Đã chặn'),
      ),
      body: list.when(
        loading: () => const Center(child: CupertinoActivityIndicator()),
        error: (e, _) => EmptyState(icon: CupertinoIcons.wifi_exclamationmark, title: 'Không tải được', message: e.toString()),
        data: (users) => users.isEmpty
            ? const EmptyState(
                icon: CupertinoIcons.hand_raised,
                title: 'Chưa chặn ai',
                message: 'Người bạn chặn hoặc báo cáo sẽ hiện ở đây. Hai bên không thấy nhau trong Đấu trường và không nhắn tin được.',
              )
            : ListView(
                padding: const EdgeInsets.only(top: AppSpace.lg),
                children: [
                  GroupedSection(
                    footer: 'Người bị chặn không được thông báo. Báo cáo cũng tự động chặn.',
                    separatorInset: 72,
                    children: [
                      for (final u in users)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm + 2),
                          child: Row(children: [
                            FighterAvatar(seed: u.id, name: u.displayName, photoUrl: u.photo, radius: 20),
                            const SizedBox(width: AppSpace.md),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(u.displayName, style: context.text.bodyLarge!.copyWith(fontWeight: FontWeight.w600)),
                                Text(
                                  'Chặn ngày ${DateFormat('dd/MM/yyyy').format(u.blockedAt)}',
                                  style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
                                ),
                              ]),
                            ),
                            CupertinoButton(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 32),
                              onPressed: () => _unblock(context, ref, u),
                              child: Text('Gỡ chặn', style: context.text.bodyLarge!.copyWith(color: context.resolve(AppColors.accent))),
                            ),
                          ]),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}
