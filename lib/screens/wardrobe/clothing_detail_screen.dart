import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/outfit_scoring_service.dart';
import '../../services/outfit_suggestion_service.dart';
import '../../services/wishlist_score_service.dart';
import '../../utils/currency_format.dart';
import '../../widgets/hanger_peek_sheet.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';
import '../outfits/create_outfit_screen.dart';
import '../outfits/outfit_detail_screen.dart';
import '../outfits/smart_suggest_screen.dart';
import 'edit_item_screen.dart';

class ClothingDetailScreen extends StatefulWidget {
  final ClothingItem item;
  final List<ClothingItem>? railItems;

  const ClothingDetailScreen({
    super.key,
    required this.item,
    this.railItems,
  });

  /// Returns up to [limit] locally scored harmony matches across different
  /// categories from [ownedItems], preferring distinct categories.
  @visibleForTesting
  static List<ClothingItem> findBestMatches(
    ClothingItem anchor,
    List<ClothingItem> ownedItems, {
    int limit = 3,
  }) {
    final scored = <({ClothingItem item, int score})>[];
    for (final candidate in ownedItems) {
      if (candidate.uid == anchor.uid) continue;
      if (candidate.isWishlist || candidate.isArchived) continue;
      if (candidate.category == anchor.category) continue;
      if (OutfitScoringService.hasHardConflict([anchor, candidate])) continue;
      final score = OutfitScoringService.evaluate(
        pieces: [anchor, candidate],
      ).displayScore;
      scored.add((item: candidate, score: score));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));

    final picked = <ClothingItem>[];
    final usedCats = <String>{};
    for (final entry in scored) {
      if (picked.length >= limit) break;
      if (usedCats.add(entry.item.category)) {
        picked.add(entry.item);
      }
    }
    if (picked.length < limit) {
      for (final entry in scored) {
        if (picked.length >= limit) break;
        if (!picked.any((p) => p.uid == entry.item.uid)) {
          picked.add(entry.item);
        }
      }
    }
    return picked;
  }

  @override
  State<ClothingDetailScreen> createState() => _ClothingDetailScreenState();
}

class _ClothingDetailScreenState extends State<ClothingDetailScreen> {
  PageController? _pageController;
  late int _currentIndex;
  late List<String> _railUids;
  final Map<String, List<({ClothingItem item, int score})>> _matchesCache = {};
  int _lastOwnedSignature = -1;
  String? _stampedUid;
  Timer? _stampTimer;

  bool get _hasRail => _railUids.length > 1;

  @override
  void initState() {
    super.initState();
    final provided = widget.railItems;
    if (provided != null && provided.length > 1) {
      _railUids = provided.map((e) => e.uid).toList();
      final idx = _railUids.indexOf(widget.item.uid);
      _currentIndex = idx >= 0 ? idx : 0;
      _pageController = PageController(initialPage: _currentIndex);
    } else {
      _railUids = [widget.item.uid];
      _currentIndex = 0;
    }
  }

  @override
  void dispose() {
    _stampTimer?.cancel();
    _pageController?.dispose();
    super.dispose();
  }

  ClothingItem _resolveItem(WardrobeProvider provider, String uid) {
    for (final it in provider.allItems) {
      if (it.uid == uid) return it;
    }
    final provided = widget.railItems;
    if (provided != null) {
      for (final it in provided) {
        if (it.uid == uid) return it;
      }
    }
    return widget.item;
  }

  List<({ClothingItem item, int score})> _matchesFor(
    ClothingItem anchor,
    List<ClothingItem> ownedItems,
  ) {
    final sig = Object.hashAll(ownedItems.map((e) => e.uid));
    if (sig != _lastOwnedSignature) {
      _matchesCache.clear();
      _lastOwnedSignature = sig;
    }
    return _matchesCache.putIfAbsent(anchor.uid, () {
      final matched = ClothingDetailScreen.findBestMatches(anchor, ownedItems);
      return matched
          .map(
            (m) => (
              item: m,
              score: OutfitScoringService.evaluate(
                pieces: [anchor, m],
              ).displayScore,
            ),
          )
          .toList();
    });
  }

