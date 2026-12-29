import 'dart:typed_data';
import 'dart:ui';

Future<void> shareBytesImpl({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
  Rect? sharePositionOrigin,
}) async {
  throw UnsupportedError('Bu platformda dosya paylaşımı desteklenmiyor');
}
