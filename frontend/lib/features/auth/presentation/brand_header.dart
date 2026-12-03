import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apple/app_icon.dart';
import '../../../core/widgets/apple/glass.dart';

/// Khung "cửa sổ" kính mờ giữa nền wallpaper — dùng chung cho splash/đăng nhập/đăng ký.
class AuthWindow extends StatelessWidget {
  const AuthWindow({super.key, required this.title, this.subtitle, required this.child, this.leading});

  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Wallpaper(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Glass(
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  shadow: true,
                  blur: 40,
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: 28, child: Align(alignment: Alignment.centerLeft, child: leading)),
                      const Center(child: AppIconMark(size: 76)),
                      const SizedBox(height: 18),
                      Text(title, textAlign: TextAlign.center, style: context.text.headlineMedium),
                      if (subtitle != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          subtitle!,
                          textAlign: TextAlign.center,
                          style: context.text.bodyMedium!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
                        ),
                      ],
                      const SizedBox(height: 26),
                      child,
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

/// Nhóm ô nhập dính liền nhau (như màn đăng nhập Apple ID).
class FieldGroup extends StatelessWidget {
  const FieldGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(Padding(
          padding: const EdgeInsets.only(left: 46),
          child: Container(height: 0.5, color: context.resolve(AppColors.separator)),
        ));
      }
      items.add(children[i]);
    }
    return Container(
      decoration: BoxDecoration(
        color: context.resolve(AppColors.card).withValues(alpha: context.isDark ? 0.7 : 0.85),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: context.resolve(AppColors.separator), width: 0.5),
      ),
      child: Column(children: items),
    );
  }
}

class FormError extends StatelessWidget {
  const FormError(this.message, {super.key});
  final String? message;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: AppMotion.base,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                message!,
                textAlign: TextAlign.center,
                style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.danger)),
              ),
            ),
    );
  }
}
