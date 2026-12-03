import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Danh sách nhóm bo góc (inset grouped) như app Cài đặt / System Settings.
class GroupedSection extends StatelessWidget {
  const GroupedSection({
    super.key,
    required this.children,
    this.header,
    this.footer,
    this.separatorInset = 16,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 28),
    this.color,
  });

  final List<Widget> children;
  final String? header;
  final String? footer;
  final double separatorInset;
  final EdgeInsetsGeometry margin;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final secondary = context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel));
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(Padding(
          padding: EdgeInsets.only(left: separatorInset),
          child: Container(height: 0.5, color: context.resolve(AppColors.separator)),
        ));
      }
      items.add(children[i]);
    }

    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 7),
              child: Text(header!.toUpperCase(), style: secondary.copyWith(letterSpacing: 0.2)),
            ),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: ColoredBox(
              color: color ?? context.resolve(AppColors.card),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items),
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 7, 16, 0),
              child: Text(footer!, style: secondary),
            ),
        ],
      ),
    );
  }
}

/// Ô biểu tượng màu bo góc như trong Settings.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, required this.color, this.size = 30});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: ShapeDecoration(
          color: context.resolve(color),
          shape: ContinuousRectangleBorder(borderRadius: BorderRadius.circular(size * 0.42)),
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.6),
      );
}

class GroupedRow extends StatelessWidget {
  const GroupedRow({
    super.key,
    required this.title,
    this.icon,
    this.iconColor = AppColors.info,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.chevron = false,
    this.titleColor,
    this.center = false,
  });

  final String title;
  final IconData? icon;
  final Color iconColor;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;
  final Color? titleColor;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.minTap + 2),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: subtitle == null ? 10 : 9),
        child: Row(
          mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start,
          children: [
            if (icon != null) ...[IconTile(icon: icon!, color: iconColor), const SizedBox(width: 12)],
            Flexible(
              fit: center ? FlexFit.loose : FlexFit.tight,
              child: Column(
                crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: context.text.bodyLarge!.copyWith(
                      color: titleColor == null ? null : context.resolve(titleColor!),
                    ),
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Text(
                        subtitle!,
                        style: context.text.bodySmall!.copyWith(color: context.resolve(AppColors.secondaryLabel)),
                      ),
                    ),
                ],
              ),
            ),
            if (value != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(value!, style: context.text.bodyLarge!.copyWith(color: context.resolve(AppColors.secondaryLabel))),
              ),
            ?trailing,
            if (chevron)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(CupertinoIcons.chevron_forward, size: 17, color: context.resolve(AppColors.tertiaryLabel)),
              ),
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return Material(type: MaterialType.transparency, child: InkWell(onTap: onTap, child: row));
  }
}

/// Hàng "nhãn ..... [ô nhập]" căn phải như Settings.
class GroupedFieldRow extends StatelessWidget {
  const GroupedFieldRow({
    super.key,
    required this.label,
    required this.controller,
    this.placeholder,
    this.keyboardType,
    this.suffix,
  });

  final String label;
  final TextEditingController controller;
  final String? placeholder;
  final TextInputType? keyboardType;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final body = context.text.bodyLarge!;
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16),
      child: Row(
        children: [
          SizedBox(width: 120, child: Text(label, style: body)),
          Expanded(
            child: CupertinoTextField(
              controller: controller,
              placeholder: placeholder,
              keyboardType: keyboardType,
              textAlign: TextAlign.end,
              decoration: null,
              padding: const EdgeInsets.symmetric(vertical: 12),
              cursorColor: context.resolve(AppColors.accent),
              style: body.copyWith(color: context.resolve(AppColors.secondaryLabel)),
              placeholderStyle: body.copyWith(color: context.resolve(CupertinoColors.placeholderText)),
            ),
          ),
          if (suffix != null)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(suffix!, style: body.copyWith(color: context.resolve(AppColors.secondaryLabel))),
            ),
        ],
      ),
    );
  }
}
