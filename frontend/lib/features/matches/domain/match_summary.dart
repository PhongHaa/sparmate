class MatchSummary {
  const MatchSummary({
    required this.id,
    required this.createdAt,
    required this.opponentId,
    required this.opponentName,
    required this.opponentPhoto,
    required this.opponentElo,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.lastSenderId,
  });

  final String id;
  final DateTime createdAt;
  final String opponentId;
  final String opponentName;
  final String? opponentPhoto;
  final int opponentElo;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final String? lastSenderId;

  bool get hasMessages => lastMessage != null;

  factory MatchSummary.fromJson(Map<String, dynamic> j) => MatchSummary(
        id: j['id'] as String,
        createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
        opponentId: j['opponent_id'] as String,
        opponentName: j['opponent_name'] as String,
        opponentPhoto: j['opponent_photo'] as String?,
        opponentElo: j['opponent_elo'] as int? ?? 1200,
        lastMessage: j['last_message'] as String?,
        lastMessageAt: j['last_message_at'] == null
            ? null
            : DateTime.parse(j['last_message_at'] as String).toLocal(),
        lastSenderId: j['last_sender_id'] as String?,
      );
}
