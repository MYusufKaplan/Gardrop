import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'camera_picker.dart';

bool isCameraPickerSupported() => true;

Future<PickedCameraFile?> pickImageBytesWeb({required bool fromCamera}) {
  final completer = Completer<PickedCameraFile?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/*'
    ..style.display = 'none';

  if (fromCamera) {
    input.capture = 'environment';
  }

  void finish(PickedCameraFile? result) {
    input.remove();
    if (!completer.isCompleted) {
      completer.complete(result);
    }
  }

  input.addEventListener(
    'change',
    ((web.Event _) {
      final files = input.files;
      if (files == null || files.length == 0) {
        finish(null);
        return;
      }
      final file = files.item(0);
      if (file == null) {
        finish(null);
        return;
      }

      final reader = web.FileReader();
      reader.addEventListener(
        'load',
        ((web.Event _) {
          final result = reader.result;
          if (result == null) {
            finish(null);
            return;
          }
          try {
            final buffer = (result as JSArrayBuffer).toDart;
            final bytes = Uint8List.view(buffer);
            final name = file.name.isNotEmpty ? file.name : 'photo.jpg';
            finish(PickedCameraFile(bytes: bytes, filename: name));
          } catch (_) {
            finish(null);
          }
        }).toJS,
      );
      reader.addEventListener(
        'error',
        ((web.Event _) => finish(null)).toJS,
      );
      reader.readAsArrayBuffer(file);
    }).toJS,
  );

  input.addEventListener(
    'cancel',
    ((web.Event _) => finish(null)).toJS,
  );

  web.document.body?.append(input);
  input.click();

  return completer.future;
}
