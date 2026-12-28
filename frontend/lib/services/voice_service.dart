import 'dart:async';

import 'voice_service_stub.dart'
    if (dart.library.io) 'voice_service_io.dart'
    if (dart.library.js_interop) 'voice_service_web.dart';

class VoiceListenOutcome {
  const VoiceListenOutcome({
    this.text,
    this.errorCode,
    this.errorMessage,
  });

  final String? text;
  final String? errorCode;
  final String? errorMessage;

  bool get hasText => text != null && text!.trim().isNotEmpty;
}

enum VoiceHandsFreeEventType { transcript, state }

class VoiceHandsFreeEvent {
  const VoiceHandsFreeEvent.transcript(this.text)
      : type = VoiceHandsFreeEventType.transcript,
        active = true,
        status = null;

  const VoiceHandsFreeEvent.state({
    required this.active,
    this.status,
  })  : type = VoiceHandsFreeEventType.state,
        text = null;

  final VoiceHandsFreeEventType type;
  final String? text;
  final bool active;
  final String? status;
}

/// Giao diện dịch vụ giọng nói (STT + TTS) đa nền tảng không phụ thuộc API key ngoài.
abstract class VoiceService {
  bool get isSttSupported;
  bool get isTtsSupported;
  bool get isHandsFreeSupported;
  bool get isHandsFreeActive;
  Stream<VoiceHandsFreeEvent> get handsFreeStream;

  Future<void> refreshCapabilities();
  Future<String?> listenVietnamese({
    String prompt = 'Nói yêu cầu của bạn với SmartCook AI...',
    Duration timeout = const Duration(seconds: 8),
  });
  Future<VoiceListenOutcome> listenVietnameseWithFeedback({
    String prompt = 'Nói yêu cầu của bạn với SmartCook AI...',
    Duration timeout = const Duration(seconds: 8),
  });
  Future<bool> startHandsFree();
  Future<void> stopHandsFree();
  Future<Map<String, dynamic>> getDiagnostics();
  Future<bool> speak(String text);
  Future<void> stopSpeaking();
}

final VoiceService _platformVoiceService = createPlatformVoiceService();
VoiceService? _debugVoiceOverride;

VoiceService get smartCookVoiceService => _debugVoiceOverride ?? _platformVoiceService;

void setDebugVoiceServiceOverride(VoiceService? service) {
  _debugVoiceOverride = service;
}
