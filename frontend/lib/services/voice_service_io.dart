import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import 'voice_service.dart';

class _IoVoiceService implements VoiceService {
  static const MethodChannel _channel = MethodChannel('vn.smartcook/voice');

  bool _stt = Platform.isAndroid;
  bool _tts = Platform.isAndroid;

  @override
  bool get isSttSupported => _stt;

  @override
  bool get isTtsSupported => _tts;

  @override
  Future<void> refreshCapabilities() async {
    if (!Platform.isAndroid) {
      _stt = false;
      _tts = false;
      return;
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('isSupported');
      if (raw != null) {
        _stt = raw['stt'] == true;
        _tts = raw['tts'] == true;
      }
    } catch (_) {
      _stt = false;
      _tts = false;
    }
  }

  @override
  Future<String?> listenVietnamese({
    String prompt = 'Nói yêu cầu của bạn với SmartCook AI...',
    Duration timeout = const Duration(seconds: 8),
  }) async {
    if (!Platform.isAndroid) return null;
    try {
      final res = await _channel.invokeMethod<String>('listenOnce', {'prompt': prompt});
      final trimmed = res?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> speak(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || !Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('speak', {'text': clean});
      return res == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> stopSpeaking() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('stopSpeaking');
    } catch (_) {}
  }
}

VoiceService createPlatformVoiceService() => _IoVoiceService();