  void _goToPage(int index) {
    if (_pageController == null) return;
    if (index < 0 || index >= _railUids.length) return;
    HapticFeedback.selectionClick();
    _pageController!.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _triggerWornStamp(ClothingItem item, WardrobeProvider provider) {
    HapticFeedback.mediumImpact();
    provider.incrementWorn(item);
    _stampTimer?.cancel();
    setState(() => _stampedUid = item.uid);
    _stampTimer = Timer(const Duration(milliseconds: 950), () {
      if (mounted) setState(() => _stampedUid = null);
    });
  }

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
            SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    children: [
                      GardropFrostedIconButton(
                        icon: LucideIcons.x,
                        tooltip: ctx.l10n.commonClose,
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
    final provider = context.watch<WardrobeProvider>();
    final outfitProvider = context.watch<OutfitProvider>();
    final activeUid = _railUids[_currentIndex.clamp(0, _railUids.length - 1)];
    final activeItem = _resolveItem(provider, activeUid);

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: IconButton(
          tooltip: context.l10n.commonBack,
          icon: const Icon(LucideIcons.arrowLeft, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        centerTitle: false,
        titleSpacing: 0,
        title: _hasRail
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.l10n.detailRailLabel(
                      '${_currentIndex + 1}'.padLeft(2, '0'),
                      '${_railUids.length}'.padLeft(2, '0'),
                    ),
                    style: GardropTypography.eyebrow(
                      context,
                      fontSize: 10,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _RailNavButton(
                    icon: LucideIcons.arrowLeft,
                    tooltip: context.l10n.detailPrevPiece,
                    enabled: _currentIndex > 0,
                    onTap: () => _goToPage(_currentIndex - 1),
                  ),
                  const SizedBox(width: 4),
                  _RailNavButton(
                    icon: LucideIcons.arrowRight,
                    tooltip: context.l10n.detailNextPiece,
                    enabled: _currentIndex < _railUids.length - 1,
                    onTap: () => _goToPage(_currentIndex + 1),
                  ),
                ],
              )
            : Text(
                context.l10n.detailHeader,
                style: GardropTypography.eyebrow(context, fontSize: 10),
              ),
        actions: [
          IconButton(
            tooltip: context.l10n.commonEdit,
            icon: const Icon(LucideIcons.pencil, size: 18),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EditItemScreen(item: activeItem),
                ),
              );
            },
          ),
          IconButton(
            tooltip: context.l10n.commonFavorite,
            icon: Icon(
              activeItem.isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              size: 20,
              color: activeItem.isFavorite
                  ? GardropColors.darkError
                  : cs.onSurface,
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              provider.toggleFavorite(activeItem);
            },
          ),
          PopupMenuButton<String>(
            tooltip: context.l10n.commonMore,
            icon: const Icon(LucideIcons.moreVertical, size: 18),
            onSelected: (value) => _handleMenuAction(context, value, activeItem),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'archive',
                child: Text(
                  activeItem.isArchived
                      ? context.l10n.commonUnarchive
                      : context.l10n.commonArchive,
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text(
                  context.l10n.commonDelete,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _hasRail
          ? PageView.builder(
              controller: _pageController,
              itemCount: _railUids.length,
              onPageChanged: (idx) {
                setState(() => _currentIndex = idx);
              },
              itemBuilder: (context, index) {
                final item = _resolveItem(provider, _railUids[index]);
                return _HangtagPassportBody(
                  item: item,
                  provider: provider,
                  outfitProvider: outfitProvider,
                  bestMatches: item.isWishlist
                      ? const []
                      : _matchesFor(item, provider.ownedItems),
                  railCount: _railUids.length,
                  railIndex: index,
                  isActive: index == _currentIndex,
                  stamped: _stampedUid == item.uid,
                  onZoom: () => _openZoomDialog(
                    context,
                    item.imagePath,
                    item.name,
                  ),
                );
              },
            )
          : _HangtagPassportBody(
              item: activeItem,
              provider: provider,
              outfitProvider: outfitProvider,
              bestMatches: activeItem.isWishlist
                  ? const []
                  : _matchesFor(activeItem, provider.ownedItems),
              railCount: 1,
              railIndex: 0,
              isActive: true,
              stamped: _stampedUid == activeItem.uid,
              onZoom: () => _openZoomDialog(
                context,
                activeItem.imagePath,
                activeItem.name,
              ),
            ),
      bottomNavigationBar: activeItem.isWishlist
          ? GardropBottomActionBar(
              secondary: OutlinedButton.icon(
                onPressed: () =>
                    _showPurchaseDialog(context, activeItem, provider),
                icon: const Icon(LucideIcons.checkCircle, size: 16),
                label: Text(
                  context.l10n.detailPurchased,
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
                        pinnedItem: activeItem,
                        wishlistMode: true,
                      ),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.sparkles, size: 17),
                label: Text(context.l10n.detailTryOutfits),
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
                        pinnedItem: activeItem,
                      ),
                    ),
                  );
                },
                icon: Icon(LucideIcons.sparkles, size: 16, color: cs.secondary),
                label: Text(
                  context.l10n.statsSuggestOutfit,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              primary: FilledButton.icon(
                onPressed: () => _triggerWornStamp(activeItem, provider),
                icon: const Icon(LucideIcons.shirt, size: 17),
                label: Text(context.l10n.commonLogWornToday),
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
              archivedNow
                  ? context.l10n.detailArchived
                  : context.l10n.detailUnarchived,
            ),
            action: SnackBarAction(
              label: context.l10n.commonUndo,
              onPressed: () => provider.toggleArchive(item),
            ),
          ),
        );
        break;
      case 'delete':
        HapticFeedback.mediumImpact();
        final messenger = ScaffoldMessenger.of(context);
        final deletedMsg = context.l10n.commonDeletedItem(item.name);
        final undoLabel = context.l10n.commonUndo;
        provider.deleteItemWithUndo(item);
        Navigator.pop(context);
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: Text(deletedMsg),
            action: SnackBarAction(
              label: undoLabel,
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
          title: Text(ctx.l10n.detailMoveToClosetTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: ctx.l10n.detailPurchasePriceLabel(
                    ctx.isEn ? '\$' : '₺',
                  ),
                  prefixText: ctx.isEn ? '\$ ' : '₺ ',
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.calendar),
                title: Text(ctx.l10n.addItemPurchaseDate),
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
              child: Text(ctx.l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.l10n.detailMoveBtn),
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
          SnackBar(content: Text(context.l10n.detailMovedSnack)),
        );
      }
    }
  }
}

