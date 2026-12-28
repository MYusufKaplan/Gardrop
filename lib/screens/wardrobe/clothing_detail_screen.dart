import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../models/clothing_item.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/outfit_suggestion_service.dart';
import '../../services/wishlist_score_service.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';
import '../outfits/create_outfit_screen.dart';
import '../outfits/outfit_detail_screen.dart';
import '../outfits/smart_suggest_screen.dart';
import 'edit_item_screen.dart';

class ClothingDetailScreen extends StatelessWidget {
  final ClothingItem item;

  const ClothingDetailScreen({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    // Watch for updates
    final provider = context.watch<WardrobeProvider>();
    final outfitProvider = context.watch<OutfitProvider>();
    final currentItem = provider.allItems.firstWhere(
      (i) => i.id == item.id,
      orElse: () => item,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(currentItem.name),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.pencil),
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
              currentItem.isFavorite ? LucideIcons.heart : LucideIcons.heart,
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
              child: ServerImage(
                imagePath: currentItem.imagePath,
                fit: BoxFit.cover,
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // İsim ve kategori
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          currentItem.name,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      if (currentItem.isWishlist)
                        const Chip(
                          avatar: Icon(LucideIcons.shoppingBag, size: 16),
                          label: Text('Wishlist'),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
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
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        height: 12,
                        child: Row(
                          children: currentItem.colors.map((clothingColor) {
                            final colorValue = int.tryParse(
                              'FF${clothingColor.hex.replaceAll('#', '')}',
                              radix: 16,
                            );
                            final hasPct = currentItem.colors.any(
                              (c) => (c.percentage ?? 0) > 0,
                            );
                            final flex = hasPct
                                ? (clothingColor.percentage ?? 1).clamp(1, 100)
                                : 1;
                            return Expanded(
                              flex: flex,
                              child: Container(
                                color: colorValue != null
                                    ? Color(colorValue)
                                    : Colors.grey,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: currentItem.colors.map((clothingColor) {
                        final hex = clothingColor.hex.replaceAll('#', '');
                        final colorValue = int.tryParse('FF$hex', radix: 16);
                        final color = colorValue != null
                            ? Color(colorValue)
                            : null;
                        final roleLabel = clothingColor.roleLabelTr;
                        final pctLabel = clothingColor.percentage != null
                            ? ' %${clothingColor.percentage}'
                            : '';
                        final label = roleLabel != null
                            ? '$roleLabel • ${clothingColor.name}$pctLabel'
                            : '${clothingColor.name}$pctLabel';
                        return Chip(
                          avatar: color != null
                              ? CircleAvatar(backgroundColor: color)
                              : null,
                          label: Text(label),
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
                  _DetailRow(label: 'Kesim', value: currentItem.fit),
                  _DetailRow(label: 'Kumaş', value: currentItem.fabric),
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
                  if (!currentItem.isWishlist)
                    _DetailRow(
                      label: 'Giyilme Sayısı',
                      value: '${currentItem.timesWorn}',
                    ),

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

                  if (currentItem.isWishlist)
                    _WishlistSection(
                      item: currentItem,
                      provider: provider,
                      outfitProvider: outfitProvider,
                    )
                  else ...[
                    // #12 Bu Parçanın Geçtiği Kombinler
                    ...(() {
                      final matchingOutfits = outfitProvider.outfitsForItem(
                        currentItem.uid,
                        provider.wishlistUids,
                      );
                      if (matchingOutfits.isEmpty) {
                        return const <Widget>[];
                      }
                      return <Widget>[
                        Text(
                          'Bu Parçanın Geçtiği Kombinler (${matchingOutfits.length})',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 256,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: matchingOutfits.length,
                            itemBuilder: (context, index) {
                              final o = matchingOutfits[index];
                              final oPieces = provider.getItemsByUids(
                                o.clothingItemUids,
                              );
                              return SizedBox(
                                width: 136,
                                child: Card(
                                  margin: const EdgeInsets.only(right: 10),
                                  child: InkWell(
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              OutfitDetailScreen(outfit: o),
                                        ),
                                      );
                                    },
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        OutfitCollage(
                                          items: oPieces,
                                          height: 190,
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            8,
                                            6,
                                            8,
                                            4,
                                          ),
                                          child: Text(
                                            o.name,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.labelMedium,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (o.rating > 0)
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                            child: Row(
                                              children: List.generate(
                                                5,
                                                (i) => Icon(
                                                  i < o.rating
                                                      ? Icons.star_rounded
                                                      : Icons
                                                            .star_outline_rounded,
                                                  size: 12,
                                                  color: i < o.rating
                                                      ? Colors.amber
                                                      : Theme.of(context)
                                                            .colorScheme
                                                            .outlineVariant,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 20),
                      ];
                    })(),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  SmartSuggestScreen(pinnedItem: currentItem),
                            ),
                          );
                        },
                        icon: const Icon(LucideIcons.sparkles),
                        label: const Text('Bu Parçayla Kombin Öner'),
                      ),
                    ),
                    const SizedBox(height: 12),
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
                        icon: const Icon(LucideIcons.shirt),
                        label: const Text('Bugün Giydim'),
                      ),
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

  void _handleMenuAction(
    BuildContext context,
    String action,
    ClothingItem item,
  ) {
    final provider = context.read<WardrobeProvider>();

    switch (action) {
      case 'archive':
        HapticFeedback.lightImpact();
        provider.toggleArchive(item);
        final archivedNow = item.isArchived;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              archivedNow ? 'Arşive taşındı' : 'Arşivden çıkarıldı',
            ),
            action: SnackBarAction(
              label: 'Geri Al',
              onPressed: () => provider.toggleArchive(item),
            ),
          ),
        );
        break;
      case 'delete':
        HapticFeedback.mediumImpact();
        final messenger = ScaffoldMessenger.of(context);
        provider.deleteItemWithUndo(item);
        Navigator.pop(context);
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: Text('"${item.name}" silindi'),
            action: SnackBarAction(
              label: 'Geri Al',
              onPressed: () => provider.restorePendingItem(item.uid),
            ),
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

class _WishlistSection extends StatelessWidget {
  final ClothingItem item;
  final WardrobeProvider provider;
  final OutfitProvider outfitProvider;

  const _WishlistSection({
    required this.item,
    required this.provider,
    required this.outfitProvider,
  });

  @override
  Widget build(BuildContext context) {
    final scorecard = WishlistScoreService.evaluate(
      item: item,
      allOutfits: outfitProvider.allOutfits,
    );
    final ratedOutfits = outfitProvider
        .wishlistOutfitsFor(item.uid)
        .where((o) => o.rating > 0)
        .toList();

    // #31 Etki Önizlemesi: bu parça dolabınla kaç yeni yüksek puanlı kombin açar?
    final impactCandidates = OutfitSuggestionService.suggestOutfits(
      allItems: provider.ownedItems,
      pinnedItem: item,
      ratedOutfits: outfitProvider.allOutfits,
      count: 20,
    );
    final highScoreUnlocked = impactCandidates
        .where((s) => s.displayScore >= 75)
        .length;

    final scoreColor = scorecard.ratedCount == 0
        ? Theme.of(context).colorScheme.outline
        : scorecard.finalScore >= 80
        ? Colors.green
        : scorecard.finalScore >= 60
        ? Colors.teal
        : scorecard.finalScore >= 40
        ? Colors.orange
        : Colors.red;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Alınmaya Değer mi?',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: scoreColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: scoreColor.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        scorecard.ratedCount == 0
                            ? '—'
                            : '${scorecard.finalScore}/100',
                        style: TextStyle(
                          color: scoreColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  scorecard.verdictLabel,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scoreColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _ScoreMetric(
                        label: 'Giyilebilir Kombin',
                        value: '${scorecard.ratedCount}',
                      ),
                    ),
                    Expanded(
                      child: _ScoreMetric(
                        label: 'Ort. Puan',
                        value: scorecard.ratedCount > 0
                            ? '${scorecard.averageRating.toStringAsFixed(1)}/5'
                            : '—',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ScoreMetric(
                        label: 'Fiyat',
                        value: scorecard.price != null
                            ? '₺${scorecard.price!.toStringAsFixed(0)}'
                            : 'Girilmedi',
                      ),
                    ),
                    Expanded(
                      child: _ScoreMetric(
                        label: 'Kombin Başına',
                        value: scorecard.costPerOutfit != null
                            ? '₺${scorecard.costPerOutfit!.toStringAsFixed(0)}'
                            : '—',
                      ),
                    ),
                  ],
                ),
                if (scorecard.ratedCount > 0) ...[
                  const SizedBox(height: 16),
                  _ProgressMetric(
                    label: 'Kombin Çeşitliliği & Kalite (%60)',
                    value: scorecard.outfitPowerScore / 100.0,
                  ),
                  if (scorecard.costEfficiencyScore != null) ...[
                    const SizedBox(height: 8),
                    _ProgressMetric(
                      label: 'Fiyat Verimi (%40)',
                      value: scorecard.costEfficiencyScore! / 100.0,
                    ),
                  ] else ...[
                    const SizedBox(height: 8),
                    Text(
                      'Fiyat eklersen kombin başına maliyet verimi de hesaplanır.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (highScoreUnlocked > 0)
          Card(
            color: Theme.of(
              context,
            ).colorScheme.primaryContainer.withValues(alpha: 0.5),
            child: ListTile(
              leading: Icon(
                LucideIcons.sparkles,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(
                '$highScoreUnlocked+ yeni yüksek puanlı kombin açıyor (≥75)',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              subtitle: const Text('Mevcut dolabınla uyumlu eşleşmeler hazır'),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SmartSuggestScreen(
                      pinnedItem: item,
                      wishlistMode: true,
                    ),
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SmartSuggestScreen(
                  pinnedItem: item,
                  wishlistMode: true,
                ),
              ),
            );
          },
          icon: const Icon(LucideIcons.sparkles),
          label: const Text('Kombinleri Dene & Puanla'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CreateOutfitScreen(
                  initialItemUid: item.uid,
                  showRatingPicker: true,
                ),
              ),
            );
          },
          icon: const Icon(LucideIcons.plus),
          label: const Text('Manuel Kombin Oluştur'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => _showPurchaseDialog(context, item, provider),
          icon: const Icon(LucideIcons.checkCircle),
          label: const Text('Satın Aldım → Gardıroba Taşı'),
        ),
        if (ratedOutfits.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            'Puanlanan Deneme Kombinleri (${ratedOutfits.length})',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          ...ratedOutfits.map((outfit) {
            final pieces = provider.getItemsByUids(outfit.clothingItemUids);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                contentPadding: const EdgeInsets.all(8),
                leading: SizedBox(
                  width: 56,
                  height: 56,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: OutfitCollage(items: pieces, height: 56),
                  ),
                ),
                title: Text(outfit.name),
                subtitle: Row(
                  children: List.generate(
                    5,
                    (i) => Icon(
                      i < outfit.rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 16,
                      color: i < outfit.rating
                          ? Colors.amber
                          : Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                ),
                trailing: const Icon(LucideIcons.chevronRight, size: 16),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => OutfitDetailScreen(outfit: outfit),
                    ),
                  );
                },
              ),
            );
          }),
        ],
      ],
    );
  }

  Future<void> _showPurchaseDialog(
    BuildContext context,
    ClothingItem item,
    WardrobeProvider provider,
  ) async {
    final priceCtrl = TextEditingController(
      text: item.price != null ? item.price!.toStringAsFixed(0) : '',
    );
    DateTime pickedDate = DateTime.now();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Gardıroba Taşı'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Satın Alma Fiyatı (₺)',
                  prefixText: '₺ ',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.calendar),
                title: const Text('Satın Alma Tarihi'),
                subtitle: Text(
                  '${pickedDate.day}/${pickedDate.month}/${pickedDate.year}',
                ),
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: pickedDate,
                    firstDate: DateTime(2015),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setDialogState(() => pickedDate = d);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Taşı'),
            ),
          ],
        ),
      ),
    );
    final finalPrice = double.tryParse(priceCtrl.text.replaceAll(',', '.'));
    WidgetsBinding.instance.addPostFrameCallback((_) => priceCtrl.dispose());

    if (confirmed == true) {
      HapticFeedback.mediumImpact();
      await provider.markAsPurchased(
        item,
        finalPrice: finalPrice,
        purchaseDate: pickedDate,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Gardırobuna eklendi! Puanladığın kombinler artık Kombinlerim sekmesinde ✓',
            ),
          ),
        );
      }
    }
  }
}

class _ScoreMetric extends StatelessWidget {
  final String label;
  final String value;

  const _ScoreMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.outline,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _ProgressMetric extends StatelessWidget {
  final String label;
  final double value;

  const _ProgressMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodySmall),
            ),
            Text(
              '${(value * 100).round()}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 6,
          ),
        ),
      ],
    );
  }
}
