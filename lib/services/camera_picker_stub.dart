import 'camera_picker.dart';

bool isCameraPickerSupported() => false;

Future<PickedCameraFile?> pickImageBytesWeb({required bool fromCamera}) async {
  return null;
}

Future<List<PickedCameraFile>> pickMultipleImagesWeb() async {
  return const [];
}
