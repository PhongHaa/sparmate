import 'package:geolocator/geolocator.dart';

/// Lấy vị trí hiện tại với độ chính xác thấp (đủ để tính khoảng cách, đỡ tốn pin).
/// Ném [Exception] với thông báo tiếng Việt khi không có quyền hoặc tắt định vị.
Future<Position> currentPosition() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw Exception('Hãy bật Dịch vụ định vị');
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
    throw Exception('Cần quyền vị trí để tìm đối thủ gần bạn');
  }
  return Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.low),
  );
}
