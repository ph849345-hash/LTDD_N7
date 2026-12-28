import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'voice_service.dart';

class _WebVoiceService implements VoiceService {
  final StreamController<VoiceHandsFreeEvent> _handsFreeController =
      StreamController<VoiceHandsFreeEvent>.broadcast();

  bool _handsFreeActive = false;
  bool _speaking = false;
  JSObject? _continuousRec;
  Timer? _restartTimer;

  JSFunction? _recognitionCtor() {
    final primary = globalContext['SpeechRecognition'];
    if (primary.isA<JSFunction>()) return primary as JSFunction;
    final webkit = globalContext['webkitSpeechRecognition'];
    if (webkit.isA<JSFunction>()) return webkit as JSFunction;
    return null;
  }

  @override
  bool get isSttSupported => _recognitionCtor() != null;

  @override
  bool get isTtsSupported =>
      globalContext.has('speechSynthesis') &&
      globalContext['SpeechSynthesisUtterance'].isA<JSFunction>();

  @override
  bool get isHandsFreeSupported => isSttSupported;

  @override
  bool get isHandsFreeActive => _handsFreeActive;

  @override
  Stream<VoiceHandsFreeEvent> get handsFreeStream => _handsFreeController.stream;

  @override
  Future<void> refreshCapabilities() async {}

