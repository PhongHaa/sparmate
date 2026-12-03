import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/apple_button.dart';
import '../../../core/widgets/apple/glass.dart';
import '../../../core/widgets/apple/grouped.dart';
import '../../../core/widgets/apple/large_title.dart';
import '../../../core/widgets/apple/toast.dart';
import '../../../core/widgets/trust_badges.dart';
import '../../legal/legal_screen.dart';
import '../application/premium_controller.dart';
import '../domain/premium.dart';

/// Trang SparMate Premium: quyền lợi, chọn gói, mua / gia hạn.
class PremiumScreen extends ConsumerWidget {
  const PremiumScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(premiumOverviewProvider);
    return Scaffold(
      backgroundColor: context.resolve(AppColors.groupedBackground),
      body: overview.when(
        loading: () => const Center(child: CupertinoActivityIndicator()),
        error: (e, _) => Stack(
          children: [
            EmptyState(
              icon: CupertinoIcons.wifi_exclamationmark,
              title: 'Không tải được gói Premium',
              message: e.toString(),
              action: AppleButton(
                label: 'Thử lại',
                kind: AppleButtonKind.tinted,
                expand: false,
                onPressed: () => ref.invalidate(premiumOverviewProvider),
              ),
            ),
            const _CloseButton(onGradient: false),
          ],
        ),
        data: (o) => _PremiumBody(overview: o),
      ),
    );
  }
}

class _PremiumBody extends ConsumerStatefulWidget {
  const _PremiumBody({required this.overview});
  final PremiumOverview overview;

  @override
  ConsumerState<_PremiumBody> createState() => _PremiumBodyState();
}

class _PremiumBodyState extends ConsumerState<_PremiumBody> {
  // Mặc định gói năm: rẻ nhất tính theo tháng.
  late String _planId = (widget.overview.plans.where((p) => p.yearly).firstOrNull ?? widget.overview.plans.first).id;
  var _buying = false;
  var _welcome = false;

  PremiumOverview get o => widget.overview;
  PremiumPlan get _plan => o.plans.firstWhere((p) => p.id == _planId, orElse: () => o.plans.first);

  /// % tiết kiệm của gói năm so với trả theo tháng.
  int? get _yearlySaving {
    final monthly = o.plans.where((p) => p.months == 1).firstOrNull;
    final yearly = o.plans.where((p) => p.yearly).firstOrNull;
    if (monthly == null || yearly == null) return null;
    return ((1 - yearly.priceVnd / (monthly.priceVnd * yearly.months)) * 100).round();
  }

