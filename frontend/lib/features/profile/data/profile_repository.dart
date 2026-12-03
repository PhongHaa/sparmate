import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/my_profile.dart';

class ProfileRepository {
  ProfileRepository(this._api);
  final ApiClient _api;

  Future<MyProfile> me() async => MyProfile.fromJson(await _api.get('/me'));

  /// Chỉ gửi những field cần đổi (PATCH).
  Future<MyProfile> update(Map<String, dynamic> patch) async =>
      MyProfile.fromJson(await _api.patch('/me', patch));

  Future<MyProfile> updateLocation(double lat, double lng) async =>
      MyProfile.fromJson(await _api.put('/me/location', {'lat': lat, 'lng': lng}));

  /// Thêm ảnh vào cuối album, trả về hồ sơ mới.
  Future<MyProfile> uploadPhoto(List<int> bytes, String filename) async =>
      MyProfile.fromJson(await _api.upload('/me/photos', bytes: bytes, filename: filename));

  /// Sắp xếp lại / bỏ ảnh (ảnh bị bỏ sẽ bị xoá trên server).
  Future<MyProfile> setPhotos(List<String> photos) => update({'photos': photos});

  Future<VerificationState> verification() async =>
      VerificationState.fromJson(await _api.get('/me/verification') as Map<String, dynamic>);

  Future<VerificationRequest> submitVerification(String pose, List<int> bytes, String filename) async =>
      VerificationRequest.fromJson(await _api.upload(
        '/me/verification',
        bytes: bytes,
        filename: filename,
        fields: {'pose': pose},
      ) as Map<String, dynamic>);
}

class VerificationRequest {
  const VerificationRequest({required this.status, required this.pose, required this.createdAt, this.note});

  /// pending | approved | rejected
  final String status;
  final String pose;
  final String? note;
  final DateTime createdAt;

  factory VerificationRequest.fromJson(Map<String, dynamic> j) => VerificationRequest(
        status: j['status'] as String,
        pose: j['pose'] as String,
        note: j['note'] as String?,
        createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
      );
}

class VerificationState {
  const VerificationState({required this.pose, this.latest});

  /// Tư thế cần làm cho lần gửi tiếp theo
  final String pose;
  final VerificationRequest? latest;

  factory VerificationState.fromJson(Map<String, dynamic> j) => VerificationState(
        pose: j['pose'] as String,
        latest: j['latest'] == null ? null : VerificationRequest.fromJson(j['latest'] as Map<String, dynamic>),
      );
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(apiClientProvider)),
);
