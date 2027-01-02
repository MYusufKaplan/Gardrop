import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../models/outfit.dart';
import '../../providers/billing_provider.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/api_service.dart';
import '../../services/outfit_scoring_service.dart';
import '../../widgets/billing/billing_prompt_helper.dart';
import '../../widgets/billing/credit_badge.dart';
import '../../widgets/mannequin_preview_dialog.dart';
import '../../widgets/mannequin_view_carousel.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/piece_swap_sheet.dart';
import '../../widgets/report_ai_content_button.dart';
import '../../widgets/server_image.dart';
import '../../widgets/share_cards/atelier_share_cards.dart';
import '../../widgets/share_cards/atelier_share_sheet.dart';
import '../wardrobe/clothing_detail_screen.dart';
import 'edit_outfit_screen.dart';
import 'suggestion_detail_screen.dart';

class OutfitDetailScreen extends StatefulWidget {
  final Outfit outfit;

  const OutfitDetailScreen({super.key, required this.outfit});

  @override
  State<OutfitDetailScreen> createState() => _OutfitDetailScreenState();
}

class _OutfitDetailScreenState extends State<OutfitDetailScreen> {
  final _collageKey = GlobalKey();
  OutfitCollageLayout _collageLayout = OutfitCollageLayout.headToToe;
  bool _preferLayout = false;
  final Set<String> _lockedUids = {};
  Map<String, dynamic>? _critique;
  bool _isCritiquing = false;

