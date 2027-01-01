import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';

import '../widgets/web_camera_capture.dart';
import 'kitchen_platform_service.dart';

/// Chọn/chụp ảnh thống nhất cho toàn bộ SmartCook:
/// - Camera trên Web: mở camera thật của trình duyệt.
/// - Camera trên Android: ưu tiên mở CameraX nội bộ (`SmartCookCameraActivity`)
///   chạy ngay trong tiến trình ứng dụng để KHÔNG bị hệ điều hành kill MainActivity
///   hay văng về màn hình giới thiệu; hỗ trợ bật đèn flash soi tủ lạnh & tự giảm tải RAM.
/// - Camera trên iOS hoặc fallback: dùng `image_picker`.
/// - Thư viện ảnh (`ImageSource.gallery`): mở trình chọn ảnh kèm khôi phục `retrieveLostData`.
Future<XFile?> pickSmartCookImage(
  BuildContext context,
  ImagePicker picker, {
  required ImageSource source,
  int? imageQuality,
  double? maxWidth,
  double? maxHeight,
  bool requestFullMetadata = true,
}) async {
  if (source == ImageSource.camera) {
    if (kIsWeb && webCameraCaptureSupported) {
      return captureWithWebCamera(context);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final targetMax = (maxWidth ?? maxHeight ?? 1920).round().clamp(720, 2560);
        final quality = (imageQuality ?? 90).clamp(70, 96);
        final capturedPath = await smartCookKitchenPlatform.captureCameraPhoto(
          maxWidth: targetMax,
          imageQuality: quality,
        );
        if (capturedPath != null && capturedPath.trim().isNotEmpty) {
          return XFile(capturedPath.trim(), mimeType: 'image/jpeg');
        }
        return null;
      } on MissingPluginException {
        // Bỏ qua trong môi trường test/desktop chưa đăng ký plugin native -> rơi xuống image_picker
      } on PlatformException catch (e) {
        if (e.code == 'CAMERA_PERMISSION_DENIED') {
          rethrow;
        }
        if (e.code != 'CAMERA_UNAVAILABLE' && e.code != 'BUSY') {
          return null;
        }
      }
    }
  }
  return picker.pickImage(
    source: source,
    imageQuality: imageQuality,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
    requestFullMetadata: requestFullMetadata,
  );
}

/// Khôi phục ảnh từ `image_picker` trên Android nếu hệ điều hành từng tái tạo Activity
/// trong lúc mở thư viện ảnh hoặc camera hệ thống.
Future<XFile?> recoverLostPickedImage(ImagePicker picker) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    final lost = await picker.retrieveLostData();
    if (lost.isEmpty) return null;
    if (lost.file != null) return lost.file;
    if (lost.files != null && lost.files!.isNotEmpty) return lost.files!.first;
  } catch (_) {}
  return null;
}
