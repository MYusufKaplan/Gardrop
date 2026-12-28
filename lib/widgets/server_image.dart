import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../services/api_service.dart';

/// A widget that displays an image from the server (disk-cached on mobile) or in-memory bytes.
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
    final url = ApiService.getImageUrl(imagePath, thumbnail: thumbnail);
    if (!kIsWeb) {
      return CachedNetworkImage(
        imageUrl: url,
        httpHeaders: ApiService.authHeaders(),
        fit: fit,
        width: width,
        height: height,
        fadeInDuration: const Duration(milliseconds: 150),
        placeholder: (context, _) =>
            Container(color: cs.surfaceContainerHighest),
        errorWidget: (context, _, error) =>
            resolvedErrorBuilder(context, error, null),
      );
    }
    return Image.network(
      url,
      fit: fit,
      width: width,
      height: height,
      errorBuilder: resolvedErrorBuilder,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Container(color: cs.surfaceContainerHighest);
      },
    );
  }
}
