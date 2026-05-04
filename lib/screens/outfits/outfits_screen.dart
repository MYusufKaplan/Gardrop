import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../models/outfit.dart';
import '../../models/clothing_item.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../widgets/outfit_collage.dart';
import 'create_outfit_screen.dart';
import 'outfit_detail_screen.dart';
import 'smart_suggest_screen.dart';

class OutfitsScreen extends StatelessWidget {
  const OutfitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OutfitProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kombinlerim'),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SmartSuggestScreen()),
              );
            },
            tooltip: 'Akıllı Öneri',
          ),
          IconButton(
            icon: const Icon(Icons.shuffle),
            onPressed: () => _generateRandom(context),
            tooltip: 'Rastgele Kombin',
          ),
          IconButton(
            icon: provider.showFavoritesOnly
                ? const Icon(Icons.favorite, color: Colors.red)
                : const Icon(Icons.favorite_border),
            onPressed: () {
              provider.setShowFavoritesOnly(!provider.showFavoritesOnly);
            },
            tooltip: 'Favoriler',
          ),
          if (provider.hasActiveFilters)
            IconButton(
              icon: const Icon(Icons.filter_alt_off),
              onPressed: () => provider.clearFilters(),
              tooltip: 'Filtreleri Temizle',
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const CreateOutfitScreen()));
        },
        icon: const Icon(Icons.add),
        label: const Text('Yeni Kombin'),
      ),
      body: Column(
        children: [
          _FilterChips(),
          const Expanded(child: _OutfitList()),
        ],
      ),
    );
  }

  void _generateRandom(BuildContext context) {
    final outfitProvider = context.read<OutfitProvider>();
    final wardrobeProvider = context.read<WardrobeProvider>();

    final randomOutfit = outfitProvider.generateRandomOutfit(
      wardrobeProvider.allItems,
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
    final outfits = context.watch<OutfitProvider>().outfits;
    final wardrobeProvider = context.watch<WardrobeProvider>();

    if (outfits.isEmpty) {
      final hasFilters = context.read<OutfitProvider>().hasActiveFilters;
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              hasFilters ? Icons.filter_alt : Icons.style,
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

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: outfits.length,
      itemBuilder: (context, index) {
        final outfit = outfits[index];
        final items = wardrobeProvider.getItemsByUids(outfit.clothingItemUids);
        return _OutfitCard(outfit: outfit, items: items);
      },
    );
  }
}

class _OutfitCard extends StatelessWidget {
  final Outfit outfit;
  final List<ClothingItem> items;

  const _OutfitCard({required this.outfit, required this.items});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Kolaj önizleme
            OutfitCollage(items: items, height: 180),

            // Bilgiler
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          outfit.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (outfit.occasion != null || outfit.season != null)
                          Text(
                            [
                              if (outfit.occasion != null) outfit.occasion!,
                              if (outfit.season != null) outfit.season!,
                            ].join(' • '),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.outline,
                                ),
                          ),
                      ],
                    ),
                  ),
                  if (outfit.rating > 0)
                    Row(
                      children: List.generate(
                        5,
                        (i) => Icon(
                          i < outfit.rating ? Icons.star : Icons.star_border,
                          size: 16,
                          color: Colors.amber,
                        ),
                      ),
                    ),
                  if (outfit.isFavorite)
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Icon(Icons.favorite, color: Colors.red, size: 20),
                    ),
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
                        Image.file(File(item.imagePath), fit: BoxFit.cover),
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
                      icon: const Icon(Icons.shuffle),
                      label: const Text('Tekrar Karıştır'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onSave,
                      icon: const Icon(Icons.save),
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
