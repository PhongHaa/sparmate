import 'package:flutter/cupertino.dart';

import '../../../core/theme/app_theme.dart';

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    this.matchId,
    this.boutId,
    this.actorId,
    this.actorName,
    this.actorPhoto,
    this.readAt,
  });

  final String id;

  /// match | bout_proposed | bout_accepted | bout_declined | bout_cancelled |
  /// bout_result | bout_reminder | review | verification
  final String kind;
  final String title;
  final String body;
  final String? matchId;
  final String? boutId;
  final String? actorId;
  final String? actorName;
  final String? actorPhoto;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get unread => readAt == null;

  AppNotification markedRead() => AppNotification(
        id: id,
        kind: kind,
        title: title,
        body: body,
        createdAt: createdAt,
        matchId: matchId,
        boutId: boutId,
        actorId: actorId,
        actorName: actorName,
        actorPhoto: actorPhoto,
        readAt: readAt ?? DateTime.now(),
      );

  (IconData, Color) get visual => switch (kind) {
        'match' => (CupertinoIcons.flame_fill, AppColors.fight),
        'bout_proposed' => (CupertinoIcons.calendar_badge_plus, AppColors.info),
        'bout_accepted' => (CupertinoIcons.checkmark_seal_fill, AppColors.success),
        'bout_declined' || 'bout_cancelled' => (CupertinoIcons.calendar_badge_minus, AppColors.dodge),
        'bout_result' => (CupertinoIcons.rosette, AppColors.gold),
        'bout_reminder' => (CupertinoIcons.alarm_fill, AppColors.warning),
        'review' => (CupertinoIcons.star_fill, AppColors.gold),
        'verification' => (CupertinoIcons.checkmark_shield_fill, AppColors.info),
        _ => (CupertinoIcons.bell_fill, AppColors.accent),
      };

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'] as String,
        kind: j['kind'] as String,
        title: j['title'] as String,
        body: j['body'] as String,
        matchId: j['match_id'] as String?,
        boutId: j['bout_id'] as String?,
        actorId: j['actor_id'] as String?,
        actorName: j['actor_name'] as String?,
        actorPhoto: j['actor_photo'] as String?,
        readAt: j['read_at'] == null ? null : DateTime.parse(j['read_at'] as String).toLocal(),
        createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
      );
}
