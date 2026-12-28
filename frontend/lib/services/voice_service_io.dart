import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import 'voice_service.dart';

class _IoVoiceService implements VoiceService {
  static const MethodChannel _channel = MethodChannel('vn.smartcook/voice');

  _IoVoiceService() {
    if (Platform.isAndroid) {
      _channel.setMethodCallHandler(_handleNativeCall);
    }
  }

  final StreamController<VoiceHandsFreeEvent> _handsFreeController =
      StreamController<VoiceHandsFreeEvent>.broadcast();

  bool _stt = Platform.isAndroid;
  bool _tts = Platform.isAndroid;
  bool _handsFreeActive = false;

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    final raw = call.arguments;
    final args = raw is Map ? raw : null;
    switch (call.method) {
      case 'onHandsFreeResult':
        final text = args?['text']?.toString().trim();
        if (text != null && text.isNotEmpty) {
          _handsFreeController.add(VoiceHandsFreeEvent.transcript(text));
        }
        break;
      case 'onHandsFreeState':
        final active = args?['active'] == true;
        final status = args?['status']?.toString();
        _handsFreeActive = active;
        _handsFreeController.add(VoiceHandsFreeEvent.state(active: active, status: status));
        break;
    }
    return null;
  }

  @override
  bool get isSttSupported => _stt;

  @override
  bool get isTtsSupported => _tts;

  @override
  bool get isHandsFreeSupported => Platform.isAndroid && _stt;

  @override
  bool get isHandsFreeActive => _handsFreeActive;

  @override
  Stream<VoiceHandsFreeEvent> get handsFreeStream => _handsFreeController.stream;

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
  Future<Map<String, dynamic>> getDiagnostics() async {
    if (!Platform.isAndroid) {
      return {
        'stt': false,
        'tts': false,
        'micGranted': false,
        'viTtsReady': false,
        'guide': 'Nhận diện giọng nói & TTS trực tiếp hiện hỗ trợ trên thiết bị Android hoặc trình duyệt Chrome.',
      };
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('getDiagnostics');
      if (raw != null) return raw;
    } catch (_) {}
    return {
      'stt': _stt,
      'tts': _tts,
      'micGranted': true,
      'viTtsReady': _tts,
      'guide': 'Hãy kiểm tra quyền Micro trong Cài đặt nếu thiết bị không phản hồi.',
    };
  }

  @override
  Future<String?> listenVietnamese({
    String prompt = 'Nói yêu cầu của bạn với SmartCook AI...',
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final out = await listenVietnameseWithFeedback(prompt: prompt, timeout: timeout);
    return out.text;
  }

  @override
  Future<VoiceListenOutcome> listenVietnameseWithFeedback({
    String prompt = 'Nói yêu cầu của bạn với SmartCook AI...',
    Duration timeout = const Duration(seconds: 8),
  }) async {
    if (!Platform.isAndroid) {
      return const VoiceListenOutcome(
        errorCode: 'UNSUPPORTED_PLATFORM',
        errorMessage: 'Thiết bị hiện tại chưa hỗ trợ micro trực tiếp. Vui lòng thử trên điện thoại Android hoặc Chrome.',
      );
    }
    try {
      final res = await _channel.invokeMethod<String>('listenOnce', {'prompt': prompt});
      final trimmed = res?.trim();
      if (trimmed == null || trimmed.isEmpty) {
        return const VoiceListenOutcome(
          errorCode: 'EMPTY_SPEECH',
          errorMessage: 'Chưa nghe rõ câu lệnh. Bạn hãy nói chậm và rõ hơn một chút nhé.',
        );
      }
      return VoiceListenOutcome(text: trimmed);
    } on PlatformException catch (e) {
      final code = e.code;
      final msg = switch (code) {
        'MIC_PERMISSION_DENIED' =>
          'Bạn chưa cấp quyền Micro cho SmartCook. Mở Cài đặt > Ứng dụng > SmartCook > Quyền để bật Micro.',
        'STT_UNAVAILABLE' =>
          'Thiết bị chưa cài đặt hoặc chưa bật dịch vụ nhận diện giọng nói Google tiếng Việt.',
        'BUSY' => 'Micro đang lắng nghe, vui lòng đợi xong lượt hiện tại.',
        _ => e.message ?? 'Không thể kích hoạt nhận diện giọng nói lúc này.',
      };
      return VoiceListenOutcome(errorCode: code, errorMessage: msg);
    } catch (_) {
      return const VoiceListenOutcome(
        errorCode: 'STT_FAILED',
        errorMessage: 'Không thể khởi động Micro. Kiểm tra quyền Micro hoặc gói giọng nói tiếng Việt trên máy.',
      );
    }
  }

  @override
  Future<bool> startHandsFree() async {
    if (!Platform.isAndroid) {
      _handsFreeActive = false;
      _handsFreeController.add(const VoiceHandsFreeEvent.state(
        active: false,
        status: 'Chế độ rảnh tay liên tục hỗ trợ Android & Chrome.',
      ));
      return false;
    }
    try {
      final ok = await _channel.invokeMethod<bool>('startHandsFree');
      _handsFreeActive = ok == true;
      if (_handsFreeActive) {
        _handsFreeController.add(const VoiceHandsFreeEvent.state(
          active: true,
          status: 'Đang lắng nghe lệnh tiếng Việt...',
        ));
      }
      return _handsFreeActive;
    } on PlatformException catch (e) {
      _handsFreeActive = false;
      _handsFreeController.add(VoiceHandsFreeEvent.state(
        active: false,
        status: e.message ?? 'Không thể bật chế độ rảnh tay.',
      ));
      return false;
    } catch (_) {
      _handsFreeActive = false;
      return false;
    }
  }

  @override
  Future<void> stopHandsFree() async {
    _handsFreeActive = false;
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod('stopHandsFree');
      } catch (_) {}
    }
    _handsFreeController.add(const VoiceHandsFreeEvent.state(
      active: false,
      status: 'Đã tắt chế độ rảnh tay',
    ));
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
