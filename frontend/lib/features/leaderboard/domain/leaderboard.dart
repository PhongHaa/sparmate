class LeaderboardEntry {
  const LeaderboardEntry({
    required this.rank,
    required this.id,
    required this.displayName,
    required this.elo,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.disciplines,
    required this.verified,
    this.premium = false,
    this.photo,
    this.distanceKm,
  });

  final int rank;
  final String id;
  final String displayName;
  final String? photo;
  final int elo;
  final int wins;
  final int losses;
  final int draws;
  final List<String> disciplines;
  final bool verified;
  final bool premium;
  final double? distanceKm;

  String get record => '$wins-$losses-$draws';

  factory LeaderboardEntry.fromJson(Map<String, dynamic> j) => LeaderboardEntry(
        rank: (j['rank'] as num).toInt(),
        id: j['id'] as String,
        displayName: j['display_name'] as String,
        photo: j['photo'] as String?,
        elo: j['elo'] as int,
        wins: j['wins'] as int,
        losses: j['losses'] as int,
        draws: j['draws'] as int,
        disciplines: List<String>.from(j['disciplines'] as List? ?? const []),
        verified: j['verified'] as bool? ?? false,
        premium: j['premium'] as bool? ?? false,
        distanceKm: (j['distance_km'] as num?)?.toDouble(),
      );
}

class Leaderboard {
  const Leaderboard({required this.entries, this.me});
  final List<LeaderboardEntry> entries;
  final LeaderboardEntry? me;
}

/// Một trận trong lịch sử của một võ sĩ, nhìn từ góc võ sĩ đó.
class BoutHistoryItem {
  const BoutHistoryItem({
    required this.id,
    required this.scheduledAt,
    required this.discipline,
    required this.venue,
    required this.opponentId,
    required this.opponentName,
    required this.result,
    this.opponentPhoto,
    this.eloDelta,
  });

  final String id;
  final DateTime scheduledAt;
  final String discipline;
  final String venue;
  final String opponentId;
  final String opponentName;
  final String? opponentPhoto;

  /// win | loss | draw
  final String result;
  final int? eloDelta;

  factory BoutHistoryItem.fromJson(Map<String, dynamic> j) => BoutHistoryItem(
        id: j['id'] as String,
        scheduledAt: DateTime.parse(j['scheduled_at'] as String).toLocal(),
        discipline: j['discipline'] as String,
        venue: j['venue'] as String,
        opponentId: j['opponent_id'] as String,
        opponentName: j['opponent_name'] as String,
        opponentPhoto: j['opponent_photo'] as String?,
        result: j['result'] as String,
        eloDelta: j['elo_delta'] as int?,
      );
}
