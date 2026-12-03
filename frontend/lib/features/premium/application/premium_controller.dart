import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/apple/alerts.dart';
import '../../auth/application/auth_controller.dart';
import '../../discover/application/discover_controller.dart';
import '../../profile/data/profile_repository.dart';
import '../data/premium_repository.dart';
import '../domain/premium.dart';

/// Bảng giá + trạng thái gói. Tải lại mỗi lần mở trang Premium.
final premiumOverviewProvider = FutureProvider.autoDispose<PremiumOverview>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.read(premiumRepositoryProvider).overview();
});

/// "Ai đã Chiến bạn" (người thường chỉ có số lượng).
final likesProvider = FutureProvider<LikesResult>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.read(premiumRepositoryProvider).likes();
});

final isPremiumProvider = Provider<bool>((ref) => ref.watch(authControllerProvider).valueOrNull?.isPremium ?? false);

/// Mua gói rồi làm mới mọi thứ phụ thuộc quyền lợi (hồ sơ, hạn mức thách đấu, danh sách đã Chiến bạn).
Future<PremiumStatus> purchasePremium(WidgetRef ref, String planId) async {
  final status = await ref.read(premiumRepositoryProvider).purchase(planId);
  await _afterChange(ref);
  return status;
}

Future<PremiumStatus> setPremiumAutoRenew(WidgetRef ref, bool enabled) async {
  final status = await ref.read(premiumRepositoryProvider).setAutoRenew(enabled);
  ref.invalidate(premiumOverviewProvider);
  return status;
}

Future<void> _afterChange(WidgetRef ref) async {
  try {
    final me = await ref.read(profileRepositoryProvider).me();
    ref.read(authControllerProvider.notifier).setProfile(me);
  } catch (_) {}
  ref.invalidate(premiumOverviewProvider);
  ref.invalidate(likesProvider);
  ref.invalidate(challengeQuotaProvider);
}

void openPremium(BuildContext context) => context.push('/premium');

/// Hỏi trước khi mở trang Premium (khi đụng giới hạn của bản thường).
Future<void> showPremiumUpsell(BuildContext context, {required String title, required String message}) async {
  final go = await showAppleConfirm(
    context,
    title: title,
    message: message,
    confirmLabel: 'Xem Premium',
    cancelLabel: 'Để sau',
  );
  if (go && context.mounted) openPremium(context);
}
