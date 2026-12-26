import 'package:flutter/material.dart';

/// Các cấp độ vật liệu Apple Liquid Glass được dùng thống nhất toàn ứng dụng SmartCook:
/// - [subtle]: Thanh tìm kiếm, ô nhập liệu, chip lọc, thẻ con lồng bên trong.
/// - [standard]: Thẻ nội dung chính (Glass Card — trong trẻo, nhìn thấy sắc nền chủ đề).
/// - [floating]: Thanh điều hướng nổi, nút Thực đơn tròn, Header nổi, thanh công cụ, dock cảm xúc.
/// - [premium]: Điểm nhấn chọn lọc, xem trước trực quan, thành phần tương tác nổi bật.
/// - [modal]: Cửa sổ báo cáo BMI, Dialog, Bottom Sheet, bình luận, chỉnh sửa (nền kính đậm chống xuyên chữ).
/// - [notification]: Trung tâm thông báo, SnackBar, cảnh báo an toàn (đọc nhanh rõ nét, không lóa).
enum LiquidGlassLevel {
  subtle,
  standard,
  floating,
  premium,
  modal,
  notification,
}

/// Chế độ hiệu năng giúp tối ưu trải nghiệm trên mọi dòng máy Android / Capacitor / Web.
enum SmartCookPerformanceMode {
  normal('normal', 'Bình thường'),
  powerSaver('powerSaver', 'Tiết kiệm');

  const SmartCookPerformanceMode(this.key, this.label);
  final String key;
  final String label;

  static SmartCookPerformanceMode fromKey(String? raw) {
    return SmartCookPerformanceMode.values.firstWhere(
      (m) => m.key == raw,
      orElse: () => SmartCookPerformanceMode.normal,
    );
  }
}

/// Bộ token chuẩn hóa toàn bộ thông số quang học của bề mặt Liquid Glass theo Theme + Level.
@immutable
class LiquidGlassSpec {
  const LiquidGlassSpec({
    required this.level,
    required this.glassOpacity,
    required this.blurIntensity,
    required this.borderOpacity,
    required this.highlightIntensity,
    required this.reflectionIntensity,
    required this.shadowDepth,
    required this.baseTint,
    required this.refractionTint,
    required this.borderTint,
    required this.highlightColor,
    required this.innerGlowColor,
    required this.isDark,
    double? nestedGlassOpacity,
  }) : nestedGlassOpacity = nestedGlassOpacity ?? glassOpacity;

  final LiquidGlassLevel level;
  final double glassOpacity;
  final double nestedGlassOpacity;
  final double blurIntensity;
  final double borderOpacity;
  final double highlightIntensity;
  final double reflectionIntensity;
  final double shadowDepth;
  final Color baseTint;
  final Color refractionTint;
  final Color borderTint;
  final Color highlightColor;
  final Color innerGlowColor;
  final bool isDark;
}

/// Cấu hình Liquid Glass toàn cục do người dùng điều khiển từ Cài đặt -> Giao diện.
@immutable
class SmartCookGlassData {
  const SmartCookGlassData({
    required this.enabled,
    this.performanceMode = SmartCookPerformanceMode.normal,
  });

  final bool enabled;
  final SmartCookPerformanceMode performanceMode;

  bool get isPowerSaver => performanceMode == SmartCookPerformanceMode.powerSaver;

  /// Ở chế độ Tiết kiệm, giữ màu/viền/độ trong kính nhưng tắt BackdropFilter nặng để cuộn mượt.
  bool get useBackdropBlur => enabled && !isPowerSaver;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SmartCookGlassData &&
          enabled == other.enabled &&
          performanceMode == other.performanceMode;

  @override
  int get hashCode => Object.hash(enabled, performanceMode);
}

class SmartCookGlassScope extends InheritedWidget {
  const SmartCookGlassScope({
    super.key,
    required this.data,
    required super.child,
  });

  final SmartCookGlassData data;

  static SmartCookGlassData of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<SmartCookGlassScope>();
    return scope?.data ?? const SmartCookGlassData(enabled: true);
  }

  @override
  bool updateShouldNotify(SmartCookGlassScope oldWidget) =>
      data != oldWidget.data;
}

/// Theo dõi độ sâu lồng nhau của bề mặt kính để tự động chặn BackdropFilter kép
/// (glass-on-glass) và điều chỉnh độ trong suốt chuẩn tránh trắng đục hoặc sương mù.
class LiquidGlassSurfaceDepth extends InheritedWidget {
  const LiquidGlassSurfaceDepth({
    super.key,
    required this.depth,
    required super.child,
  });

  final int depth;

  static int of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<LiquidGlassSurfaceDepth>();
    return scope?.depth ?? 0;
  }

  @override
  bool updateShouldNotify(LiquidGlassSurfaceDepth oldWidget) =>
      depth != oldWidget.depth;
}

extension SmartCookGlassExtension on BuildContext {
  SmartCookGlassData get scGlass => SmartCookGlassScope.of(this);
  int get scGlassDepth => LiquidGlassSurfaceDepth.of(this);
}