  @override
  Future<Map<String, dynamic>> getDiagnostics() async {
    return {
      'stt': isSttSupported,
      'tts': isTtsSupported,
      'micGranted': isSttSupported,
      'viTtsReady': isTtsSupported,
      'guide': isSttSupported
          ? 'Trình duyệt hỗ trợ Web Speech tiếng Việt (hãy cấp quyền Micro khi trình duyệt hỏi).'
          : 'Trình duyệt này chưa hỗ trợ Web Speech API. Hãy thử Chrome/Edge hoặc nhập trực tiếp.',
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
    final ctor = _recognitionCtor();
    if (ctor == null) {
      return const VoiceListenOutcome(
        errorCode: 'WEB_STT_UNSUPPORTED',
        errorMessage: 'Trình duyệt chưa hỗ trợ nhận diện giọng nói. Hãy dùng Chrome/Edge và bật quyền Micro.',
      );
    }

    final completer = Completer<VoiceListenOutcome>();
    try {
      final rec = ctor.callAsConstructor<JSObject>();
      rec.setProperty('lang'.toJS, 'vi-VN'.toJS);
      rec.setProperty('interimResults'.toJS, false.toJS);
      rec.setProperty('maxAlternatives'.toJS, 1.toJS);

      void finish(VoiceListenOutcome value) {
        if (!completer.isCompleted) {
          completer.complete(value);
        }
      }

      rec.setProperty(
        'onresult'.toJS,
        ((JSObject event) {
          try {
            final results = event['results'] as JSObject?;
            final firstList = results?.getProperty<JSObject?>(0.toJS);
            final alt = firstList?.getProperty<JSObject?>(0.toJS);
            final transcript = (alt?['transcript'] as JSString?)?.toDart.trim();
            finish((transcript == null || transcript.isEmpty)
                ? const VoiceListenOutcome(errorCode: 'EMPTY_SPEECH', errorMessage: 'Chưa nghe rõ lời nói.')
                : VoiceListenOutcome(text: transcript));
          } catch (_) {
            finish(const VoiceListenOutcome(errorCode: 'STT_PARSE', errorMessage: 'Không đọc được dữ liệu micro.'));
          }
        }).toJS,
      );
      rec.setProperty(
        'onerror'.toJS,
        ((JSAny _) => finish(const VoiceListenOutcome(
              errorCode: 'WEB_STT_ERROR',
              errorMessage: 'Chưa cấp quyền Micro trên trình duyệt hoặc kết nối giọng nói bị gián đoạn.',
            ))).toJS,
      );
      rec.setProperty(
        'onend'.toJS,
        (() => finish(const VoiceListenOutcome(
              errorCode: 'EMPTY_SPEECH',
              errorMessage: 'Chưa ghi nhận lời nói, vui lòng chạm Micro và thử lại.',
            ))).toJS,
      );
      rec.callMethod<JSAny?>('start'.toJS);

      return await completer.future.timeout(timeout, onTimeout: () {
        try {
          rec.callMethod<JSAny?>('stop'.toJS);
        } catch (_) {}
        return const VoiceListenOutcome(
          errorCode: 'TIMEOUT',
          errorMessage: 'Hết thời gian lắng nghe, bạn hãy chạm Micro để nói lại nhé.',
        );
      });
    } catch (_) {
      return const VoiceListenOutcome(
        errorCode: 'WEB_STT_FAILED',
        errorMessage: 'Không thể mở Micro trên trình duyệt.',
      );
    }
  }

  @override
  Future<bool> startHandsFree() async {
    final ctor = _recognitionCtor();
    if (ctor == null) {
      _handsFreeActive = false;
      _handsFreeController.add(const VoiceHandsFreeEvent.state(
        active: false,
        status: 'Trình duyệt chưa hỗ trợ Web Speech cho chế độ rảnh tay.',
      ));
      return false;
    }
    _handsFreeActive = true;
    _handsFreeController.add(const VoiceHandsFreeEvent.state(
      active: true,
      status: 'Sẵn sàng nghe lệnh tiếng Việt...',
    ));
    if (!_speaking) {
      _startWebLoop();
    }
    return true;
  }

  void _startWebLoop() {
    if (!_handsFreeActive || _speaking) return;
    final ctor = _recognitionCtor();
    if (ctor == null) return;
    _restartTimer?.cancel();
    try {
      final rec = ctor.callAsConstructor<JSObject>();
      _continuousRec = rec;
      rec.setProperty('lang'.toJS, 'vi-VN'.toJS);
      rec.setProperty('continuous'.toJS, false.toJS);
      rec.setProperty('interimResults'.toJS, false.toJS);
      rec.setProperty('maxAlternatives'.toJS, 1.toJS);

      rec.setProperty(
        'onresult'.toJS,
        ((JSObject event) {
          try {
            final results = event['results'] as JSObject?;
            final firstList = results?.getProperty<JSObject?>(0.toJS);
            final alt = firstList?.getProperty<JSObject?>(0.toJS);
            final transcript = (alt?['transcript'] as JSString?)?.toDart.trim();
            if (transcript != null && transcript.isNotEmpty) {
              _handsFreeController.add(VoiceHandsFreeEvent.transcript(transcript));
            }
          } catch (_) {}
        }).toJS,
      );
      rec.setProperty(
        'onerror'.toJS,
        ((JSObject event) {
          final err = (event['error'] as JSString?)?.toDart ?? '';
          if (err == 'not-allowed' || err == 'service-not-allowed') {
            _handsFreeActive = false;
            _continuousRec = null;
            _handsFreeController.add(const VoiceHandsFreeEvent.state(
              active: false,
              status: 'Chưa cấp quyền Micro trên trình duyệt.',
            ));
            return;
          }
          _scheduleLoopRestart(delayMs: 550);
        }).toJS,
      );
      rec.setProperty(
        'onend'.toJS,
        (() {
          if (identical(_continuousRec, rec)) {
            _continuousRec = null;
          }
          _scheduleLoopRestart(delayMs: 320);
        }).toJS,
      );
      rec.callMethod<JSAny?>('start'.toJS);
    } catch (_) {
      _scheduleLoopRestart(delayMs: 700);
    }
  }

  void _scheduleLoopRestart({int delayMs = 350}) {
    if (!_handsFreeActive || _speaking) return;
    _restartTimer?.cancel();
    _restartTimer = Timer(Duration(milliseconds: delayMs), _startWebLoop);
  }

  @override
  Future<void> stopHandsFree() async {
    _handsFreeActive = false;
    _restartTimer?.cancel();
    _restartTimer = null;
    try {
      _continuousRec?.callMethod<JSAny?>('stop'.toJS);
    } catch (_) {}
    _continuousRec = null;
    _handsFreeController.add(const VoiceHandsFreeEvent.state(
      active: false,
      status: 'Đã tắt chế độ rảnh tay',
    ));
  }

  @override
  Future<bool> speak(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || !isTtsSupported) return false;
    try {
      _speaking = true;
      _restartTimer?.cancel();
      try {
        _continuousRec?.callMethod<JSAny?>('stop'.toJS);
      } catch (_) {}
      _continuousRec = null;

      final synth = globalContext['speechSynthesis'] as JSObject;
      synth.callMethod<JSAny?>('cancel'.toJS);
      final ctor = globalContext['SpeechSynthesisUtterance'] as JSFunction;
      final utt = ctor.callAsConstructor<JSObject>(clean.toJS);
      utt.setProperty('lang'.toJS, 'vi-VN'.toJS);

      void onDoneSpeaking() {
        _speaking = false;
        _scheduleLoopRestart(delayMs: 350);
      }

      utt.setProperty('onend'.toJS, onDoneSpeaking.toJS);
      utt.setProperty('onerror'.toJS, onDoneSpeaking.toJS);
      synth.callMethod<JSAny?>('speak'.toJS, utt);
      return true;
    } catch (_) {
      _speaking = false;
      _scheduleLoopRestart(delayMs: 400);
      return false;
    }
  }

  @override
  Future<void> stopSpeaking() async {
    _speaking = false;
    if (!isTtsSupported) {
      _scheduleLoopRestart(delayMs: 350);
      return;
    }
    try {
      final synth = globalContext['speechSynthesis'] as JSObject;
      synth.callMethod<JSAny?>('cancel'.toJS);
    } catch (_) {}
    _scheduleLoopRestart(delayMs: 350);
  }
}

VoiceService createPlatformVoiceService() => _WebVoiceService();
