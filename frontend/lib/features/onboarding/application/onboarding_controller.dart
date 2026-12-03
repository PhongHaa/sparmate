import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../profile/domain/my_profile.dart';

/// Đã xem màn chào chưa. Lưu trên máy, nên chỉ hiện ở lần mở app đầu tiên.
class IntroSeenController extends AsyncNotifier<bool> {
  static const _key = 'intro_seen';
  final _storage = const FlutterSecureStorage();

  @override
  Future<bool> build() async {
    try {
      return await _storage.read(key: _key) == '1';
    } catch (_) {
      // Không đọc được bộ nhớ (vd. trình duyệt chặn) thì coi như đã xem, không chặn người dùng.
      return true;
    }
  }

  Future<void> markSeen() async {
    state = const AsyncData(true);
    try {
      await _storage.write(key: _key, value: '1');
    } catch (_) {}
  }
}

final introSeenProvider = AsyncNotifierProvider<IntroSeenController, bool>(IntroSeenController.new);

/// Hồ sơ còn thiếu thông tin tối thiểu để ghép cặp: môn võ và cân nặng
/// (thuật toán lọc theo hạng cân).
bool needsProfileSetup(MyProfile p) => p.disciplines.isEmpty || p.weightKg == null;
