import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/apple_button.dart';
import '../../../core/widgets/apple/apple_field.dart';
import '../application/auth_controller.dart';
import '../../legal/legal_screen.dart';
import 'brand_header.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _valid => _email.text.contains('@') && _password.text.isNotEmpty;

  Future<void> _submit() async {
    if (!_valid || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).login(_email.text.trim(), _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthWindow(
      title: 'SparMate',
      subtitle: 'Tìm đối thủ đấu tập quanh bạn',
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FieldGroup(children: [
              AppleTextField(
                controller: _email,
                plain: true,
                icon: CupertinoIcons.at,
                placeholder: 'Email',
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                onChanged: (_) => setState(() {}),
              ),
              AppleTextField(
                controller: _password,
                plain: true,
                icon: CupertinoIcons.lock,
                placeholder: 'Mật khẩu',
                obscure: true,
                textInputAction: TextInputAction.go,
                autofillHints: const [AutofillHints.password],
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
              ),
            ]),
            Align(
              alignment: Alignment.centerRight,
              child: CupertinoButton(
                padding: const EdgeInsets.only(top: 10),
                minimumSize: const Size(0, 32),
                onPressed: () => context.go('/forgot'),
                child: Text(
                  'Quên mật khẩu?',
                  style: context.text.bodyMedium!.copyWith(color: context.resolve(AppColors.accent)),
                ),
              ),
            ),
            FormError(_error),
            const SizedBox(height: 14),
            AppleButton(label: 'Đăng nhập', loading: _loading, onPressed: _valid ? _submit : null),
            const SizedBox(height: 8),
            AppleButton(
              label: 'Tạo tài khoản võ sĩ mới',
              kind: AppleButtonKind.plain,
              onPressed: () => context.go('/register'),
            ),
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _FooterLink('Điều khoản', () => openLegal(context, 'terms')),
              Text('·', style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.tertiaryLabel))),
              _FooterLink('Quyền riêng tư', () => openLegal(context, 'privacy')),
            ]),
          ],
        ),
      ),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 32),
        onPressed: onTap,
        child: Text(label, style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel))),
      );
}