class _RailNavButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  const _RailNavButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(GardropRadii.button),
      onTap: enabled ? onTap : null,
      child: Tooltip(
        message: tooltip,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(GardropRadii.button),
            border: Border.all(
              color: enabled
                  ? cs.outlineVariant
                  : cs.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
          child: Icon(
            icon,
            size: 14,
            color: enabled
                ? cs.onSurface
                : cs.onSurfaceVariant.withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }
}

class _HangtagPassportBody extends StatelessWidget {
  final ClothingItem item;
  final WardrobeProvider provider;
  final OutfitProvider outfitProvider;
  final List<({ClothingItem item, int score})> bestMatches;
  final int railCount;
  final int railIndex;
  final bool isActive;
  final bool stamped;
  final VoidCallback onZoom;

  const _HangtagPassportBody({
    required this.item,
    required this.provider,
    required this.outfitProvider,
    required this.bestMatches,
    required this.railCount,
    required this.railIndex,
    required this.isActive,
    required this.stamped,
    required this.onZoom,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final matchingOutfits = outfitProvider.outfitsForItem(
      item.uid,
      provider.wishlistUids,
    );

    final hasPrice = item.price != null && item.price! > 0;
    final cpw = (!item.isWishlist && hasPrice && item.timesWorn > 0)
        ? item.price! / item.timesWorn
        : null;
    final targetWears = hasPrice
        ? (item.price! / 250).clamp(5, 25).round()
        : 0;
    final amortiProgress = (targetWears > 0)
        ? (item.timesWorn / targetWears).clamp(0.0, 1.0)
        : 0.0;
    final amortiPct = (amortiProgress * 100).round();

    final rawEyebrow = [
      context.locTaxonomy(item.category),
      if (item.subCategory != null && item.subCategory!.isNotEmpty)
        context.locTaxonomy(item.subCategory!),
    ].join('  ·  ');
    final categoryEyebrow = context.isEn
        ? rawEyebrow.toUpperCase()
        : GardropTypography.toUpperTr(rawEyebrow);

    final hasAttributes = item.patterns.isNotEmpty ||
        (item.fit?.isNotEmpty ?? false) ||
        (item.fabric?.isNotEmpty ?? false) ||
        (item.brand?.isNotEmpty ?? false) ||
        item.seasons.isNotEmpty ||
        item.occasions.isNotEmpty;

    final heroWell = GardropStudioWell(
      radius: GardropRadii.gallery,
      padding: const EdgeInsets.all(20),
      border: Border.all(color: cs.outlineVariant, width: 0.75),
      child: ServerImage(
        imagePath: item.imagePath,
        fit: BoxFit.contain,
      ),
    );

    final visibleDots = railCount.clamp(0, 7);
    final activeDot = railCount <= 7
        ? railIndex
        : ((railIndex / (railCount - 1)) * 6).round();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Full-width Hangtag Studio Hero
          GestureDetector(
            onTap: onZoom,
            child: SizedBox(
              height: 320,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  isActive
                      ? Hero(tag: 'clothing-${item.uid}', child: heroWell)
                      : heroWell,
                  if (railCount > 1)
                    Positioned(
                      bottom: 12,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < visibleDots; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(horizontal: 2.5),
                              width: i == activeDot ? 18 : 6,
                              height: 2.5,
                              decoration: BoxDecoration(
                                color: i == activeDot
                                    ? cs.onSurface
                                    : cs.onSurface.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                        ],
                      ),
                    ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: cs.surface.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: cs.outlineVariant, width: 0.75),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.maximize2,
                            size: 11,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            context.l10n.detailZoom,
                            style: GardropTypography.eyebrow(
                              context,
                              fontSize: 8.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Center(child: WornInkStamp(visible: stamped)),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // Eyebrow + Editorial Italic Title
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      categoryEyebrow,
                      style: GardropTypography.eyebrow(context, fontSize: 10),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.name,
                      style: GardropTypography.italicEditorial(
                        context,
                        fontSize: 26,
                      ),
                    ),
                  ],
                ),
              ),
              if (item.isWishlist)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: cs.secondaryContainer.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(GardropRadii.chip),
                    border: Border.all(
                      color: cs.secondary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.shoppingBag,
                        size: 12,
                        color: cs.secondary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'WISHLIST',
                        style: GardropTypography.eyebrow(
                          context,
                          fontSize: 8.5,
                          color: cs.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          // Weighted Color-Proportion Strip
          if (item.colors.isNotEmpty) ...[
            const SizedBox(height: 14),
            _ColorProportionStrip(colors: item.colors),
          ],

          const SizedBox(height: 18),

          // Hairline CPW Amortization Ledger (owned items)
          if (!item.isWishlist) ...[
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                border: Border.symmetric(
                  horizontal: BorderSide(color: cs.outlineVariant, width: 1),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _LedgerMetric(
                      value: '${item.timesWorn}',
                      label: context.l10n.detailWearsUpper,
                    ),
                  ),
                  Container(width: 1, height: 34, color: cs.outlineVariant),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: _LedgerMetric(
                        value: hasPrice
                            ? formatCurrency(
                                item.price!,
                                isEnglish: context.isEn,
                              )
                            : '—',
                        label: context.l10n.detailPriceUpper,
                      ),
                    ),
                  ),
                  Container(width: 1, height: 34, color: cs.outlineVariant),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: _LedgerMetric(
                        value: cpw != null
                            ? formatCurrency(cpw, isEnglish: context.isEn)
                            : '—',
                        label: context.l10n.detailPerWearUpper,
                        valueColor: cpw != null
                            ? GardropColors.success(context)
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (hasPrice) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.detailAmortiUpper,
                      style: GardropTypography.eyebrow(context, fontSize: 9),
                    ),
                  ),
                  Text(
                    item.timesWorn == 0
                        ? context.l10n.detailAmortiZero
                        : amortiPct >= 100
                        ? context.l10n.detailAmortiDone
                        : context.l10n.detailAmortiPct(amortiPct),
                    style: tt.labelSmall?.copyWith(
                      color: item.timesWorn == 0
                          ? cs.onSurfaceVariant
                          : GardropColors.success(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: amortiProgress,
                  minHeight: 4,
                  color: GardropColors.success(context),
                  backgroundColor: cs.outlineVariant.withValues(alpha: 0.45),
                ),
              ),
            ],
            const SizedBox(height: 22),
          ],

          // Best Local Matches Strip
          if (!item.isWishlist && bestMatches.isNotEmpty) ...[
            Text(
              context.l10n.detailBestMatchesUpper,
              style: GardropTypography.eyebrow(context, fontSize: 10),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < bestMatches.length; i++) ...[
                  if (i > 0) const SizedBox(width: 9),
                  Expanded(
                    child: _BestMatchTile(
                      match: bestMatches[i].item,
                      score: bestMatches[i].score,
                    ),
                  ),
                ],
                for (var i = bestMatches.length; i < 3; i++) ...[
                  const SizedBox(width: 9),
                  const Expanded(child: SizedBox.shrink()),
                ],
              ],
            ),
            const SizedBox(height: 22),
          ],

          // Hairline Archive Attributes Ledger
          if (hasAttributes) ...[
            const AtelierHairlineRule(),
            const SizedBox(height: 14),
            Text(
              context.l10n.detailDetailsUpper,
              style: GardropTypography.eyebrow(context, fontSize: 10),
            ),
            const SizedBox(height: 10),
            _LedgerRow(label: context.l10n.detailBrandUpper, value: item.brand),
            _LedgerRow(
              label: context.l10n.detailFitUpper,
              value: item.fit != null ? context.locTaxonomy(item.fit!) : null,
            ),
            _LedgerRow(
              label: context.l10n.detailFabricUpper,
              value: item.fabric != null
                  ? context.locTaxonomy(item.fabric!)
                  : null,
            ),
            _LedgerRow(
              label: context.l10n.detailPatternUpper,
              value: item.patterns.isNotEmpty
                  ? item.patterns.map(context.locTaxonomy).join(', ')
                  : null,
            ),
            _LedgerRow(
              label: context.l10n.detailSeasonUpper,
              value: item.seasons.isNotEmpty
                  ? item.seasons.map(context.locTaxonomy).join(', ')
                  : null,
            ),
            _LedgerRow(
              label: context.l10n.detailOccasionUpper,
              value: item.occasions.isNotEmpty
                  ? item.occasions.map(context.locTaxonomy).join(', ')
                  : null,
            ),
            const SizedBox(height: 14),
          ],

          if (item.notes != null && item.notes!.isNotEmpty) ...[
            const AtelierHairlineRule(),
            const SizedBox(height: 14),
            Text(
              context.l10n.detailNotesUpper,
              style: GardropTypography.eyebrow(context, fontSize: 10),
            ),
            const SizedBox(height: 8),
            Text(
              item.notes!,
              style: tt.bodyMedium?.copyWith(height: 1.48),
            ),
            const SizedBox(height: 18),
          ],

          if (item.isWishlist)
            _WishlistSection(
              item: item,
              provider: provider,
              outfitProvider: outfitProvider,
            )
          else if (matchingOutfits.isNotEmpty) ...[
            const AtelierHairlineRule(),
            const SizedBox(height: 14),
            Text(
              context.l10n.detailOutfitsWithPiece(matchingOutfits.length),
              style: GardropTypography.eyebrow(context, fontSize: 10),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 228,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: matchingOutfits.length,
                itemBuilder: (context, index) {
                  final o = matchingOutfits[index];
                  final oPieces = provider.getItemsByUids(o.clothingItemUids);
                  return SizedBox(
                    width: 132,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                          GardropRadii.gallery,
                        ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => OutfitDetailScreen(outfit: o),
                            ),
                          );
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  GardropRadii.gallery,
                                ),
                                child: (o.mannequinImagePath != null &&
                                        o.mannequinImagePath!.isNotEmpty)
                                    ? ServerImage(
                                        imagePath: o.mannequinImagePath!,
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
                                fontWeight: FontWeight.w600,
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
    );
  }
}

