import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show MaterialPage;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/legal/legal_screen.dart';
import '../../features/home/home_shell.dart';
import '../../features/matches/domain/match_summary.dart';
import '../../features/matches/presentation/chat_screen.dart';
import '../../features/onboarding/application/onboarding_controller.dart';
import '../../features/onboarding/presentation/profile_setup_screen.dart';
import '../../features/onboarding/presentation/welcome_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/premium/presentation/likes_screen.dart';
import '../../features/premium/presentation/premium_screen.dart';
import '../../features/profile/presentation/verification_screen.dart';
import '../../features/safety/presentation/blocked_users_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  // Cầu nối Riverpod -> Listenable để GoRouter chạy lại redirect khi trạng thái đổi.
  final auth = ValueNotifier(ref.read(authControllerProvider));
  final intro = ValueNotifier(ref.read(introSeenProvider));
  ref.listen(authControllerProvider, (_, next) => auth.value = next);
  ref.listen(introSeenProvider, (_, next) => intro.value = next);
  ref.onDispose(auth.dispose);
  ref.onDispose(intro.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: Listenable.merge([auth, intro]),
    redirect: (context, state) {
      final loc = state.matchedLocation;

      if ((auth.value.isLoading && !auth.value.hasValue) || !intro.value.hasValue) {
        return loc == '/splash' ? null : '/splash';
      }
      // Điều khoản & chính sách đọc được cả khi chưa đăng nhập (từ màn đăng ký).
      if (loc.startsWith('/legal/')) return null;

      final user = auth.value.valueOrNull;
      final onAuthPage = loc == '/login' || loc == '/register' || loc == '/forgot';

      // Chưa đăng nhập: lần đầu mở app thì xem màn chào, sau đó vào đăng nhập/đăng ký.
      if (user == null) {
        if (intro.value.value != true) return loc == '/welcome' ? null : '/welcome';
        return onAuthPage ? null : '/login';
      }

      // Hồ sơ thiếu môn võ/cân nặng thì phải thiết lập trước khi quẹt.
      if (needsProfileSetup(user)) return loc == '/setup' ? null : '/setup';

      // Hồ sơ đã đủ: /setup vẫn mở được để xem màn hoàn tất.
      if (onAuthPage || loc == '/splash' || loc == '/welcome') return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/setup', builder: (_, _) => const ProfileSetupScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/forgot', builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: '/', builder: (_, _) => const HomeShell()),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(path: '/verification', builder: (_, _) => const VerificationScreen()),
      GoRoute(path: '/blocked', builder: (_, _) => const BlockedUsersScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(
        path: '/premium',
        pageBuilder: (_, state) => MaterialPage(key: state.pageKey, fullscreenDialog: true, child: const PremiumScreen()),
      ),
      GoRoute(path: '/likes', builder: (_, _) => const LikesScreen()),
      GoRoute(
        path: '/legal/:slug',
        builder: (_, state) => LegalScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/chat/:matchId',
        builder: (_, state) => ChatScreen(
          matchId: state.pathParameters['matchId']!,
          initial: state.extra as MatchSummary?,
        ),
      ),
    ],
  );
});
