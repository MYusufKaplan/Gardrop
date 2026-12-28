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

Future<List<PickedCameraFile>> pickMultipleImagesWeb() {
  final completer = Completer<List<PickedCameraFile>>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/*'
    ..multiple = true
    ..style.display = 'none';

  void finish(List<PickedCameraFile> results) {
    input.remove();
    if (!completer.isCompleted) {
      completer.complete(results);
    }
  }

  Future<void> readFiles(web.FileList files) async {
    final out = <PickedCameraFile>[];
    for (int i = 0; i < files.length; i++) {
      final file = files.item(i);
      if (file == null) continue;
      final fileCompleter = Completer<PickedCameraFile?>();
      final reader = web.FileReader();
      reader.addEventListener(
        'load',
        ((web.Event _) {
          try {
            final buffer = (reader.result as JSArrayBuffer).toDart;
            final bytes = Uint8List.view(buffer);
            final name = file.name.isNotEmpty ? file.name : 'photo_$i.jpg';
            fileCompleter.complete(
              PickedCameraFile(bytes: bytes, filename: name),
            );
          } catch (_) {
            fileCompleter.complete(null);
          }
        }).toJS,
      );
      reader.addEventListener(
        'error',
        ((web.Event _) => fileCompleter.complete(null)).toJS,
      );
      reader.readAsArrayBuffer(file);
      final res = await fileCompleter.future;
      if (res != null) out.add(res);
    }
    finish(out);
  }

  input.addEventListener(
    'change',
    ((web.Event _) {
      final files = input.files;
      if (files == null || files.length == 0) {
        finish(const []);
        return;
      }
      unawaited(readFiles(files));
    }).toJS,
  );

  input.addEventListener(
    'cancel',
    ((web.Event _) => finish(const [])).toJS,
  );

  web.document.body?.append(input);
  input.click();

  return completer.future;
}
