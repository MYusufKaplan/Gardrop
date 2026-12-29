import 'dart:typed_data';

import 'file_share_helper_stub.dart'
    if (dart.library.io) 'file_share_helper_io.dart'
    if (dart.library.js_interop) 'file_share_helper_web.dart' as impl;

class FileShareHelper {
  static Future<void> shareBytes({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) {
    return impl.shareBytesImpl(
      bytes: bytes,
      filename: filename,
      mimeType: mimeType,
    );
  }
}
