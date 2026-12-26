import 'voice_service_stub.dart'
    if (dart.library.io) 'voice_service_io.dart'
    if (dart.library.js_interop) 'voice_service_web.dart';

/// Giao diện dịch vụ giọng nói (STT + TTS) đa nền tảng không phụ thuộc API key ngoài.
abstract class VoiceService {
  bool get isSttSupported;
  bool get isTtsSupported;

  Future<void> refreshCapabilities();
  Future<String?> listenVietnamese({
    String prompt = 'Nói yêu cầu của bạn với SmartCook AI...',
    Duration timeout = const Duration(seconds: 8),
  });
  Future<bool> speak(String text);
  Future<void> stopSpeaking();
}

final VoiceService _platformVoiceService = createPlatformVoiceService();
VoiceService? _debugVoiceOverride;

VoiceService get smartCookVoiceService => _debugVoiceOverride ?? _platformVoiceService;

void setDebugVoiceServiceOverride(VoiceService? service) {
  _debugVoiceOverride = service;
}
