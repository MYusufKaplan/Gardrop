import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/clothing_item.dart';
import '../../providers/wardrobe_provider.dart';
import 'edit_item_screen.dart';

class ClothingDetailScreen extends StatelessWidget {
  final ClothingItem item;

  const ClothingDetailScreen({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    // Watch for updates
    final provider = context.watch<WardrobeProvider>();
    final currentItem = provider.allItems.firstWhere(
      (i) => i.id == item.id,
      orElse: () => item,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(currentItem.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EditItemScreen(item: currentItem),
                ),
              );
            },
            tooltip: 'Düzenle',
          ),
          IconButton(
            icon: Icon(
              currentItem.isFavorite ? Icons.favorite : Icons.favorite_border,
              color: currentItem.isFavorite ? Colors.red : null,
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              provider.toggleFavorite(currentItem);
            },
            tooltip: 'Favori',
          ),
          PopupMenuButton<String>(
            onSelected: (value) =>
                _handleMenuAction(context, value, currentItem),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'archive',
                child: Text(
                  currentItem.isArchived ? 'Arşivden Çıkar' : 'Arşivle',
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Text('Sil', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Fotoğraf
            AspectRatio(
              aspectRatio: 1,
              child: Image.file(
                File(currentItem.imagePath),
                fit: BoxFit.cover,
                errorBuilder: (_, e, s) =>
                    const Center(child: Icon(Icons.broken_image, size: 80)),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // İsim ve kategori
                  Text(
                    currentItem.name,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      currentItem.category,
                      if (currentItem.subCategory != null)
                        currentItem.subCategory,
                    ].join(' • '),
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Renkler
                  if (currentItem.colors.isNotEmpty) ...[
                    Text(
                      'Renkler',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: currentItem.colors.map((clothingColor) {
                        final hex = clothingColor.hex;
                        final colorValue = int.tryParse('FF$hex', radix: 16);
                        final color = colorValue != null
                            ? Color(colorValue)
                            : null;
                        return Chip(
                          avatar: color != null
                              ? CircleAvatar(backgroundColor: color)
                              : null,
                          label: Text(clothingColor.name),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Detaylar
                  _DetailRow(
                    label: 'Desen',
                    value: currentItem.patterns.isNotEmpty
                        ? currentItem.patterns.join(', ')
                        : null,
                  ),
                  _DetailRow(label: 'Marka', value: currentItem.brand),
                  _DetailRow(
                    label: 'Mevsim',
                    value: currentItem.seasons.isNotEmpty
                        ? currentItem.seasons.join(', ')
                        : null,
                  ),
                  _DetailRow(
                    label: 'Kullanım',
                    value: currentItem.occasions.isNotEmpty
                        ? currentItem.occasions.join(', ')
                        : null,
                  ),
                  _DetailRow(
                    label: 'Fiyat',
                    value: currentItem.price != null
                        ? '₺${currentItem.price!.toStringAsFixed(2)}'
                        : null,
                  ),
                  _DetailRow(
                    label: 'Giyilme Sayısı',
                    value: '${currentItem.timesWorn}',
                  ),

                  const SizedBox(height: 16),

                  const SizedBox(height: 16),

                  // Notlar
                  if (currentItem.notes != null &&
                      currentItem.notes!.isNotEmpty) ...[
                    Text(
                      'Notlar',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(currentItem.notes!),
                  ],

                  const SizedBox(height: 24),

                  // Giydim butonu
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        provider.incrementWorn(currentItem);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Giyilme sayısı güncellendi ✓'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      },
                      icon: const Icon(Icons.checkroom),
                      label: const Text('Bugün Giydim'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleMenuAction(
    BuildContext context,
    String action,
    ClothingItem item,
  ) {
    final provider = context.read<WardrobeProvider>();

    switch (action) {
      case 'archive':
        provider.toggleArchive(item);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              item.isArchived ? 'Arşive taşındı' : 'Arşivden çıkarıldı',
            ),
          ),
        );
        break;
      case 'delete':
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Kıyafeti Sil'),
            content: const Text(
              'Bu kıyafeti silmek istediğinden emin misin? Bu işlem geri alınamaz.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('İptal'),
              ),
              TextButton(
                onPressed: () {
                  HapticFeedback.heavyImpact();
                  provider.deleteItem(item);
                  Navigator.pop(ctx);
                  Navigator.pop(context);
                },
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Sil'),
              ),
            ],
          ),
        );
        break;
    }
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String? value;

  const _DetailRow({required this.label, this.value});

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ),
          Expanded(child: Text(value!)),
        ],
      ),
    );
  }
}