  Future<void> _buy() async {
    setState(() => _buying = true);
    try {
      await purchasePremium(ref, _plan.id);
      HapticFeedback.heavyImpact();
      if (mounted) setState(() => _welcome = true);
    } catch (e) {
      if (mounted) showErrorToast(context, e);
    } finally {
      if (mounted) setState(() => _buying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = o.status.active;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.only(bottom: bottom + 190),
          children: [
            _Hero(active: active, welcome: _welcome),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpace.xl),
                    if (active) _StatusSection(overview: o),
                    GroupedSection(
                      header: 'Quyền lợi',
                      separatorInset: 58,
                      children: [
                        GroupedRow(
                          icon: CupertinoIcons.bolt_fill,
                          iconColor: AppColors.challenge,
                          title: '${o.premiumChallengeLimit} lượt Thách đấu mỗi ngày',
                          subtitle: 'Bản thường: ${o.freeChallengeLimit} lượt.',
                        ),
                        const GroupedRow(
                          icon: CupertinoIcons.flame_fill,
                          iconColor: AppColors.accent,
                          title: 'Xem ai đã Chiến bạn',
                          subtitle: 'Chiến lại là thành kèo ngay.',
                        ),
                        GroupedRow(
                          icon: CupertinoIcons.arrow_uturn_left,
                          iconColor: AppColors.indigo,
                          title: 'Hoàn tác thoải mái',
                          subtitle: 'Không giới hạn ${o.freeUndoMinutes} phút như bản thường.',
                        ),
                        const GroupedRow(
                          icon: CupertinoIcons.star_circle_fill,
                          iconColor: PremiumBadge.gold,
                          title: 'Huy hiệu Premium',
                          subtitle: 'Trên thẻ võ sĩ và bảng xếp hạng.',
                        ),
                      ],
                    ),
                    if (!_welcome) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(32, 0, 32, 7),
                        child: Text(
                          (active ? 'Gia hạn thêm' : 'Chọn gói').toUpperCase(),
                          style: context.text.bodySmall!.copyWith(
                            color: context.resolve(AppColors.secondaryLabel),
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Gói năm đứng trước: lựa chọn được khuyến nghị.
                              for (final (i, p) in ([...o.plans]..sort((a, b) => b.months - a.months)).indexed) ...[
                                if (i > 0) const SizedBox(width: AppSpace.md),
                                Expanded(
                                  child: _PlanCard(
                                    plan: p,
                                    selected: p.id == _planId,
                                    saving: p.yearly ? _yearlySaving : null,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _planId = p.id);
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (active)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(32, 8, 32, 0),
                          child: Text(
                            'Thời gian mua thêm được cộng nối tiếp sau hạn hiện tại.',
                            style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        const _CloseButton(onGradient: true),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _BuyBar(
            label: _welcome
                ? 'Bắt đầu thôi'
                : !o.onSale
                ? 'Sắp mở bán'
                : '${active ? 'Gia hạn' : 'Đăng ký'} · ${formatVnd(_plan.priceVnd)}/${_plan.yearly ? 'năm' : 'tháng'}',
            loading: _buying,
            onPressed: _welcome ? () => context.pop() : (o.onSale ? _buy : null),
            note: o.sandbox
                ? 'Chế độ thử nghiệm: không trừ tiền, gói không tự gia hạn.'
                : 'Gói tự gia hạn trừ khi bạn tắt ít nhất 24 giờ trước khi hết hạn.',
          ),
        ),
      ],
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onGradient});
  final bool onGradient;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(AppSpace.sm),
      child: Semantics(
        button: true,
        label: 'Đóng',
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(AppSize.minTap, AppSize.minTap),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: onGradient ? Colors.black.withValues(alpha: 0.22) : context.resolve(AppColors.fill),
            ),
            child: Icon(
              CupertinoIcons.xmark,
              size: 15,
              color: onGradient ? Colors.white : context.resolve(AppColors.secondaryLabel),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Đầu trang: nền gradient thương hiệu, huy hiệu vàng, tiêu đề.
class _Hero extends StatelessWidget {
  const _Hero({required this.active, required this.welcome});
  final bool active;
  final bool welcome;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final subtitle = welcome
        ? 'Chào mừng bạn tới Premium! Quyền lợi đã được mở khoá.'
        : active
        ? 'Bạn đang dùng Premium. Cảm ơn bạn đã ủng hộ SparMate.'
        : 'Đấu nhiều hơn. Tìm đối thủ nhanh hơn.';
    return Container(
      padding: EdgeInsets.fromLTRB(24, top + 48, 24, 32),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF8A1F), Color(0xFFE5361B), Color(0xFF9E1F3F)],
          stops: [0, 0.55, 1],
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 8)),
              ],
            ),
            child: Icon(
              welcome ? CupertinoIcons.checkmark_alt : CupertinoIcons.star_circle_fill,
              size: welcome ? 40 : 56,
              color: welcome ? context.resolve(AppColors.success) : PremiumBadge.gold,
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Text(
            'SparMate Premium',
            textAlign: TextAlign.center,
            style: context.text.headlineMedium!.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpace.xs + 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: context.text.bodyLarge!.copyWith(color: Colors.white.withValues(alpha: 0.88)),
          ),
        ],
      ),
    );
  }
}

