import 'package:flutter/cupertino.dart';

import '../../theme/app_theme.dart';

/// Ô nhập kiểu Apple. `plain: true` khi đặt trong [GroupedSection] (không nền, không viền).
class AppleTextField extends StatelessWidget {
  const AppleTextField({
    super.key,
    required this.controller,
    this.placeholder,
    this.icon,
    this.obscure = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onSubmitted,
    this.onChanged,
    this.minLines,
    this.maxLines = 1,
    this.maxLength,
    this.plain = false,
    this.textAlign = TextAlign.start,
    this.suffix,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String? placeholder;
  final IconData? icon;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final int? minLines;
  final int? maxLines;
  final int? maxLength;
  final bool plain;
  final TextAlign textAlign;
  final String? suffix;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final body = context.text.bodyLarge!;
    return CupertinoTextField(
      controller: controller,
      placeholder: placeholder,
      obscureText: obscure,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      minLines: minLines,
      maxLines: maxLines,
      maxLength: maxLength,
      textAlign: textAlign,
      autofocus: autofocus,
      cursorColor: context.resolve(AppColors.accent),
      style: body.copyWith(color: context.resolve(AppColors.label)),
      placeholderStyle: body.copyWith(color: context.resolve(CupertinoColors.placeholderText)),
      padding: EdgeInsets.symmetric(horizontal: plain ? 16 : 12, vertical: 12),
      prefix: icon == null
          ? null
          : Padding(
              padding: EdgeInsets.only(left: plain ? 16 : 12),
              child: Icon(icon, size: 19, color: context.resolve(AppColors.secondaryLabel)),
            ),
      suffix: suffix == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(suffix!, style: body.copyWith(color: context.resolve(AppColors.secondaryLabel))),
            ),
      decoration: plain
          ? null
          : BoxDecoration(color: context.resolve(AppColors.fill), borderRadius: BorderRadius.circular(AppRadius.md)),
    );
  }
}
