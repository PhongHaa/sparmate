import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'app_icon.dart';
import 'apple_button.dart';
import 'apple_field.dart';
import 'glass.dart';

/// Hộp thoại kiểu macOS: icon app ở trên, tiêu đề đậm, nội dung, hai nút cạnh nhau.
Future<T?> _showAlert<T>(BuildContext context, WidgetBuilder builder) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Đóng',
    barrierColor: Colors.black.withValues(alpha: 0.28),
    transitionDuration: AppMotion.base,
    transitionBuilder: (_, anim, _, child) {
      final curve = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curve,
        child: ScaleTransition(scale: Tween(begin: 1.06, end: 1.0).animate(curve), child: child),
      );
    },
    pageBuilder: (context, _, _) => Center(child: Material(type: MaterialType.transparency, child: builder(context))),
  );
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.title, this.message, this.content, required this.actions});
  final String title;
  final String? message;
  final Widget? content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Glass(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      opacity: context.isDark ? 0.82 : 0.86,
      shadow: true,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      child: SizedBox(
        width: 290,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppIconMark(size: 56),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: context.text.titleMedium),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
              ),
            ],
            if (content != null) ...[const SizedBox(height: 14), content!],
            const SizedBox(height: 18),
            Row(
              children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: actions[i]),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> showAppleConfirm(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = 'Đồng ý',
  String cancelLabel = 'Huỷ',
  bool destructive = false,
}) async {
  final result = await _showAlert<bool>(
    context,
    (c) => _AlertCard(
      title: title,
      message: message,
      actions: [
        AppleButton(
          label: cancelLabel,
          kind: AppleButtonKind.gray,
          color: AppColors.label,
          small: true,
          onPressed: () => Navigator.pop(c, false),
        ),
        AppleButton(
          label: confirmLabel,
          small: true,
          destructive: destructive,
          onPressed: () => Navigator.pop(c, true),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<String?> showApplePrompt(
  BuildContext context, {
  required String title,
  String? message,
  String? placeholder,
  String confirmLabel = 'Gửi',
  bool password = false,
  bool destructive = false,
}) {
  return _showAlert<String>(
    context,
    (_) => _PromptCard(
      title: title,
      message: message,
      placeholder: placeholder,
      confirmLabel: confirmLabel,
      password: password,
      destructive: destructive,
    ),
  );
}

class _PromptCard extends StatefulWidget {
  const _PromptCard({
    required this.title,
    this.message,
    this.placeholder,
    required this.confirmLabel,
    this.password = false,
    this.destructive = false,
  });
  final String title;
  final String? message;
  final String? placeholder;
  final String confirmLabel;

  /// Một dòng, che ký tự (xác nhận mật khẩu).
  final bool password;
  final bool destructive;

  @override
  State<_PromptCard> createState() => _PromptCardState();
}

class _PromptCardState extends State<_PromptCard> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _AlertCard(
      title: widget.title,
      message: widget.message,
      content: AppleTextField(
        controller: _controller,
        placeholder: widget.placeholder,
        minLines: widget.password ? 1 : 3,
        maxLines: widget.password ? 1 : 5,
        obscure: widget.password,
        autofillHints: widget.password ? const [AutofillHints.password] : null,
        autofocus: true,
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        AppleButton(
          label: 'Huỷ',
          kind: AppleButtonKind.gray,
          color: AppColors.label,
          small: true,
          onPressed: () => Navigator.pop(context),
        ),
        AppleButton(
          label: widget.confirmLabel,
          small: true,
          destructive: widget.destructive,
          // Mật khẩu giữ nguyên khoảng trắng.
          onPressed: _controller.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, widget.password ? _controller.text : _controller.text.trim()),
        ),
      ],
    );
  }
}
