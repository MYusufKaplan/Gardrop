import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../providers/billing_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/outfit_scoring_service.dart';
import '../../widgets/billing/credit_badge.dart';
import '../../widgets/mannequin_preview_dialog.dart';
import '../../widgets/server_image.dart';
import 'outfit_detail_screen.dart';

enum _ReelBaseMode { separates, dress }

/// Clueless-style interactive swipeable outfit slot reel.
class OutfitReelScreen extends StatefulWidget {
  const OutfitReelScreen({super.key});

  @override
  State<OutfitReelScreen> createState() => _OutfitReelScreenState();
}

class _OutfitReelScreenState extends State<OutfitReelScreen> {
  static const _optionalSlots = [
    'Dış Giyim',
    'Ayakkabı',
    'Çanta',
    'Eşarp',
    'Aksesuar',
  ];

  final _rng = Random();
  _ReelBaseMode _baseMode = _ReelBaseMode.separates;
  final Set<String> _enabledOptionalSlots = {};
  final Set<String> _lockedSlots = {};
  final Map<String, int> _slotIndices = {};
  final Map<String, PageController> _controllers = {};
  bool _initializedDefaults = false;
  bool _saving = false;
  bool _shuffling = false;

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, List<ClothingItem>> _groupItems(List<ClothingItem> owned) {
    final map = <String, List<ClothingItem>>{};
    for (final item in owned) {
      map.putIfAbsent(item.category, () => []).add(item);
    }
    return map;
  }

  void _ensureDefaults(Map<String, List<ClothingItem>> grouped) {
    if (_initializedDefaults) return;
    _initializedDefaults = true;

    final hasSeparates =
        (grouped['Üst Giyim']?.isNotEmpty ?? false) &&
        (grouped['Alt Giyim']?.isNotEmpty ?? false);
    final hasDress = grouped['Elbise']?.isNotEmpty ?? false;

    if (!hasSeparates && hasDress) {
      _baseMode = _ReelBaseMode.dress;
    }
    if (grouped['Ayakkabı']?.isNotEmpty ?? false) {
      _enabledOptionalSlots.add('Ayakkabı');
    }
    try {
      if (context.read<ProfileProvider>().hijabiMode &&
          (grouped['Eşarp']?.isNotEmpty ?? false)) {
        _enabledOptionalSlots.add('Eşarp');
      }
    } catch (_) {}
  }

  List<String> _activeSlotCategories(Map<String, List<ClothingItem>> grouped) {
    final slots = <String>[];
    if (_baseMode == _ReelBaseMode.dress) {
      if (grouped['Elbise']?.isNotEmpty ?? false) slots.add('Elbise');
    } else {
      if (grouped['Üst Giyim']?.isNotEmpty ?? false) slots.add('Üst Giyim');
      if (grouped['Alt Giyim']?.isNotEmpty ?? false) slots.add('Alt Giyim');
    }
    for (final cat in _optionalSlots) {
      if (_enabledOptionalSlots.contains(cat) &&
          (grouped[cat]?.isNotEmpty ?? false)) {
        slots.add(cat);
      }
    }
    return slots;
  }

  PageController _controllerFor(String category, int length) {
    final currentIdx = (_slotIndices[category] ?? 0)
        .clamp(0, max(0, length - 1))
        .toInt();
    _slotIndices[category] = currentIdx;
    return _controllers.putIfAbsent(
      category,
      () => PageController(
        initialPage: currentIdx,
        viewportFraction: 0.44,
      ),
    );
  }

  void _disposeInactiveControllers(List<String> activeSlots) {
    final stale = _controllers.keys
        .where((k) => !activeSlots.contains(k))
        .toList();
    for (final k in stale) {
      _controllers.remove(k)?.dispose();
    }
  }

  List<ClothingItem> _currentPieces(
    List<String> activeSlots,
    Map<String, List<ClothingItem>> grouped,
  ) {
    final pieces = <ClothingItem>[];
    for (final cat in activeSlots) {
      final list = grouped[cat];
      if (list == null || list.isEmpty) continue;
      final idx = (_slotIndices[cat] ?? 0).clamp(0, list.length - 1);
      pieces.add(list[idx]);
    }
    return pieces;
  }

