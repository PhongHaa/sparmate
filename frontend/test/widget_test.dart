import 'package:dam_nhau/features/discover/domain/fighter_card.dart';
import 'package:dam_nhau/features/matches/domain/bout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FighterCard parse JSON từ backend', () {
    final card = FighterCard.fromJson({
      'id': 'u1',
      'display_name': 'Tuấn Tay Sắt',
      'bio': '',
      'age': 30,
      'weight_kg': 68.0,
      'height_cm': 172,
      'stance': 'orthodox',
      'disciplines': ['boxing'],
      'skill_level': 'amateur',
      'photos': <String>[],
      'elo': 1260,
      'wins': 12,
      'losses': 5,
      'draws': 1,
      'distance_km': 3.2,
      'challenged_me': true,
    });
    expect(card.record, '12-5-1');
    expect(card.challengedMe, isTrue);
  });

  test('Bout.reportOf trả kết quả theo phía người dùng', () {
    final bout = Bout.fromJson({
      'id': 'b1',
      'match_id': 'm1',
      'proposer_id': 'a',
      'discipline': 'boxing',
      'venue': 'Phòng tập Q1',
      'scheduled_at': '2026-01-01T10:00:00Z',
      'rounds': 3,
      'round_minutes': 3,
      'status': 'disputed',
      'a_report': 'a_win',
      'b_report': 'b_win',
      'winner_id': null,
      'is_draw': false,
      'user_a': 'a',
      'user_b': 'b',
    });
    expect(bout.status, BoutStatus.disputed);
    expect(bout.reportOf('a'), 'a_win');
    expect(bout.reportOf('b'), 'b_win');
  });
}
