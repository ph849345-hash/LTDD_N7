import 'dart:io' show Platform;
import 'package:flutter/services.dart';
import 'kitchen_platform_service.dart';

class _IoKitchenPlatformService implements KitchenPlatformService {
  static const MethodChannel _channel = MethodChannel('vn.smartcook/kitchen');

  @override
  Future<void> setKeepScreenOn(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('setKeepScreenOn', {'enabled': enabled});
    } catch (_) {}
  }

  @override
  Future<void> triggerTimerDoneAlert({
    required String title,
    required String body,
  }) async {
    try {
      await HapticFeedback.heavyImpact();
      await SystemSound.play(SystemSoundType.alert);
    } catch (_) {}
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('showTimerDoneAlert', {
        'title': title,
        'body': body,
      });
    } catch (_) {}
  }

  @override
  Future<bool> showLocalReminder({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('showLocalNotification', {
        'id': id,
        'title': title,
        'body': body,
        'isTimer': false,
      });
      return res == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> ensureNotificationPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('ensureNotificationPermission');
      return res == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> scheduleBackgroundSync({int intervalMinutes = 360}) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('scheduleBackgroundSync', {
        'intervalMinutes': intervalMinutes,
      });
      return res == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> scheduleReminderAfter({
    required int id,
    required int delaySeconds,
    required String title,
    required String body,
  }) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('scheduleReminderAfter', {
        'id': id,
        'delaySeconds': delaySeconds,
        'title': title,
        'body': body,
      });
      return res == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> shareText({required String subject, required String text}) async {
    if (!Platform.isAndroid) {
      await Clipboard.setData(ClipboardData(text: text));
      return false;
    }
    try {
      final res = await _channel.invokeMethod<bool>('shareText', {
        'subject': subject,
        'text': text,
      });
      return res == true;
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      return false;
    }
  }

  @override
  Future<bool> shareImage({
    required Uint8List bytes,
    required String fileName,
    String caption = '',
  }) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('shareImage', {
        'bytes': bytes,
        'fileName': fileName,
        'caption': caption,
      });
      return res == true;
    } catch (_) {
      return false;
    }
  }
  @override
  Future<String?> scanLiveBarcode() async {
    if (!Platform.isAndroid) return null;
    try {
      final res = await _channel.invokeMethod<String>('scanLiveBarcode');
      final trimmed = res?.trim();
      return (trimmed != null && trimmed.isNotEmpty) ? trimmed : null;
    } on PlatformException catch (e) {
      if (e.code == 'CAMERA_PERMISSION_DENIED') {
        rethrow;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<LiveBarcodeCapture?> scanLiveBarcodeCapture() async {
    if (!Platform.isAndroid) return null;
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('scanLiveBarcodeCapture');
      final code = res?['barcode']?.toString().trim();
      if (code == null || code.isEmpty) return null;
      final imgPath = res?['imagePath']?.toString().trim();
      return LiveBarcodeCapture(
        barcode: code,
        imagePath: (imgPath != null && imgPath.isNotEmpty) ? imgPath : null,
      );
    } on PlatformException catch (e) {
      if (e.code == 'CAMERA_PERMISSION_DENIED') {
        rethrow;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> captureCameraPhoto({int maxWidth = 1920, int imageQuality = 90}) async {
    if (!Platform.isAndroid) return null;
    try {
      final res = await _channel.invokeMethod<String>('captureCameraPhoto', {
        'maxWidth': maxWidth,
        'imageQuality': imageQuality,
      });
      final trimmed = res?.trim();
      return (trimmed != null && trimmed.isNotEmpty) ? trimmed : null;
    } on PlatformException catch (e) {
      if (e.code == 'CAMERA_PERMISSION_DENIED' || e.code == 'CAMERA_UNAVAILABLE') {
        rethrow;
      }
      return null;
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> updateHomeWidget({
    required String mealHeadline,
    required String mealSubline,
    required int expiringCount,
    required String expiringPreview,
    required int shoppingPendingCount,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('updateHomeWidget', {
        'mealHeadline': mealHeadline,
        'mealSubline': mealSubline,
        'expiringCount': expiringCount,
        'expiringPreview': expiringPreview,
        'shoppingPendingCount': shoppingPendingCount,
      });
    } catch (_) {}
  }
}

KitchenPlatformService createPlatformKitchenService() => _IoKitchenPlatformService();
