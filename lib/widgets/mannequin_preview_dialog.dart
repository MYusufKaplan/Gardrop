import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../l10n/l10n_helper.dart';
import '../models/clothing_item.dart';
import '../providers/billing_provider.dart';
import '../services/api_service.dart';
import 'billing/billing_prompt_helper.dart';
import 'mannequin_view_carousel.dart';
import 'report_ai_content_button.dart';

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

/// Geçici aday parça için manken önizlemesi döndürür (SQLite/GCS'ye kaydedilmez).
Future<Uint8List?> showEphemeralMannequinPreviewDialog(
  BuildContext context, {
  required ClothingItem candidateItem,
  required List<ClothingItem> ownedPieces,
  String? occasion,
  String? season,
}) {
  return showDialog<Uint8List>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _EphemeralMannequinPreviewDialog(
      candidateItem: candidateItem,
      ownedPieces: ownedPieces,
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
      BillingProvider.maybeOf(context, listen: false)?.load();
      setState(() {
        _imagePath = path;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (e is BillingException || e is AiConsentDeclinedException) {
        Navigator.of(context).pop(null);
        handleBillingException(context, e);
        return;
      }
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
          Text(context.l10n.mannequinTitle),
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
                              context.l10n.mannequinDressing,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.mannequinWaitSub,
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
                                context.l10n.mannequinFailed,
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
                      ? MannequinViewCarousel(
                          imagePath: _imagePath!,
                          fit: BoxFit.contain,
                          compact: true,
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.mannequinSaveHint,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            if (!_loading && _imagePath != null) ...[
              const SizedBox(height: 6),
              ReportAiContentButton(
                feature: 'mannequin',
                contentSnippet: _imagePath,
              ),
            ],
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: Text(context.l10n.commonCancel),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedButton.icon(
              onPressed: _loading ? null : _generate,
              icon: const Icon(LucideIcons.refreshCw, size: 16),
              label: Text(
                _error != null
                    ? context.l10n.commonRetry
                    : (BillingProvider.maybeOf(context)?.isUnlimited == true
                        ? context.l10n.commonRetryShort
                        : context.l10n.commonRetryCredits(2)),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: (_loading || _imagePath == null)
                  ? null
                  : () => Navigator.pop(context, _imagePath),
              icon: const Icon(LucideIcons.check, size: 16),
              label: Text(context.l10n.commonUse),
            ),
          ],
        ),
      ],
    );
  }
}

class _EphemeralMannequinPreviewDialog extends StatefulWidget {
  final ClothingItem candidateItem;
  final List<ClothingItem> ownedPieces;
  final String? occasion;
  final String? season;

  const _EphemeralMannequinPreviewDialog({
    required this.candidateItem,
    required this.ownedPieces,
    this.occasion,
    this.season,
  });

  @override
  State<_EphemeralMannequinPreviewDialog> createState() =>
      _EphemeralMannequinPreviewDialogState();
}

class _EphemeralMannequinPreviewDialogState
    extends State<_EphemeralMannequinPreviewDialog> {
  Uint8List? _imageBytes;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _generate();
  }

  Future<void> _generate() async {
    final bytes = widget.candidateItem.localImageBytes;
    if (bytes == null || bytes.isEmpty) {
      setState(() {
        _error = context.l10n.mannequinMissingBytes;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ApiService.generateEphemeralMannequin(
        candidateBytes: bytes,
        candidateFilename: 'candidate.jpg',
        candidateName: widget.candidateItem.name,
        candidateCategory: widget.candidateItem.category,
        candidateColors: widget.candidateItem.colors
            .map((c) => c.name)
            .where((n) => n.isNotEmpty)
            .join(', '),
        candidateFabric: widget.candidateItem.fabric,
        pieceUids: widget.ownedPieces.map((p) => p.uid).toList(),
        occasion: widget.occasion,
        season: widget.season,
      );
      if (!mounted) return;
      BillingProvider.maybeOf(context, listen: false)?.load();
      setState(() {
        _imageBytes = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (e is BillingException || e is AiConsentDeclinedException) {
        Navigator.of(context).pop(null);
        handleBillingException(context, e);
        return;
      }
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
          Text(context.l10n.mannequinTitle),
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
                              context.l10n.mannequinDressing,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.mannequinWaitSub,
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
                                context.l10n.mannequinFailed,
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
                      : _imageBytes != null
                      ? Image.memory(_imageBytes!, fit: BoxFit.contain)
                      : const SizedBox.shrink(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.mannequinEphemeralHint,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            if (!_loading && _imageBytes != null) ...[
              const SizedBox(height: 6),
              ReportAiContentButton(
                feature: 'evaluate_addition_mannequin',
                contentSnippet: widget.candidateItem.name,
              ),
            ],
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: Text(context.l10n.commonCancel),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedButton.icon(
              onPressed: _loading ? null : _generate,
              icon: const Icon(LucideIcons.refreshCw, size: 16),
              label: Text(
                _error != null
                    ? context.l10n.commonRetry
                    : (BillingProvider.maybeOf(context)?.isUnlimited == true
                        ? context.l10n.commonRetryShort
                        : context.l10n.commonRetryCredits(2)),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: (_loading || _imageBytes == null)
                  ? null
                  : () => Navigator.pop(context, _imageBytes),
              icon: const Icon(LucideIcons.check, size: 16),
              label: Text(context.l10n.commonUse),
            ),
          ],
        ),
      ],
    );
  }
}
