import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../constants/categories.dart';
import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../models/clothing_item.dart';
import '../../providers/billing_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/api_service.dart';
import '../../services/camera_picker.dart';
import '../../widgets/billing/billing_prompt_helper.dart';
import '../../widgets/billing/credit_packs_sheet.dart';
import '../../widgets/billing/ruella_plus_sheet.dart';
import '../../widgets/server_image.dart';

enum _QueueStatus { pending, uploading, touchUp, tagging, ready, saved, error }

class _UploadEntry {
  final PickedCameraFile file;
  _QueueStatus status = _QueueStatus.pending;
  bool runTouchUp = false;
  String? imagePath;
  String? error;

  final TextEditingController nameController = TextEditingController();
  String category = Categories.all.first;
  String? subCategory;
  String? fit;
  String? fabric;
  List<ClothingColor> colors = [];
  List<String> patterns = [];
  List<String> seasons = [];
  List<String> occasions = [];
  String? notes;

  _UploadEntry({required this.file}) {
    nameController.text = 'Yeni Parça';
  }

  void dispose() => nameController.dispose();
}

/// Toplu fotoğraf yükleme kuyruğu (Warm Atelier styling + sticky bottom save bar).
class BulkUploadScreen extends StatefulWidget {
  const BulkUploadScreen({super.key});

  @override
  State<BulkUploadScreen> createState() => _BulkUploadScreenState();
}

class _BulkUploadScreenState extends State<BulkUploadScreen> {
  static const _uuid = Uuid();
  final List<_UploadEntry> _entries = [];
  bool _applyTouchUp = false;
  bool _isProcessing = false;
  bool _isSaving = false;

  @override
  void dispose() {
    for (final e in _entries) {
      e.dispose();
    }
    super.dispose();
  }

