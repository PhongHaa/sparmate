import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../profile/domain/my_profile.dart';
import '../data/auth_repository.dart';

/// Trạng thái đăng nhập: `null` = chưa đăng nhập.
class AuthController extends AsyncNotifier<MyProfile?> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  Future<MyProfile?> build() {
    // Phiên hết hạn hẳn (refresh token bị thu hồi / quá hạn) -> về màn đăng nhập.
    final sub = ref.read(apiClientProvider).sessionExpired.listen((_) => state = const AsyncData(null));
    ref.onDispose(sub.cancel);
    return _repo.restore();
  }

  /// Ném [ApiException] nếu thất bại để màn hình tự hiển thị lỗi.
  Future<void> login(String email, String password) async {
    final user = await _repo.login(email, password);
    state = AsyncData(user);
  }

  Future<void> register(String email, String password, String displayName) async {
    final user = await _repo.register(email, password, displayName);
    state = AsyncData(user);
  }

  Future<void> logout() async {
    await _repo.logout();
    state = const AsyncData(null);
  }

  Future<void> resetPassword(String email, String code, String newPassword) async {
    final user = await _repo.resetPassword(email, code, newPassword);
    state = AsyncData(user);
  }

  /// Ném [ApiException] nếu sai mật khẩu.
  Future<void> deleteAccount(String password) async {
    await _repo.deleteAccount(password);
    state = const AsyncData(null);
  }

  /// Cập nhật hồ sơ trong bộ nhớ sau khi sửa ở màn Hồ sơ.
  void setProfile(MyProfile profile) => state = AsyncData(profile);
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, MyProfile?>(AuthController.new);

/// Id người dùng hiện tại (tiện cho các màn hình khác).
final currentUserIdProvider = Provider<String?>(
  (ref) => ref.watch(authControllerProvider.select((s) => s.valueOrNull?.id)),
);
