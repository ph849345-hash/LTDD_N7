import 'dart:js_interop';
import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;
import 'kitchen_platform_service.dart';

class _WebKitchenPlatformService implements KitchenPlatformService {
  @override
  Future<void> setKeepScreenOn(bool enabled) async {}

  @override
  Future<void> triggerTimerDoneAlert({
    required String title,
    required String body,
  }) async {
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  @override
  Future<bool> showLocalReminder({
    required int id,
    required String title,
    required String body,
  }) async =>
      false;

  @override
  Future<bool> ensureNotificationPermission() async => false;

  @override
  Future<bool> scheduleBackgroundSync({int intervalMinutes = 360}) async => false;

  @override
  Future<bool> scheduleReminderAfter({
    required int id,
    required int delaySeconds,
    required String title,
    required String body,
  }) async =>
      false;

  @override
  Future<bool> shareText({required String subject, required String text}) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {}
    return false;
  }

  @override
  Future<bool> shareImage({
    required Uint8List bytes,
    required String fileName,
    String caption = '',
  }) async {
    try {
      final parts = <JSAny>[bytes.toJS].toJS;
      final blob = web.Blob(parts, web.BlobPropertyBag(type: 'image/png'));
      final url = web.URL.createObjectURL(blob);
      final anchor = web.document.createElement('a') as web.HTMLAnchorElement
        ..href = url
        ..download = fileName;
      web.document.body?.append(anchor);
      anchor.click();
      anchor.remove();
      web.URL.revokeObjectURL(url);
      return true;
    } catch (_) {
      return false;
    }
  }
  @override
  Future<String?> scanLiveBarcode() async => null;

  @override
  Future<LiveBarcodeCapture?> scanLiveBarcodeCapture() async => null;

  @override
  Future<String?> captureCameraPhoto({int maxWidth = 1920, int imageQuality = 90}) async => null;

  @override
  Future<void> updateHomeWidget({
    required String mealHeadline,
    required String mealSubline,
    required int expiringCount,
    required String expiringPreview,
    required int shoppingPendingCount,
  }) async {}
}

KitchenPlatformService createPlatformKitchenService() => _WebKitchenPlatformService();