  Future<int?> _confirmBulkStudioCredits(int photoCount) async {
    final billing = BillingProvider.maybeOf(context, listen: false);
    final balance = billing?.totalCredits ?? 0;
    final enforced = billing?.isEnforced ?? false;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final hasEnough = !enforced || balance >= photoCount;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Stüdyo Kredi Önizlemesi',
                  style: GardropTypography.editorial(sheetCtx, fontSize: 22),
                ),
                const SizedBox(height: 6),
                Text(
                  '$photoCount fotoğraf × 1 Kredi = $photoCount Kredi\nBakiyen: $balance Kredi',
                  style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                if (hasEnough)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: cs.secondary,
                      foregroundColor: cs.onSecondary,
                    ),
                    onPressed: () => Navigator.of(sheetCtx).pop(photoCount),
                    child: Text('$photoCount Kredi ile Başlat'),
                  )
                else ...[
                  if (balance > 0) ...[
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: cs.secondary,
                        foregroundColor: cs.onSecondary,
                      ),
                      onPressed: () => Navigator.of(sheetCtx).pop(balance),
                      child: Text('İlk $balance Fotoğrafa Stüdyo Uygula'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  FilledButton.tonal(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop(null);
                      showCreditPacksSheet(
                        context,
                        requiredCredits: photoCount,
                      );
                    },
                    child: const Text('Kredi Paketi Al'),
                  ),
                ],
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(0),
                  child: const Text('Stüdyosuz Devam Et (0 Kredi)'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(null),
                  child: const Text('Vazgeç'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickPhotos() async {
    final files = await CameraPicker.pickMultiple();
    if (files.isEmpty || !mounted) return;
    HapticFeedback.lightImpact();

    int studioCount = 0;
    if (_applyTouchUp) {
      final isUnlimited =
          BillingProvider.maybeOf(context, listen: false)?.isUnlimited ?? false;
      if (isUnlimited) {
        studioCount = files.length;
      } else {
        final confirmed = await _confirmBulkStudioCredits(files.length);
        if (confirmed == null || !mounted) return;
        studioCount = confirmed;
      }
    }

    setState(() {
      for (var i = 0; i < files.length; i++) {
        final entry = _UploadEntry(file: files[i]);
        entry.runTouchUp = _applyTouchUp && i < studioCount;
        _entries.add(entry);
      }
    });
    _processQueue();
  }

  Future<void> _processQueue() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    var stopTouchUps = false;
    BillingException? lastBillingError;

    for (final entry in _entries) {
      if (!mounted) break;
      if (entry.status != _QueueStatus.pending) continue;

      try {
        setState(() => entry.status = _QueueStatus.uploading);
        final dot = entry.file.filename.lastIndexOf('.');
        final ext = (dot >= 0 && dot < entry.file.filename.length - 1)
            ? entry.file.filename.substring(dot + 1).toLowerCase()
            : 'jpg';
        final uploadedPath = await ApiService.uploadImage(
          entry.file.bytes,
          '${_uuid.v4()}.$ext',
        );
        entry.imagePath = uploadedPath;

        String? touchUpToken;
        if (entry.runTouchUp && !stopTouchUps && mounted) {
          setState(() => entry.status = _QueueStatus.touchUp);
          try {
            final res = await ApiService.touchUpImageDetailed(uploadedPath);
            entry.imagePath = res.imagePath;
            touchUpToken = res.touchUpToken;
          } on BillingException catch (be) {
            stopTouchUps = true;
            lastBillingError = be;
          } catch (_) {}
        }

        if (!mounted) break;
        setState(() => entry.status = _QueueStatus.tagging);
        try {
          final data = await ApiService.autoTagImage(
            entry.imagePath!,
            touchUpToken: touchUpToken,
          );
          _applyAutoTag(entry, data);
        } on BillingException catch (be) {
          lastBillingError ??= be;
        } catch (_) {}

        if (mounted) setState(() => entry.status = _QueueStatus.ready);
      } catch (e) {
        if (mounted) {
          setState(() {
            entry.status = _QueueStatus.error;
            entry.error = e.toString();
          });
        }
      }
    }

    if (mounted) {
      setState(() => _isProcessing = false);
      BillingProvider.maybeOf(context, listen: false)?.load();
      if (lastBillingError != null) {
        handleBillingException(context, lastBillingError);
      }
    }
  }

  void _applyAutoTag(_UploadEntry entry, Map<String, dynamic> data) {
    final name = (data['name'] as String?)?.trim();
    if (name != null && name.isNotEmpty) {
      entry.nameController.text = name;
    }
    final isMen = context.read<ProfileProvider>().isMen;
    final allowedCats = Categories.forGender(isMen: isMen);
    final cat = (data['category'] as String?)?.trim();
    if (cat != null && allowedCats.contains(cat)) {
      entry.category = cat;
      final subs = Categories.subCategoriesFor(cat, isMen: isMen);
      final sub = (data['subCategory'] as String?)?.trim();
      entry.subCategory = (subs != null && sub != null && subs.contains(sub))
          ? sub
          : null;
    }
    final fit = (data['fit'] as String?)?.trim();
    if (fit != null && Fits.all.contains(fit)) entry.fit = fit;
    final fab = (data['fabric'] as String?)?.trim();
    if (fab != null && Fabrics.all.contains(fab)) entry.fabric = fab;

    final colors = data['colors'] as List<dynamic>?;
    if (colors != null) {
      entry.colors = colors
          .whereType<Map<String, dynamic>>()
          .map((m) {
            final cname = (m['name'] as String? ?? '').trim();
            final chex = (m['hex'] as String? ?? '')
                .replaceAll('#', '')
                .toUpperCase();
            final pct = (m['percentage'] as num?)?.toInt();
            final role = (m['role'] as String?)?.trim();
            if (cname.isEmpty || chex.length != 6) return null;
            return ClothingColor(
              name: cname,
              hex: chex,
              percentage: pct,
              role: role,
            );
          })
          .whereType<ClothingColor>()
          .toList();
    }

    final pats = data['patterns'] as List<dynamic>?;
    if (pats != null) {
      entry.patterns =
          pats.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }
    final seas = data['seasons'] as List<dynamic>?;
    if (seas != null) {
      entry.seasons =
          seas.map((e) => e.toString()).where(Seasons.all.contains).toList();
    }
    final occs = data['occasions'] as List<dynamic>?;
    if (occs != null) {
      entry.occasions =
          occs.map((e) => e.toString()).where(Occasions.all.contains).toList();
    }
    final notes = (data['notes'] as String?)?.trim();
    if (notes != null && notes.isNotEmpty) entry.notes = notes;
  }

  Future<void> _saveAllReady() async {
    final ready = _entries
        .where((e) => e.status == _QueueStatus.ready && e.imagePath != null)
        .toList();
    if (ready.isEmpty) return;

    setState(() => _isSaving = true);
    final wardrobe = context.read<WardrobeProvider>();
    int savedCount = 0;

    for (final entry in ready) {
      try {
        await wardrobe.addItem(
          name: entry.nameController.text.trim().isEmpty
              ? 'Yeni Parça'
              : entry.nameController.text.trim(),
          imagePath: entry.imagePath!,
          category: entry.category,
          subCategory: entry.subCategory,
          fit: entry.fit,
          fabric: entry.fabric,
          colors: entry.colors,
          patterns: entry.patterns,
          seasons: entry.seasons,
          occasions: entry.occasions,
          notes: entry.notes,
        );
        if (mounted) {
          setState(() => entry.status = _QueueStatus.saved);
        }
        savedCount++;
      } catch (e) {
        if (mounted) {
          setState(() {
            entry.status = _QueueStatus.error;
            entry.error = e.toString();
          });
        }
      }
    }

    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() => _isSaving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$savedCount kıyafet dolabına eklendi')),
    );
    if (_entries.every((e) => e.status == _QueueStatus.saved)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final billing = BillingProvider.maybeOf(context);
    final isMen = context.watch<ProfileProvider>().isMen;
    final allowedCats = Categories.forGender(isMen: isMen);
    final readyCount =
        _entries.where((e) => e.status == _QueueStatus.ready).length;

    if (billing != null && billing.isEnforced && !billing.isPlus) {
      return Scaffold(
        appBar: AppBar(title: const Text('Toplu Fotoğraf Ekle')),
        body: GardropEmptyState(
          icon: LucideIcons.layers,
          iconColor: cs.secondary,
          title: 'Ruella Plus ile açılır',
          message:
              'Birden fazla fotoğrafı sırayla yükleyip etiketlemek için Ruella Plus aboneliği gerekiyor.',
          primaryAction: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: cs.secondary,
              foregroundColor: cs.onSecondary,
            ),
            onPressed: () =>
                showRuellaPlusSheet(context, highlightFeature: 'bulk_upload'),
            child: const Text('Ruella Plus\'a Geç'),
          ),
        ),
      );
    }

    final studioSubtitle = billing?.isUnlimited == true
        ? 'Her fotoğrafı temiz stüdyo arka planına dönüştürür'
        : (billing != null
            ? '1 Kredi / fotoğraf · Bakiyen: ${billing.totalCredits} Kredi'
            : '1 Kredi / fotoğraf · Her fotoğrafı temiz stüdyo arka planına dönüştürür');

    return Scaffold(
      appBar: AppBar(title: const Text('Toplu Fotoğraf Ekle')),
      body: Column(
        children: [
          GardropSectionCard(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            color: cs.secondaryContainer.withValues(alpha: 0.30),
            borderColor: cs.secondary.withValues(alpha: 0.28),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('AI Stüdyo Fotoğrafı Uygula'),
              subtitle: Text(studioSubtitle),
              secondary: Icon(LucideIcons.wand2, color: cs.secondary),
              value: _applyTouchUp,
              onChanged: _isProcessing
                  ? null
                  : (v) => setState(() => _applyTouchUp = v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: _pickPhotos,
                icon: const Icon(LucideIcons.layers, size: 17),
                label: Text(
                  _entries.isEmpty
                      ? 'Galeriden Çoklu Fotoğraf Seç'
                      : 'Daha Fazla Fotoğraf Ekle',
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _entries.isEmpty
                ? GardropEmptyState(
                    icon: LucideIcons.layers,
                    iconColor: cs.secondary,
                    title: 'Dolabını hızla dolduralım',
                    message:
                        'Birden fazla fotoğraf seç — sırayla yükleyip etiketleyeyim, sen sadece onaylayıp kaydet',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: _entries.length,
                    itemBuilder: (context, index) {
                      final entry = _entries[index];
                      return GardropSectionCard(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 74,
                              height: 92,
                              child: GardropStudioWell(
                                radius: 10,
                                padding: const EdgeInsets.all(4),
                                child: entry.imagePath != null
                                    ? ServerImage(
                                        imagePath: entry.imagePath!,
                                        thumbnail: true,
                                        fit: BoxFit.contain,
                                      )
                                    : Image.memory(
                                        entry.file.bytes,
                                        fit: BoxFit.contain,
                                      ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _statusBadge(entry, cs),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: entry.nameController,
                                    enabled: entry.status == _QueueStatus.ready,
                                    decoration: const InputDecoration(
                                      labelText: 'Ad',
                                      isDense: true,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  DropdownButtonFormField<String>(
                                    initialValue:
                                        allowedCats.contains(entry.category)
                                        ? entry.category
                                        : allowedCats.first,
                                    decoration: const InputDecoration(
                                      labelText: 'Kategori',
                                      isDense: true,
                                    ),
                                    items: allowedCats
                                        .map(
                                          (c) => DropdownMenuItem(
                                            value: c,
                                            child: Text(c),
                                          ),
                                        )
                                        .toList(),
                                    onChanged:
                                        entry.status == _QueueStatus.ready
                                        ? (v) {
                                            if (v != null) {
                                              setState(() {
                                                entry.category = v;
                                                entry.subCategory = null;
                                              });
                                            }
                                          }
                                        : null,
                                  ),
                                  if (entry.colors.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: entry.colors.map((c) {
                                        final colVal = int.tryParse(
                                          'FF${c.hex}',
                                          radix: 16,
                                        );
                                        return Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            CircleAvatar(
                                              radius: 5.5,
                                              backgroundColor: colVal != null
                                                  ? Color(colVal)
                                                  : Colors.grey,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              c.percentage != null
                                                  ? '${c.name} %${c.percentage}'
                                                  : c.name,
                                              style: const TextStyle(
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (entry.status != _QueueStatus.saved &&
                                !_isProcessing)
                              IconButton(
                                icon: const Icon(LucideIcons.x, size: 17),
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  setState(() {
                                    _entries.removeAt(index).dispose();
                                  });
                                },
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: readyCount > 0
          ? GardropBottomActionBar(
              primary: FilledButton.icon(
                onPressed: _isSaving ? null : _saveAllReady,
                icon: _isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.check, size: 17),
                label: Text('Tümünü Kaydet ($readyCount)'),
              ),
            )
          : null,
    );
  }

  Widget _statusBadge(_UploadEntry entry, ColorScheme cs) {
    switch (entry.status) {
      case _QueueStatus.pending:
        return Text(
          'Sırada...',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
        );
      case _QueueStatus.uploading:
        return Row(
          children: [
            SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 2, color: cs.secondary),
            ),
            const SizedBox(width: 6),
            const Text('Yükleniyor...', style: TextStyle(fontSize: 12)),
          ],
        );
      case _QueueStatus.touchUp:
        return Row(
          children: [
            SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 2, color: cs.secondary),
            ),
            const SizedBox(width: 6),
            const Text(
              'Stüdyo hazırlanıyor...',
              style: TextStyle(fontSize: 12),
            ),
          ],
        );
      case _QueueStatus.tagging:
        return Row(
          children: [
            SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 2, color: cs.secondary),
            ),
            const SizedBox(width: 6),
            const Text('AI etiketliyor...', style: TextStyle(fontSize: 12)),
          ],
        );
      case _QueueStatus.ready:
        return Text(
          'Kayda hazır',
          style: TextStyle(
            color: GardropColors.success(context),
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        );
      case _QueueStatus.saved:
        return Text(
          'Dolabına eklendi',
          style: TextStyle(
            color: cs.tertiary,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        );
      case _QueueStatus.error:
        return Text(
          'Hata: ${entry.error ?? ''}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: cs.error, fontSize: 12),
        );
    }
  }
}
