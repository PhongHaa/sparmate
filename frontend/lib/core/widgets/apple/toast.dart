import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'glass.dart';

/// Thông báo nổi dạng viên thuốc kính mờ ở đỉnh màn hình (giống HUD/notification của macOS).
/// [color] ghi đè màu icon (vd. [AppColors.warning] cho thông báo bị chặn nhưng không phải lỗi).
void showToast(BuildContext context, String message, {IconData? icon, Color? color, bool error = false}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Toast(
      message: message,
      icon: icon ?? (error ? CupertinoIcons.exclamationmark_circle_fill : CupertinoIcons.checkmark_circle_fill),
      color: color ?? (error ? AppColors.danger : AppColors.success),
      onDone: () => entry.remove(),
    ),
  );
  overlay.insert(entry);
}

/// Tiện cho các khối try/catch: hiển thị lỗi gọn gàng.
void showErrorToast(BuildContext context, Object error) =>
    showToast(context, error.toString().replaceFirst('Exception: ', ''), error: true);

class _Toast extends StatefulWidget {
  const _Toast({required this.message, required this.icon, required this.color, required this.onDone});
  final String message;
  final IconData icon;
  final Color color;
  final VoidCallback onDone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: AppMotion.base);

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    await _c.forward();
    await Future<void>.delayed(const Duration(milliseconds: 2600));
    if (!mounted) return;
    await _c.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return IgnorePointer(
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 10, left: 20, right: 20),
              child: FadeTransition(
                opacity: curve,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, -0.6), end: Offset.zero).animate(curve),
                  child: Glass(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    shadow: true,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(widget.icon, size: 20, color: context.resolve(widget.color)),
                        const SizedBox(width: 8),
                        Flexible(child: Text(widget.message, style: context.text.titleSmall)),
                      ],
                    ),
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
