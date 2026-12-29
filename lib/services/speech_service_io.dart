import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../l10n/l10n_helper.dart';

final stt.SpeechToText _speech = stt.SpeechToText();
bool _initialized = false;
String? _preferredLocaleId;
String? _preferredForLang;
void Function(String error)? _activeOnError;
void Function()? _activeOnEnd;

bool isSpeechSupported() => true;

String _mapSpeechError(String rawMsg) {
  final lower = rawMsg.toLowerCase();
  if (lower.contains('permission')) {
    return AppLocale.pick(
      'Mikrofon veya konuşma tanıma izni verilmedi',
      'Microphone or speech recognition permission was denied',
    );
  }
  if (lower.contains('no_match') || lower.contains('speech_timeout')) {
    return AppLocale.pick(
      'Seni duyamadım, tekrar deneyebilir misin?',
      'I couldn’t hear you — could you try again?',
    );
  }
  if (lower.contains('network')) {
    return AppLocale.pick(
      'Ses tanıma için internet bağlantısı gerekiyor',
      'An internet connection is required for speech recognition',
    );
  }
  return rawMsg.trim().isNotEmpty
      ? rawMsg
      : AppLocale.pick('Ses tanıma hatası oluştu', 'Speech recognition error');
}

Future<void> _resolvePreferredLocale() async {
  final lang = AppLocale.languageCode;
  if (_preferredForLang == lang && _preferredLocaleId != null) return;
  final locales = await _speech.locales();
  final exactTargets = lang == 'en'
      ? {'en_us', 'en-us', 'en_gb', 'en-gb'}
      : {'tr_tr', 'tr-tr'};
  String? exact;
  String? fallback;
  for (final loc in locales) {
    final lower = loc.localeId.toLowerCase();
    if (exactTargets.contains(lower)) {
      exact = loc.localeId;
      break;
    }
    if (fallback == null && lower.startsWith(lang)) {
      fallback = loc.localeId;
    }
  }
  _preferredLocaleId = exact ?? fallback ?? (lang == 'en' ? 'en_US' : 'tr_TR');
  _preferredForLang = lang;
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
        _activeOnError?.call(
          AppLocale.pick(
            'Mikrofon veya konuşma tanıma izni verilmedi',
            'Microphone or speech recognition permission was denied',
          ),
        );
        return;
      }
      _initialized = true;
    }
    await _resolvePreferredLocale();

    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(
        localeId: _preferredLocaleId ??
            (AppLocale.isEnglish ? 'en_US' : 'tr_TR'),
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
    _activeOnError?.call(
      AppLocale.pick(
        'Ses tanıma başlatılamadı: $e',
        'Could not start speech recognition: $e',
      ),
    );
  }
}

void stopSpeechRecognition() {
  _activeOnError = null;
  _activeOnEnd = null;
  if (_speech.isListening) {
    _speech.stop();
  }
}
