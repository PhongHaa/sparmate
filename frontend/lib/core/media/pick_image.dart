import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';

/// Ảnh đã chọn, sẵn sàng tải lên.
typedef PickedImage = ({List<int> bytes, String filename});

final _picker = ImagePicker();

bool get canUseCamera => _picker.supportsImageSource(ImageSource.camera);

/// Chọn/chụp ảnh. Nén về JPEG ≤ 1440px để tải lên nhanh (server nhận tối đa 8MB).
Future<PickedImage?> pickImage({required bool camera, bool front = false}) async {
  final file = await _picker.pickImage(
    source: camera ? ImageSource.camera : ImageSource.gallery,
    preferredCameraDevice: front ? CameraDevice.front : CameraDevice.rear,
    maxWidth: 1440,
    maxHeight: 1440,
    imageQuality: 85,
  );
  if (file == null) return null;
  return (bytes: await file.readAsBytes(), filename: file.name);
}

/// Hỏi nguồn ảnh (máy ảnh / thư viện). Không có máy ảnh thì mở thư viện luôn.
Future<PickedImage?> pickImageWithSource(BuildContext context, {bool front = false}) async {
  if (!canUseCamera) return pickImage(camera: false);
  final camera = await showCupertinoModalPopup<bool>(
    context: context,
    builder: (ctx) => CupertinoActionSheet(
      actions: [
        CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx, true), child: const Text('Chụp ảnh')),
        CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx, false), child: const Text('Chọn từ thư viện')),
      ],
      cancelButton: CupertinoActionSheetAction(
        isDefaultAction: true,
        onPressed: () => Navigator.pop(ctx),
        child: const Text('Huỷ'),
      ),
    ),
  );
  if (camera == null) return null;
  return pickImage(camera: camera, front: front);
}
