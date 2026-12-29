import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../l10n/l10n_helper.dart';
import 'api_service.dart';
import 'camera_picker.dart';

/// Image service for Flutter Web — supports camera capture & gallery selection.
class ImageService {
  static const _uuid = Uuid();

  /// Resolves the true upload file extension from magic bytes first so
  /// iOS HEIC photos converted to JPEG never carry a `.heic` extension.
  static String resolveUploadExtension(Uint8List bytes, String filename) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'jpg';
    }
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'webp';
    }
    final dotIdx = filename.lastIndexOf('.');
    if (dotIdx >= 0 && dotIdx < filename.length - 1) {
      final ext = filename.substring(dotIdx + 1).toLowerCase();
      if (ext.isNotEmpty) return ext;
    }
    return 'jpg';
  }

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
                title: Text(ctx.l10n.commonPickCameraTitle),
                subtitle: Text(ctx.l10n.commonPickCameraSub),
                onTap: () {
                  final future = CameraPicker.pick(fromCamera: true);
                  Navigator.pop(ctx, future);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(LucideIcons.image, size: 20),
                ),
                title: Text(ctx.l10n.commonPickGalleryTitle),
                subtitle: Text(ctx.l10n.commonPickGallerySub),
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
                title: Text(ctx.l10n.commonPickCameraTitle),
                subtitle: Text(ctx.l10n.commonPickCameraSub),
                onTap: () {
                  final future = CameraPicker.pick(fromCamera: true);
                  Navigator.pop(ctx, future);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(LucideIcons.image, size: 20),
                ),
                title: Text(ctx.l10n.commonPickGalleryTitle),
                subtitle: Text(ctx.l10n.commonPickGallerySub),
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

    final ext = resolveUploadExtension(picked.bytes, picked.filename);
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
