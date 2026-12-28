import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import 'api_service.dart';
import 'camera_picker.dart';

/// Image service for Flutter Web — supports camera capture & gallery selection.
class ImageService {
  static const _uuid = Uuid();

  /// Pick image bytes with Camera or Gallery WITHOUT uploading to the server.
  /// Starts `<input type="file">` synchronously inside `onTap` for mobile browsers.
  static Future<PickedCameraFile?> pickImageBytesWithSource(
    BuildContext context,
  ) async {
    if (!CameraPicker.isSupported) {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return null;
      final file = result.files.first;
      final bytes = file.bytes;
      if (bytes == null) return null;
      return PickedCameraFile(bytes: bytes, filename: file.name);
    }

    final pickFuture = await showModalBottomSheet<Future<PickedCameraFile?>>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(LucideIcons.camera, size: 20),
                ),
                title: const Text('Kamera ile Çek'),
                subtitle: const Text('Yeni bir kıyafet fotoğrafı çek'),
                onTap: () {
                  final future = CameraPicker.pick(fromCamera: true);
                  Navigator.pop(ctx, future);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(LucideIcons.image, size: 20),
                ),
                title: const Text('Galeriden Seç'),
                subtitle: const Text('Mevcut bir fotoğrafı yükle'),
                onTap: () {
                  final future = CameraPicker.pick(fromCamera: false);
                  Navigator.pop(ctx, future);
                },
              ),
            ],
          ),
        ),
      ),
    );

    if (pickFuture == null) return null;
    return pickFuture;
  }

  /// Show a bottom sheet letting the user choose Camera or Gallery.
  /// Starts the `<input type="file">` click synchronously inside `onTap` so
  /// mobile Safari/Chrome accept it as a direct user gesture.
  static Future<String?> pickImageWithSource(BuildContext context) async {
    if (!CameraPicker.isSupported) {
      return pickImage();
    }

    final pickFuture = await showModalBottomSheet<Future<PickedCameraFile?>>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(LucideIcons.camera, size: 20),
                ),
                title: const Text('Kamera ile Çek'),
                subtitle: const Text('Yeni bir kıyafet fotoğrafı çek'),
                onTap: () {
                  final future = CameraPicker.pick(fromCamera: true);
                  Navigator.pop(ctx, future);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(LucideIcons.image, size: 20),
                ),
                title: const Text('Galeriden Seç'),
                subtitle: const Text('Mevcut bir fotoğrafı yükle'),
                onTap: () {
                  final future = CameraPicker.pick(fromCamera: false);
                  Navigator.pop(ctx, future);
                },
              ),
            ],
          ),
        ),
      ),
    );

    if (pickFuture == null) return null;
    final picked = await pickFuture;
    if (picked == null) return null;

    final dotIdx = picked.filename.lastIndexOf('.');
    final ext = (dotIdx >= 0 && dotIdx < picked.filename.length - 1)
        ? picked.filename.substring(dotIdx + 1).toLowerCase()
        : 'jpg';
    final filename = '${_uuid.v4()}.$ext';
    return ApiService.uploadImage(picked.bytes, filename);
  }

  /// Pick image from device (fallback file picker)
  static Future<String?> pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
      withData: true,
    );

    if (result == null || result.files.isEmpty) return null;

    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) return null;

    final extension = file.extension ?? 'jpg';
    final filename = '${_uuid.v4()}.$extension';

    // Upload to server
    final imagePath = await ApiService.uploadImage(bytes, filename);
    return imagePath;
  }

  /// Upload raw bytes directly (e.g., after cropping)
  static Future<String?> uploadBytes(
    Uint8List bytes, {
    String extension = 'jpg',
  }) async {
    final filename = '${_uuid.v4()}.$extension';
    final imagePath = await ApiService.uploadImage(bytes, filename);
    return imagePath;
  }

  /// Delete image — handled server-side when clothing item is deleted
  static Future<void> deleteImage(String imagePath) async {
    // Server handles image deletion when the clothing item is deleted
    // No separate call needed
  }

  /// Get the display URL for an image path
  static String getImageUrl(String imagePath) {
    return ApiService.getImageUrl(imagePath);
  }
}
