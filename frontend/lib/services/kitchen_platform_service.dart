import 'dart:typed_data';
import 'kitchen_platform_service_stub.dart'
    if (dart.library.io) 'kitchen_platform_service_io.dart'
    if (dart.library.js_interop) 'kitchen_platform_service_web.dart';

class LiveBarcodeCapture {
  const LiveBarcodeCapture({
    required this.barcode,
    this.imagePath,
    this.imageBytes,
  });
  final String barcode;
  final String? imagePath;
  final Uint8List? imageBytes;
}

/// Dịch vụ tích hợp nền tảng cho chế độ Bếp thông minh:
/// - Giữ sáng màn hình khi đang nấu
/// - Rung + chuông + thông báo hệ thống khi hết giờ đếm ngược
/// - Thông báo cục bộ + lịch chạy nền định kỳ Android (JobScheduler / AlarmManager)
/// - Chia sẻ văn bản & hình ảnh PNG qua Share Sheet / Download
abstract class KitchenPlatformService {
  Future<void> setKeepScreenOn(bool enabled);
  Future<void> triggerTimerDoneAlert({
    required String title,
    required String body,
  });
  Future<bool> showLocalReminder({
    required int id,
    required String title,
    required String body,
  });
  Future<bool> ensureNotificationPermission();
  Future<bool> scheduleBackgroundSync({int intervalMinutes = 360});
  Future<bool> scheduleReminderAfter({
    required int id,
    required int delaySeconds,
    required String title,
    required String body,
  });
  Future<bool> shareText({required String subject, required String text});
  Future<bool> shareImage({
    required Uint8List bytes,
    required String fileName,
    String caption = '',
  });
  Future<String?> scanLiveBarcode();
  Future<LiveBarcodeCapture?> scanLiveBarcodeCapture() async {
    final code = await scanLiveBarcode();
    if (code == null || code.trim().isEmpty) return null;
    return LiveBarcodeCapture(barcode: code.trim());
  }
  Future<String?> captureCameraPhoto({int maxWidth = 1920, int imageQuality = 90}) async => null;
  Future<void> updateHomeWidget({
    required String mealHeadline,
    required String mealSubline,
    required int expiringCount,
    required String expiringPreview,
    required int shoppingPendingCount,
  });
}

final KitchenPlatformService _platformKitchenService = createPlatformKitchenService();
KitchenPlatformService? _debugKitchenOverride;

KitchenPlatformService get smartCookKitchenPlatform =>
    _debugKitchenOverride ?? _platformKitchenService;

void setDebugKitchenPlatformOverride(KitchenPlatformService? service) {
  _debugKitchenOverride = service;
}
