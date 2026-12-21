import 'dart:js_interop';
import 'dart:js_interop_unsafe';

JSObject? _activeRecognition;

JSFunction? _getRecognitionCtor() {
  final global = globalContext;
  if (global.hasProperty('SpeechRecognition'.toJS).toDart) {
    final ctor = global.getProperty('SpeechRecognition'.toJS);
    if (ctor != null && ctor.typeofEquals('function')) {
      return ctor as JSFunction;
    }
  }
  if (global.hasProperty('webkitSpeechRecognition'.toJS).toDart) {
    final ctor = global.getProperty('webkitSpeechRecognition'.toJS);
    if (ctor != null && ctor.typeofEquals('function')) {
      return ctor as JSFunction;
    }
  }
  return null;
}

bool isSpeechSupported() => _getRecognitionCtor() != null;

void startSpeechRecognition({
  required void Function(String interim) onInterim,
  required void Function(String finalText) onFinal,
  required void Function(String error) onError,
  void Function()? onEnd,
}) {
  final ctor = _getRecognitionCtor();
  if (ctor == null) {
    onError('Tarayıcınız sesli komutları desteklemiyor (Chrome/Edge önerilir).');
    return;
  }

  stopSpeechRecognition();

  try {
    final rec = ctor.callAsConstructor<JSObject>();
    rec.setProperty('lang'.toJS, 'tr-TR'.toJS);
    rec.setProperty('interimResults'.toJS, true.toJS);
    rec.setProperty('continuous'.toJS, false.toJS);
    rec.setProperty('maxAlternatives'.toJS, 1.toJS);

    String lastTranscript = '';
    bool emittedFinal = false;

    rec.setProperty(
      'onresult'.toJS,
      ((JSObject event) {
        final results = event.getProperty<JSObject>('results'.toJS);
        final length =
            (results.getProperty<JSNumber>('length'.toJS)).toDartInt;
        final buf = StringBuffer();
        bool hasFinal = false;

        for (int i = 0; i < length; i++) {
          final res = results.getProperty<JSObject>(i.toJS);
          final isFinal =
              (res.getProperty<JSBoolean>('isFinal'.toJS)).toDart;
          final alt = res.getProperty<JSObject>(0.toJS);
          final transcript =
              (alt.getProperty<JSString>('transcript'.toJS)).toDart;
          buf.write(transcript);
          if (isFinal) hasFinal = true;
        }

        final text = buf.toString().trim();
        if (text.isNotEmpty) {
          lastTranscript = text;
          onInterim(text);
          if (hasFinal && !emittedFinal) {
            emittedFinal = true;
            onFinal(text);
          }
        }
      }).toJS,
    );

    rec.setProperty(
      'onerror'.toJS,
      ((JSObject event) {
        final err =
            (event.getProperty<JSString>('error'.toJS)).toDart;
        if (err == 'aborted') return;
        if (err == 'not-allowed') {
          onError('Mikrofon izni reddedildi.');
        } else if (err == 'no-speech') {
          onError('Ses algılanamadı, tekrar deneyin.');
        } else {
          onError('Ses tanıma hatası: $err');
        }
      }).toJS,
    );

    rec.setProperty(
      'onend'.toJS,
      (() {
        if (!emittedFinal && lastTranscript.isNotEmpty) {
          emittedFinal = true;
          onFinal(lastTranscript);
        }
        onEnd?.call();
      }).toJS,
    );

    _activeRecognition = rec;
    rec.callMethod('start'.toJS);
  } catch (e) {
    onError('Mikrofon başlatılamadı: $e');
  }
}

void stopSpeechRecognition() {
  try {
    _activeRecognition?.callMethod('stop'.toJS);
  } catch (_) {}
  _activeRecognition = null;
}
