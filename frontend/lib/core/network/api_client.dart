import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import '../storage/token_storage.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  /// Tính năng cần gói Premium (server trả 402).
  bool get isPremiumRequired => statusCode == 402;

  @override
  String toString() => message;
}

/// Bọc Dio: gắn token, tự gia hạn phiên, chuẩn hoá lỗi `{ "error": "..." }` thành [ApiException].
///
/// Gia hạn phiên: trước mỗi request, nếu access token sắp hết hạn thì đổi refresh token lấy
/// cặp mới; nếu server vẫn trả 401 thì thử gia hạn một lần rồi gửi lại. Mọi lần gia hạn
/// dùng chung một Future, vì server thu hồi cả phiên khi một refresh token bị dùng hai lần.
class ApiClient {
  ApiClient(this._tokens)
      : _dio = Dio(_options()),
        _bare = Dio(_options()) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (!_isAuthPath(options.path)) {
            final token = await validAccessToken();
            if (token != null) options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (e, handler) async {
          final req = e.requestOptions;
          final retriable = e.response?.statusCode == 401 && !_isAuthPath(req.path) && req.extra['retried'] != true;
          if (!retriable) return handler.next(e);
          final token = await _refresh();
          if (token == null) return handler.next(e);
          try {
            req.extra['retried'] = true;
            req.headers['Authorization'] = 'Bearer $token';
            // FormData chỉ gửi được một lần: tạo bản sao khi gửi lại ảnh.
            if (req.data is FormData) req.data = (req.data as FormData).clone();
            handler.resolve(await _dio.fetch<dynamic>(req));
          } on DioException catch (err) {
            handler.next(err);
          }
        },
      ),
    );
  }

  static BaseOptions _options() => BaseOptions(
        baseUrl: '${Env.apiBaseUrl}/api',
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 30),
        contentType: 'application/json',
      );

  final Dio _dio;

  /// Không gắn interceptor: dùng để gọi /auth/refresh mà không vòng lặp.
  final Dio _bare;
  final TokenStorage _tokens;
  Future<String?>? _refreshing;
  final _expired = StreamController<void>.broadcast();

  /// Phát khi phiên không gia hạn được nữa (refresh token hết hạn / bị thu hồi).
  Stream<void> get sessionExpired => _expired.stream;

  static bool _isAuthPath(String path) => path.startsWith('/auth/');

  /// Access token còn dùng được (tự gia hạn nếu còn dưới 30 giây). null = chưa đăng nhập.
  Future<String?> validAccessToken() async {
    final token = await _tokens.read();
    if (token == null) return null;
    final exp = _expiry(token);
    if (exp != null && exp.isBefore(DateTime.now().add(const Duration(seconds: 30)))) {
      return await _refresh() ?? token;
    }
    return token;
  }

  Future<String?> _refresh() => _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<String?> _doRefresh() async {
    final refresh = await _tokens.readRefresh();
    if (refresh == null) return null;
    try {
      final res = await _bare.post<dynamic>('/auth/refresh', data: {'refresh_token': refresh});
      final data = res.data as Map<String, dynamic>;
      await _tokens.write(data['token'] as String, data['refresh_token'] as String);
      return data['token'] as String;
    } on DioException catch (e) {
      // Chỉ đăng xuất khi server từ chối hẳn; mất mạng thì giữ phiên để thử lại sau.
      if (e.response?.statusCode == 401) {
        await _tokens.clear();
        _expired.add(null);
      }
      return null;
    }
  }

  /// Đọc `exp` trong JWT (không kiểm chữ ký, chỉ để biết khi nào cần gia hạn).
  static DateTime? _expiry(String jwt) {
    try {
      final payload = jwt.split('.')[1];
      final json = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(payload))));
      return DateTime.fromMillisecondsSinceEpoch((json['exp'] as int) * 1000);
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => _dio.get(path, queryParameters: query));

  Future<dynamic> post(String path, [Object? body]) => _send(() => _dio.post(path, data: body));

  Future<dynamic> patch(String path, [Object? body]) => _send(() => _dio.patch(path, data: body));

  Future<dynamic> put(String path, [Object? body]) => _send(() => _dio.put(path, data: body));

  Future<dynamic> delete(String path, [Object? body]) => _send(() => _dio.delete(path, data: body));

  /// Tải một ảnh lên (multipart, trường `file`) kèm các trường chữ.
  Future<dynamic> upload(
    String path, {
    required List<int> bytes,
    required String filename,
    Map<String, String> fields = const {},
  }) =>
      _send(() => _dio.post(
            path,
            data: FormData.fromMap({
              ...fields,
              'file': MultipartFile.fromBytes(bytes, filename: filename),
            }),
            options: Options(sendTimeout: const Duration(seconds: 60)),
          ));

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      final res = await call();
      return res.data;
    } on DioException catch (e) {
      final data = e.response?.data;
      final message = switch (data) {
        {'error': final String msg} => msg,
        _ when e.response == null => 'Không kết nối được máy chủ',
        _ => 'Lỗi máy chủ (${e.response?.statusCode})',
      };
      throw ApiException(message, statusCode: e.response?.statusCode);
    }
  }
}

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(ref.watch(tokenStorageProvider)),
);
