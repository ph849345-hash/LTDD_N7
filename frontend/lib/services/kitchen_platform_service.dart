import 'dart:typed_data';
import 'kitchen_platform_service_stub.dart'
    if (dart.library.io) 'kitchen_platform_service_io.dart'
    if (dart.library.js_interop) 'kitchen_platform_service_web.dart';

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
}

final KitchenPlatformService _platformKitchenService = createPlatformKitchenService();
KitchenPlatformService? _debugKitchenOverride;

KitchenPlatformService get smartCookKitchenPlatform =>
    _debugKitchenOverride ?? _platformKitchenService;

void setDebugKitchenPlatformOverride(KitchenPlatformService? service) {
  _debugKitchenOverride = service;
}
