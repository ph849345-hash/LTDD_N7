import 'dart:io';
import 'package:flutter/material.dart';

/// Triển khai đọc ảnh trực tiếp từ hệ thống tệp cho Android / Desktop / VM test.
Widget? buildPlatformLocalFileImage({
  required String path,
  double? width,
  double? height,
  required BoxFit fit,
  required ImageErrorWidgetBuilder errorBuilder,
}) {
  return Image.file(
    File(path),
    width: width,
    height: height,
    fit: fit,
    errorBuilder: errorBuilder,
  );
}
