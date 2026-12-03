import '../../profile/domain/my_profile.dart';

export '../../profile/domain/my_profile.dart' show Reputation;

enum SwipeAction {
  fight('fight'),
  dodge('dodge'),
  challenge('challenge');

  const SwipeAction(this.wire);
  final String wire;
}

class FighterCard {
  const FighterCard({
    required this.id,
    required this.displayName,
    required this.bio,
    required this.age,
    required this.weightKg,
    required this.heightCm,
    required this.stance,
    required this.disciplines,
    required this.skillLevel,
    required this.photos,
    required this.elo,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.distanceKm,
    required this.challengedMe,
    this.verified = false,
    this.premium = false,
    this.reputation = Reputation.none,
  });

  final String id;
  final String displayName;
  final String bio;
  final int? age;
  final double? weightKg;
  final int? heightCm;
  final String? stance;
  final List<String> disciplines;
  final String skillLevel;
  final List<String> photos;
  final int elo;
  final int wins;
  final int losses;
  final int draws;
  final double? distanceKm;
  final bool challengedMe;
  final bool verified;

  /// Đang dùng Premium: hiện huy hiệu.
  final bool premium;
  final Reputation reputation;

  String get record => '$wins-$losses-$draws';

  factory FighterCard.fromJson(Map<String, dynamic> j) => FighterCard(
        id: j['id'] as String,
        displayName: j['display_name'] as String,
        bio: j['bio'] as String? ?? '',
        age: j['age'] as int?,
        weightKg: (j['weight_kg'] as num?)?.toDouble(),
        heightCm: j['height_cm'] as int?,
        stance: j['stance'] as String?,
        disciplines: List<String>.from(j['disciplines'] as List? ?? const []),
        skillLevel: j['skill_level'] as String? ?? 'beginner',
        photos: List<String>.from(j['photos'] as List? ?? const []),
        elo: j['elo'] as int? ?? 1200,
        wins: j['wins'] as int? ?? 0,
        losses: j['losses'] as int? ?? 0,
        draws: j['draws'] as int? ?? 0,
        distanceKm: (j['distance_km'] as num?)?.toDouble(),
        challengedMe: j['challenged_me'] as bool? ?? false,
        verified: j['verified'] as bool? ?? false,
        premium: j['premium'] as bool? ?? false,
        reputation: Reputation.fromJson(j),
      );
}

class SwipeResult {
  const SwipeResult({required this.matched, this.matchId, this.opponent, this.challenges});

  final bool matched;
  final String? matchId;
  final FighterCard? opponent;
  final ChallengeQuota? challenges;

  factory SwipeResult.fromJson(Map<String, dynamic> j) => SwipeResult(
        matched: j['matched'] as bool? ?? false,
        matchId: j['match_id'] as String?,
        opponent: j['opponent'] == null
            ? null
            : FighterCard.fromJson(j['opponent'] as Map<String, dynamic>),
        challenges: j['challenges'] == null
            ? null
            : ChallengeQuota.fromJson(j['challenges'] as Map<String, dynamic>),
      );
}

/// Hạn mức thách đấu (cửa sổ trượt 24h).
class ChallengeQuota {
  const ChallengeQuota({required this.limit, required this.used, required this.remaining, this.nextResetAt});

  final int limit;
  final int used;
  final int remaining;

  /// Lúc có thêm 1 lượt (lượt cũ nhất hết hạn). null nếu chưa dùng lượt nào.
  final DateTime? nextResetAt;

  bool get exhausted => remaining <= 0;

  factory ChallengeQuota.fromJson(Map<String, dynamic> j) => ChallengeQuota(
        limit: j['limit'] as int? ?? 3,
        used: j['used'] as int? ?? 0,
        remaining: j['remaining'] as int? ?? 0,
        nextResetAt: j['next_reset_at'] == null ? null : DateTime.parse(j['next_reset_at'] as String).toLocal(),
      );
}

/// Kết quả hoàn tác: thẻ được trả lại lên đầu chồng.
class UndoResult {
  const UndoResult({required this.action, required this.fighter, required this.challenges});

  final SwipeAction action;
  final FighterCard fighter;
  final ChallengeQuota challenges;

  factory UndoResult.fromJson(Map<String, dynamic> j) => UndoResult(
        action: SwipeAction.values.firstWhere((a) => a.wire == j['action'], orElse: () => SwipeAction.dodge),
        fighter: FighterCard.fromJson(j['fighter'] as Map<String, dynamic>),
        challenges: ChallengeQuota.fromJson(j['challenges'] as Map<String, dynamic>),
      );
}
