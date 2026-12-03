import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/apple_button.dart';
import '../../../core/widgets/apple/apple_field.dart';
import '../../legal/legal_screen.dart';
import '../application/auth_controller.dart';
import 'brand_header.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _agreed = false;
  // Liên kết trong câu đồng ý: chạm vào thì mở văn bản, không bật/tắt ô tick.
  late final _links = {
    for (final slug in ['terms', 'privacy', 'safety'])
      slug: TapGestureRecognizer()..onTap = () => openLegal(context, slug),
  };
  var _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    for (final r in _links.values) {
      r.dispose();
    }
    super.dispose();
  }

  String? _validate() {
    final name = _name.text.trim().length;
    if (name < 2 || name > 40) return 'Biệt danh cần từ 2 đến 40 ký tự';
    if (!_email.text.contains('@')) return 'Email không hợp lệ';
    if (_password.text.length < 8) return 'Mật khẩu cần ít nhất 8 ký tự';
    if (!_agreed) return 'Bạn cần đồng ý điều khoản và luật đấu tập an toàn';
    return null;
  }

  Future<void> _submit() async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .register(_email.text.trim(), _password.text, _name.text.trim());
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  TextSpan _link(String text, String slug) => TextSpan(
        text: text,
        recognizer: _links[slug],
        style: TextStyle(color: context.resolve(AppColors.accent), fontWeight: FontWeight.w600),
      );

  @override
  Widget build(BuildContext context) {
    final secondary = context.resolve(AppColors.secondaryLabel);
    return AuthWindow(
      title: 'Võ sĩ mới',
      subtitle: 'Tạo hồ sơ để bắt đầu tìm kèo',
      leading: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        onPressed: () => context.go('/login'),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(CupertinoIcons.chevron_back, size: 20, color: context.resolve(AppColors.accent)),
          Text('Đăng nhập', style: context.text.bodyLarge!.copyWith(color: context.resolve(AppColors.accent))),
        ]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldGroup(children: [
            AppleTextField(
              controller: _name,
              plain: true,
              icon: CupertinoIcons.person,
              placeholder: 'Biệt danh trên sàn',
              textInputAction: TextInputAction.next,
            ),
            AppleTextField(
              controller: _email,
              plain: true,
              icon: CupertinoIcons.at,
              placeholder: 'Email',
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
            ),
            AppleTextField(
              controller: _password,
              plain: true,
              icon: CupertinoIcons.lock,
              placeholder: 'Mật khẩu (ít nhất 8 ký tự)',
              obscure: true,
              onSubmitted: (_) => _submit(),
            ),
          ]),
          const SizedBox(height: 16),
          Semantics(
            checked: _agreed,
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _agreed = !_agreed),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Nút tick tròn kiểu iOS, đủ lớn để thấy rõ ở cả nền sáng lẫn tối.
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: AnimatedContainer(
                      duration: AppMotion.fast,
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _agreed ? context.resolve(AppColors.accent) : CupertinoColors.transparent,
                        border: Border.all(
                          color: _agreed ? context.resolve(AppColors.accent) : context.resolve(AppColors.tertiaryLabel),
                          width: 1.6,
                        ),
                      ),
                      child: _agreed ? const Icon(CupertinoIcons.checkmark, size: 14, color: CupertinoColors.white) : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: context.text.bodySmall!.copyWith(color: secondary),
                        children: [
                          TextSpan(text: 'Cam kết của võ sĩ. ', style: context.text.titleSmall),
                          const TextSpan(
                            text: 'Tôi đủ 18 tuổi, chỉ đấu tập tự nguyện tại phòng tập có đồ bảo hộ '
                                'và người giám sát, dừng ngay khi đối phương xin thua. Tôi đồng ý với ',
                          ),
                          _link('Điều khoản sử dụng', 'terms'),
                          const TextSpan(text: ', '),
                          _link('Chính sách quyền riêng tư', 'privacy'),
                          const TextSpan(text: ' và '),
                          _link('Luật đấu tập an toàn', 'safety'),
                          const TextSpan(text: '.'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          FormError(_error),
          const SizedBox(height: 20),
          AppleButton(label: 'Tạo tài khoản', loading: _loading, onPressed: _submit),
        ],
      ),
    );
  }
}
