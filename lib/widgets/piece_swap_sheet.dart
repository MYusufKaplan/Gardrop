import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../design_system/gardrop_theme.dart';
import '../l10n/l10n_helper.dart';
import '../models/clothing_item.dart';
import '../providers/outfit_provider.dart';
import '../providers/wardrobe_provider.dart';
import '../services/outfit_scoring_service.dart';
import '../services/preference_learning_service.dart';
import 'server_image.dart';

/// Tek parça değişim modalı (#17): Seçilen parça yerine gardıroptan
/// en uyumlu ilk 5 alternatifi puanlarıyla gösterir.
Future<ClothingItem?> showPieceSwapSheet(
  BuildContext context, {
  required List<ClothingItem> currentPieces,
  required ClothingItem pieceToReplace,
  String? season,
  String? occasion,
}) {
  final wardrobe = context.read<WardrobeProvider>();
  final outfits = context.read<OutfitProvider>().allOutfits;
  final tasteProfile = PreferenceLearningService.buildProfile(
    outfits,
    wardrobe.allItems,
  );

  final swaps = OutfitScoringService.findBestSwaps(
    currentPieces: currentPieces,
    pieceToReplace: pieceToReplace,
    ownedItems: wardrobe.ownedItems,
    season: season,
    occasion: occasion,
    tasteProfile: tasteProfile,
    limit: 6,
  );

  return showModalBottomSheet<ClothingItem>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.repeat, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ctx.l10n.swapTitle(pieceToReplace.name),
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              ctx.l10n.swapSub(ctx.locTaxonomy(pieceToReplace.category)),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
            const SizedBox(height: 12),
            if (swaps.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(ctx.l10n.swapEmpty),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: swaps.length,
                  itemBuilder: (_, index) {
                    final cand = swaps[index];
                    final score = cand.breakdown.displayScore;
                    final color = score >= 75
                        ? GardropColors.success(context)
                        : score >= 55
                        ? GardropColors.warning(context)
                        : Theme.of(context).colorScheme.error;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: ServerImage(
                            imagePath: cand.item.imagePath,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                          ),
                        ),
                        title: Text(cand.item.name),
                        subtitle: cand.breakdown.highlights.isNotEmpty
                            ? Text(
                                cand.breakdown.highlights.first,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : Text(
                                ctx.locTaxonomy(
                                  cand.item.subCategory ?? cand.item.category,
                                ),
                              ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$score',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        onTap: () => Navigator.pop(ctx, cand.item),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
