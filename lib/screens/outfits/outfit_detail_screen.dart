import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/outfit.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/export_service.dart';
import '../../widgets/outfit_collage.dart';
import '../wardrobe/clothing_detail_screen.dart';
import 'edit_outfit_screen.dart';

class OutfitDetailScreen extends StatefulWidget {
  final Outfit outfit;

  const OutfitDetailScreen({super.key, required this.outfit});

  @override
  State<OutfitDetailScreen> createState() => _OutfitDetailScreenState();
}

class _OutfitDetailScreenState extends State<OutfitDetailScreen> {
  final _collageKey = GlobalKey();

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

    return Scaffold(
      appBar: AppBar(
        title: Text(currentOutfit.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: _exportCollage,
            tooltip: 'Paylaş',
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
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
              currentOutfit.isFavorite ? Icons.favorite : Icons.favorite_border,
              color: currentOutfit.isFavorite ? Colors.red : null,
            ),
            onPressed: () => outfitProvider.toggleFavorite(currentOutfit),
            tooltip: 'Favori',
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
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
            // Kombin kolaj görünümü
            RepaintBoundary(
              key: _collageKey,
              child: OutfitCollage(items: items, height: 320),
            ),

            const SizedBox(height: 16),

            // Parçalara tıklanabilir liste
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: items
                  .map(
                    (item) => ActionChip(
                      avatar: ClipOval(
                        child: Image.file(
                          File(item.imagePath),
                          width: 24,
                          height: 24,
                          fit: BoxFit.cover,
                        ),
                      ),
                      label: Text(item.name),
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

            const SizedBox(height: 24),

            // Detaylar
            if (currentOutfit.occasion != null) ...[
              _InfoChip(icon: Icons.event, label: currentOutfit.occasion!),
              const SizedBox(height: 8),
            ],
            if (currentOutfit.season != null) ...[
              _InfoChip(icon: Icons.wb_sunny, label: currentOutfit.season!),
              const SizedBox(height: 8),
            ],

            const SizedBox(height: 16),

            // Puanlama
            Text('Puanla', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: List.generate(5, (index) {
                return IconButton(
                  icon: Icon(
                    index < currentOutfit.rating
                        ? Icons.star
                        : Icons.star_border,
                    color: Colors.amber,
                    size: 32,
                  ),
                  onPressed: () {
                    outfitProvider.rateOutfit(currentOutfit, index + 1);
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

            // Bugün giydim butonu
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  outfitProvider.incrementWorn(currentOutfit);
                  // Kıyafetlerin giyilme sayısını da artır
                  for (final item in items) {
                    wardrobeProvider.incrementWorn(item);
                  }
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
    );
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

  void _confirmDelete(Outfit outfit) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kombini Sil'),
        content: const Text(
          'Bu kombini silmek istediğinden emin misin? Kıyafetler silinmez.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () {
              context.read<OutfitProvider>().deleteOutfit(outfit);
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Sil'),
          ),
        ],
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
