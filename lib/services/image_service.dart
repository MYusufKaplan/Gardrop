import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

class ImageService {
  static final ImagePicker _picker = ImagePicker();
  static const _uuid = Uuid();

  /// Kameradan fotoğraf çek
  static Future<File?> pickFromCamera() async {
    final XFile? photo = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
    );
    if (photo == null) return null;
    return _saveToAppDirectory(File(photo.path));
  }

  /// Galeriden fotoğraf seç
  static Future<File?> pickFromGallery() async {
    final XFile? photo = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
    );
    if (photo == null) return null;
    return _saveToAppDirectory(File(photo.path));
  }

  /// Fotoğrafı kırp
  static Future<File?> cropImage(File imageFile) async {
    final croppedFile = await ImageCropper().cropImage(
      sourcePath: imageFile.path,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Fotoğrafı Kırp',
          toolbarColor: Colors.deepPurple,
          toolbarWidgetColor: Colors.white,
          initAspectRatio: CropAspectRatioPreset.original,
          lockAspectRatio: false,
        ),
        IOSUiSettings(title: 'Fotoğrafı Kırp'),
      ],
    );
    if (croppedFile == null) return null;
    return File(croppedFile.path);
  }

  /// Fotoğrafı uygulama dizinine kaydet
  static Future<File> _saveToAppDirectory(File file) async {
    final appDir = await getApplicationDocumentsDirectory();
    final clothesDir = Directory('${appDir.path}/clothes_images');
    if (!await clothesDir.exists()) {
      await clothesDir.create(recursive: true);
    }

    final extension = file.path.split('.').last;
    final newFileName = '${_uuid.v4()}.$extension';
    final newPath = '${clothesDir.path}/$newFileName';

    return file.copy(newPath);
  }

  /// Fotoğrafı sil
  static Future<void> deleteImage(String imagePath) async {
    final file = File(imagePath);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