  Future<void> _shuffle(
    List<String> activeSlots,
    Map<String, List<ClothingItem>> grouped,
  ) async {
    if (_shuffling) return;
    final unlocked = activeSlots
        .where(
          (cat) =>
              !_lockedSlots.contains(cat) && (grouped[cat]?.length ?? 0) > 1,
        )
        .toList();
    if (unlocked.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.reelNeedUnlockedSlot)),
      );
      return;
    }

    setState(() => _shuffling = true);
    AnalyticsService.logEvent('outfit_reel_shuffled', category: 'outfit');
    HapticFeedback.mediumImpact();

    final currentSig = activeSlots
        .map((c) => '${_slotIndices[c] ?? 0}')
        .join(',');

    Map<String, int>? bestPick;
    var bestScore = -1;

    for (var attempt = 0; attempt < 14; attempt++) {
      final candidateIdx = <String, int>{};
      final pieces = <ClothingItem>[];
      for (final cat in activeSlots) {
        final list = grouped[cat]!;
        final int idx;
        if (_lockedSlots.contains(cat) || list.length <= 1) {
          idx = (_slotIndices[cat] ?? 0).clamp(0, list.length - 1);
        } else {
          idx = _rng.nextInt(list.length);
        }
        candidateIdx[cat] = idx;
        pieces.add(list[idx]);
      }

      final sig = activeSlots.map((c) => '${candidateIdx[c]}').join(',');
      if (sig == currentSig && attempt < 10) continue;

      final score = OutfitScoringService.evaluate(pieces: pieces).displayScore;
      if (score > bestScore) {
        bestScore = score;
        bestPick = candidateIdx;
      }
    }

    if (bestPick != null) {
      for (var i = 0; i < unlocked.length; i++) {
        final cat = unlocked[i];
        final target = bestPick[cat]!;
        if (i > 0) {
          await Future<void>.delayed(const Duration(milliseconds: 55));
        }
        if (!mounted) return;
        setState(() => _slotIndices[cat] = target);
        final ctrl = _controllers[cat];
        if (ctrl != null && ctrl.hasClients) {
          ctrl.animateToPage(
            target,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
          );
        }
      }
    }

    if (mounted) {
      setState(() => _shuffling = false);
    }
  }

  Future<void> _saveOutfit(List<ClothingItem> pieces) async {
    if (pieces.isEmpty || _saving) return;
    final nameCtrl = TextEditingController(text: context.l10n.reelDefaultName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.outfitSaveTitle),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: ctx.l10n.outfitNameLabel,
            hintText: ctx.l10n.reelNameHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, nameCtrl.text.trim()),
            child: Text(ctx.l10n.commonSave),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => nameCtrl.dispose());

    if (name == null || name.isEmpty || !mounted) return;

    setState(() => _saving = true);
    try {
      final created = await context.read<OutfitProvider>().createOutfit(
        name: name,
        clothingItemUids: pieces.map((e) => e.uid).toList(),
      );
      AnalyticsService.logEvent('outfit_reel_saved', category: 'outfit');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.commonSavedToOutfits(name)),
          action: SnackBarAction(
            label: context.l10n.commonView,
            onPressed: () {
              Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute(
                  builder: (_) => OutfitDetailScreen(outfit: created),
                ),
              );
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.commonSaveError('$e'))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _previewMannequin(List<ClothingItem> pieces) async {
    if (pieces.isEmpty) return;
    AnalyticsService.logEvent('outfit_reel_mannequin', category: 'ai');
    await showMannequinPreviewDialog(context, pieces: pieces);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final owned = context.watch<WardrobeProvider>().ownedItems;
    final grouped = _groupItems(owned);

    final hasSeparates =
        (grouped['Üst Giyim']?.isNotEmpty ?? false) &&
        (grouped['Alt Giyim']?.isNotEmpty ?? false);
    final hasDress = grouped['Elbise']?.isNotEmpty ?? false;

    if (!hasSeparates && !hasDress) {
      return Scaffold(
        appBar: AppBar(title: Text(context.l10n.reelTitle)),
        body: GardropEmptyState(
          icon: LucideIcons.shuffle,
          iconColor: cs.secondary,
          title: context.l10n.reelEmptyTitle,
          message: context.l10n.reelEmptyMsg,
          primaryAction: OutlinedButton(
            onPressed: () => Navigator.maybePop(context),
            child: Text(context.l10n.commonGoBack),
          ),
        ),
      );
    }

    _ensureDefaults(grouped);
    if (_baseMode == _ReelBaseMode.separates && !hasSeparates && hasDress) {
      _baseMode = _ReelBaseMode.dress;
    } else if (_baseMode == _ReelBaseMode.dress && !hasDress && hasSeparates) {
      _baseMode = _ReelBaseMode.separates;
    }

    final activeSlots = _activeSlotCategories(grouped);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _disposeInactiveControllers(activeSlots);
    });

    final availableOptional = _optionalSlots
        .where((c) => grouped[c]?.isNotEmpty ?? false)
        .toList();
    final activePieces = _currentPieces(activeSlots, grouped);
    final breakdown = activePieces.isEmpty
        ? null
        : OutfitScoringService.evaluate(pieces: activePieces);
    final score = breakdown?.displayScore ?? 0;
    final scoreColor = score >= 70
        ? GardropColors.success(context)
        : score >= 50
        ? GardropColors.warning(context)
        : cs.error;
    final highlightText =
        (breakdown != null && breakdown.highlights.isNotEmpty)
        ? breakdown.highlights.first
        : context.l10n.reelSwipeHint;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.reelTitle),
        actions: [
          if (BillingProvider.maybeOf(context)?.isUnlimited == true)
            IconButton(
              tooltip: context.l10n.commonMannequinView,
              icon: const Icon(LucideIcons.shirt, size: 20),
              onPressed: activePieces.isEmpty
                  ? null
                  : () => _previewMannequin(activePieces),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton.icon(
                icon: const Icon(LucideIcons.shirt, size: 17),
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(context.l10n.commonMannequin),
                    const SizedBox(width: 6),
                    const CreditCostPill(credits: 2),
                  ],
                ),
                onPressed: activePieces.isEmpty
                    ? null
                    : () => _previewMannequin(activePieces),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SafeArea(
              top: false,
              bottom: false,
              child: Column(
                children: [
          // Editorial Live Harmony Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: cs.outlineVariant, width: 1),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$score',
                      style: GardropTypography.numericEditorial(
                        context,
                        fontSize: 32,
                        color: scoreColor,
                      ).copyWith(height: 1.0),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '/100',
                      style: GardropTypography.eyebrow(
                        context,
                        fontSize: 9.5,
                        color: cs.onSurfaceVariant,
                      ).copyWith(letterSpacing: 0.4),
                    ),
                  ],
                ),
                Container(
                  width: 1,
                  height: 30,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  color: cs.outlineVariant,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.reelLiveHarmony,
                        style: GardropTypography.eyebrow(
                          context,
                          fontSize: 9.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        highlightText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.bodySmall?.copyWith(color: cs.onSurface),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Base mode toggle (shown only if user owns both separates and dresses)
          if (hasSeparates && hasDress)
            AtelierTabRow<_ReelBaseMode>(
              selected: _baseMode,
              onChanged: (v) => setState(() => _baseMode = v),
              segments: [
                (
                  value: _ReelBaseMode.separates,
                  label: context.l10n.reelSeparates,
                  count: null,
                ),
                (
                  value: _ReelBaseMode.dress,
                  label: context.locTaxonomy('Elbise'),
                  count: null,
                ),
              ],
            ),

          // Tailored 6px hairline layer slot toggles
          if (availableOptional.isNotEmpty)
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: availableOptional.map((cat) {
                  final selected = _enabledOptionalSlots.contains(cat);
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(GardropRadii.chip),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          if (selected) {
                            _enabledOptionalSlots.remove(cat);
                            _lockedSlots.remove(cat);
                          } else {
                            _enabledOptionalSlots.add(cat);
                          }
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? cs.onSurface
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(
                            GardropRadii.chip,
                          ),
                          border: Border.all(
                            color: selected
                                ? cs.onSurface
                                : cs.outlineVariant,
                            width: 1,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            selected
                                ? '✓ ${context.locTaxonomy(cat)}'
                                : '+ ${context.locTaxonomy(cat)}',
                            style: tt.labelSmall?.copyWith(
                              color: selected
                                  ? cs.surface
                                  : cs.onSurfaceVariant,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

          // Scrollable Slot Reels with delicate centered plumb axis
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        width: 1,
                        color: cs.outlineVariant.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ),
                ListView.builder(
                  padding: const EdgeInsets.fromLTRB(0, 8, 0, 16),
                  itemCount: activeSlots.length,
                  itemBuilder: (context, index) {
                    final cat = activeSlots[index];
                    final items = grouped[cat]!;
                    final activeIdx = (_slotIndices[cat] ?? 0).clamp(
                      0,
                      items.length - 1,
                    );
                    final activeItem = items[activeIdx];
                    final isLocked = _lockedSlots.contains(cat);
                    final controller = _controllerFor(cat, items.length);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                            child: Row(
                              children: [
                                Text(
                                  context.isEn
                                      ? context.locTaxonomy(cat).toUpperCase()
                                      : GardropTypography.toUpperTr(cat),
                                  style: GardropTypography.eyebrow(
                                    context,
                                    fontSize: 9.5,
                                    color: cs.onSurface,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    activeItem.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: tt.bodySmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  borderRadius: BorderRadius.circular(
                                    GardropRadii.chip,
                                  ),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      if (isLocked) {
                                        _lockedSlots.remove(cat);
                                      } else {
                                        _lockedSlots.add(cat);
                                      }
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isLocked
                                          ? cs.secondary.withValues(alpha: 0.14)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(
                                        GardropRadii.chip,
                                      ),
                                      border: Border.all(
                                        color: isLocked
                                            ? cs.secondary
                                            : cs.outlineVariant,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isLocked
                                              ? LucideIcons.lock
                                              : LucideIcons.unlock,
                                          size: 11.5,
                                          color: isLocked
                                              ? cs.secondary
                                              : cs.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          isLocked
                                              ? context.l10n.commonLocked
                                              : context.l10n.commonLock,
                                          style: tt.labelSmall?.copyWith(
                                            color: isLocked
                                                ? cs.secondary
                                                : cs.onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 136,
                            child: PageView.builder(
                              controller: controller,
                              physics: isLocked
                                  ? const NeverScrollableScrollPhysics()
                                  : const BouncingScrollPhysics(),
                              itemCount: items.length,
                              onPageChanged: (newIdx) {
                                HapticFeedback.selectionClick();
                                setState(() => _slotIndices[cat] = newIdx);
                              },
                              itemBuilder: (context, pageIdx) {
                                final item = items[pageIdx];
                                final isCentered = pageIdx == activeIdx;
                                return AnimatedScale(
                                  scale: isCentered ? 1.0 : 0.86,
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  child: AnimatedOpacity(
                                    opacity: isCentered ? 1.0 : 0.48,
                                    duration: const Duration(milliseconds: 220),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      child: GardropStudioWell(
                                        radius: GardropRadii.gallery,
                                        padding: const EdgeInsets.all(8),
                                        border: isLocked && isCentered
                                            ? Border.all(
                                                color: cs.secondary,
                                                width: 1.5,
                                              )
                                            : null,
                                        child: ServerImage(
                                          imagePath: item.imagePath,
                                          thumbnail: true,
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
                ],
              ),
            ),
          ),

          // Balanced Bottom Action Bar
          GardropBottomActionBar(
            secondary: OutlinedButton.icon(
              onPressed: _shuffling ? null : () => _shuffle(activeSlots, grouped),
              icon: const Icon(LucideIcons.shuffle, size: 16),
              label: Text(context.l10n.commonShuffle),
            ),
            primary: FilledButton.icon(
              onPressed: (_saving || activePieces.isEmpty)
                  ? null
                  : () => _saveOutfit(activePieces),
              icon: _saving
                  ? SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: cs.onPrimary,
                      ),
                    )
                  : const Icon(LucideIcons.save, size: 16),
              label: Text(context.l10n.outfitSaveTitle),
            ),
          ),
        ],
      ),
    );
  }
}
