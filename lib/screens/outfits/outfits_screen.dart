import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../models/outfit.dart';
import '../../models/clothing_item.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/mannequin_preview_dialog.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';
import '../../widgets/skeleton_grid.dart';
import 'calendar_tab.dart';
import 'create_outfit_screen.dart';
import 'outfit_detail_screen.dart';
import 'recreate_outfit_screen.dart';
import 'smart_suggest_screen.dart';
import 'voice_stylist_screen.dart';

class OutfitsScreen extends StatelessWidget {
  const OutfitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OutfitProvider>();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Kombinlerim'),
          actions: [
            IconButton(
              icon: const Icon(LucideIcons.imagePlus),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const RecreateOutfitScreen(),
                  ),
                );
              },
              tooltip: 'Fotoğraftan Kombin Kur',
            ),
            IconButton(
              icon: const Icon(LucideIcons.mic),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const VoiceStylistScreen(),
                  ),
                );
              },
              tooltip: 'Sesli Stilist',
            ),
            IconButton(
              icon: const Icon(LucideIcons.sparkles),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SmartSuggestScreen()),
                );
              },
              tooltip: 'Akıllı Öneri',
            ),
            IconButton(
              icon: const Icon(LucideIcons.shuffle),
              onPressed: () => _generateRandom(context),
              tooltip: 'Rastgele Kombin',
            ),
            IconButton(
              icon: provider.showFavoritesOnly
                  ? const Icon(LucideIcons.heart, color: Colors.red)
                  : const Icon(LucideIcons.heart),
              onPressed: () {
                provider.setShowFavoritesOnly(!provider.showFavoritesOnly);
              },
              tooltip: 'Favoriler',
            ),
            if (provider.hasActiveFilters)
              IconButton(
                icon: const Icon(LucideIcons.filterX),
                onPressed: () => provider.clearFilters(),
                tooltip: 'Filtreleri Temizle',
              ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Kombinler'),
              Tab(text: 'Takvim'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CreateOutfitScreen()),
            );
          },
          icon: const Icon(LucideIcons.plus),
          label: const Text('Yeni Kombin'),
        ),
        body: TabBarView(
          children: [
            Column(
              children: [
                const _FolderChips(),
                _FilterChips(),
                const Expanded(child: _OutfitList()),
              ],
            ),
            const CalendarTab(),
          ],
        ),
      ),
    );
  }

  void _generateRandom(BuildContext context) {
    final outfitProvider = context.read<OutfitProvider>();
    final wardrobeProvider = context.read<WardrobeProvider>();

    final randomOutfit = outfitProvider.generateRandomOutfit(
      wardrobeProvider.ownedItems,
    );

    if (randomOutfit == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Rastgele kombin oluşturmak için en az bir üst ve bir alt giyim gerekli',
          ),
        ),
      );
      return;
    }

    final items = wardrobeProvider.getItemsByUids(
      randomOutfit.clothingItemUids,
    );
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _RandomOutfitSheet(
        outfit: randomOutfit,
        items: items,
        onSave: () async {
          await outfitProvider.createOutfit(
            name: 'Rastgele Kombin',
            clothingItemUids: randomOutfit.clothingItemUids,
          );
          if (context.mounted) {
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Kombin kaydedildi ✓')),
            );
          }
        },
        onShuffle: () {
          Navigator.pop(ctx);
          _generateRandom(context);
        },
      ),
    );
  }
}

class _FolderChips extends StatefulWidget {
  const _FolderChips();

  @override
  State<_FolderChips> createState() => _FolderChipsState();
}

class _FolderChipsState extends State<_FolderChips> {
  bool _organizing = false;

