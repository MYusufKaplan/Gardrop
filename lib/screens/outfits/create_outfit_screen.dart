import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/outfit_scoring_service.dart';
import '../../services/preference_learning_service.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';

/// Baştan ayağa görsel slot kombin oluşturucu (Stage + 3-col Studio Well picker + Save sheet).
class CreateOutfitScreen extends StatefulWidget {
  final String? initialItemUid;
  final bool showRatingPicker;

  const CreateOutfitScreen({
    super.key,
    this.initialItemUid,
    this.showRatingPicker = false,
  });

  @override
  State<CreateOutfitScreen> createState() => _CreateOutfitScreenState();
}

class _CreateOutfitScreenState extends State<CreateOutfitScreen> {
  final Set<String> _selectedItemUids = {};
  final Set<String> _lockedItemUids = {};
  String _name = '';
  String _notes = '';
  String? _selectedOccasion;
  String? _selectedSeason;
  String? _filterCategory = 'Üst Giyim';
  int _rating = 0;

  static const _headToToeSlots = [
    'Eşarp',
    'Dış Giyim',
    'Üst Giyim',
    'Elbise',
    'Alt Giyim',
    'Ayakkabı',
    'Çanta',
    'Aksesuar',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialItemUid != null) {
      _selectedItemUids.add(widget.initialItemUid!);
      _filterCategory = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final wardrobeProvider = context.watch<WardrobeProvider>();
    final outfitProvider = context.watch<OutfitProvider>();
    final isMen = context.watch<ProfileProvider>().isMen;

    final allItems = wardrobeProvider.allItems
        .where((i) => !i.isArchived)
        .toList();
    final selectedItems = allItems
        .where((i) => _selectedItemUids.contains(i.uid))
        .toList();
    final filteredItems = _filterCategory != null
        ? allItems.where((i) => i.category == _filterCategory).toList()
        : allItems;

    int? liveScore;
    if (selectedItems.length >= 2) {
      final taste = PreferenceLearningService.buildProfile(
        outfitProvider.allOutfits,
        allItems,
      );
      liveScore = OutfitScoringService.evaluate(
        pieces: selectedItems,
        season: _selectedSeason,
        occasion: _selectedOccasion,
        tasteProfile: taste,
      ).displayScore;
    }

    final scoreColor = liveScore == null
        ? cs.onSurfaceVariant
        : liveScore >= 70
        ? GardropColors.success(context)
        : liveScore >= 50
        ? GardropColors.warning(context)
        : cs.error;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.createOutfitTitle),
        actions: [
          if (liveScore != null)
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: scoreColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scoreColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  '$liveScore',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: scoreColor,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: const Size(0, 34),
              ),
              onPressed: _selectedItemUids.length >= 2
                  ? () => _openSaveSheet(selectedItems)
                  : null,
              child: Text(context.l10n.commonSave),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Top Interactive Lookbook Stage (~38% of body)
          Expanded(
            flex: 4,
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: GardropStudioWell.defaultColor(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: selectedItems.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.layers,
                            size: 32,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            context.l10n.outfitPickAtLeast2,
                            style: tt.titleSmall?.copyWith(
                              color: cs.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.l10n.outfitLivePreviewSub,
                            style: tt.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    )
                  : Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: OutfitCollage(
                            items: selectedItems,
                            height: null,
                            layout: OutfitCollageLayout.headToToe,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 6,
                          child: Column(
                            children: [
                              Expanded(
                                child: ListView.separated(
                                  itemCount: selectedItems.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 5),
                                  itemBuilder: (context, idx) {
                                    final item = selectedItems[idx];
                                    final locked = _lockedItemUids.contains(
                                      item.uid,
                                    );
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).cardTheme.color,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: cs.outlineVariant,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          GestureDetector(
                                            onTap: () {
                                              HapticFeedback.selectionClick();
                                              setState(() {
                                                if (locked) {
                                                  _lockedItemUids.remove(
                                                    item.uid,
                                                  );
                                                } else {
                                                  _lockedItemUids.add(item.uid);
                                                }
                                              });
                                            },
                                            child: Icon(
                                              locked
                                                  ? LucideIcons.lock
                                                  : LucideIcons.unlock,
                                              size: 14,
                                              color: locked
                                                  ? cs.secondary
                                                  : cs.onSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              item.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: tt.labelSmall?.copyWith(
                                                color: cs.onSurface,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                          GestureDetector(
                                            onTap: () => setState(() {
                                              _selectedItemUids.remove(
                                                item.uid,
                                              );
                                              _lockedItemUids.remove(item.uid);
                                            }),
                                            child: Icon(
                                              LucideIcons.x,
                                              size: 14,
                                              color: cs.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                      ),
                                      onPressed: () =>
                                          _shuffleUnlocked(selectedItems),
                                      icon: const Icon(
                                        LucideIcons.dices,
                                        size: 14,
                                      ),
                                      label: Text(
                                        context.l10n.commonShuffle,
                                        style: const TextStyle(fontSize: 11.5),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  IconButton(
                                    tooltip: context.l10n.commonClear,
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => setState(() {
                                      _selectedItemUids.clear();
                                      _lockedItemUids.clear();
                                    }),
                                    icon: Icon(
                                      LucideIcons.trash2,
                                      size: 16,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),

          // Slot Pills
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                ..._headToToeSlots
                    .where(
                      (cat) =>
                          !isMen ||
                          !Categories.womenOnlyCategories.contains(cat),
                    )
                    .map((cat) {
                      final hasInSlot = selectedItems.any(
                        (i) => i.category == cat,
                      );
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          avatar: hasInSlot
                              ? Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: cs.secondary,
                                    shape: BoxShape.circle,
                                  ),
                                )
                              : null,
                          label: Text(context.locTaxonomy(cat)),
                          showCheckmark: false,
                          selected: _filterCategory == cat,
                          onSelected: (_) {
                            HapticFeedback.selectionClick();
                            setState(
                              () => _filterCategory = _filterCategory == cat
                                  ? null
                                  : cat,
                            );
                          },
                        ),
                      );
                    }),
                ChoiceChip(
                  label: Text(context.l10n.commonAll),
                  showCheckmark: false,
                  selected: _filterCategory == null,
                  onSelected: (_) => setState(() => _filterCategory = null),
                ),
              ],
            ),
          ),

          // Bottom 3-Column Studio Well Picker (~60%)
          Expanded(
            flex: 6,
            child: filteredItems.isEmpty
                ? Center(
                    child: Text(
                      context.l10n.outfitEmptySlot,
                      style: tt.bodyMedium?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          childAspectRatio: 0.78,
                        ),
                    itemCount: filteredItems.length,
                    itemBuilder: (context, index) {
                      final item = filteredItems[index];
                      final isSelected = _selectedItemUids.contains(item.uid);

                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            if (isSelected) {
                              _selectedItemUids.remove(item.uid);
                              _lockedItemUids.remove(item.uid);
                            } else {
                              _selectedItemUids.add(item.uid);
                            }
                          });
                        },
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            GardropStudioWell(
                              radius: 12,
                              padding: const EdgeInsets.all(5),
                              border: Border.all(
                                color: isSelected
                                    ? cs.primary
                                    : cs.outlineVariant.withValues(alpha: 0.6),
                                width: isSelected ? 2 : 1,
                              ),
                              child: ServerImage(
                                imagePath: item.imagePath,
                                thumbnail: true,
                                fit: BoxFit.contain,
                              ),
                            ),
                            if (item.isWishlist)
                              Positioned(
                                bottom: 5,
                                left: 5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cs.secondaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Wishlist',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: cs.onSecondaryContainer,
                                    ),
                                  ),
                                ),
                              ),
                            if (isSelected)
                              Positioned(
                                top: 5,
                                right: 5,
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: cs.primary,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    LucideIcons.check,
                                    color: cs.onPrimary,
                                    size: 13,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _shuffleUnlocked(List<ClothingItem> current) {
    final wardrobe = context.read<WardrobeProvider>();
    final unlocked = current
        .where((i) => !_lockedItemUids.contains(i.uid) && !i.isWishlist)
        .toList();
    if (unlocked.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.outfitNeedUnlocked),
        ),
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
        season: _selectedSeason,
        occasion: _selectedOccasion,
        limit: 4,
      );
      if (swaps.isNotEmpty) {
        final pick = swaps[rng.nextInt(swaps.length)].item;
        final idx = working.indexWhere((p) => p.uid == target.uid);
        if (idx >= 0) working[idx] = pick;
      }
    }

    setState(() {
      _selectedItemUids
        ..clear()
        ..addAll(working.map((p) => p.uid));
    });
  }

