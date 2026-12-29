import 'package:image_picker/image_picker.dart';

import 'camera_picker.dart';

final ImagePicker _picker = ImagePicker();

bool isCameraPickerSupported() => true;

Future<PickedCameraFile?> pickImageBytesWeb({required bool fromCamera}) async {
  final XFile? file = await _picker.pickImage(
    source: fromCamera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: 1600,
    imageQuality: 88,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return PickedCameraFile(bytes: bytes, filename: file.name);
}

Future<List<PickedCameraFile>> pickMultipleImagesWeb() async {
  final List<XFile> files = await _picker.pickMultiImage(
    maxWidth: 1600,
    imageQuality: 88,
  );
  if (files.isEmpty) return const [];
  final out = <PickedCameraFile>[];
  for (final file in files) {
    final bytes = await file.readAsBytes();
    out.add(PickedCameraFile(bytes: bytes, filename: file.name));
  }
  return out;
}
