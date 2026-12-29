import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../l10n/l10n_helper.dart';
import 'file_share_helper.dart';

/// Exports a RepaintBoundary widget as a crisp PNG and opens the share/download sheet.
class ExportService {
  static Future<void> exportAndShare(
    GlobalKey repaintKey, {
    String filePrefix = 'ruella',
    double pixelRatio = 3.0,
    Rect? sharePositionOrigin,
  }) async {
    final boundary =
        repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      throw Exception(
        AppLocale.pick('Görsel oluşturulamadı', 'Could not render image'),
      );
    }

    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw Exception(
        AppLocale.pick(
          'Görüntü verisi oluşturulamadı',
          'Could not encode image data',
        ),
      );
    }

    final bytes = byteData.buffer.asUint8List();

    await FileShareHelper.shareBytes(
      bytes: bytes,
      filename: '${filePrefix}_${DateTime.now().millisecondsSinceEpoch}.png',
      mimeType: 'image/png',
      sharePositionOrigin:
          sharePositionOrigin ??
          FileShareHelper.originFromContext(repaintKey.currentContext),
    );
  }
}
