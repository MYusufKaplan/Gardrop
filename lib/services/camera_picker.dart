import 'dart:typed_data';

import 'camera_picker_stub.dart'
    if (dart.library.io) 'camera_picker_io.dart'
    if (dart.library.js_interop) 'camera_picker_web.dart' as impl;

class PickedCameraFile {
  final Uint8List bytes;
  final String filename;

  const PickedCameraFile({required this.bytes, required this.filename});
}

/// Web kamera/galeri seçici (`<input type="file" accept="image/*" capture="environment">`).
class CameraPicker {
  static bool get isSupported => impl.isCameraPickerSupported();

  /// Kullanıcı dokunuş (gesture) bağlamı içinde senkron olarak çağrılmalıdır.
  static Future<PickedCameraFile?> pick({required bool fromCamera}) {
    return impl.pickImageBytesWeb(fromCamera: fromCamera);
  }

  /// Galeriden birden fazla fotoğraf seç (toplu yükleme için).
  static Future<List<PickedCameraFile>> pickMultiple() {
    return impl.pickMultipleImagesWeb();
  }
}
