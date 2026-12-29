import 'speech_service_stub.dart'
    if (dart.library.io) 'speech_service_io.dart'
    if (dart.library.js_interop) 'speech_service_web.dart' as impl;

/// Tarayıcı içi Türkçe Ses-Metin (Web Speech API, tr-TR) servisi.
class SpeechService {
  static bool get isSupported => impl.isSpeechSupported();

  static void startListening({
    required void Function(String interim) onInterim,
    required void Function(String finalText) onFinal,
    required void Function(String error) onError,
    void Function()? onEnd,
  }) {
    impl.startSpeechRecognition(
      onInterim: onInterim,
      onFinal: onFinal,
      onError: onError,
      onEnd: onEnd,
    );
  }

  static void stopListening() => impl.stopSpeechRecognition();
}