  @override
  Widget build(BuildContext context) {
    final outfitProvider = context.watch<OutfitProvider>();
    final wishlistUids = context.watch<WardrobeProvider>().wishlistUids;
    final folders = outfitProvider.foldersFor(wishlistUids);
    final hasUnfoldered = outfitProvider
        .allRegularOutfits(wishlistUids)
        .any((o) => o.folder == null || o.folder!.trim().isEmpty);

    if (folders.isEmpty && !hasUnfoldered) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              avatar: const Icon(LucideIcons.folderOpen, size: 14),
              label: const Text('Tüm Klasörler'),
              selected: outfitProvider.filterFolder == null,
              onSelected: (_) => outfitProvider.setFilterFolder(null),
            ),
          ),
          ...folders.map(
            (folder) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onLongPress: () => _renameFolderDialog(context, folder),
                child: ChoiceChip(
                  avatar: const Icon(LucideIcons.folder, size: 14),
                  label: Text(folder),
                  selected: outfitProvider.filterFolder == folder,
                  onSelected: (_) {
                    outfitProvider.setFilterFolder(
                      outfitProvider.filterFolder == folder ? null : folder,
                    );
                  },
                ),
              ),
            ),
          ),
          if (hasUnfoldered)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                avatar: _organizing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.sparkles, size: 14),
                label: Text(
                  _organizing ? 'Klasörleniyor...' : 'AI ile Klasörle',
                ),
                onPressed: _organizing ? null : _organizeWithAi,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _organizeWithAi() async {
    setState(() => _organizing = true);
    try {
      final res = await ApiService.organizeFolders();
      if (!mounted) return;
      await context.read<OutfitProvider>().loadOutfits();
      if (!mounted) return;
      final updated = (res['updated'] as num?)?.toInt() ?? 0;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            updated > 0
                ? '$updated kombin klasörlere yerleştirildi ✓ (Ad değiştirmek için klasöre basılı tut)'
                : 'Klasörlenecek yeni kombin bulunamadı',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Klasörleme hatası: $e')),
      );
    } finally {
      if (mounted) setState(() => _organizing = false);
    }
  }

  Future<void> _renameFolderDialog(BuildContext context, String oldName) async {
    final controller = TextEditingController(text: oldName);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Klasörü Yeniden Adlandır'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Yeni klasör adı'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (newName != null &&
        newName.isNotEmpty &&
        newName != oldName &&
        context.mounted) {
      await context.read<OutfitProvider>().renameFolder(oldName, newName);
    }
  }
}

