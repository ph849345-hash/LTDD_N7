import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'voice_service.dart';

class _WebVoiceService implements VoiceService {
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
  Future<void> refreshCapabilities() async {}

  @override
  Future<String?> listenVietnamese({
    String prompt = 'Nói yêu cầu của bạn với SmartCook AI...',
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final ctor = _recognitionCtor();
    if (ctor == null) return null;

    final completer = Completer<String?>();
    try {
      final rec = ctor.callAsConstructor<JSObject>();
      rec.setProperty('lang'.toJS, 'vi-VN'.toJS);
      rec.setProperty('interimResults'.toJS, false.toJS);
      rec.setProperty('maxAlternatives'.toJS, 1.toJS);

      void finish(String? value) {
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
            finish((transcript == null || transcript.isEmpty) ? null : transcript);
          } catch (_) {
            finish(null);
          }
        }).toJS,
      );
      rec.setProperty(
        'onerror'.toJS,
        ((JSAny _) => finish(null)).toJS,
      );
      rec.setProperty(
        'onend'.toJS,
        (() => finish(null)).toJS,
      );
      rec.callMethod<JSAny?>('start'.toJS);

      return await completer.future.timeout(timeout, onTimeout: () {
        try {
          rec.callMethod<JSAny?>('stop'.toJS);
        } catch (_) {}
        return null;
      });
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> speak(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || !isTtsSupported) return false;
    try {
      final synth = globalContext['speechSynthesis'] as JSObject;
      synth.callMethod<JSAny?>('cancel'.toJS);
      final ctor = globalContext['SpeechSynthesisUtterance'] as JSFunction;
      final utt = ctor.callAsConstructor<JSObject>(clean.toJS);
      utt.setProperty('lang'.toJS, 'vi-VN'.toJS);
      synth.callMethod<JSAny?>('speak'.toJS, utt);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> stopSpeaking() async {
    if (!isTtsSupported) return;
    try {
      final synth = globalContext['speechSynthesis'] as JSObject;
      synth.callMethod<JSAny?>('cancel'.toJS);
    } catch (_) {}
  }
}

VoiceService createPlatformVoiceService() => _WebVoiceService();
