import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'glass.dart';

/// Thanh điều hướng có Large Title, thu gọn khi cuộn (kiểu iOS/macOS).
///
/// Tự viết thay cho `CupertinoSliverNavigationBar` vì bản đó ẩn Large Title
/// khi màn hình nằm ngang — mà cửa sổ desktop/web luôn nằm ngang.
class AppleSliverNavBar extends StatelessWidget {
  const AppleSliverNavBar({super.key, required this.title, this.trailing, this.background});

  final String title;
  final Widget? trailing;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _NavBarDelegate(
        title: title,
        trailing: trailing,
        topPadding: MediaQuery.paddingOf(context).top,
        background: background ?? context.resolve(AppColors.groupedBackground),
        separator: context.resolve(AppColors.separator),
        largeStyle: context.text.headlineLarge!,
        smallStyle: context.text.titleMedium!,
      ),
    );
  }
}

class _NavBarDelegate extends SliverPersistentHeaderDelegate {
  _NavBarDelegate({
    required this.title,
    required this.trailing,
    required this.topPadding,
    required this.background,
    required this.separator,
    required this.largeStyle,
    required this.smallStyle,
  });

  final String title;
  final Widget? trailing;
  final double topPadding;
  final Color background;
  final Color separator;
  final TextStyle largeStyle;
  final TextStyle smallStyle;

  /// Chiều cao (dưới thanh trạng thái) khi thu gọn: chỉ còn tiêu đề nhỏ ở giữa.
  static const _bar = 46.0;

  /// Chiều cao khi mở rộng: đúng một hàng Large Title, không chừa dải trống phía trên
  /// (cùng khoảng cách với `LargeTitleHeader` ở Đấu trường / Xếp hạng).
  static const _large = 58.0;

  @override
  double get minExtent => topPadding + _bar;

  @override
  double get maxExtent => topPadding + _large;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final t = (shrinkOffset / (_large - _bar)).clamp(0.0, 1.0);
    final collapsed = t > 0.85;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Nền: trùng màu trang khi mở rộng, chuyển sang kính mờ + đường kẻ khi thu gọn
        AnimatedSwitcher(
          duration: AppMotion.fast,
          child: collapsed
              ? Glass(
                  key: const ValueKey('glass'),
                  tint: background,
                  opacity: 0.8,
                  border: Border(bottom: BorderSide(color: separator, width: 0.5)),
                  child: const SizedBox.expand(),
                )
              : ColoredBox(key: const ValueKey('solid'), color: background),
        ),
        // Tiêu đề nhỏ ở giữa, hiện khi thu gọn
        Positioned(
          top: topPadding,
          left: 96,
          right: 96,
          bottom: 0,
          child: Center(
            child: AnimatedOpacity(
              duration: AppMotion.fast,
              opacity: collapsed ? 1 : 0,
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: smallStyle),
            ),
          ),
        ),
        // Large Title, mờ dần và thu nhỏ khi cuộn
        Positioned(
          left: 20,
          right: trailing != null ? 96 : 20,
          bottom: 8,
          child: IgnorePointer(
            child: Opacity(
              opacity: (1 - t * 1.4).clamp(0.0, 1.0),
              child: Transform.scale(
                alignment: Alignment.bottomLeft,
                scale: 1 - t * 0.15,
                child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: largeStyle),
              ),
            ),
          ),
        ),
        // Nút bên phải: giữa vùng dưới thanh trạng thái, nên thẳng hàng với Large Title
        // khi mở rộng và với tiêu đề nhỏ khi thu gọn.
        if (trailing != null)
          Positioned(top: topPadding, bottom: 0, right: 8, child: Center(child: trailing!)),
      ],
    );
  }

  @override
  bool shouldRebuild(_NavBarDelegate old) =>
      title != old.title ||
      trailing != old.trailing ||
      topPadding != old.topPadding ||
      background != old.background ||
      largeStyle != old.largeStyle;
}
