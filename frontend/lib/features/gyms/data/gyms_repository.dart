import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/gym.dart';

class GymsRepository {
  GymsRepository(this._api);
  final ApiClient _api;

  /// Gần mình nhất trước.
  Future<List<Gym>> search({String? query, String? discipline}) async {
    final data = await _api.get('/gyms', query: {
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      'discipline': ?discipline,
      'limit': 50,
    }) as List;
    return data.map((e) => Gym.fromJson(e as Map<String, dynamic>)).toList();
  }
}

final gymsRepositoryProvider = Provider<GymsRepository>(
  (ref) => GymsRepository(ref.watch(apiClientProvider)),
);
