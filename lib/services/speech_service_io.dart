import 'package:speech_to_text/speech_to_text.dart' as stt;

final stt.SpeechToText _speech = stt.SpeechToText();
bool _initialized = false;
String? _preferredLocaleId;
void Function(String error)? _activeOnError;
void Function()? _activeOnEnd;

bool isSpeechSupported() => true;

String _mapSpeechError(String rawMsg) {
  final lower = rawMsg.toLowerCase();
  if (lower.contains('permission')) {
    return 'Mikrofon veya konuşma tanıma izni verilmedi';
  }
  if (lower.contains('no_match') || lower.contains('speech_timeout')) {
    return 'Seni duyamadım, tekrar deneyebilir misin?';
  }
  if (lower.contains('network')) {
    return 'Ses tanıma için internet bağlantısı gerekiyor';
  }
  return rawMsg.trim().isNotEmpty ? rawMsg : 'Ses tanıma hatası oluştu';
}

Future<void> startSpeechRecognition({
  required void Function(String interim) onInterim,
  required void Function(String finalText) onFinal,
  required void Function(String error) onError,
  void Function()? onEnd,
}) async {
  _activeOnError = onError;
  _activeOnEnd = onEnd;

  try {
    if (!_initialized) {
      final ok = await _speech.initialize(
        onError: (err) {
          _activeOnError?.call(_mapSpeechError(err.errorMsg));
        },
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            _activeOnEnd?.call();
          }
        },
      );
      if (!ok) {
        _activeOnError?.call('Mikrofon veya konuşma tanıma izni verilmedi');
        return;
      }
      _initialized = true;
      final locales = await _speech.locales();
      String? exactTr;
      String? fallbackTr;
      for (final loc in locales) {
        final lower = loc.localeId.toLowerCase();
        if (lower == 'tr_tr' || lower == 'tr-tr') {
          exactTr = loc.localeId;
          break;
        }
        if (fallbackTr == null && lower.startsWith('tr')) {
          fallbackTr = loc.localeId;
        }
      }
      _preferredLocaleId = exactTr ?? fallbackTr ?? 'tr_TR';
    }

    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(
        localeId: _preferredLocaleId ?? 'tr_TR',
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
        cancelOnError: true,
        listenMode: stt.ListenMode.dictation,
      ),
      onResult: (result) {
        final text = result.recognizedWords.trim();
        if (result.finalResult) {
          if (text.isNotEmpty) {
            onFinal(text);
          } else {
            _activeOnEnd?.call();
          }
        } else if (text.isNotEmpty) {
          onInterim(text);
        }
      },
    );
  } catch (e) {
    _activeOnError?.call('Ses tanıma başlatılamadı: $e');
  }
}

void stopSpeechRecognition() {
  _activeOnError = null;
  _activeOnEnd = null;
  if (_speech.isListening) {
    _speech.stop();
  }
}
