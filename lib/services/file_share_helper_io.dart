import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<void> shareBytesImpl({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
  Rect? sharePositionOrigin,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$filename');
  await file.writeAsBytes(bytes, flush: true);
  final effectiveOrigin =
      (sharePositionOrigin != null && !sharePositionOrigin.isEmpty)
      ? sharePositionOrigin
      : const Rect.fromLTWH(0, 0, 1, 1);
  await Share.shareXFiles(
    [XFile(file.path, mimeType: mimeType)],
    sharePositionOrigin: effectiveOrigin,
  );
}
