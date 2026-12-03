import 'package:flutter/widgets.dart';

/// Từ độ rộng này trở lên dùng bố cục kiểu app macOS (sidebar + split view).
const kWideBreakpoint = 900.0;

extension LayoutContext on BuildContext {
  bool get isWide => MediaQuery.sizeOf(this).width >= kWideBreakpoint;
}
