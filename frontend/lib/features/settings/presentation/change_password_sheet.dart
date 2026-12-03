import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/apple_button.dart';
import '../../../core/widgets/apple/apple_field.dart';
import '../../../core/widgets/apple/toast.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/brand_header.dart';

/// Đổi mật khẩu khi đang đăng nhập: gửi mã 6 số tới email của tài khoản,
/// nhập mã + mật khẩu mới. Dùng chung API với "Quên mật khẩu".
Future<void> showChangePasswordSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 520),
  backgroundColor: context.resolve(AppColors.groupedBackground),
  builder: (_) => const _ChangePasswordSheet(),
);

class _ChangePasswordSheet extends ConsumerStatefulWidget {
  const _ChangePasswordSheet();

  @override
  ConsumerState<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends ConsumerState<_ChangePasswordSheet> {
  static const _resendAfter = 60;

  final _code = TextEditingController();
  final _password = TextEditingController();
  late final String _email = ref.read(authControllerProvider).valueOrNull?.email ?? '';
  var _codeSent = false;
  var _loading = false;
  String? _error;
  var _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _valid => _code.text.trim().length == 6 && _password.text.length >= 8;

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

  Future<void> _send() => _run(() async {
    await ref.read(authRepositoryProvider).forgotPassword(_email);
    if (!mounted) return;
    setState(() => _codeSent = true);
    _timer?.cancel();
    _cooldown = _resendAfter;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  });

  Future<void> _submit() => _run(() async {
    await ref.read(authControllerProvider.notifier).resetPassword(_email, _code.text.trim(), _password.text);
    if (!mounted) return;
    showToast(context, 'Đã đổi mật khẩu. Các thiết bị khác đã bị đăng xuất.', icon: CupertinoIcons.lock_fill);
    Navigator.of(context).pop();
  });

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    final secondary = context.resolve(AppColors.secondaryLabel);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Thanh tiêu đề sheet: Huỷ · Đổi mật khẩu
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.md, AppSpace.sm, 0),
            child: Row(
              children: [
                SizedBox(
                  width: 84,
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                    alignment: Alignment.centerLeft,
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('Huỷ', style: context.text.bodyLarge!.copyWith(color: accent)),
                  ),
                ),
                Expanded(
                  child: Text('Đổi mật khẩu', textAlign: TextAlign.center, style: context.text.titleMedium),
                ),
                const SizedBox(width: 84),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, AppSpace.lg, 20, MediaQuery.paddingOf(context).bottom + AppSpace.xxl),
              child: AnimatedSwitcher(
                duration: AppMotion.base,
                child: _codeSent ? _resetStep(accent, secondary) : _intro(secondary),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _intro(Color secondary) => Column(
    key: const ValueKey('intro'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Icon(CupertinoIcons.lock_rotation, size: 44, color: context.resolve(AppColors.accent)),
      const SizedBox(height: AppSpace.md),
      Text(
        'Chúng tôi sẽ gửi mã xác nhận 6 số tới',
        textAlign: TextAlign.center,
        style: context.text.bodyMedium!.copyWith(color: secondary),
      ),
      const SizedBox(height: 2),
      Text(_email, textAlign: TextAlign.center, style: context.text.titleSmall),
      FormError(_error),
      const SizedBox(height: AppSpace.xl),
      AppleButton(label: 'Gửi mã', loading: _loading, onPressed: _email.isEmpty ? null : _send),
    ],
  );

  Widget _resetStep(Color accent, Color secondary) => Column(
    key: const ValueKey('reset'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Mã đã gửi tới $_email và hết hạn sau 15 phút.',
        textAlign: TextAlign.center,
        style: context.text.bodyMedium!.copyWith(color: secondary),
      ),
      const SizedBox(height: AppSpace.lg),
      FieldGroup(
        children: [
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
            onSubmitted: (_) => _valid ? _submit() : null,
          ),
        ],
      ),
      FormError(_error),
      const SizedBox(height: AppSpace.xl),
      AppleButton(label: 'Đặt mật khẩu mới', loading: _loading, onPressed: _valid ? _submit : null),
      const SizedBox(height: AppSpace.sm),
      AppleButton(
        label: _cooldown > 0 ? 'Gửi lại mã sau ${_cooldown}s' : 'Gửi lại mã',
        kind: AppleButtonKind.plain,
        onPressed: _cooldown > 0 || _loading ? null : _send,
      ),
      const SizedBox(height: AppSpace.xs),
      Text(
        'Đổi xong, mọi thiết bị khác đang đăng nhập sẽ bị đăng xuất.',
        textAlign: TextAlign.center,
        style: context.text.bodySmall!.copyWith(color: secondary),
      ),
    ],
  );
}