class _FilterChips extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OutfitProvider>();

    return SizedBox(
      height: 50,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          // Kullanım / Occasion filtreleri
          ...Occasions.all.map(
            (occasion) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(occasion),
                selected: provider.filterOccasion == occasion,
                onSelected: (_) {
                  provider.setFilterOccasion(
                    provider.filterOccasion == occasion ? null : occasion,
                  );
                },
              ),
            ),
          ),
          // Ayırıcı
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: VerticalDivider(
              width: 1,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          // Mevsim filtreleri
          ...Seasons.all.map(
            (season) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(season),
                selected: provider.filterSeason == season,
                onSelected: (_) {
                  provider.setFilterSeason(
                    provider.filterSeason == season ? null : season,
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OutfitList extends StatelessWidget {
  const _OutfitList();

  @override
  Widget build(BuildContext context) {
    final wardrobeProvider = context.watch<WardrobeProvider>();
    final outfitProvider = context.watch<OutfitProvider>();
    if (outfitProvider.isLoading) {
      return const SkeletonGrid(itemCount: 6, childAspectRatio: 0.50);
    }
    final outfits = outfitProvider.regularOutfits(
      wardrobeProvider.wishlistUids,
    );

    if (outfits.isEmpty) {
      final hasFilters = context.read<OutfitProvider>().hasActiveFilters;
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              hasFilters ? LucideIcons.filterX : LucideIcons.sparkles,
              size: 80,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              hasFilters
                  ? 'Filtrelerle eşleşen kombin yok'
                  : 'Henüz kombin yok',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hasFilters
                  ? 'Filtreleri değiştirmeyi dene'
                  : 'İlk kombinini oluşturmak için butona bas',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final crossAxisCount = w >= 1100
            ? 5
            : w >= 840
            ? 4
            : w >= 600
            ? 3
            : 2;
        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: 0.50,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: outfits.length,
          itemBuilder: (context, index) {
            final outfit = outfits[index];
            final items = wardrobeProvider.getItemsByUids(
              outfit.clothingItemUids,
            );
            return _OutfitCard(outfit: outfit, items: items);
          },
        );
      },
    );
  }
}

class _OutfitCard extends StatefulWidget {
  final Outfit outfit;
  final List<ClothingItem> items;

  const _OutfitCard({required this.outfit, required this.items});

  @override
  State<_OutfitCard> createState() => _OutfitCardState();
}

class _OutfitCardState extends State<_OutfitCard> {
  bool _preferLayout = false;

  Future<void> _regenerateMannequin() async {
    final approved = await showMannequinPreviewDialog(
      context,
      pieces: widget.items,
      occasion: widget.outfit.occasion,
      season: widget.outfit.season,
    );
    if (approved != null && mounted) {
      await context.read<OutfitProvider>().setMannequinImage(
        widget.outfit,
        approved,
      );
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
        icon: Icon(icon, size: 15, color: Colors.white),
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final outfit = widget.outfit;
    final items = widget.items;
    final hasMannequin =
        outfit.mannequinImagePath != null &&
        outfit.mannequinImagePath!.isNotEmpty;
    final showingMannequin = hasMannequin && !_preferLayout;

    final meta = [
      if (outfit.folder != null) outfit.folder!,
      if (outfit.occasion != null) outfit.occasion!,
      if (outfit.season != null) outfit.season!,
    ].join(' • ');

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => OutfitDetailScreen(outfit: outfit),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Dikey manken / lookbook kolaj önizleme
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  showingMannequin
                      ? ServerImage(
                          imagePath: outfit.mannequinImagePath!,
                          fit: BoxFit.cover,
                        )
                      : OutfitCollage(items: items, height: null),
                  if (hasMannequin)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: _overlayIconButton(
                        icon: showingMannequin
                            ? LucideIcons.layoutGrid
                            : LucideIcons.shirt,
                        tooltip: showingMannequin
                            ? 'Kolaj görünümüne geç'
                            : 'Manken görünümüne geç',
                        onPressed: () =>
                            setState(() => _preferLayout = !_preferLayout),
                      ),
                    ),
                  if (showingMannequin)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: _overlayIconButton(
                        icon: LucideIcons.refreshCw,
                        tooltip: 'Mankeni Yeniden Oluştur',
                        onPressed: _regenerateMannequin,
                      ),
                    ),
                ],
              ),
            ),

            // Kompakt alt bilgi
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    outfit.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (outfit.rating > 0 || outfit.isFavorite) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (outfit.rating > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(
                              5,
                              (i) => Icon(
                                i < outfit.rating
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                size: 13,
                                color: i < outfit.rating
                                    ? Colors.amber
                                    : Theme.of(context)
                                        .colorScheme
                                        .outlineVariant,
                              ),
                            ),
                          ),
                        const Spacer(),
                        if (outfit.isFavorite)
                          const Icon(
                            LucideIcons.heart,
                            color: Colors.red,
                            size: 16,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RandomOutfitSheet extends StatelessWidget {
  final Outfit outfit;
  final List<ClothingItem> items;
  final VoidCallback onSave;
  final VoidCallback onShuffle;

  const _RandomOutfitSheet({
    required this.outfit,
    required this.items,
    required this.onSave,
    required this.onShuffle,
  });

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Rastgele Kombin 🎲',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Expanded(
              child: GridView.builder(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ServerImage(
                          imagePath: item.imagePath,
                          fit: BoxFit.cover,
                        ),
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: Container(
                            color: Colors.black54,
                            padding: const EdgeInsets.all(6),
                            child: Text(
                              item.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onShuffle,
                      icon: const Icon(LucideIcons.shuffle),
                      label: const Text('Tekrar Karıştır'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onSave,
                      icon: const Icon(LucideIcons.save),
                      label: const Text('Kaydet'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
