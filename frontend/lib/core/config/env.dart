import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// Cấu hình môi trường. Ghi đè bằng:
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080`
class Env {
  Env._();

  /// Phiên bản hiển thị trong Cài đặt và chân trang Hồ sơ.
  static const appVersion = '0.1';

  static const _override = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_override.isNotEmpty) return _override;
    // Android emulator trỏ về máy host qua 10.0.2.2
    if (!kIsWeb && Platform.isAndroid) return 'http://10.0.2.2:8080';
    return 'http://localhost:8080';
  }

  static String get wsBaseUrl => apiBaseUrl.replaceFirst(RegExp('^http'), 'ws');

  /// Ảnh tải lên được lưu dạng `/uploads/...`: ghép với địa chỉ API. URL đầy đủ giữ nguyên.
  static String? media(String? path) {
    if (path == null || path.isEmpty) return null;
    return path.startsWith('/') ? '$apiBaseUrl$path' : path;
  }
}
