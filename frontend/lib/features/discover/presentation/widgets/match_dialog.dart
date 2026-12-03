import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/apple/apple_button.dart';
import '../../../../core/widgets/fighter_avatar.dart';
import '../../../profile/domain/my_profile.dart';
import '../../domain/fighter_card.dart';

/// Màn "Kèo đã chốt": làm mờ toàn bộ phía sau, hai avatar chạm nhau.
/// Trả về true nếu người dùng muốn nhắn tin ngay.
Future<bool?> showMatchDialog(
  BuildContext context,
  FighterCard opponent, {
  MyProfile? me,
}) {
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Kèo đã chốt',
    barrierColor: Colors.transparent,
    transitionDuration: AppMotion.slow,
    transitionBuilder: (_, anim, _, child) {
      final curve = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(opacity: curve, child: child);
    },
    pageBuilder: (context, anim, _) =>
        _MatchView(opponent: opponent, me: me, anim: anim),
  );
}

class _MatchView extends StatelessWidget {
  const _MatchView({
    required this.opponent,
    required this.me,
    required this.anim,
  });
  final FighterCard opponent;
  final MyProfile? me;
  final Animation<double> anim;

  @override
  Widget build(BuildContext context) {
    final pop = CurvedAnimation(parent: anim, curve: Curves.elasticOut);
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
      child: ColoredBox(
        color: Colors.black.withValues(alpha: context.isDark ? 0.45 : 0.25),
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              // Chạm ra ngoài để đóng, giống các sheet/popover của Apple
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).pop(false),
                ),
              ),
              SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ScaleTransition(
                            scale: Tween(begin: 0.6, end: 1.0).animate(pop),
                            child: SizedBox(
                              height: 120,
                              width: 220,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Positioned(
                                    left: 10,
                                    child: _Ring(
                                      child: me == null
                                          ? const SizedBox.shrink()
                                          : FighterAvatar(
                                              seed: me!.id,
                                              name: me!.displayName,
                                              photoUrl: me!.photos.firstOrNull,
                                              radius: 52,
                                            ),
                                    ),
                                  ),
                                  Positioned(
                                    right: 10,
                                    child: _Ring(
                                      child: FighterAvatar(
                                        seed: opponent.id,
                                        name: opponent.displayName,
                                        photoUrl: opponent.photos.firstOrNull,
                                        radius: 52,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 46,
                                    height: 46,
                                    decoration: const BoxDecoration(
                                      gradient: AppColors.brandGradient,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      CupertinoIcons.flame_fill,
                                      color: Colors.white,
                                      size: 24,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 26),
                          Text(
                            'Kèo đã chốt!',
                            style: context.text.displaySmall!.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Bạn và ${opponent.displayName} đều muốn đấu.\nNhắn tin để hẹn phòng tập và thể thức.',
                            textAlign: TextAlign.center,
                            style: context.text.bodyMedium!.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 28),
                          AppleButton(
                            label: 'Nhắn hẹn trận',
                            icon: CupertinoIcons.chat_bubble_fill,
                            onPressed: () => Navigator.of(context).pop(true),
                          ),
                          const SizedBox(height: 6),
                          AppleButton(
                            label: 'Tiếp tục tìm đối thủ',
                            kind: AppleButtonKind.plain,
                            color: CupertinoColors.white,
                            onPressed: () => Navigator.of(context).pop(false),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white,
      boxShadow: [
        BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 20),
      ],
    ),
    child: child,
  );
}
