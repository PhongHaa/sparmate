import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/apple_button.dart';
import '../../../core/widgets/apple/glass.dart';
import '../application/onboarding_controller.dart';
import 'widgets/illustrations.dart';

/// Màn chào lần đầu mở app: 3 trang giới thiệu, trang cuối là luật an toàn.
/// "Bỏ qua" chỉ nhảy tới trang luật, không bỏ qua luật.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _pages = PageController();
  var _index = 0;

  static const _count = 3;
  bool get _last => _index == _count - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    if (page < 0 || page >= _count) return;
    _pages.animateToPage(page, duration: AppMotion.slow, curve: AppMotion.standard);
  }

  Future<void> _finish(String route) async {
    await ref.read(introSeenProvider.notifier).markSeen();
    if (mounted) context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _goTo(_index + 1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _goTo(_index - 1),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: Wallpaper(
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    children: [
                      // "Bỏ qua" ẩn ở trang cuối nhưng vẫn giữ chỗ để bố cục không nhảy.
                      SizedBox(
                        height: AppSize.minTap + AppSpace.sm,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: AnimatedOpacity(
                            duration: AppMotion.fast,
                            opacity: _last ? 0 : 1,
                            child: CupertinoButton(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
                              onPressed: _last ? null : () => _goTo(_count - 1),
                              child: Text(
                                'Bỏ qua',
                                style: context.text.bodyLarge!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: PageView(
                          controller: _pages,
                          onPageChanged: (i) {
                            HapticFeedback.selectionClick();
                            setState(() => _index = i);
                          },
                          children: const [
                            _Slide(
                              illustration: SwipeIllustration(),
                              title: 'Tìm bạn đấu tập\nquanh bạn',
                              body: 'Quẹt phải để Chiến, trái để Né, lên để Thách đấu. '
                                  'Hai bên cùng Chiến là thành kèo.',
                            ),
                            _Slide(
                              illustration: BoutIllustration(),
                              title: 'Chốt kèo,\nhẹn trận',
                              body: 'Nhắn tin, chọn phòng tập và thể thức. '
                                  'Đấu xong hai bên cùng báo kết quả để tính Elo.',
                            ),
                            _SafetySlide(),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpace.xxl),
                      _Dots(count: _count, index: _index, onTap: _goTo),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpace.xxl, AppSpace.xl, AppSpace.xxl, AppSpace.sm),
                        child: AnimatedSwitcher(
                          duration: AppMotion.base,
                          child: _last
                              ? AppleButton(
                                  key: const ValueKey('start'),
                                  label: 'Tôi đồng ý, tạo hồ sơ',
                                  onPressed: () => _finish('/register'),
                                )
                              : AppleButton(
                                  key: const ValueKey('next'),
                                  label: 'Tiếp tục',
                                  onPressed: () => _goTo(_index + 1),
                                ),
                        ),
                      ),
                      CupertinoButton(
                        onPressed: () => _finish('/login'),
                        child: Text(
                          'Tôi đã có tài khoản',
                          style: context.text.titleSmall!.copyWith(color: context.resolve(AppColors.accent)),
                        ),
                      ),
                      const SizedBox(height: AppSpace.sm),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({required this.illustration, required this.title, required this.body});
  final Widget illustration;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl),
      child: Column(
        children: [
          Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: illustration))),
          Text(title, textAlign: TextAlign.center, style: context.text.headlineLarge),
          const SizedBox(height: AppSpace.md),
          Text(
            body,
            textAlign: TextAlign.center,
            style: context.text.bodyLarge!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
          ),
        ],
      ),
    );
  }
}

/// Trang luật: người dùng phải đọc trước khi tạo hồ sơ.
class _SafetySlide extends StatelessWidget {
  const _SafetySlide();

  static const _rules = [
    (CupertinoIcons.person_crop_circle_badge_checkmark, 'Từ 18 tuổi, đấu tập tự nguyện'),
    (CupertinoIcons.building_2_fill, 'Chỉ ở phòng tập, có người giám sát'),
    (CupertinoIcons.shield_lefthalf_fill, 'Đủ đồ bảo hộ: găng, bảo vệ răng, mũ'),
    (CupertinoIcons.hand_raised_fill, 'Dừng ngay khi đối phương xin thua'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl),
      child: Column(
        children: [
          const Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: SafetyIllustration()))),
          Text('Đấu tập an toàn', textAlign: TextAlign.center, style: context.text.headlineLarge),
          const SizedBox(height: AppSpace.lg),
          Glass(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
            child: Column(
              children: [
                for (final (icon, text) in _rules)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                    child: Row(
                      children: [
                        Icon(icon, size: AppSize.iconMd, color: context.resolve(AppColors.success)),
                        const SizedBox(width: AppSpace.md),
                        Expanded(child: Text(text, style: context.text.bodyMedium)),
                      ],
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

/// Chấm trang: chấm hiện tại kéo dài thành viên thuốc.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index, required this.onTap});
  final int count;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Trang ${index + 1} trên $count',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            GestureDetector(
              onTap: () => onTap(i),
              child: AnimatedContainer(
                duration: AppMotion.base,
                curve: AppMotion.standard,
                margin: const EdgeInsets.symmetric(horizontal: AppSpace.xs - 1),
                width: i == index ? 22 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: i == index
                      ? context.resolve(AppColors.accent)
                      : context.resolve(AppColors.label).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
