import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'share_intent_reader_stub.dart'
    if (dart.library.io) 'share_intent_reader_io.dart';

/// Bridges Android `ACTION_SEND` image shares into Ruella's
/// "Dolabıma Yakışır mı?" flow (safe no-op on web & desktop).
class ShareIntentService {
  static const _channel = MethodChannel('app.ruella.mobile/share_intent');

  static ({Uint8List bytes, String filename})? _pending;
  static bool _initialized = false;

  static void stashPending(Uint8List bytes, String filename) {
    _pending = (bytes: bytes, filename: filename);
  }

  static ({Uint8List bytes, String filename})? takePending() {
    final value = _pending;
    _pending = null;
    return value;
  }

  static Future<void> initialize(
    void Function(Uint8List bytes, String filename) onSharedImage,
  ) async {
    if (kIsWeb || _initialized) return;
    _initialized = true;

    Future<void> dispatchPath(String? path) async {
      if (path == null || path.isEmpty) return;
      final file = await readSharedImageFile(path);
      if (file != null) {
        onSharedImage(file.bytes, file.filename);
      }
    }

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedImage') {
        final path = call.arguments as String?;
        await dispatchPath(path);
      }
    });

    try {
      final initialPath = await _channel.invokeMethod<String>(
        'consumeInitialSharedImage',
      );
      await dispatchPath(initialPath);
    } on MissingPluginException {
      // Non-Android / test environment
    } on PlatformException {
      // Ignore transient platform channel errors
    }
  }
}
