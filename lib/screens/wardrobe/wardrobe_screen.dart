import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../models/clothing_item.dart';
import '../../providers/wardrobe_provider.dart';
import 'clothing_detail_screen.dart';

class WardrobeScreen extends StatelessWidget {
  const WardrobeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gardırobum'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => _showSearch(context),
            tooltip: 'Ara',
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.filter_list),
            tooltip: 'Filtrele',
            onSelected: (value) {
              final provider = context.read<WardrobeProvider>();
              if (value == 'favorites') {
                provider.setShowFavoritesOnly(!provider.showFavoritesOnly);
              } else if (value == 'archived') {
                provider.setShowArchived(!provider.showArchived);
              }
            },
            itemBuilder: (context) {
              final provider = context.read<WardrobeProvider>();
              return [
                CheckedPopupMenuItem(
                  value: 'favorites',
                  checked: provider.showFavoritesOnly,
                  child: const Text('Sadece Favoriler'),
                ),
                CheckedPopupMenuItem(
                  value: 'archived',
                  checked: provider.showArchived,
                  child: const Text('Arşivlenmiş'),
                ),
              ];
            },
          ),
        ],
      ),
      body: Column(
        children: [
          _CategoryChips(),
          const Expanded(child: _ClothingGrid()),
        ],
      ),
    );
  }

  void _showSearch(BuildContext context) {
    showSearch(context: context, delegate: _ClothingSearchDelegate());
  }
}

class _CategoryChips extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WardrobeProvider>();

    return SizedBox(
      height: 50,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: const Text('Tümü'),
              selected: provider.selectedCategory == null,
              onSelected: (_) => provider.setCategory(null),
            ),
          ),
          ...Categories.all.map(
            (category) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(category),
                selected: provider.selectedCategory == category,
                onSelected: (_) => provider.setCategory(
                  provider.selectedCategory == category ? null : category,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClothingGrid extends StatelessWidget {
  const _ClothingGrid();

  @override
  Widget build(BuildContext context) {
    final items = context.watch<WardrobeProvider>().items;

    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.checkroom,
              size: 80,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              'Gardırobun boş',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'İlk kıyafetini eklemek için + butonuna bas',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.75,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) => _ClothingCard(item: items[index]),
    );
  }
}

class _ClothingCard extends StatelessWidget {
  final ClothingItem item;

  const _ClothingCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ClothingDetailScreen(item: item)),
        );
      },
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    File(item.imagePath),
                    fit: BoxFit.cover,
                    errorBuilder: (_, e, s) =>
                        const Center(child: Icon(Icons.broken_image, size: 40)),
                  ),
                  if (item.isFavorite)
                    const Positioned(
                      top: 4,
                      right: 4,
                      child: Icon(Icons.favorite, color: Colors.red, size: 18),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                item.name,
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClothingSearchDelegate extends SearchDelegate<ClothingItem?> {
  _ClothingSearchDelegate() : super(searchFieldLabel: 'Kıyafet ara...');

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      IconButton(icon: const Icon(Icons.clear), onPressed: () => query = ''),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () => close(context, null),
    );
  }

  @override
  Widget buildResults(BuildContext context) => _buildSearchResults(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildSearchResults(context);

  Widget _buildSearchResults(BuildContext context) {
    final provider = context.read<WardrobeProvider>();
    final allItems = provider.allItems.where((item) {
      if (query.isEmpty) return false;
      final q = query.toLowerCase();
      return item.name.toLowerCase().contains(q) ||
          item.category.toLowerCase().contains(q) ||
          (item.brand?.toLowerCase().contains(q) ?? false);
    }).toList();

    if (allItems.isEmpty) {
      return const Center(child: Text('Sonuç bulunamadı'));
    }

    return ListView.builder(
      itemCount: allItems.length,
      itemBuilder: (context, index) {
        final item = allItems[index];
        return ListTile(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              File(item.imagePath),
              width: 50,
              height: 50,
              fit: BoxFit.cover,
              errorBuilder: (_, e, s) => const Icon(Icons.broken_image),
            ),
          ),
          title: Text(item.name),
          subtitle: Text(item.category),
          onTap: () {
            close(context, item);
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ClothingDetailScreen(item: item),
              ),
            );
          },
        );
      },
    );
  }
}
