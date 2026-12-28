import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../constants/categories.dart';
import '../../models/clothing_item.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/api_service.dart';
import '../../services/camera_picker.dart';
import '../../widgets/server_image.dart';

enum _QueueStatus { pending, uploading, touchUp, tagging, ready, saved, error }

class _UploadEntry {
  final PickedCameraFile file;
  _QueueStatus status = _QueueStatus.pending;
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

/// #1 Toplu Fotoğraf Yükleme Kuyruğu (Upload + opsiyonel Stüdyo + AI Etiketleme)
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

  Future<void> _pickPhotos() async {
    final files = await CameraPicker.pickMultiple();
    if (files.isEmpty || !mounted) return;
    HapticFeedback.lightImpact();

    setState(() {
      for (final f in files) {
        _entries.add(_UploadEntry(file: f));
      }
    });
    _processQueue();
  }

  Future<void> _processQueue() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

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

        if (_applyTouchUp && mounted) {
          setState(() => entry.status = _QueueStatus.touchUp);
          try {
            entry.imagePath = await ApiService.touchUpImage(uploadedPath);
          } catch (_) {
            // Stüdyo başarısız olursa orijinal fotoğrafla devam et
          }
        }

        if (!mounted) break;
        setState(() => entry.status = _QueueStatus.tagging);
        try {
          final data = await ApiService.autoTagImage(entry.imagePath!);
          _applyAutoTag(entry, data);
        } catch (_) {
          // Etiketleme başarısız olsa da kaydetme anında inline tamamlanır
        }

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

    if (mounted) setState(() => _isProcessing = false);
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
      entry.patterns = pats.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }
    final seas = data['seasons'] as List<dynamic>?;
    if (seas != null) {
      entry.seasons = seas.map((e) => e.toString()).where(Seasons.all.contains).toList();
    }
    final occs = data['occasions'] as List<dynamic>?;
    if (occs != null) {
      entry.occasions = occs.map((e) => e.toString()).where(Occasions.all.contains).toList();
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
      SnackBar(content: Text('$savedCount kıyafet gardıroba eklendi ✓')),
    );
    if (_entries.every((e) => e.status == _QueueStatus.saved)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isMen = context.watch<ProfileProvider>().isMen;
    final allowedCats = Categories.forGender(isMen: isMen);
    final readyCount =
        _entries.where((e) => e.status == _QueueStatus.ready).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Toplu Fotoğraf Ekle'),
        actions: [
          if (readyCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _saveAllReady,
                icon: _isSaving
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.check, size: 16),
                label: Text('Kaydet ($readyCount)'),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: SwitchListTile(
              title: const Text('AI Stüdyo Fotoğrafı Uygula'),
              subtitle: const Text(
                'Yüklenen her fotoğrafı stüdyo arka planına dönüştürür (ekstra AI süresi/maliyeti)',
              ),
              secondary: const Icon(LucideIcons.wand2),
              value: _applyTouchUp,
              onChanged: _isProcessing
                  ? null
                  : (v) => setState(() => _applyTouchUp = v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: _pickPhotos,
                icon: const Icon(LucideIcons.layers),
                label: Text(
                  _entries.isEmpty
                      ? 'Galeriden Çoklu Fotoğraf Seç'
                      : 'Daha Fazla Fotoğraf Ekle',
                ),
              ),
            ),
          ),
          Expanded(
            child: _entries.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            LucideIcons.layers,
                            size: 56,
                            color: cs.outline,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Birden fazla kıyafet fotoğrafını tek seferde seçip AI ile sırayla etiketle',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _entries.length,
                    itemBuilder: (context, index) {
                      final entry = _entries[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 72,
                                  height: 88,
                                  child: entry.imagePath != null
                                      ? ServerImage(
                                          imagePath: entry.imagePath!,
                                          fit: BoxFit.cover,
                                        )
                                      : Image.memory(
                                          entry.file.bytes,
                                          fit: BoxFit.cover,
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
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    DropdownButtonFormField<String>(
                                      initialValue: allowedCats.contains(entry.category)
                                          ? entry.category
                                          : allowedCats.first,
                                      decoration: const InputDecoration(
                                        labelText: 'Kategori',
                                        isDense: true,
                                        border: OutlineInputBorder(),
                                      ),
                                      items: allowedCats
                                          .map(
                                            (c) => DropdownMenuItem(
                                              value: c,
                                              child: Text(c),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: entry.status == _QueueStatus.ready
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
                                                radius: 6,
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
                                  icon: const Icon(LucideIcons.x, size: 18),
                                  onPressed: () {
                                    setState(() {
                                      _entries.removeAt(index).dispose();
                                    });
                                  },
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(_UploadEntry entry, ColorScheme cs) {
    switch (entry.status) {
      case _QueueStatus.pending:
        return Text('Sırada...', style: TextStyle(color: cs.outline, fontSize: 12));
      case _QueueStatus.uploading:
        return const Row(
          children: [
            SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 6),
            Text('Yükleniyor...', style: TextStyle(fontSize: 12)),
          ],
        );
      case _QueueStatus.touchUp:
        return const Row(
          children: [
            SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 6),
            Text('Stüdyo fotoğrafı hazırlanıyor...', style: TextStyle(fontSize: 12)),
          ],
        );
      case _QueueStatus.tagging:
        return const Row(
          children: [
            SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 6),
            Text('AI etiketliyor...', style: TextStyle(fontSize: 12)),
          ],
        );
      case _QueueStatus.ready:
        return const Text(
          'Kayda hazır ✓',
          style: TextStyle(color: Colors.green, fontWeight: FontWeight.w600, fontSize: 12),
        );
      case _QueueStatus.saved:
        return const Text(
          'Gardıroba eklendi ✓',
          style: TextStyle(color: Colors.teal, fontWeight: FontWeight.w600, fontSize: 12),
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
