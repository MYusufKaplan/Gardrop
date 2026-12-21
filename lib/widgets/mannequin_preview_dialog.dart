import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../models/clothing_item.dart';
import '../services/api_service.dart';
import 'server_image.dart';

/// Kullanıcı onayladığında üretilen `imagePath` değerini döndürür;
/// iptal edilirse `null` döner.
Future<String?> showMannequinPreviewDialog(
  BuildContext context, {
  required List<ClothingItem> pieces,
  String? occasion,
  String? season,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _MannequinPreviewDialog(
      pieces: pieces,
      occasion: occasion,
      season: season,
    ),
  );
}

class _MannequinPreviewDialog extends StatefulWidget {
  final List<ClothingItem> pieces;
  final String? occasion;
  final String? season;

  const _MannequinPreviewDialog({
    required this.pieces,
    this.occasion,
    this.season,
  });

  @override
  State<_MannequinPreviewDialog> createState() =>
      _MannequinPreviewDialogState();
}

class _MannequinPreviewDialogState extends State<_MannequinPreviewDialog> {
  String? _imagePath;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _generate();
  }

  Future<void> _generate() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final path = await ApiService.generateMannequin(
        pieceUids: widget.pieces.map((p) => p.uid).toList(),
        occasion: widget.occasion,
        season: widget.season,
      );
      if (!mounted) return;
      setState(() {
        _imagePath = path;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Row(
        children: [
          Icon(LucideIcons.shirt, size: 20, color: cs.primary),
          const SizedBox(width: 8),
          const Text('Manken Görünümü'),
        ],
      ),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: Container(
                  color: cs.surfaceContainerHighest,
                  child: _loading
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const CircularProgressIndicator(),
                            const SizedBox(height: 16),
                            Text(
                              'Manken giydiriliyor...',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Bu işlem birkaç saniye sürebilir',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        )
                      : _error != null
                      ? Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                LucideIcons.alertCircle,
                                color: cs.error,
                                size: 36,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Oluşturulamadı',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                maxLines: 5,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        )
                      : _imagePath != null
                      ? ServerImage(
                          imagePath: _imagePath!,
                          fit: BoxFit.contain,
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Onaylarsan bu görsel kombin fotoğrafı olarak kaydedilir.',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text('İptal'),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedButton.icon(
              onPressed: _loading ? null : _generate,
              icon: const Icon(LucideIcons.refreshCw, size: 16),
              label: const Text('Tekrar'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: (_loading || _imagePath == null)
                  ? null
                  : () => Navigator.pop(context, _imagePath),
              icon: const Icon(LucideIcons.check, size: 16),
              label: const Text('Kullan'),
            ),
          ],
        ),
      ],
    );
  }
}
