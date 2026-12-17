import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';

/// Nền tảng Android/iOS/Desktop dùng camera hệ điều hành thông qua `image_picker`,
/// nên không cần khung chụp ảnh riêng.
bool get webCameraCaptureSupported => false;

Future<XFile?> captureWithWebCamera(BuildContext context) async => null;
