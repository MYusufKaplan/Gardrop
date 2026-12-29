import '../l10n/l10n_helper.dart';

bool isSpeechSupported() => false;

void startSpeechRecognition({
  required void Function(String interim) onInterim,
  required void Function(String finalText) onFinal,
  required void Function(String error) onError,
  void Function()? onEnd,
}) {
  onError(
    AppLocale.pick(
      'Ses tanıma yalnızca tarayıcıda desteklenir',
      'Speech recognition is only supported in the browser',
    ),
  );
}

void stopSpeechRecognition() {}
