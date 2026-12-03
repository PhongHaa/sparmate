import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/realtime/realtime_service.dart';
import '../data/matches_repository.dart';
import '../domain/chat_message.dart';

/// Tin nhắn của một kèo (cũ -> mới). Nhận tin mới qua WebSocket.
class ChatController extends AutoDisposeFamilyAsyncNotifier<List<ChatMessage>, String> {
  MatchesRepository get _repo => ref.read(matchesRepositoryProvider);
  var _loadingOlder = false;
  var _hasMore = true;

  bool get hasMore => _hasMore;

  @override
  Future<List<ChatMessage>> build(String matchId) async {
    final sub = ref.read(realtimeServiceProvider).events.listen((event) {
      if (event.type != 'new_message') return;
      final msg = ChatMessage.fromJson(event.data);
      if (msg.matchId == matchId) _append(msg);
    });
    ref.onDispose(sub.cancel);

    final messages = await _repo.messages(matchId);
    _hasMore = messages.length >= 50;
    return messages;
  }

  Future<void> send(String body) async {
    final msg = await _repo.send(arg, body);
    _append(msg);
  }

  Future<void> loadOlder() async {
    final current = state.valueOrNull;
    if (current == null || current.isEmpty || _loadingOlder || !_hasMore) return;
    _loadingOlder = true;
    try {
      final older = await _repo.messages(arg, before: current.first.createdAt);
      _hasMore = older.length >= 50;
      state = AsyncData([...older, ...current]);
    } finally {
      _loadingOlder = false;
    }
  }

  /// Tin có thể về qua cả HTTP response lẫn WebSocket -> khử trùng theo id.
  void _append(ChatMessage msg) {
    final current = state.valueOrNull;
    if (current == null || current.any((m) => m.id == msg.id)) return;
    state = AsyncData([...current, msg]);
  }
}

final chatControllerProvider = AsyncNotifierProvider.autoDispose
    .family<ChatController, List<ChatMessage>, String>(ChatController.new);
