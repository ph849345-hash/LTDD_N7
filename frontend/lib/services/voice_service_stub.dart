import 'dart:async';

import 'voice_service.dart';

class _StubVoiceService implements VoiceService {
  @override
  bool get isSttSupported => false;

  @override
  bool get isTtsSupported => false;

  @override
  bool get isHandsFreeSupported => false;

  @override
  bool get isHandsFreeActive => false;

  @override
  Stream<VoiceHandsFreeEvent> get handsFreeStream =>
      const Stream<VoiceHandsFreeEvent>.empty();

  @override
  Future<void> refreshCapabilities() async {}

  @override
  Future<Map<String, dynamic>> getDiagnostics() async => {
        'stt': false,
        'tts': false,
        'micGranted': false,
        'viTtsReady': false,
        'guide': 'Thiết bị hiện tại chưa hỗ trợ dịch vụ giọng nói.',
      };

  @override
  Future<String?> listenVietnamese({
    String prompt = 'Nói yêu cầu của bạn với SmartCook AI...',
    Duration timeout = const Duration(seconds: 8),
  }) async =>
      null;

  @override
  Future<VoiceListenOutcome> listenVietnameseWithFeedback({
    String prompt = 'Nói yêu cầu của bạn với SmartCook AI...',
    Duration timeout = const Duration(seconds: 8),
  }) async =>
      const VoiceListenOutcome(
        errorCode: 'UNSUPPORTED_PLATFORM',
        errorMessage: 'Môi trường hiện tại chưa hỗ trợ thu âm giọng nói trực tiếp.',
      );

  @override
  Future<bool> startHandsFree() async => false;

  @override
  Future<void> stopHandsFree() async {}

  @override
  Future<bool> speak(String text) async => false;

  @override
  Future<void> stopSpeaking() async {}
}

VoiceService createPlatformVoiceService() => _StubVoiceService();