class _ColorProportionStrip extends StatelessWidget {
  final List<ClothingColor> colors;

  const _ColorProportionStrip({required this.colors});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasPct = colors.any((c) => (c.percentage ?? 0) > 0);
    final total = colors.fold<int>(
      0,
      (sum, c) => sum + (hasPct ? (c.percentage ?? 1).clamp(1, 100) : 1),
    );
    final displayed = colors.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 10,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: cs.outlineVariant, width: 0.75),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              for (var i = 0; i < colors.length; i++) ...[
                if (i > 0) Container(width: 1.5, color: cs.surface),
                Expanded(
                  flex: hasPct
                      ? (colors[i].percentage ?? 1).clamp(1, 100)
                      : 1,
                  child: Container(
                    color: _parseHex(colors[i].hex),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final c in displayed)
              Builder(
                builder: (context) {
                  final w = hasPct ? (c.percentage ?? 1).clamp(1, 100) : 1;
                  final pct = total > 0 ? ((w / total) * 100).round() : 0;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _parseHex(c.hex),
                          borderRadius: BorderRadius.circular(2),
                          border: Border.all(
                            color: cs.outlineVariant,
                            width: 0.75,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '$pct% ${context.isEn ? context.locColor(c.name).toUpperCase() : GardropTypography.toUpperTr(c.name)}',
                        style: GardropTypography.eyebrow(context, fontSize: 9),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ],
    );
  }

  static Color _parseHex(String hex) {
    final parsed = int.tryParse('FF${hex.replaceAll('#', '')}', radix: 16);
    return parsed != null ? Color(parsed) : const Color(0xFF8E8880);
  }
}

class _LedgerMetric extends StatelessWidget {
  final String value;
  final String label;
  final Color? valueColor;

  const _LedgerMetric({
    required this.value,
    required this.label,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GardropTypography.numericEditorial(
            context,
            fontSize: 20,
            color: valueColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GardropTypography.eyebrow(context, fontSize: 8.5),
        ),
      ],
    );
  }
}

class _BestMatchTile extends StatelessWidget {
  final ClothingItem match;
  final int score;

  const _BestMatchTile({required this.match, required this.score});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(GardropRadii.gallery),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ClothingDetailScreen(item: match),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 0.92,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GardropStudioWell(
                  radius: GardropRadii.gallery,
                  padding: const EdgeInsets.all(7),
                  border: Border.all(color: cs.outlineVariant, width: 0.75),
                  child: ServerImage(
                    imagePath: match.imagePath,
                    thumbnail: true,
                    fit: BoxFit.contain,
                  ),
                ),
                Positioned(
                  top: 5,
                  right: 5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surface.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: cs.outlineVariant, width: 0.6),
                    ),
                    child: Text(
                      '$score',
                      style: GardropTypography.eyebrow(
                        context,
                        fontSize: 8.5,
                        color: GardropColors.success(context),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            match.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: cs.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  final String label;
  final String? value;

  const _LedgerRow({required this.label, this.value});

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: GardropTypography.eyebrow(context, fontSize: 9),
            ),
          ),
          Expanded(
            child: Text(
              value!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: cs.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _MetricTile({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: GardropStudioWell.defaultColor(context),
        borderRadius: BorderRadius.circular(GardropRadii.gallery),
        border: Border.all(color: cs.outlineVariant, width: 0.75),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            GardropTypography.toUpperTr(label),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GardropTypography.eyebrow(context, fontSize: 8),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: cs.onSurface,
              fontWeight: FontWeight.w700,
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
          InkWell(
            borderRadius: BorderRadius.circular(GardropRadii.folio),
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
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.secondaryContainer.withValues(alpha: 0.42),
                borderRadius: BorderRadius.circular(GardropRadii.folio),
                border: Border.all(
                  color: cs.secondary.withValues(alpha: 0.30),
                ),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.sparkles, color: cs.secondary, size: 19),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.detailWishlistUnlocks(highScoreUnlocked),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          context.l10n.detailWishlistUnlocksSub,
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
          ),
          const SizedBox(height: 16),
        ],
        const AtelierHairlineRule(),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                context.l10n.detailWorthBuyingUpper,
                style: GardropTypography.eyebrow(context, fontSize: 10),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: scoreColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(GardropRadii.chip),
                border: Border.all(color: scoreColor.withValues(alpha: 0.4)),
              ),
              child: Text(
                scorecard.ratedCount == 0
                    ? '—'
                    : '${scorecard.finalScore}/100',
                style: TextStyle(
                  color: scoreColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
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
                label: context.l10n.detailWearableOutfits,
                value: '${scorecard.ratedCount}',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MetricTile(
                label: context.l10n.detailAvgRating,
                value: scorecard.ratedCount > 0
                    ? '${scorecard.averageRating.toStringAsFixed(1)}/5'
                    : '—',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MetricTile(
                label: context.l10n.detailCostPerOutfit,
                value: scorecard.costPerOutfit != null
                    ? formatCurrency(
                        scorecard.costPerOutfit!,
                        isEnglish: context.isEn,
                      )
                    : '—',
              ),
            ),
          ],
        ),
        if (scorecard.ratedCount > 0) ...[
          const SizedBox(height: 14),
          _ProgressMetric(
            label: context.l10n.detailVarietyScore,
            value: scorecard.outfitPowerScore / 100.0,
          ),
          if (scorecard.costEfficiencyScore != null) ...[
            const SizedBox(height: 8),
            _ProgressMetric(
              label: context.l10n.detailPriceScore,
              value: scorecard.costEfficiencyScore! / 100.0,
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              context.l10n.detailAddPriceHint,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ],
        const SizedBox(height: 14),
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
          label: Text(context.l10n.detailManualTryBtn),
        ),
        if (ratedOutfits.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            context.l10n.detailRatedTryOutfits(ratedOutfits.length),
            style: GardropTypography.eyebrow(context, fontSize: 10),
          ),
          const SizedBox(height: 8),
          ...ratedOutfits.map((outfit) {
            final pieces = provider.getItemsByUids(outfit.clothingItemUids);
            return InkWell(
              borderRadius: BorderRadius.circular(GardropRadii.gallery),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => OutfitDetailScreen(outfit: outfit),
                  ),
                );
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(GardropRadii.gallery),
                  border: Border.all(color: cs.outlineVariant, width: 0.75),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 48,
                      height: 60,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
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
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 4,
            color: cs.secondary,
            backgroundColor: cs.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ],
    );
  }
}
