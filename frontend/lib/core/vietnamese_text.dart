import 'package:flutter/services.dart';

/// Tiện ích xử lý văn bản tiếng Việt an toàn cho IME (Telex / VNI).
/// KHÔNG can thiệp vào quá trình đang gõ (composing region);
/// chỉ chuẩn hóa khoảng trắng sau khi người dùng hoàn tất nhập hoặc trước khi lưu.
class VietnameseText {
  const VietnameseText._();

  /// Chuẩn hóa chuỗi sau khi nhập xong (cắt khoảng trắng đầu/cuối), giữ nguyên 100% dấu tiếng Việt.
  static String finalize(String input) => input.trim();

  /// Kiểm tra trạng thái bộ gõ có đang ghép dấu (IME composing) hay không.
  static bool isComposing(TextEditingValue value) =>
      value.composing.isValid && !value.composing.isCollapsed;
}