class _StatusSection extends ConsumerWidget {
  const _StatusSection({required this.overview});
  final PremiumOverview overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = overview.status;
    final until = s.premiumUntil;
    final current = s.current;
    return GroupedSection(
      header: 'Gói của bạn',
      footer: overview.sandbox ? 'Gói thử nghiệm được tạo bằng thanh toán giả lập.' : null,
      separatorInset: 58,
      children: [
        GroupedRow(
          icon: CupertinoIcons.star_circle_fill,
          iconColor: PremiumBadge.gold,
          title: current?.plan == 'yearly' ? 'Premium 1 năm' : 'Premium 1 tháng',
          subtitle: until == null ? null : 'Hiệu lực đến ${DateFormat('dd/MM/yyyy').format(until)}',
        ),
        // Tự gia hạn chỉ có nghĩa khi thanh toán thật qua cửa hàng.
        if (!overview.sandbox && current != null)
          GroupedRow(
            icon: CupertinoIcons.arrow_2_circlepath,
            iconColor: AppColors.success,
            title: 'Tự động gia hạn',
            trailing: CupertinoSwitch(
              value: current.autoRenew,
              activeTrackColor: context.resolve(AppColors.success),
              onChanged: (v) async {
                try {
                  await setPremiumAutoRenew(ref, v);
                } catch (e) {
                  if (context.mounted) showErrorToast(context, e);
                }
              },
            ),
          ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.selected, required this.saving, required this.onTap});

  final PremiumPlan plan;
  final bool selected;
  final int? saving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    final secondary = context.resolve(AppColors.secondaryLabel);
    return Semantics(
      button: true,
      selected: selected,
      label: '${plan.name}, ${formatVnd(plan.priceVnd)}',
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
            decoration: BoxDecoration(
              color: context.resolve(AppColors.card),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: selected ? accent : Colors.transparent, width: 2),
              boxShadow: selected ? AppShadow.raised(context.isDark) : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(plan.yearly ? '1 năm' : '1 tháng', style: context.text.titleMedium)),
                    AnimatedSwitcher(
                      duration: AppMotion.fast,
                      child: Icon(
                        selected ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                        key: ValueKey(selected),
                        size: 22,
                        color: selected ? accent : context.resolve(AppColors.tertiaryLabel),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(formatVnd(plan.priceVnd), style: context.text.headlineSmall!.tabular),
                ),
                const SizedBox(height: 2),
                Text(
                  plan.yearly ? 'chỉ ${formatVnd(plan.perMonthVnd)}/tháng' : 'thanh toán hằng tháng',
                  style: context.text.bodySmall!.copyWith(color: secondary),
                ),
                if (saving != null && saving! > 0) ...[
                  const SizedBox(height: AppSpace.sm + 2),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: context.resolve(AppColors.success).withValues(alpha: context.isDark ? 0.25 : 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      'Tiết kiệm $saving%',
                      style: context.text.labelSmall!.copyWith(
                        color: context.resolve(AppColors.success),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Thanh mua cố định ở đáy: nút chính, ghi chú thanh toán, liên kết điều khoản.
class _BuyBar extends StatelessWidget {
  const _BuyBar({required this.label, required this.loading, required this.onPressed, required this.note});

  final String label;
  final bool loading;
  final VoidCallback? onPressed;
  final String note;

  @override
  Widget build(BuildContext context) {
    final secondary = context.resolve(AppColors.secondaryLabel);
    final small = context.text.labelSmall!.copyWith(color: secondary);
    return Glass(
      blur: 30,
      tint: context.resolve(AppColors.groupedBackground),
      opacity: 0.9,
      border: Border(top: BorderSide(color: context.resolve(AppColors.separator), width: 0.5)),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppleButton(label: label, loading: loading, onPressed: onPressed),
                  const SizedBox(height: AppSpace.sm),
                  Text(note, textAlign: TextAlign.center, style: small),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Link('Điều khoản', () => openLegal(context, 'terms')),
                      Text('·', style: small),
                      _Link('Quyền riêng tư', () => openLegal(context, 'privacy')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    minimumSize: const Size(0, 28),
    onPressed: onTap,
    child: Text(
      label,
      style: context.text.labelSmall!.copyWith(
        color: context.resolve(AppColors.secondaryLabel),
        decoration: TextDecoration.underline,
      ),
    ),
  );
}
