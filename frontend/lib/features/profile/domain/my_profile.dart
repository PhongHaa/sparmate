class MyProfile {
  const MyProfile({
    required this.id,
    required this.email,
    required this.displayName,
    required this.bio,
    required this.birthYear,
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
    required this.lat,
    required this.lng,
    required this.maxDistanceKm,
    required this.weightToleranceKg,
    this.prefDisciplines = const [],
    this.prefSkillLevels = const [],
    this.prefAgeMin,
    this.prefAgeMax,
    this.verified = false,
    this.verificationStatus,
    this.premiumUntil,
    this.reputation = Reputation.none,
  });

  final String id;
  final String email;
  final String displayName;
  final String bio;
  final int? birthYear;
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
  final double? lat;
  final double? lng;
  final int maxDistanceKm;
  final double weightToleranceKg;

  /// Bộ lọc ghép đối thủ (rỗng / null = không lọc).
  final List<String> prefDisciplines;
  final List<String> prefSkillLevels;
  final int? prefAgeMin;
  final int? prefAgeMax;

  final bool verified;

  /// pending | approved | rejected | null (chưa gửi)
  final String? verificationStatus;

  /// Hạn gói Premium (null nếu chưa từng mua; có thể đã qua).
  final DateTime? premiumUntil;
  final Reputation reputation;

  bool get isPremium => premiumUntil?.isAfter(DateTime.now()) ?? false;

  bool get hasLocation => lat != null && lng != null;

  /// Số tiêu chí lọc đang bật (ngoài bán kính và cân nặng luôn có).
  int get activeFilterCount =>
      (prefDisciplines.isNotEmpty ? 1 : 0) +
      (prefSkillLevels.isNotEmpty ? 1 : 0) +
      ((prefAgeMin ?? 18) > 18 || (prefAgeMax ?? 80) < 80 ? 1 : 0);

  factory MyProfile.fromJson(Map<String, dynamic> j) => MyProfile(
        id: j['id'] as String,
        email: j['email'] as String,
        displayName: j['display_name'] as String,
        bio: j['bio'] as String? ?? '',
        birthYear: j['birth_year'] as int?,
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
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        maxDistanceKm: j['max_distance_km'] as int? ?? 25,
        weightToleranceKg: (j['weight_tolerance_kg'] as num?)?.toDouble() ?? 10,
        prefDisciplines: List<String>.from(j['pref_disciplines'] as List? ?? const []),
        prefSkillLevels: List<String>.from(j['pref_skill_levels'] as List? ?? const []),
        prefAgeMin: j['pref_age_min'] as int?,
        prefAgeMax: j['pref_age_max'] as int?,
        verified: j['verified'] as bool? ?? false,
        verificationStatus: j['verification_status'] as String?,
        premiumUntil: DateTime.tryParse(j['premium_until'] as String? ?? '')?.toLocal(),
        reputation: Reputation.fromJson(j),
      );
}

/// Uy tín tổng hợp từ đánh giá sau trận.
class Reputation {
  const Reputation({this.ratingAvg, this.ratingCount = 0, this.noShowCount = 0});

  static const none = Reputation();

  /// Điểm fair-play trung bình 1-5
  final double? ratingAvg;
  final int ratingCount;

  /// Số lần bị báo bỏ kèo không đến
  final int noShowCount;

  bool get hasRating => ratingAvg != null && ratingCount > 0;

  /// Bỏ kèo từ 2 lần trở lên thì cảnh báo người khác.
  bool get unreliable => noShowCount >= 2;

  factory Reputation.fromJson(Map<String, dynamic> j) => Reputation(
        ratingAvg: (j['rating_avg'] as num?)?.toDouble(),
        ratingCount: (j['rating_count'] as num?)?.toInt() ?? 0,
        noShowCount: (j['no_show_count'] as num?)?.toInt() ?? 0,
      );
}
