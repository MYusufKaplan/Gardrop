import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../models/clothing_item.dart';
import '../../models/outfit.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/api_service.dart';
import '../../services/export_service.dart';
import '../../services/outfit_scoring_service.dart';
import '../../widgets/mannequin_preview_dialog.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/piece_swap_sheet.dart';
import '../../widgets/server_image.dart';
import '../wardrobe/clothing_detail_screen.dart';
import 'edit_outfit_screen.dart';
import 'suggestion_detail_screen.dart';

class OutfitDetailScreen extends StatefulWidget {
  final Outfit outfit;

  const OutfitDetailScreen({super.key, required this.outfit});

  @override
  State<OutfitDetailScreen> createState() => _OutfitDetailScreenState();
}

class _OutfitDetailScreenState extends State<OutfitDetailScreen> {
  final _collageKey = GlobalKey();
  OutfitCollageLayout _collageLayout = OutfitCollageLayout.headToToe;
  bool _preferLayout = false;
  final Set<String> _lockedUids = {};
  Map<String, dynamic>? _critique;
  bool _isCritiquing = false;

  Future<void> _openMannequinDialog(
    Outfit outfit,
    List<ClothingItem> items,
  ) async {
    final approved = await showMannequinPreviewDialog(
      context,
      pieces: items,
      occasion: outfit.occasion,
      season: outfit.season,
    );
    if (approved != null && mounted) {
      await context.read<OutfitProvider>().setMannequinImage(outfit, approved);
      if (mounted) {
        setState(() => _preferLayout = false);
      }
    }
  }

