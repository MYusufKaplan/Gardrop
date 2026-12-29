import 'dart:io';
import 'dart:typed_data';

Future<({Uint8List bytes, String filename})?> readSharedImageFile(
  String path,
) async {
  try {
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    final name = path.split(Platform.pathSeparator).last;
    try {
      await file.delete();
    } catch (_) {}
    if (bytes.isEmpty) return null;
    return (bytes: bytes, filename: name.isNotEmpty ? name : 'shared.jpg');
  } catch (_) {
    return null;
  }
}
