import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../services/api_service.dart';

/// A widget that displays an image from the server or in-memory bytes.
class ServerImage extends StatelessWidget {
  final String imagePath;
  final Uint8List? memoryBytes;
  final BoxFit fit;
  final double? width;
  final double? height;
  final bool thumbnail;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;

  const ServerImage({
    super.key,
    required this.imagePath,
    this.memoryBytes,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.thumbnail = false,
    this.errorBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final resolvedErrorBuilder =
        errorBuilder ??
        (context, error, stackTrace) => Container(
          color: cs.surfaceContainerHighest,
          child: Icon(LucideIcons.imageOff, color: cs.outline),
        );
    if (memoryBytes != null) {
      return Image.memory(
        memoryBytes!,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: resolvedErrorBuilder,
      );
    }
    return Image.network(
      ApiService.getImageUrl(imagePath, thumbnail: thumbnail),
      fit: fit,
      width: width,
      height: height,
      errorBuilder: resolvedErrorBuilder,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Container(color: cs.surfaceContainerHigh);
      },
    );
  }
}
