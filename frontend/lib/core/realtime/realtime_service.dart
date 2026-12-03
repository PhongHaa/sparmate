import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../features/auth/application/auth_controller.dart';
import '../config/env.dart';
import '../network/api_client.dart';

/// Sự kiện từ server: new_match | new_message | bout_updated | unmatched | notification
class RealtimeEvent {
  const RealtimeEvent(this.type, this.data);

  final String type;
  final Map<String, dynamic> data;
}

/// Giữ một kết nối WebSocket, tự kết nối lại khi rớt mạng.
class RealtimeService {
  RealtimeService(this._api);

  final ApiClient _api;
  final _events = StreamController<RealtimeEvent>.broadcast();
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _retry;
  var _attempt = 0;
  var _disposed = false;

  Stream<RealtimeEvent> get events => _events.stream;

  Future<void> connect() async {
    if (_disposed) return;
    // Lấy token còn hạn (tự gia hạn nếu cần) để không kết nối lại mãi bằng token đã hết hạn.
    final token = await _api.validAccessToken();
    if (token == null) return;

    final uri = Uri.parse('${Env.wsBaseUrl}/ws?token=${Uri.encodeQueryComponent(token)}');
    try {
      final channel = WebSocketChannel.connect(uri);
      await channel.ready;
      if (_disposed) {
        await channel.sink.close();
        return;
      }
      _channel = channel;
      _attempt = 0;
      _sub = channel.stream.listen(
        _onData,
        onDone: _scheduleReconnect,
        onError: (_) => _scheduleReconnect(),
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _onData(dynamic raw) {
    try {
      final json = jsonDecode(raw as String) as Map<String, dynamic>;
      _events.add(RealtimeEvent(json['type'] as String, json['data'] as Map<String, dynamic>));
    } catch (_) {
      // bỏ qua gói tin không hợp lệ
    }
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    _sub?.cancel();
    _channel = null;
    _retry?.cancel();
    // Backoff: 1s, 2s, 4s ... tối đa 30s
    final delay = Duration(seconds: (1 << _attempt).clamp(1, 30));
    _attempt = (_attempt + 1).clamp(0, 5);
    _retry = Timer(delay, connect);
  }

  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
    _events.close();
  }
}

/// Tự kết nối khi đăng nhập, tự đóng khi đăng xuất (vì phụ thuộc user id).
final realtimeServiceProvider = Provider<RealtimeService>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  final service = RealtimeService(ref.read(apiClientProvider));
  if (userId != null) service.connect();
  ref.onDispose(service.dispose);
  return service;
});

final realtimeEventsProvider = StreamProvider<RealtimeEvent>(
  (ref) => ref.watch(realtimeServiceProvider).events,
);
