import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/clothing_item.dart';
import '../../providers/outfit_provider.dart';
import '../../services/color_harmony_service.dart';
import '../../widgets/outfit_collage.dart';
import '../wardrobe/clothing_detail_screen.dart';

/// Kaydedilmemiş bir kombin önerisinin detay ekranı.
/// OutfitDetailScreen'e benzer ama "Bugün Giydim" yerine "Kombini Kaydet" var.
class SuggestionDetailScreen extends StatelessWidget {
  final List<ClothingItem> pieces;
  final int displayScore;
  final String? occasion;
  final String? season;

  const SuggestionDetailScreen({
    super.key,
    required this.pieces,
    required this.displayScore,
    this.occasion,
    this.season,
  });

  @override
  Widget build(BuildContext context) {
    final harmonyText = ColorHarmonyService.describeHarmony(displayScore);

    return Scaffold(
      appBar: AppBar(title: const Text('Kombin Önerisi')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Kolaj
            OutfitCollage(items: pieces, height: 320),

            const SizedBox(height: 16),

            // Puan
            Row(
              children: [
                Text(
                  harmonyText,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                _ScoreBadge(score: displayScore),
              ],
            ),

            const SizedBox(height: 16),

            // Parçalara tıklanabilir liste
            Text('Parçalar', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: pieces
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

            const SizedBox(height: 16),

            // Detaylar
            if (occasion != null)
              Chip(
                avatar: const Icon(Icons.event, size: 18),
                label: Text(occasion!),
              ),
            if (season != null)
              Chip(
                avatar: const Icon(Icons.wb_sunny, size: 18),
                label: Text(season!),
              ),

            const SizedBox(height: 16),

            // Renk paleti
            Text('Renk Paleti', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: pieces.expand((p) => p.colors).map((c) {
                final colorValue = int.tryParse('FF${c.hex}', radix: 16);
                final color = colorValue != null
                    ? Color(colorValue)
                    : Colors.grey;
                return Chip(
                  avatar: CircleAvatar(backgroundColor: color, radius: 10),
                  label: Text(c.name),
                  visualDensity: VisualDensity.compact,
                );
              }).toList(),
            ),

            const SizedBox(height: 24),

            // Kombini kaydet butonu
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _save(context),
                icon: const Icon(Icons.save),
                label: const Text('Kombini Kaydet'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save(BuildContext context) async {
    final provider = context.read<OutfitProvider>();
    await provider.createOutfit(
      name: 'Akıllı Öneri',
      clothingItemUids: pieces.map((p) => p.uid).toList(),
      occasion: occasion,
      season: season,
    );

    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Kombin kaydedildi ✓')));
      Navigator.pop(context);
    }
  }
}

class _ScoreBadge extends StatelessWidget {
  final int score;

  const _ScoreBadge({required this.score});

  @override
  Widget build(BuildContext context) {
    final color = score >= 70
        ? Colors.green
        : score >= 50
        ? Colors.orange
        : Colors.red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        '$score/100',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }
}
