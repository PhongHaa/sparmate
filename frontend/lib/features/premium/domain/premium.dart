import 'package:intl/intl.dart';

import '../../discover/domain/fighter_card.dart';

/// Gói bán. Giá lấy từ server, app chỉ hiển thị lại.
class PremiumPlan {
  const PremiumPlan({required this.id, required this.name, required this.months, required this.priceVnd});

  final String id;
  final String name;
  final int months;
  final int priceVnd;

  bool get yearly => months >= 12;
  int get perMonthVnd => (priceVnd / months).round();

  factory PremiumPlan.fromJson(Map<String, dynamic> j) => PremiumPlan(
    id: j['id'] as String,
    name: j['name'] as String,
    months: (j['months'] as num).toInt(),
    priceVnd: (j['price_vnd'] as num).toInt(),
  );
}

class PremiumSubscription {
  const PremiumSubscription({
    required this.plan,
    required this.provider,
    required this.expiresAt,
    required this.autoRenew,
  });

  final String plan;
  final String provider;
  final DateTime expiresAt;
  final bool autoRenew;

  factory PremiumSubscription.fromJson(Map<String, dynamic> j) => PremiumSubscription(
    plan: j['plan'] as String,
    provider: j['provider'] as String,
    expiresAt: DateTime.parse(j['expires_at'] as String).toLocal(),
    autoRenew: j['auto_renew'] as bool? ?? false,
  );
}

class PremiumStatus {
  const PremiumStatus({required this.active, this.premiumUntil, this.current});

  final bool active;
  final DateTime? premiumUntil;
  final PremiumSubscription? current;

  factory PremiumStatus.fromJson(Map<String, dynamic> j) => PremiumStatus(
    active: j['active'] as bool? ?? false,
    premiumUntil: DateTime.tryParse(j['premium_until'] as String? ?? '')?.toLocal(),
    current: j['current'] == null ? null : PremiumSubscription.fromJson(j['current'] as Map<String, dynamic>),
  );
}

class PremiumOverview {
  const PremiumOverview({
    required this.plans,
    required this.sandbox,
    required this.onSale,
    required this.status,
    required this.freeChallengeLimit,
    required this.premiumChallengeLimit,
    required this.freeUndoMinutes,
  });

  final List<PremiumPlan> plans;

  /// Thanh toán giả lập: không trừ tiền, không tự gia hạn.
  final bool sandbox;
  final bool onSale;
  final PremiumStatus status;
  final int freeChallengeLimit;
  final int premiumChallengeLimit;
  final int freeUndoMinutes;

  factory PremiumOverview.fromJson(Map<String, dynamic> j) {
    final mode = j['payment_mode'] as String? ?? 'disabled';
    return PremiumOverview(
      plans: (j['plans'] as List).map((e) => PremiumPlan.fromJson(e as Map<String, dynamic>)).toList(),
      sandbox: mode == 'sandbox',
      onSale: mode != 'disabled',
      status: PremiumStatus.fromJson(j['status'] as Map<String, dynamic>),
      freeChallengeLimit: (j['free_challenge_limit'] as num?)?.toInt() ?? 3,
      premiumChallengeLimit: (j['premium_challenge_limit'] as num?)?.toInt() ?? 10,
      freeUndoMinutes: (j['free_undo_minutes'] as num?)?.toInt() ?? 10,
    );
  }
}

/// "Ai đã Chiến bạn". `locked`: chưa có Premium, chỉ biết số lượng.
class LikesResult {
  const LikesResult({required this.count, required this.locked, required this.fighters});

  final int count;
  final bool locked;
  final List<FighterCard> fighters;

  factory LikesResult.fromJson(Map<String, dynamic> j) => LikesResult(
    count: (j['count'] as num).toInt(),
    locked: j['locked'] as bool? ?? true,
    fighters: (j['fighters'] as List? ?? const []).map((e) => FighterCard.fromJson(e as Map<String, dynamic>)).toList(),
  );
}

/// 599000 -> "599.000đ"
String formatVnd(int amount) => '${NumberFormat.decimalPattern('vi').format(amount)}đ';
