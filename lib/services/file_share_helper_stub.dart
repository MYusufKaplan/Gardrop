import 'dart:typed_data';

Future<void> shareBytesImpl({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) async {
  throw UnsupportedError('Bu platformda dosya paylaşımı desteklenmiyor');
}