  Future<void> _openMannequinDialog(
    Outfit outfit,
    List<ClothingItem> items,
  ) async {
    final approved = await showMannequinPreviewDialog(
      context,
      pieces: items,
      occasion: outfit.occasion,
      season: outfit.season,
    );
    if (approved != null && mounted) {
      AnalyticsService.logEvent('ai_mannequin_generated', category: 'ai');
      await context.read<OutfitProvider>().setMannequinImage(outfit, approved);
      if (mounted) {
        setState(() => _preferLayout = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final outfitProvider = context.watch<OutfitProvider>();
    final wardrobeProvider = context.watch<WardrobeProvider>();

    final currentOutfit = outfitProvider.allOutfits.firstWhere(
      (o) => o.id == widget.outfit.id,
      orElse: () => widget.outfit,
    );

    final items = wardrobeProvider.getItemsByUids(
      currentOutfit.clothingItemUids,
    );
    final hasWishlistItem = items.any((i) => i.isWishlist);
    final hasMannequin =
        currentOutfit.mannequinImagePath != null &&
        currentOutfit.mannequinImagePath!.isNotEmpty;
    final showingMannequin = hasMannequin && !_preferLayout;

    final cal = context.watch<CalendarProvider>();
    final repeated = cal.recentlyWornMainPieces(
      items,
      outfitProvider.allOutfits,
    );

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 430,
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
                  tooltip: context.l10n.commonBack,
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
            ),
            actions: [
              Center(
                child: GardropFrostedIconButton(
                  icon: LucideIcons.share2,
                  tooltip: context.l10n.commonShare,
                  onPressed: _exportCollage,
                ),
              ),
              const SizedBox(width: 8),
              Center(
                child: GardropFrostedIconButton(
                  icon: currentOutfit.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  iconColor: currentOutfit.isFavorite
                      ? const Color(0xFFE06C6C)
                      : Colors.white,
                  tooltip: context.l10n.commonFavorite,
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    outfitProvider.toggleFavorite(currentOutfit);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Center(
                child: PopupMenuButton<String>(
                  tooltip: context.l10n.commonMore,
                  onSelected: (v) {
                    if (v == 'edit') {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              EditOutfitScreen(outfit: currentOutfit),
                        ),
                      );
                    } else if (v == 'calendar') {
                      _scheduleOnCalendar(currentOutfit);
                    } else if (v == 'mannequin') {
                      _openMannequinDialog(currentOutfit, items);
                    } else if (v == 'delete') {
                      _confirmDelete(currentOutfit);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'edit',
                      child: Text(context.l10n.commonEdit),
                    ),
                    PopupMenuItem(
                      value: 'calendar',
                      child: Text(context.l10n.outfitScheduleCalendar),
                    ),
                    if (hasMannequin)
                      PopupMenuItem(
                        value: 'mannequin',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(context.l10n.outfitsRegenMannequin),
                            if (!(BillingProvider.maybeOf(
                                  context,
                                )?.isUnlimited ??
                                false)) ...[
                              const SizedBox(width: 8),
                              const CreditCostPill(credits: 2),
                            ],
                          ],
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
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'outfit-${currentOutfit.id ?? currentOutfit.uid}',
                    child: RepaintBoundary(
                      key: _collageKey,
                      child: Container(
                        color: GardropStudioWell.defaultColor(context),
                        padding: EdgeInsets.only(
                          top: MediaQuery.of(context).padding.top + 52,
                          bottom: 52,
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 360),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) {
                            return AnimatedBuilder(
                              animation: animation,
                              child: child,
                              builder: (context, child) {
                                final angle = (1.0 - animation.value) * 0.42;
                                return FadeTransition(
                                  opacity: animation,
                                  child: Transform(
                                    alignment: Alignment.center,
                                    transform: Matrix4.identity()
                                      ..setEntry(3, 2, 0.0012)
                                      ..rotateY(angle),
                                    child: child,
                                  ),
                                );
                              },
                            );
                          },
                          child: showingMannequin
                              ? KeyedSubtree(
                                  key: const ValueKey('mannequin'),
                                  child: MannequinViewCarousel(
                                    imagePath:
                                        currentOutfit.mannequinImagePath!,
                                    fit: BoxFit.contain,
                                  ),
                                )
                              : KeyedSubtree(
                                  key: ValueKey(
                                    'collage-${_collageLayout.name}',
                                  ),
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth: _collageLayout ==
                                                OutfitCollageLayout.headToToe
                                            ? 310
                                            : 420,
                                      ),
                                      child: OutfitCollage(
                                        items: items,
                                        height: null,
                                        layout: _collageLayout,
                                        showLabels: _collageLayout ==
                                            OutfitCollageLayout.headToToe,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                  // Bottom-of-hero pill toggle
                  Positioned(
                    bottom: 12,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.56),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (hasMannequin)
                              _HeroTogglePill(
                                label: context.l10n.commonMannequin,
                                active: showingMannequin,
                                onTap: () =>
                                    setState(() => _preferLayout = false),
                              )
                            else
                              _HeroTogglePill(
                                label:
                                    BillingProvider.maybeOf(
                                              context,
                                            )?.isUnlimited ==
                                            true
                                        ? context.l10n.commonMannequinView
                                        : context
                                              .l10n
                                              .commonMannequinViewCredits,
                                icon: LucideIcons.shirt,
                                active: false,
                                onTap: () =>
                                    _openMannequinDialog(currentOutfit, items),
                              ),
                            _HeroTogglePill(
                              label: context.l10n.commonHeadToToe,
                              active: !showingMannequin &&
                                  _collageLayout ==
                                      OutfitCollageLayout.headToToe,
                              onTap: () => setState(() {
                                _preferLayout = true;
                                _collageLayout = OutfitCollageLayout.headToToe;
                              }),
                            ),
                            _HeroTogglePill(
                              label: context.l10n.commonGrid,
                              active: !showingMannequin &&
                                  _collageLayout == OutfitCollageLayout.grid,
                              onTap: () => setState(() {
                                _preferLayout = true;
                                _collageLayout = OutfitCollageLayout.grid;
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    currentOutfit.name,
                    style: GardropTypography.editorial(context, fontSize: 25),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      ...List.generate(5, (index) {
                        final isFilled = index < currentOutfit.rating;
                        return InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            final newRating =
                                currentOutfit.rating == index + 1
                                ? 0
                                : index + 1;
                            outfitProvider.rateOutfit(currentOutfit, newRating);
                          },
                          child: Padding(
                            padding: const EdgeInsets.only(right: 2),
                            child: Icon(
                              isFilled
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color: isFilled
                                  ? const Color(0xFFC2A679)
                                  : cs.outlineVariant,
                              size: 26,
                            ),
                          ),
                        );
                      }),
                      const SizedBox(width: 10),
                      Text(
                        context.l10n.commonWornTimes(currentOutfit.timesWorn),
                        style: tt.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (hasWishlistItem)
                        Chip(
                          avatar: Icon(
                            LucideIcons.shoppingBag,
                            size: 14,
                            color: cs.secondary,
                          ),
                          label: Text(context.l10n.outfitContainsWishlist),
                          visualDensity: VisualDensity.compact,
                        ),
                      if (currentOutfit.occasion != null)
                        Chip(
                          avatar: const Icon(LucideIcons.calendar, size: 14),
                          label: Text(
                            context.locTaxonomy(currentOutfit.occasion!),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      if (currentOutfit.season != null)
                        Chip(
                          avatar: const Icon(LucideIcons.sun, size: 14),
                          label: Text(
                            context.locTaxonomy(currentOutfit.season!),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ActionChip(
                        avatar: const Icon(LucideIcons.folder, size: 14),
                        label: Text(
                          currentOutfit.folder?.isNotEmpty == true
                              ? context.locTaxonomy(currentOutfit.folder!)
                              : context.l10n.outfitPickFolder,
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _pickFolder(currentOutfit),
                      ),
                    ],
                  ),
                  if (repeated.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: GardropColors.warning(
                          context,
                        ).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: GardropColors.warning(
                            context,
                          ).withValues(alpha: 0.36),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.alertTriangle,
                            size: 16,
                            color: GardropColors.warning(context),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.l10n.outfitRepeatAlert(
                                cal.noRepeatDays,
                                repeated.map((e) => e.name).take(2).join(', '),
                              ),
                              style: tt.bodySmall?.copyWith(
                                color: cs.onSurface,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (currentOutfit.notes != null &&
                      currentOutfit.notes!.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    GardropSectionCard(
                      title: context.l10n.commonNotes,
                      child: Text(
                        currentOutfit.notes!,
                        style: tt.bodyMedium?.copyWith(height: 1.45),
                      ),
                    ),
                  ],

                  if (_critique != null) ...[
                    const SizedBox(height: 16),
                    _buildCritiqueCard(currentOutfit, wardrobeProvider),
                  ],

                  const SizedBox(height: 22),

                  // Unified Interactive Pieces List
                  Row(
                    children: [
                      Text(
                        context.l10n.outfitPiecesHeader(items.length),
                        style: tt.titleMedium,
                      ),
                      const Spacer(),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                        ),
                        onPressed: () =>
                            _shuffleVariation(currentOutfit, items),
                        icon: const Icon(LucideIcons.dices, size: 15),
                        label: Text(
                          context.l10n.outfitShuffleUnlocked,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...items.map((item) {
                    final locked = _lockedUids.contains(item.uid);
                    return GardropSectionCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ClothingDetailScreen(item: item),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: GardropStudioWell(
                              radius: 10,
                              padding: const EdgeInsets.all(3),
                              child: ServerImage(
                                imagePath: item.imagePath,
                                thumbnail: true,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        item.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: tt.titleSmall,
                                      ),
                                    ),
                                    if (item.isWishlist) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: cs.secondaryContainer,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          'Wishlist',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: cs.onSecondaryContainer,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                Text(
                                  context.locTaxonomy(
                                    item.subCategory ?? item.category,
                                  ),
                                  style: tt.bodySmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: locked
                                ? context.l10n.commonUnlock
                                : context.l10n.outfitLockPiece,
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              locked ? LucideIcons.lock : LucideIcons.unlock,
                              size: 17,
                              color: locked
                                  ? cs.secondary
                                  : cs.onSurfaceVariant,
                            ),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                if (locked) {
                                  _lockedUids.remove(item.uid);
                                } else {
                                  _lockedUids.add(item.uid);
                                }
                              });
                            },
                          ),
                          if (!item.isWishlist)
                            IconButton(
                              tooltip: context.l10n.outfitSwapPiece,
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                LucideIcons.repeat,
                                size: 17,
                                color: cs.onSurfaceVariant,
                              ),
                              onPressed: () =>
                                  _swapPiece(currentOutfit, items, item),
                            ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: GardropBottomActionBar(
        secondary: FilledButton.tonalIcon(
          style: FilledButton.styleFrom(
            backgroundColor: cs.secondaryContainer.withValues(alpha: 0.6),
            foregroundColor: cs.onSecondaryContainer,
          ),
          onPressed: _isCritiquing ? null : () => _runCritique(currentOutfit),
          icon: _isCritiquing
              ? SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: cs.secondary,
                  ),
                )
              : Icon(LucideIcons.sparkles, size: 16, color: cs.secondary),
          label: Text(
            _isCritiquing
                ? context.l10n.commonReviewing
                : context.l10n.commonAiStylist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        primary: FilledButton.icon(
          onPressed: () async {
            final calendarProvider = context.read<CalendarProvider>();
            await outfitProvider.incrementWorn(currentOutfit);
            for (final item in items) {
              await wardrobeProvider.incrementWorn(item);
            }
            await calendarProvider.logOutfitForDate(
              DateTime.now(),
              currentOutfit.uid,
            );
            if (!context.mounted) return;
            HapticFeedback.mediumImpact();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(context.l10n.outfitWearLogged),
                duration: const Duration(seconds: 2),
              ),
            );
          },
          icon: const Icon(LucideIcons.shirt, size: 17),
          label: Text(context.l10n.commonLogWornToday),
        ),
      ),
    );
  }

  Widget _buildCritiqueCard(
    Outfit currentOutfit,
    WardrobeProvider wardrobeProvider,
  ) {
    final cs = Theme.of(context).colorScheme;
    final c = _critique!;
    final verdict = c['verdict'] as String? ?? '';
    final strengths = (c['strengths'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    final suggestion = c['suggestion'] as String? ?? '';
    final swap = c['swapRecommendation'] as Map<String, dynamic>?;

    ClothingItem? replaceItem;
    ClothingItem? withItem;
    if (swap != null) {
      final rUid = swap['replaceUid'] as String? ?? '';
      final wUid = swap['withUid'] as String? ?? '';
      replaceItem = wardrobeProvider.allItems.cast<ClothingItem?>().firstWhere(
        (i) => i?.uid == rUid,
        orElse: () => null,
      );
      withItem = wardrobeProvider.allItems.cast<ClothingItem?>().firstWhere(
        (i) => i?.uid == wUid,
        orElse: () => null,
      );
    }

    return GardropSectionCard(
      color: cs.secondaryContainer.withValues(alpha: 0.35),
      borderColor: cs.secondary.withValues(alpha: 0.30),
      leading: Icon(LucideIcons.sparkles, size: 18, color: cs.secondary),
      title: context.l10n.outfitCritiqueTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(verdict, style: Theme.of(context).textTheme.bodyMedium),
          if (strengths.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...strengths.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  '• $s',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ],
          if (suggestion.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              suggestion,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
          if (replaceItem != null && withItem != null) ...[
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: () async {
                final updatedUids = currentOutfit.clothingItemUids
                    .map((u) => u == replaceItem!.uid ? withItem!.uid : u)
                    .toList();
                currentOutfit.clothingItemUids = updatedUids;
                await context.read<OutfitProvider>().updateOutfit(
                  currentOutfit,
                );
                if (mounted) {
                  setState(() => _critique = null);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        context.l10n.outfitSwappedPair(
                          replaceItem!.name,
                          withItem!.name,
                        ),
                      ),
                    ),
                  );
                }
              },
              icon: Icon(LucideIcons.repeat, size: 15, color: cs.secondary),
              label: Text(
                '${replaceItem.name} → ${withItem.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: ReportAiContentButton(
              feature: 'critique_outfit',
              contentSnippet: verdict,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _runCritique(Outfit outfit) async {
    AnalyticsService.logEvent('ai_outfit_critique', category: 'ai');
    setState(() => _isCritiquing = true);
    try {
      final res = await ApiService.critiqueOutfit(
        outfitItemUids: outfit.clothingItemUids,
        occasion: outfit.occasion,
        season: outfit.season,
      );
      if (mounted) setState(() => _critique = res);
    } catch (e) {
      if (mounted && !handleBillingException(context, e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.outfitCritiqueError('$e'))),
        );
      }
    } finally {
      if (mounted) setState(() => _isCritiquing = false);
    }
  }

  Future<void> _swapPiece(
    Outfit outfit,
    List<ClothingItem> currentItems,
    ClothingItem target,
  ) async {
    final replacement = await showPieceSwapSheet(
      context,
      currentPieces: currentItems,
      pieceToReplace: target,
      season: outfit.season,
      occasion: outfit.occasion,
    );
    if (replacement != null && mounted) {
      outfit.clothingItemUids = outfit.clothingItemUids
          .map((u) => u == target.uid ? replacement.uid : u)
          .toList();
      await context.read<OutfitProvider>().updateOutfit(outfit);
      AnalyticsService.logEvent('piece_swapped', category: 'outfit');
      if (mounted) {
        setState(() => _critique = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.outfitSwappedWith(replacement.name)),
          ),
        );
      }
    }
  }

  Future<void> _scheduleOnCalendar(Outfit outfit) async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date != null && mounted) {
      await context.read<CalendarProvider>().logOutfitForDate(date, outfit.uid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.outfitScheduledDate(
                '${date.day}/${date.month}/${date.year}',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _pickFolder(Outfit outfit) async {
    final outfitProvider = context.read<OutfitProvider>();
    final wishlistUids = context.read<WardrobeProvider>().wishlistUids;
    final existingFolders = outfitProvider.foldersFor(wishlistUids);
    final controller = TextEditingController();

    final chosen = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            16 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ctx.l10n.outfitMoveFolderTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      decoration: InputDecoration(
                        hintText: ctx.l10n.outfitFolderHint,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      final name = controller.text.trim();
                      if (name.isNotEmpty) {
                        Navigator.pop(ctx, name);
                      }
                    },
                    child: Text(ctx.l10n.commonCreate),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (outfit.folder != null)
                    ActionChip(
                      avatar: const Icon(LucideIcons.x, size: 14),
                      label: Text(ctx.l10n.outfitRemoveFolder),
                      onPressed: () => Navigator.pop(ctx, ''),
                    ),
                  ...existingFolders.map(
                    (f) => ChoiceChip(
                      label: Text(ctx.locTaxonomy(f)),
                      showCheckmark: false,
                      selected: outfit.folder == f,
                      onSelected: (_) => Navigator.pop(ctx, f),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());

    if (chosen != null && mounted) {
      await outfitProvider.moveOutfitToFolder(outfit, chosen);
    }
  }

  Future<void> _exportCollage() async {
    AnalyticsService.logEvent('outfit_collage_exported', category: 'social');
    final outfitProvider = context.read<OutfitProvider>();
    final wardrobeProvider = context.read<WardrobeProvider>();
    final currentOutfit = outfitProvider.allOutfits.firstWhere(
      (o) => o.id == widget.outfit.id,
      orElse: () => widget.outfit,
    );
    final items = wardrobeProvider.getItemsByUids(
      currentOutfit.clothingItemUids,
    );
    final hasMannequin =
        currentOutfit.mannequinImagePath != null &&
        currentOutfit.mannequinImagePath!.isNotEmpty;

    showAtelierShareSheet(
      context,
      title: context.l10n.outfitSharePoster,
      filePrefix: 'ruella_ootd',
      initialTheme: AtelierPosterTheme.parchment,
      toggles: [
        if (hasMannequin)
          (
            key: 'showCollage',
            label: context.l10n.outfitShowCollageToggle,
            initial: _preferLayout,
          ),
      ],
      cardBuilder: (theme, options) => EditorialOotdShareCard(
        outfit: currentOutfit,
        items: items,
        showMannequin: hasMannequin && !(options['showCollage'] ?? false),
        theme: theme,
      ),
    );
  }

  void _shuffleVariation(Outfit outfit, List<ClothingItem> current) {
    final wardrobe = context.read<WardrobeProvider>();
    final unlocked = current
        .where((i) => !_lockedUids.contains(i.uid) && !i.isWishlist)
        .toList();
    if (unlocked.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.outfitNeedUnlocked)),
      );
      return;
    }

    HapticFeedback.lightImpact();
    final rng = Random();
    final working = List<ClothingItem>.from(current);
    final owned = wardrobe.ownedItems;

    for (final target in unlocked) {
      final swaps = OutfitScoringService.findBestSwaps(
        currentPieces: working,
        pieceToReplace: target,
        ownedItems: owned,
        season: outfit.season,
        occasion: outfit.occasion,
        limit: 4,
      );
      if (swaps.isNotEmpty) {
        final pick = swaps[rng.nextInt(swaps.length)].item;
        final idx = working.indexWhere((p) => p.uid == target.uid);
        if (idx >= 0) working[idx] = pick;
      }
    }

    final breakdown = OutfitScoringService.evaluate(
      pieces: working,
      season: outfit.season,
      occasion: outfit.occasion,
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SuggestionDetailScreen(
          pieces: working,
          displayScore: breakdown.displayScore,
          breakdown: breakdown,
          occasion: outfit.occasion,
          season: outfit.season,
        ),
      ),
    );
  }

  void _confirmDelete(Outfit outfit) {
    HapticFeedback.mediumImpact();
    final outfitProvider = context.read<OutfitProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final deletedMsg = context.l10n.commonDeletedItem(outfit.name);
    final undoLabel = context.l10n.commonUndo;
    outfitProvider.deleteOutfitWithUndo(outfit);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text(deletedMsg),
        action: SnackBarAction(
          label: undoLabel,
          onPressed: () => outfitProvider.restorePendingOutfit(outfit.uid),
        ),
      ),
    );
  }
}

class _HeroTogglePill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool active;
  final VoidCallback onTap;

  const _HeroTogglePill({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 12,
                color: active ? Colors.black87 : Colors.white,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.black87 : Colors.white,
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
