import 'voice_service.dart';

class _StubVoiceService implements VoiceService {
  @override
  bool get isSttSupported => false;

  @override
  bool get isTtsSupported => false;

  @override
  Future<void> refreshCapabilities() async {}

  @override
  Future<String?> listenVietnamese({
    String prompt = 'Nói yêu cầu của bạn với SmartCook AI...',
    Duration timeout = const Duration(seconds: 8),
  }) async =>
      null;

  @override
  Future<bool> speak(String text) async => false;

  @override
  Future<void> stopSpeaking() async {}
}

VoiceService createPlatformVoiceService() => _StubVoiceService();
