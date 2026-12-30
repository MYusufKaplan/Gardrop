import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'server_image.dart';

/// Derives the ordered list of mannequin view paths from the stored primary
/// [imagePath] using the zero-migration `_4v` naming convention:
///   `<uuid>_4v.jpg` -> Front (0°), Right (90°), Back (180°), Left (270°)
/// Legacy single-view paths return `[imagePath]`.
List<String> mannequinViewPaths(String imagePath) {
  final match = RegExp(r'^(.+_4v)(\.(?:jpe?g|png|webp))$', caseSensitive: false)
      .firstMatch(imagePath);
  if (match == null) {
    return [imagePath];
  }
  final base = match.group(1)!;
  final ext = match.group(2)!;
  return [
    '$base$ext',
    '${base}_v1$ext',
    '${base}_v2$ext',
    '${base}_v3$ext',
  ];
}

/// Interactive swipeable 4-angle mannequin viewer (Front / Right / Back / Left).
/// Falls back cleanly to a single static [ServerImage] for legacy outfits.
class MannequinViewCarousel extends StatefulWidget {
  final String imagePath;
  final BoxFit fit;
  final bool compact;

  const MannequinViewCarousel({
    super.key,
    required this.imagePath,
    this.fit = BoxFit.contain,
    this.compact = false,
  });

  @override
  State<MannequinViewCarousel> createState() => _MannequinViewCarouselState();
}

class _MannequinViewCarouselState extends State<MannequinViewCarousel> {
  late final PageController _controller;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
  }

  @override
  void didUpdateWidget(covariant MannequinViewCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath) {
      _index = 0;
      if (_controller.hasClients) {
        _controller.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _angleLabel(BuildContext context, int i) {
    final isTr = Localizations.localeOf(context).languageCode == 'tr';
    const trLabels = ['Ön', 'Sağ', 'Arka', 'Sol'];
    const enLabels = ['Front', 'Right', 'Back', 'Left'];
    final labels = isTr ? trLabels : enLabels;
    return labels[i.clamp(0, labels.length - 1)];
  }

  @override
  Widget build(BuildContext context) {
    final views = mannequinViewPaths(widget.imagePath);
    if (views.length <= 1) {
      return ServerImage(
        imagePath: widget.imagePath,
        fit: widget.fit,
      );
    }

    final cs = Theme.of(context).colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _controller,
          itemCount: views.length,
          onPageChanged: (i) {
            if (_index != i) {
              setState(() => _index = i);
            }
          },
          itemBuilder: (context, i) => ServerImage(
            imagePath: views[i],
            fit: widget.fit,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: widget.compact ? 8 : 14,
          child: Center(
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 8 : 10,
                vertical: widget.compact ? 4 : 5,
              ),
              decoration: BoxDecoration(
                color: cs.surface.withValues(alpha: 0.86),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: 0.6),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.rotateCw,
                    size: widget.compact ? 11 : 13,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _angleLabel(context, _index),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w600,
                          fontSize: widget.compact ? 10 : 11,
                        ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(views.length, (i) {
                      final active = i == _index;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _controller.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2.5,
                            vertical: 2,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: active ? 14 : 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: active
                                  ? cs.primary
                                  : cs.onSurfaceVariant.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
