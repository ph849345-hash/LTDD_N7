import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';

import '../widgets/web_camera_capture.dart';

/// Chọn/chụp ảnh thống nhất cho toàn bộ SmartCook.
///
/// * `ImageSource.camera` trên Web: mở camera thật của trình duyệt (khung xem trước + nút Chụp),
///   vì `image_picker` trên trình duyệt máy tính chỉ mở hộp thoại chọn tệp.
/// * Android/iOS: dùng camera hệ điều hành như cũ.
/// * `ImageSource.gallery`: luôn mở thư viện ảnh/tệp.
Future<XFile?> pickSmartCookImage(
  BuildContext context,
  ImagePicker picker, {
  required ImageSource source,
  int? imageQuality,
  double? maxWidth,
  double? maxHeight,
  bool requestFullMetadata = true,
}) {
  if (source == ImageSource.camera && kIsWeb && webCameraCaptureSupported) {
    return captureWithWebCamera(context);
  }
  return picker.pickImage(
    source: source,
    imageQuality: imageQuality,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
    requestFullMetadata: requestFullMetadata,
  );
}