  Future<void> _openSaveSheet(List<ClothingItem> selectedItems) async {
    final nameCtrl = TextEditingController(text: _name);
    final notesCtrl = TextEditingController(text: _notes);
    String? occ = _selectedOccasion;
    String? seas = _selectedSeason;
    int rating = _rating;
    final showRating = widget.showRatingPicker ||
        selectedItems.any((i) => i.isWishlist);

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              16 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    ctx.l10n.outfitSaveTitle,
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: ctx.l10n.outfitNameAiLabel,
                      hintText: ctx.l10n.outfitNameHint,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: occ,
                          decoration: InputDecoration(
                            labelText: ctx.l10n.commonOccasion,
                          ),
                          isExpanded: true,
                          items: [
                            DropdownMenuItem(
                              value: null,
                              child: Text(ctx.l10n.commonUnselected),
                            ),
                            ...Occasions.all.map(
                              (o) => DropdownMenuItem(
                                value: o,
                                child: Text(ctx.locTaxonomy(o)),
                              ),
                            ),
                          ],
                          onChanged: (v) => setSheetState(() => occ = v),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: seas,
                          decoration: InputDecoration(
                            labelText: ctx.l10n.commonSeason,
                          ),
                          isExpanded: true,
                          items: [
                            DropdownMenuItem(
                              value: null,
                              child: Text(ctx.l10n.commonUnselected),
                            ),
                            ...Seasons.all.map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(ctx.locTaxonomy(s)),
                              ),
                            ),
                          ],
                          onChanged: (v) => setSheetState(() => seas = v),
                        ),
                      ),
                    ],
                  ),
                  if (showRating) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          ctx.l10n.outfitRatingLabel,
                          style: Theme.of(ctx).textTheme.titleSmall,
                        ),
                        const Spacer(),
                        ...List.generate(5, (i) {
                          final filled = i < rating;
                          return IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              filled
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color: filled
                                  ? const Color(0xFFC2A679)
                                  : Theme.of(ctx).colorScheme.outlineVariant,
                              size: 26,
                            ),
                            onPressed: () {
                              setSheetState(() {
                                rating = rating == i + 1 ? 0 : i + 1;
                              });
                            },
                          );
                        }),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesCtrl,
                    decoration: InputDecoration(
                      labelText: ctx.l10n.commonNotesOptional,
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(ctx, true),
                    icon: const Icon(LucideIcons.save, size: 17),
                    label: Text(ctx.l10n.outfitSaveTitle),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    _name = nameCtrl.text.trim();
    _notes = notesCtrl.text.trim();
    _selectedOccasion = occ;
    _selectedSeason = seas;
    _rating = rating;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      nameCtrl.dispose();
      notesCtrl.dispose();
    });

    if (confirmed == true && mounted) {
      await _save();
    }
  }

  Future<void> _save() async {
    final userProvidedName = _name.isNotEmpty;
    final name = userProvidedName
        ? _name
        : context.l10n.outfitDefaultPrefix(
            DateTime.now().day,
            DateTime.now().month,
          );

    final provider = context.read<OutfitProvider>();
    final created = await provider.createOutfit(
      name: name,
      clothingItemUids: _selectedItemUids.toList(),
      occasion: _selectedOccasion,
      season: _selectedSeason,
      notes: _notes.isEmpty ? null : _notes,
      rating: _rating,
    );

    if (!userProvidedName) {
      provider.autoNameIfDefault(created, userProvidedName: false);
    }

    if (mounted) {
      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.stylistOutfitSaved)),
      );
      Navigator.pop(context);
    }
  }
}
