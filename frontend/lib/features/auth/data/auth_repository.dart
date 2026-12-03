import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../../profile/domain/my_profile.dart';

class AuthRepository {
  AuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStorage _tokens;

  Future<MyProfile> login(String email, String password) =>
      _authenticate('/auth/login', {'email': email, 'password': password});

  Future<MyProfile> register(String email, String password, String displayName) =>
      _authenticate('/auth/register', {
        'email': email,
        'password': password,
        'display_name': displayName,
      });

  /// Khôi phục phiên khi mở app. ApiClient tự gia hạn token; không gia hạn được -> null.
  Future<MyProfile?> restore() async {
    if (await _tokens.read() == null) return null;
    try {
      return MyProfile.fromJson(await _api.get('/me') as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await _tokens.clear();
        return null;
      }
      rethrow;
    }
  }

  /// Thu hồi refresh token trên server (bỏ qua lỗi mạng) rồi xoá token trên máy.
  Future<void> logout() async {
    final refresh = await _tokens.readRefresh();
    if (refresh != null) {
      try {
        await _api.post('/auth/logout', {'refresh_token': refresh});
      } catch (_) {}
    }
    await _tokens.clear();
  }

  /// Gửi mã 6 số về email. Server luôn trả thành công để không lộ email nào đã đăng ký.
  Future<void> forgotPassword(String email) => _api.post('/auth/password/forgot', {'email': email});

  /// Đặt mật khẩu mới bằng mã, đồng thời đăng nhập luôn.
  Future<MyProfile> resetPassword(String email, String code, String newPassword) =>
      _authenticate('/auth/password/reset', {
        'email': email,
        'code': code,
        'new_password': newPassword,
      });

  /// Xoá vĩnh viễn tài khoản (cần mật khẩu hiện tại).
  Future<void> deleteAccount(String password) async {
    await _api.delete('/me', {'password': password});
    await _tokens.clear();
  }

  Future<MyProfile> _authenticate(String path, Map<String, dynamic> body) async {
    final data = await _api.post(path, body) as Map<String, dynamic>;
    await _tokens.write(data['token'] as String, data['refresh_token'] as String);
    return MyProfile.fromJson(data['user'] as Map<String, dynamic>);
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider), ref.watch(tokenStorageProvider)),
);
