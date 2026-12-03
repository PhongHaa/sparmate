import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/premium.dart';

class PremiumRepository {
  PremiumRepository(this._api);
  final ApiClient _api;

  Future<PremiumOverview> overview() async =>
      PremiumOverview.fromJson(await _api.get('/premium') as Map<String, dynamic>);

  /// Mua gói. Hiện chỉ có `sandbox` (giả lập). Khi bật App Store / Google Play:
  /// gửi `provider` tương ứng kèm `receipt` lấy từ cửa hàng.
  Future<PremiumStatus> purchase(String planId, {String provider = 'sandbox', String? receipt}) async =>
      PremiumStatus.fromJson(
        await _api.post('/premium/purchase', {'plan': planId, 'provider': provider, 'receipt': ?receipt})
            as Map<String, dynamic>,
      );

  Future<PremiumStatus> setAutoRenew(bool enabled) async =>
      PremiumStatus.fromJson(await _api.put('/premium/auto-renew', {'enabled': enabled}) as Map<String, dynamic>);

  Future<LikesResult> likes() async => LikesResult.fromJson(await _api.get('/me/likes') as Map<String, dynamic>);
}

final premiumRepositoryProvider = Provider<PremiumRepository>((ref) => PremiumRepository(ref.watch(apiClientProvider)));
