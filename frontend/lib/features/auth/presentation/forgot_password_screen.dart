import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/apple_button.dart';
import '../../../core/widgets/apple/apple_field.dart';
import '../../../core/widgets/apple/toast.dart';
import '../application/auth_controller.dart';
import '../data/auth_repository.dart';
import 'brand_header.dart';

/// Quên mật khẩu, hai bước: nhập email để nhận mã 6 số -> nhập mã + mật khẩu mới.
/// Đặt lại thành công thì đăng nhập luôn (router tự chuyển vào app).
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  static const _resendAfter = 60;

  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  var _codeSent = false;
  var _loading = false;
  String? _error;
  var _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [_email, _code, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _emailValid => _email.text.contains('@') && _email.text.contains('.');
  bool get _resetValid => _code.text.trim().length == 6 && _password.text.length >= 8;

  Future<void> _run(Future<void> Function() action) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendCode() => _run(() async {
        await ref.read(authRepositoryProvider).forgotPassword(_email.text.trim());
        if (!mounted) return;
        setState(() => _codeSent = true);
        _startCooldown();
        showToast(context, 'Đã gửi mã nếu email này có tài khoản', icon: CupertinoIcons.envelope_fill);
      });

  Future<void> _reset() => _run(() async {
        await ref
            .read(authControllerProvider.notifier)
            .resetPassword(_email.text.trim(), _code.text.trim(), _password.text);
        if (mounted) showToast(context, 'Đã đổi mật khẩu');
      });

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = _resendAfter);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    final secondary = context.resolve(AppColors.secondaryLabel);
    return AuthWindow(
      title: _codeSent ? 'Nhập mã xác nhận' : 'Quên mật khẩu',
      subtitle: _codeSent
          ? 'Mã 6 số đã gửi tới ${_email.text.trim()}. Mã hết hạn sau 15 phút.'
          : 'Nhập email đã đăng ký, chúng tôi sẽ gửi mã để đặt lại mật khẩu.',
      leading: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        onPressed: _codeSent ? () => setState(() => _codeSent = false) : () => context.go('/login'),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(CupertinoIcons.chevron_back, size: 20, color: accent),
          Text(_codeSent ? 'Đổi email' : 'Đăng nhập', style: context.text.bodyLarge!.copyWith(color: accent)),
        ]),
      ),
      child: AnimatedSwitcher(
        duration: AppMotion.base,
        child: _codeSent ? _resetStep(accent, secondary) : _emailStep(),
      ),
    );
  }

  Widget _emailStep() => Column(
        key: const ValueKey('email'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldGroup(children: [
            AppleTextField(
              controller: _email,
              plain: true,
              icon: CupertinoIcons.at,
              placeholder: 'Email',
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.go,
              autofillHints: const [AutofillHints.email],
              autofocus: true,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _emailValid ? _sendCode() : null,
            ),
          ]),
          FormError(_error),
          const SizedBox(height: 20),
          AppleButton(label: 'Gửi mã', loading: _loading, onPressed: _emailValid ? _sendCode : null),
        ],
      );

  Widget _resetStep(Color accent, Color secondary) => Column(
        key: const ValueKey('reset'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldGroup(children: [
            AppleTextField(
              controller: _code,
              plain: true,
              icon: CupertinoIcons.number,
              placeholder: 'Mã 6 số',
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.oneTimeCode],
              autofocus: true,
              maxLength: 6,
              onChanged: (_) => setState(() {}),
            ),
            AppleTextField(
              controller: _password,
              plain: true,
              icon: CupertinoIcons.lock,
              placeholder: 'Mật khẩu mới (ít nhất 8 ký tự)',
              obscure: true,
              textInputAction: TextInputAction.go,
              autofillHints: const [AutofillHints.newPassword],
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _resetValid ? _reset() : null,
            ),
          ]),
          FormError(_error),
          const SizedBox(height: 20),
          AppleButton(label: 'Đặt mật khẩu mới', loading: _loading, onPressed: _resetValid ? _reset : null),
          const SizedBox(height: 8),
          AppleButton(
            label: _cooldown > 0 ? 'Gửi lại mã sau ${_cooldown}s' : 'Gửi lại mã',
            kind: AppleButtonKind.plain,
            onPressed: _cooldown > 0 || _loading
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    _sendCode();
                  },
          ),
          const SizedBox(height: 4),
          Text(
            'Đặt lại xong, mọi thiết bị khác đang đăng nhập sẽ bị đăng xuất.',
            textAlign: TextAlign.center,
            style: context.text.bodySmall!.copyWith(color: secondary),
          ),
        ],
      );
}
