bool isSpeechSupported() => false;

void startSpeechRecognition({
  required void Function(String interim) onInterim,
  required void Function(String finalText) onFinal,
  required void Function(String error) onError,
  void Function()? onEnd,
}) {
  onError('Ses tanıma yalnızca tarayıcıda desteklenir');
}

void stopSpeechRecognition() {}
