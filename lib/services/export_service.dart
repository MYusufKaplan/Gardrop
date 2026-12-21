import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

/// Kombin kolajını görüntü olarak dışa aktarma servisi (web).
class ExportService {
  /// RepaintBoundary key'ini kullanarak widget'ı görüntüye çevirir ve indirir.
  static Future<void> exportAndShare(GlobalKey repaintKey) async {
    final boundary =
        repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      throw Exception('Kolaj render edilemedi');
    }

    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw Exception('Görüntü verisi oluşturulamadı');
    }

    final bytes = byteData.buffer.asUint8List();

    // Web: trigger download
    final blob = html.Blob([bytes], 'image/png');
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute(
        'download',
        'kombin_${DateTime.now().millisecondsSinceEpoch}.png',
      )
      ..click();
    html.Url.revokeObjectUrl(url);
  }
}
