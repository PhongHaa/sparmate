import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Lưu cặp token trong Keychain (iOS) / EncryptedSharedPreferences (Android).
/// `access`: JWT sống ngắn gửi kèm request; `refresh`: dùng để xin cặp mới.
class TokenStorage {
  static const _accessKey = 'auth_token';
  static const _refreshKey = 'refresh_token';
  final _storage = const FlutterSecureStorage();
  String? _access;
  String? _refresh;
  bool _loaded = false;

  Future<void> _load() async {
    if (_loaded) return;
    _access = await _storage.read(key: _accessKey);
    _refresh = await _storage.read(key: _refreshKey);
    _loaded = true;
  }

  Future<String?> read() async {
    await _load();
    return _access;
  }

  Future<String?> readRefresh() async {
    await _load();
    return _refresh;
  }

  Future<void> write(String access, String refresh) async {
    _access = access;
    _refresh = refresh;
    _loaded = true;
    await _storage.write(key: _accessKey, value: access);
    await _storage.write(key: _refreshKey, value: refresh);
  }

  Future<void> clear() async {
    _access = null;
    _refresh = null;
    _loaded = true;
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }
}

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());
