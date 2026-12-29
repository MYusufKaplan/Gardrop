import 'package:speech_to_text/speech_to_text.dart' as stt;

final stt.SpeechToText _speech = stt.SpeechToText();
bool _initialized = false;
String? _preferredLocaleId;

bool isSpeechSupported() => true;

Future<void> startSpeechRecognition({
  required void Function(String interim) onInterim,
  required void Function(String finalText) onFinal,
  required void Function(String error) onError,
  void Function()? onEnd,
}) async {
  try {
    if (!_initialized) {
      final ok = await _speech.initialize(
        onError: (err) {
          onError(err.errorMsg);
        },
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            onEnd?.call();
          }
        },
      );
      if (!ok) {
        onError('Mikrofon veya konuşma tanıma izni verilmedi');
        return;
      }
      _initialized = true;
      final locales = await _speech.locales();
      for (final loc in locales) {
        if (loc.localeId.toLowerCase().startsWith('tr')) {
          _preferredLocaleId = loc.localeId;
          break;
        }
      }
    }

    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(
        localeId: _preferredLocaleId,
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
        cancelOnError: true,
      ),
      onResult: (result) {
        final text = result.recognizedWords.trim();
        if (result.finalResult) {
          if (text.isNotEmpty) {
            onFinal(text);
          } else {
            onEnd?.call();
          }
        } else if (text.isNotEmpty) {
          onInterim(text);
        }
      },
    );
  } catch (e) {
    onError('Ses tanıma başlatılamadı: $e');
  }
}

void stopSpeechRecognition() {
  if (_speech.isListening) {
    _speech.stop();
  }
}
