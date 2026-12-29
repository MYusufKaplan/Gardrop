import 'dart:typed_data';
import 'dart:ui';

import '../l10n/l10n_helper.dart';

Future<void> shareBytesImpl({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
  Rect? sharePositionOrigin,
}) async {
  throw UnsupportedError(
    AppLocale.pick(
      'Bu platformda dosya paylaşımı desteklenmiyor',
      'File sharing is not supported on this platform',
    ),
  );
}
