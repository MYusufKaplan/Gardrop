import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'file_share_helper_stub.dart'
    if (dart.library.io) 'file_share_helper_io.dart'
    if (dart.library.js_interop) 'file_share_helper_web.dart' as impl;

class FileShareHelper {
  static Rect? originFromContext(BuildContext? context) {
    if (context == null) return null;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.hasSize ||
        renderObject.size.isEmpty) {
      return null;
    }
    final rect = renderObject.localToGlobal(Offset.zero) & renderObject.size;
    final screenSize = MediaQuery.maybeSizeOf(context);
    if (screenSize == null || screenSize.isEmpty) return rect;
    final clamped = rect.intersect(Offset.zero & screenSize);
    if (!clamped.isEmpty) return clamped;
    return Rect.fromCenter(
      center: Offset(screenSize.width / 2, screenSize.height / 2),
      width: 1,
      height: 1,
    );
  }

  static Future<void> shareBytes({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
    Rect? sharePositionOrigin,
  }) {
    return impl.shareBytesImpl(
      bytes: bytes,
      filename: filename,
      mimeType: mimeType,
      sharePositionOrigin: sharePositionOrigin,
    );
  }
}
