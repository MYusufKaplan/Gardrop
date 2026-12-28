import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../models/clothing_item.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/outfit_suggestion_service.dart';
import '../../services/wishlist_score_service.dart';
import '../../utils/currency_format.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';
import '../outfits/create_outfit_screen.dart';
import '../outfits/outfit_detail_screen.dart';
import '../outfits/smart_suggest_screen.dart';
import 'edit_item_screen.dart';

class ClothingDetailScreen extends StatelessWidget {
  final ClothingItem item;

  const ClothingDetailScreen({super.key, required this.item});

  void _openZoomDialog(BuildContext context, String imagePath, String title) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.transparent,
        child: Stack(
          fit: StackFit.expand,
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Center(
                child: ServerImage(
                  imagePath: imagePath,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned(
              top: MediaQuery.of(ctx).padding.top + 12,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  GardropFrostedIconButton(
                    icon: LucideIcons.x,
                    tooltip: 'Kapat',
                    onPressed: () => Navigator.pop(ctx),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final provider = context.watch<WardrobeProvider>();
    final outfitProvider = context.watch<OutfitProvider>();
    final currentItem = provider.allItems.firstWhere(
      (i) => i.id == item.id,
      orElse: () => item,
    );

    final matchingOutfits = outfitProvider.outfitsForItem(
      currentItem.uid,
      provider.wishlistUids,
    );

    final cpw = (!currentItem.isWishlist &&
            currentItem.price != null &&
            currentItem.price! > 0 &&
            currentItem.timesWorn > 0)
        ? currentItem.price! / currentItem.timesWorn
        : null;

    final categoryEyebrow = [
      currentItem.category,
      if (currentItem.subCategory != null) currentItem.subCategory!,
    ].join(' • ');

    final hasAttributes = currentItem.patterns.isNotEmpty ||
        (currentItem.fit?.isNotEmpty ?? false) ||
        (currentItem.fabric?.isNotEmpty ?? false) ||
        (currentItem.brand?.isNotEmpty ?? false) ||
        currentItem.seasons.isNotEmpty ||
        currentItem.occasions.isNotEmpty;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 370,
            pinned: true,
            automaticallyImplyLeading: false,
            backgroundColor: GardropStudioWell.defaultColor(context),
            surfaceTintColor: Colors.transparent,
            leadingWidth: 60,
            leading: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Center(
                child: GardropFrostedIconButton(
                  icon: LucideIcons.arrowLeft,
                  tooltip: 'Geri',
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
            ),
            actions: [
              Center(
                child: GardropFrostedIconButton(
                  icon: LucideIcons.pencil,
                  tooltip: 'Düzenle',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => EditItemScreen(item: currentItem),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              Center(
                child: GardropFrostedIconButton(
                  icon: currentItem.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  iconColor: currentItem.isFavorite
                      ? const Color(0xFFE06C6C)
                      : Colors.white,
                  tooltip: 'Favori',
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    provider.toggleFavorite(currentItem);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Center(
                child: PopupMenuButton<String>(
                  tooltip: 'Daha fazla',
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
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.52),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.moreVertical,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: GestureDetector(
                onTap: () => _openZoomDialog(
                  context,
                  currentItem.imagePath,
                  currentItem.name,
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: 'clothing-${currentItem.uid}',
                      child: GardropStudioWell(
                        radius: 0,
                        padding: EdgeInsets.fromLTRB(
                          24,
                          MediaQuery.of(context).padding.top + 56,
                          24,
                          20,
                        ),
                        child: ServerImage(
                          imagePath: currentItem.imagePath,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 14,
                      bottom: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.maximize2,
                              size: 12,
                              color: Colors.white,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Yakınlaştır',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Eyebrow + Editorial Title
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              categoryEyebrow.toUpperCase(),
                              style: tt.labelSmall?.copyWith(
                                color: cs.onSurfaceVariant,
                                letterSpacing: 0.9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              currentItem.name,
                              style: GardropTypography.editorial(
                                context,
                                fontSize: 25,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (currentItem.isWishlist)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: cs.secondaryContainer.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: cs.secondary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.shoppingBag,
                                size: 13,
                                color: cs.secondary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Wishlist',
                                style: tt.labelSmall?.copyWith(
                                  color: cs.secondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Quick Glance Metric Strip
                  if (!currentItem.isWishlist || currentItem.price != null) ...[
                    Row(
                      children: [
                        if (!currentItem.isWishlist)
                          Expanded(
                            child: _MetricTile(
                              label: 'Giyilme',
                              value: '${currentItem.timesWorn} kez',
                            ),
                          ),
                        if (!currentItem.isWishlist &&
                            currentItem.price != null)
                          const SizedBox(width: 8),
                        if (currentItem.price != null)
                          Expanded(
                            child: _MetricTile(
                              label: 'Fiyat',
                              value: formatTry(currentItem.price!),
                            ),
                          ),
                        if (cpw != null) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: _MetricTile(
                              label: 'Giyim Başına',
                              value: formatTry(cpw, decimals: 1),
                              accent: cs.tertiary,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Color DNA
                  if (currentItem.colors.isNotEmpty) ...[
                    GardropSectionCard(
                      title: 'Renk DNA\'sı',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              height: 10,
                              child: Row(
                                children: currentItem.colors.map((c) {
                                  final v = int.tryParse(
                                    'FF${c.hex.replaceAll('#', '')}',
                                    radix: 16,
                                  );
                                  final hasPct = currentItem.colors.any(
                                    (x) => (x.percentage ?? 0) > 0,
                                  );
                                  return Expanded(
                                    flex: hasPct
                                        ? (c.percentage ?? 1).clamp(1, 100)
                                        : 1,
                                    child: Container(
                                      color: v != null ? Color(v) : Colors.grey,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: currentItem.colors.map((c) {
                              final hex = c.hex.replaceAll('#', '');
                              final v = int.tryParse('FF$hex', radix: 16);
                              final roleLabel = c.roleLabelTr;
                              final pctLabel =
                                  c.percentage != null ? ' %${c.percentage}' : '';
                              final label = roleLabel != null
                                  ? '$roleLabel • ${c.name}$pctLabel'
                                  : '${c.name}$pctLabel';
                              return Chip(
                                avatar: CircleAvatar(
                                  backgroundColor:
                                      v != null ? Color(v) : Colors.grey,
                                ),
                                label: Text(label),
                                visualDensity: VisualDensity.compact,
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Attributes Card
                  if (hasAttributes) ...[
                    GardropSectionCard(
                      title: 'Detaylar',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _DetailRow(label: 'Marka', value: currentItem.brand),
                          _DetailRow(label: 'Kesim', value: currentItem.fit),
                          _DetailRow(label: 'Kumaş', value: currentItem.fabric),
                          _DetailRow(
                            label: 'Desen',
                            value: currentItem.patterns.isNotEmpty
                                ? currentItem.patterns.join(', ')
                                : null,
                          ),
                          if (currentItem.seasons.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: currentItem.seasons
                                  .map(
                                    (s) => Chip(
                                      avatar: Icon(
                                        LucideIcons.sun,
                                        size: 13,
                                        color: cs.onSurfaceVariant,
                                      ),
                                      label: Text(s),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                          if (currentItem.occasions.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: currentItem.occasions
                                  .map(
                                    (o) => Chip(
                                      label: Text(o),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (currentItem.notes != null &&
                      currentItem.notes!.isNotEmpty) ...[
                    GardropSectionCard(
                      title: 'Notlar',
                      child: Text(
                        currentItem.notes!,
                        style: tt.bodyMedium?.copyWith(height: 1.45),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (currentItem.isWishlist)
                    _WishlistSection(
                      item: currentItem,
                      provider: provider,
                      outfitProvider: outfitProvider,
                    )
                  else if (matchingOutfits.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Bu Parçanın Geçtiği Kombinler (${matchingOutfits.length})',
                      style: tt.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 242,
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
                            child: Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          OutfitDetailScreen(outfit: o),
                                    ),
                                  );
                                },
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(14),
                                        child: (o.mannequinImagePath != null &&
                                                o.mannequinImagePath!
                                                    .isNotEmpty)
                                            ? ServerImage(
                                                imagePath:
                                                    o.mannequinImagePath!,
                                                thumbnail: true,
                                                fit: BoxFit.cover,
                                              )
                                            : OutfitCollage(
                                                items: oPieces,
                                                height: null,
                                              ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      o.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: tt.labelMedium?.copyWith(
                                        color: cs.onSurface,
                                      ),
                                    ),
                                    if (o.rating > 0)
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.star_rounded,
                                            size: 12,
                                            color: Color(0xFFC2A679),
                                          ),
                                          const SizedBox(width: 2),
                                          Text(
                                            '${o.rating}/5',
                                            style: tt.labelSmall?.copyWith(
                                              color: cs.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: currentItem.isWishlist
          ? GardropBottomActionBar(
              secondary: OutlinedButton.icon(
                onPressed: () =>
                    _showPurchaseDialog(context, currentItem, provider),
                icon: const Icon(LucideIcons.checkCircle, size: 16),
                label: const Text(
                  'Satın Aldım',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              primary: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: cs.secondary,
                  foregroundColor: cs.onSecondary,
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SmartSuggestScreen(
                        pinnedItem: currentItem,
                        wishlistMode: true,
                      ),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.sparkles, size: 17),
                label: const Text('Kombinleri Dene'),
              ),
            )
          : GardropBottomActionBar(
              secondary: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: cs.secondaryContainer.withValues(alpha: 0.6),
                  foregroundColor: cs.onSecondaryContainer,
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SmartSuggestScreen(
                        pinnedItem: currentItem,
                      ),
                    ),
                  );
                },
                icon: Icon(LucideIcons.sparkles, size: 16, color: cs.secondary),
                label: const Text(
                  'Kombin Öner',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              primary: FilledButton.icon(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  provider.incrementWorn(currentItem);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Giyilme sayısı güncellendi'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.shirt, size: 17),
                label: const Text('Bugün Giydim'),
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

  static Future<void> _showPurchaseDialog(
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
              'Gardırobuna eklendi — puanladığın kombinler artık Kombinler sekmesinde',
            ),
          ),
        );
      }
    }
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? accent;

  const _MetricTile({
    required this.label,
    required this.value,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: GardropStudioWell.defaultColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: accent ?? cs.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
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
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value!,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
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
    final cs = Theme.of(context).colorScheme;
    final scorecard = WishlistScoreService.evaluate(
      item: item,
      allOutfits: outfitProvider.allOutfits,
    );
    final ratedOutfits = outfitProvider
        .wishlistOutfitsFor(item.uid)
        .where((o) => o.rating > 0)
        .toList();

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
        ? cs.onSurfaceVariant
        : scorecard.finalScore >= 80
        ? GardropColors.success(context)
        : scorecard.finalScore >= 60
        ? cs.tertiary
        : scorecard.finalScore >= 40
        ? GardropColors.warning(context)
        : cs.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (highScoreUnlocked > 0) ...[
          GardropSectionCard(
            color: cs.secondaryContainer.withValues(alpha: 0.42),
            borderColor: cs.secondary.withValues(alpha: 0.28),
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
            child: Row(
              children: [
                Icon(LucideIcons.sparkles, color: cs.secondary, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$highScoreUnlocked+ yüksek puanlı kombin açıyor',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        'Dolabınla uyumlu eşleşmeleri puanlamaya hazır',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: cs.secondary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        GardropSectionCard(
          title: 'Alınmaya Değer mi?',
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: scoreColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scoreColor.withValues(alpha: 0.4)),
            ),
            child: Text(
              scorecard.ratedCount == 0 ? '—' : '${scorecard.finalScore}/100',
              style: TextStyle(
                color: scoreColor,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                scorecard.verdictLabel,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scoreColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      label: 'Giyilebilir Kombin',
                      value: '${scorecard.ratedCount}',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetricTile(
                      label: 'Ort. Puan',
                      value: scorecard.ratedCount > 0
                          ? '${scorecard.averageRating.toStringAsFixed(1)}/5'
                          : '—',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetricTile(
                      label: 'Kombin Başı',
                      value: scorecard.costPerOutfit != null
                          ? formatTry(scorecard.costPerOutfit!)
                          : '—',
                    ),
                  ),
                ],
              ),
              if (scorecard.ratedCount > 0) ...[
                const SizedBox(height: 14),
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
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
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
          icon: const Icon(LucideIcons.plus, size: 16),
          label: const Text('Manuel Deneme Kombini Oluştur'),
        ),
        if (ratedOutfits.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Puanlanan Deneme Kombinleri (${ratedOutfits.length})',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          ...ratedOutfits.map((outfit) {
            final pieces = provider.getItemsByUids(outfit.clothingItemUids);
            return GardropSectionCard(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(8),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => OutfitDetailScreen(outfit: outfit),
                  ),
                );
              },
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    height: 60,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: OutfitCollage(items: pieces, height: 60),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          outfit.name,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Row(
                          children: List.generate(
                            5,
                            (i) => Icon(
                              i < outfit.rating
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              size: 14,
                              color: i < outfit.rating
                                  ? const Color(0xFFC2A679)
                                  : cs.outlineVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ),
            );
          }),
        ],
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
    final cs = Theme.of(context).colorScheme;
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
            minHeight: 5,
            color: cs.secondary,
            backgroundColor: cs.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ],
    );
  }
}