  Widget _overlayIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.58),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 18, color: Colors.white),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final outfitProvider = context.watch<OutfitProvider>();
    final wardrobeProvider = context.watch<WardrobeProvider>();

    final currentOutfit = outfitProvider.allOutfits.firstWhere(
      (o) => o.id == widget.outfit.id,
      orElse: () => widget.outfit,
    );

    final items = wardrobeProvider.getItemsByUids(
      currentOutfit.clothingItemUids,
    );
    final hasWishlistItem = items.any((i) => i.isWishlist);

    return Scaffold(
      appBar: AppBar(
        title: Text(currentOutfit.name),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.calendarPlus),
            onPressed: () => _scheduleOnCalendar(currentOutfit),
            tooltip: 'Takvime Planla',
          ),
          IconButton(
            icon: const Icon(LucideIcons.share2),
            onPressed: _exportCollage,
            tooltip: 'Paylaş',
          ),
          IconButton(
            icon: const Icon(LucideIcons.pencil),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EditOutfitScreen(outfit: currentOutfit),
                ),
              );
            },
            tooltip: 'Düzenle',
          ),
          IconButton(
            icon: Icon(
              currentOutfit.isFavorite ? LucideIcons.heart : LucideIcons.heart,
              color: currentOutfit.isFavorite ? Colors.red : null,
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              outfitProvider.toggleFavorite(currentOutfit);
            },
            tooltip: 'Favori',
          ),
          IconButton(
            icon: const Icon(LucideIcons.trash2),
            onPressed: () => _confirmDelete(currentOutfit),
            tooltip: 'Sil',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Kolaj / Manken görünüm seçici (#19)
            Builder(
              builder: (context) {
                final hasMannequin =
                    currentOutfit.mannequinImagePath != null &&
                    currentOutfit.mannequinImagePath!.isNotEmpty;
                final showingMannequin = hasMannequin && !_preferLayout;

                return Column(
                  children: [
                    Row(
                      children: [
                        if (!hasMannequin)
                          OutlinedButton.icon(
                            onPressed: () =>
                                _openMannequinDialog(currentOutfit, items),
                            icon: const Icon(LucideIcons.shirt, size: 16),
                            label: const Text('Mankende Gör'),
                          )
                        else
                          Text(
                            showingMannequin ? 'Manken Görünümü' : 'Görünüm',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        const Spacer(),
                        if (!showingMannequin)
                          SegmentedButton<OutfitCollageLayout>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: OutfitCollageLayout.headToToe,
                                label: Text('Baştan Ayağa'),
                              ),
                              ButtonSegment(
                                value: OutfitCollageLayout.grid,
                                label: Text('Izgara'),
                              ),
                            ],
                            selected: {_collageLayout},
                            onSelectionChanged: (s) {
                              setState(() => _collageLayout = s.first);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Kombin manken / kolaj görünümü
                    RepaintBoundary(
                      key: _collageKey,
                      child: showingMannequin
                          ? Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 320),
                                child: SizedBox(
                                  height: 480,
                                  width: double.infinity,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        ServerImage(
                                          imagePath:
                                              currentOutfit.mannequinImagePath!,
                                          fit: BoxFit.cover,
                                        ),
                                        Positioned(
                                          top: 8,
                                          left: 8,
                                          child: _overlayIconButton(
                                            icon: LucideIcons.layoutGrid,
                                            tooltip: 'Kolaj görünümüne geç',
                                            onPressed: () => setState(
                                              () => _preferLayout = true,
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          top: 8,
                                          right: 8,
                                          child: _overlayIconButton(
                                            icon: LucideIcons.refreshCw,
                                            tooltip: 'Mankeni Yeniden Oluştur',
                                            onPressed: () => _openMannequinDialog(
                                              currentOutfit,
                                              items,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : Stack(
                              children: [
                                _collageLayout == OutfitCollageLayout.headToToe
                                    ? Center(
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 320,
                                          ),
                                          child: OutfitCollage(
                                            items: items,
                                            height: 480,
                                            layout:
                                                OutfitCollageLayout.headToToe,
                                            showLabels: true,
                                          ),
                                        ),
                                      )
                                    : OutfitCollage(
                                        items: items,
                                        height: 320,
                                        layout: OutfitCollageLayout.grid,
                                        showLabels: false,
                                      ),
                                if (hasMannequin)
                                  Positioned(
                                    top: 8,
                                    left: 8,
                                    child: _overlayIconButton(
                                      icon: LucideIcons.shirt,
                                      tooltip: 'Manken görünümüne geç',
                                      onPressed: () => setState(
                                        () => _preferLayout = false,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ],
                );
              },
            ),

            if (hasWishlistItem) ...[
              const SizedBox(height: 12),
              Chip(
                avatar: Icon(
                  LucideIcons.shoppingBag,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
                label: const Text('Wishlist parçası içeriyor'),
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.primaryContainer.withValues(alpha: 0.5),
              ),
            ],

            const SizedBox(height: 16),

            // Parçalara tıklanabilir liste
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: items
                  .map(
                    (item) => InputChip(
                      avatar: ClipOval(
                        child: ServerImage(
                          imagePath: item.imagePath,
                          width: 24,
                          height: 24,
                          fit: BoxFit.cover,
                        ),
                      ),
                      label: item.isWishlist
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(item.name),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Wishlist',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Text(item.name),
                      deleteIcon: const Icon(LucideIcons.repeat, size: 15),
                      deleteButtonTooltipMessage: 'Parçayı değiştir',
                      onDeleted: item.isWishlist
                          ? null
                          : () => _swapPiece(currentOutfit, items, item),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ClothingDetailScreen(item: item),
                          ),
                        );
                      },
                    ),
                  )
                  .toList(),
            ),

            const SizedBox(height: 12),
            // #11 Kilitle & Karıştır
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ...items.map((it) {
                  final locked = _lockedUids.contains(it.uid);
                  return FilterChip(
                    avatar: Icon(
                      locked ? LucideIcons.lock : LucideIcons.unlock,
                      size: 13,
                    ),
                    label: Text(
                      it.name,
                      style: const TextStyle(fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                    selected: locked,
                    visualDensity: VisualDensity.compact,
                    onSelected: (v) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        if (v) {
                          _lockedUids.add(it.uid);
                        } else {
                          _lockedUids.remove(it.uid);
                        }
                      });
                    },
                  );
                }),
                ActionChip(
                  avatar: const Icon(LucideIcons.dices, size: 14),
                  label: const Text('Kilitsizleri Karıştır'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _shuffleVariation(currentOutfit, items),
                ),
              ],
            ),

            // #24 Tekrar Giyim Uyarısı
            Builder(
              builder: (context) {
                final cal = context.watch<CalendarProvider>();
                final repeated = cal.recentlyWornMainPieces(
                  items,
                  outfitProvider.allOutfits,
                );
                if (repeated.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Chip(
                    avatar: const Icon(
                      LucideIcons.alertTriangle,
                      size: 16,
                      color: Colors.orange,
                    ),
                    label: Text(
                      'Son ${cal.noRepeatDays} günde giyildi: ${repeated.map((e) => e.name).take(2).join(', ')}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    backgroundColor: Colors.orange.withValues(alpha: 0.14),
                  ),
                );
              },
            ),

            const SizedBox(height: 16),

            // Detaylar & Klasör (#13)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (currentOutfit.occasion != null)
                  _InfoChip(
                    icon: LucideIcons.calendar,
                    label: currentOutfit.occasion!,
                  ),
                if (currentOutfit.season != null)
                  _InfoChip(
                    icon: LucideIcons.sun,
                    label: currentOutfit.season!,
                  ),
                ActionChip(
                  avatar: const Icon(LucideIcons.folder, size: 16),
                  label: Text(
                    currentOutfit.folder?.isNotEmpty == true
                        ? currentOutfit.folder!
                        : 'Klasör Seç',
                  ),
                  onPressed: () => _pickFolder(currentOutfit),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Puanlama
            Row(
              children: [
                Text('Puanla', style: Theme.of(context).textTheme.titleSmall),
                const Spacer(),
                Text(
                  currentOutfit.rating > 0
                      ? '${currentOutfit.rating}/5'
                      : 'Puanlanmadı',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: List.generate(5, (index) {
                final isFilled = index < currentOutfit.rating;
                return IconButton(
                  tooltip: '${index + 1} yıldız',
                  icon: Icon(
                    isFilled ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: isFilled
                        ? Colors.amber
                        : Theme.of(context).colorScheme.outline,
                    size: 32,
                  ),
                  onPressed: () {
                    final newRating = currentOutfit.rating == index + 1
                        ? 0
                        : index + 1;
                    outfitProvider.rateOutfit(currentOutfit, newRating);
                  },
                );
              }),
            ),

            const SizedBox(height: 16),

            // Giyilme sayısı
            Row(
              children: [
                Text(
                  'Giyilme: ${currentOutfit.timesWorn} kez',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),

            if (currentOutfit.notes != null &&
                currentOutfit.notes!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Notlar', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(currentOutfit.notes!),
            ],

            const SizedBox(height: 24),

            // AI Stilist Yorumu (#4)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isCritiquing
                    ? null
                    : () => _runCritique(currentOutfit),
                icon: _isCritiquing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.sparkles),
                label: Text(
                  _isCritiquing
                      ? 'Stilist inceliyor...'
                      : 'AI Stilist Yorumu',
                ),
              ),
            ),

            if (_critique != null) ...[
              const SizedBox(height: 12),
              _buildCritiqueCard(currentOutfit, wardrobeProvider),
            ],

            const SizedBox(height: 12),

            // Bugün giydim butonu
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async {
                  final calendarProvider = context.read<CalendarProvider>();
                  await outfitProvider.incrementWorn(currentOutfit);
                  for (final item in items) {
                    await wardrobeProvider.incrementWorn(item);
                  }
                  await calendarProvider.logOutfitForDate(
                    DateTime.now(),
                    currentOutfit.uid,
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Giyilme sayısı ve takvim güncellendi ✓'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.shirt),
                label: const Text('Bugün Giydim'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCritiqueCard(
    Outfit currentOutfit,
    WardrobeProvider wardrobeProvider,
  ) {
    final c = _critique!;
    final verdict = c['verdict'] as String? ?? '';
    final strengths = (c['strengths'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    final suggestion = c['suggestion'] as String? ?? '';
    final swap = c['swapRecommendation'] as Map<String, dynamic>?;

    ClothingItem? replaceItem;
    ClothingItem? withItem;
    if (swap != null) {
      final rUid = swap['replaceUid'] as String? ?? '';
      final wUid = swap['withUid'] as String? ?? '';
      replaceItem = wardrobeProvider.allItems.cast<ClothingItem?>().firstWhere(
        (i) => i?.uid == rUid,
        orElse: () => null,
      );
      withItem = wardrobeProvider.allItems.cast<ClothingItem?>().firstWhere(
        (i) => i?.uid == wUid,
        orElse: () => null,
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  LucideIcons.sparkles,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'AI Stilist Değerlendirmesi',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(verdict),
            if (strengths.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...strengths.map(
                (s) => Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '• $s',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
            ],
            if (suggestion.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                suggestion,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            ],
            if (replaceItem != null && withItem != null) ...[
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: () async {
                  final updatedUids = currentOutfit.clothingItemUids
                      .map((u) => u == replaceItem!.uid ? withItem!.uid : u)
                      .toList();
                  currentOutfit.clothingItemUids = updatedUids;
                  await context.read<OutfitProvider>().updateOutfit(currentOutfit);
                  if (mounted) {
                    setState(() => _critique = null);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '${replaceItem!.name} → ${withItem!.name} değiştirildi ✓',
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(LucideIcons.repeat, size: 16),
                label: Text(
                  '${replaceItem.name} → ${withItem.name} Değiştir',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _runCritique(Outfit outfit) async {
    setState(() => _isCritiquing = true);
    try {
      final res = await ApiService.critiqueOutfit(
        outfitItemUids: outfit.clothingItemUids,
        occasion: outfit.occasion,
        season: outfit.season,
      );
      if (mounted) {
        setState(() => _critique = res);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('AI yorumu alınamadı: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isCritiquing = false);
    }
  }

  Future<void> _swapPiece(
    Outfit outfit,
    List<ClothingItem> currentItems,
    ClothingItem target,
  ) async {
    final replacement = await showPieceSwapSheet(
      context,
      currentPieces: currentItems,
      pieceToReplace: target,
      season: outfit.season,
      occasion: outfit.occasion,
    );
    if (replacement != null && mounted) {
      outfit.clothingItemUids = outfit.clothingItemUids
          .map((u) => u == target.uid ? replacement.uid : u)
          .toList();
      await context.read<OutfitProvider>().updateOutfit(outfit);
      if (mounted) {
        setState(() => _critique = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${replacement.name} ile değiştirildi ✓')),
        );
      }
    }
  }

  Future<void> _scheduleOnCalendar(Outfit outfit) async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date != null && mounted) {
      await context.read<CalendarProvider>().logOutfitForDate(date, outfit.uid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${date.day}/${date.month}/${date.year} tarihine planlandı ✓',
            ),
          ),
        );
      }
    }
  }

  Future<void> _pickFolder(Outfit outfit) async {
    final outfitProvider = context.read<OutfitProvider>();
    final wishlistUids = context.read<WardrobeProvider>().wishlistUids;
    final existingFolders = outfitProvider.foldersFor(wishlistUids);
    final controller = TextEditingController();

    final chosen = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Klasöre Taşı',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      decoration: const InputDecoration(
                        hintText: 'Yeni klasör adı...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      final name = controller.text.trim();
                      if (name.isNotEmpty) {
                        Navigator.pop(ctx, name);
                      }
                    },
                    child: const Text('Oluştur'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (outfit.folder != null)
                    ActionChip(
                      avatar: const Icon(LucideIcons.x, size: 14),
                      label: const Text('Klasörden Çıkar'),
                      onPressed: () => Navigator.pop(ctx, ''),
                    ),
                  ...existingFolders.map(
                    (f) => ChoiceChip(
                      label: Text(f),
                      selected: outfit.folder == f,
                      onSelected: (_) => Navigator.pop(ctx, f),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());

    if (chosen != null && mounted) {
      await outfitProvider.moveOutfitToFolder(outfit, chosen);
    }
  }

  Future<void> _exportCollage() async {
    try {
      await ExportService.exportAndShare(_collageKey);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Paylaşma hatası: $e')));
    }
  }

  void _shuffleVariation(Outfit outfit, List<ClothingItem> current) {
    final wardrobe = context.read<WardrobeProvider>();
    final unlocked = current
        .where((i) => !_lockedUids.contains(i.uid) && !i.isWishlist)
        .toList();
    if (unlocked.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Karıştırmak için en az 1 kilitsiz parça bırak'),
        ),
      );
      return;
    }

    HapticFeedback.lightImpact();
    final rng = Random();
    final working = List<ClothingItem>.from(current);
    final owned = wardrobe.ownedItems;

    for (final target in unlocked) {
      final swaps = OutfitScoringService.findBestSwaps(
        currentPieces: working,
        pieceToReplace: target,
        ownedItems: owned,
        season: outfit.season,
        occasion: outfit.occasion,
        limit: 4,
      );
      if (swaps.isNotEmpty) {
        final pick = swaps[rng.nextInt(swaps.length)].item;
        final idx = working.indexWhere((p) => p.uid == target.uid);
        if (idx >= 0) working[idx] = pick;
      }
    }

    final breakdown = OutfitScoringService.evaluate(
      pieces: working,
      season: outfit.season,
      occasion: outfit.occasion,
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SuggestionDetailScreen(
          pieces: working,
          displayScore: breakdown.displayScore,
          breakdown: breakdown,
          occasion: outfit.occasion,
          season: outfit.season,
        ),
      ),
    );
  }

  void _confirmDelete(Outfit outfit) {
    HapticFeedback.mediumImpact();
    final outfitProvider = context.read<OutfitProvider>();
    final messenger = ScaffoldMessenger.of(context);
    outfitProvider.deleteOutfitWithUndo(outfit);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text('"${outfit.name}" silindi'),
        action: SnackBarAction(
          label: 'Geri Al',
          onPressed: () => outfitProvider.restorePendingOutfit(outfit.uid),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Chip(avatar: Icon(icon, size: 18), label: Text(label));
  }
}
