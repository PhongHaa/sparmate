enum BoutStatus { proposed, accepted, declined, cancelled, disputed, completed }

class Bout {
  const Bout({
    required this.id,
    required this.matchId,
    required this.proposerId,
    required this.discipline,
    required this.venue,
    required this.scheduledAt,
    required this.rounds,
    required this.roundMinutes,
    required this.status,
    required this.aReport,
    required this.bReport,
    required this.winnerId,
    required this.isDraw,
    required this.userA,
    required this.userB,
    this.gymId,
    this.aEloDelta,
    this.bEloDelta,
    this.aReviewed = false,
    this.bReviewed = false,
  });

  final String id;
  final String matchId;
  final String proposerId;
  final String discipline;
  final String venue;
  final DateTime scheduledAt;
  final int rounds;
  final int roundMinutes;
  final BoutStatus status;
  final String? aReport;
  final String? bReport;
  final String? winnerId;
  final bool isDraw;
  final String userA;
  final String userB;
  final String? gymId;
  final int? aEloDelta;
  final int? bEloDelta;
  final bool aReviewed;
  final bool bReviewed;

  int? eloDeltaOf(String userId) => userId == userA ? aEloDelta : bEloDelta;
  bool reviewedBy(String userId) => userId == userA ? aReviewed : bReviewed;

  /// Đã được đánh giá đối thủ chưa: sau khi chốt kết quả, hoặc trận đã qua giờ mà còn treo
  /// (để báo đối thủ không đến).
  bool canReview(String userId) =>
      !reviewedBy(userId) &&
      (status == BoutStatus.completed ||
          (hasStarted && (status == BoutStatus.accepted || status == BoutStatus.disputed)));

  bool get hasStarted => scheduledAt.isBefore(DateTime.now());
  bool get isOpen => status == BoutStatus.proposed || status == BoutStatus.accepted;

  /// Kết quả mà [userId] đã báo (null nếu chưa báo).
  String? reportOf(String userId) => userId == userA ? aReport : bReport;

  factory Bout.fromJson(Map<String, dynamic> j) => Bout(
        id: j['id'] as String,
        matchId: j['match_id'] as String,
        proposerId: j['proposer_id'] as String,
        discipline: j['discipline'] as String,
        venue: j['venue'] as String,
        scheduledAt: DateTime.parse(j['scheduled_at'] as String).toLocal(),
        rounds: j['rounds'] as int,
        roundMinutes: j['round_minutes'] as int,
        status: BoutStatus.values.byName(j['status'] as String),
        aReport: j['a_report'] as String?,
        bReport: j['b_report'] as String?,
        winnerId: j['winner_id'] as String?,
        isDraw: j['is_draw'] as bool? ?? false,
        userA: j['user_a'] as String,
        userB: j['user_b'] as String,
        gymId: j['gym_id'] as String?,
        aEloDelta: j['a_elo_delta'] as int?,
        bEloDelta: j['b_elo_delta'] as int?,
        aReviewed: j['a_reviewed'] as bool? ?? false,
        bReviewed: j['b_reviewed'] as bool? ?? false,
      );
}
