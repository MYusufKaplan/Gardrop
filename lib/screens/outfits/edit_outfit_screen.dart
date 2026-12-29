import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/outfit.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/outfit_scoring_service.dart';
import '../../services/preference_learning_service.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';

class EditOutfitScreen extends StatefulWidget {
  final Outfit outfit;

  const EditOutfitScreen({super.key, required this.outfit});

  @override
  State<EditOutfitScreen> createState() => _EditOutfitScreenState();
}

class _EditOutfitScreenState extends State<EditOutfitScreen> {
  late Set<String> _selectedItemUids;
  late String _name;
  late String _notes;
  late String? _selectedOccasion;
  late String? _selectedSeason;
  String? _filterCategory;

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
    _name = widget.outfit.name;
    _notes = widget.outfit.notes ?? '';
    _selectedItemUids = Set.from(widget.outfit.clothingItemUids);
    _selectedOccasion = widget.outfit.occasion;
    _selectedSeason = widget.outfit.season;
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
        title: Text(context.l10n.editOutfitTitle),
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
              onPressed: _selectedItemUids.length >= 2 ? _openSaveSheet : null,
              child: Text(context.l10n.commonSave),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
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
                      child: Text(
                        context.l10n.outfitPickMin2,
                        style: tt.titleSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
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
                                            onTap: () => setState(
                                              () => _selectedItemUids.remove(
                                                item.uid,
                                              ),
                                            ),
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
                              const SizedBox(height: 4),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: () =>
                                      setState(() => _selectedItemUids.clear()),
                                  child: Text(context.l10n.commonClear),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),

          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                ChoiceChip(
                  label: Text(context.l10n.commonAll),
                  showCheckmark: false,
                  selected: _filterCategory == null,
                  onSelected: (_) => setState(() => _filterCategory = null),
                ),
                const SizedBox(width: 6),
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
                          onSelected: (_) => setState(
                            () => _filterCategory = _filterCategory == cat
                                ? null
                                : cat,
                          ),
                        ),
                      );
                    }),
              ],
            ),
          ),

          Expanded(
            flex: 6,
            child: filteredItems.isEmpty
                ? Center(
                    child: Text(
                      context.l10n.outfitEmptyCat,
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

  Future<void> _openSaveSheet() async {
    final nameCtrl = TextEditingController(text: _name);
    final notesCtrl = TextEditingController(text: _notes);
    String? occ = _selectedOccasion;
    String? seas = _selectedSeason;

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
                    ctx.l10n.commonSaveChanges,
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: ctx.l10n.outfitNameLabel,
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
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesCtrl,
                    decoration: InputDecoration(
                      labelText: ctx.l10n.commonNotes,
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(ctx, true),
                    icon: const Icon(LucideIcons.check, size: 17),
                    label: Text(ctx.l10n.commonSave),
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      nameCtrl.dispose();
      notesCtrl.dispose();
    });

    if (confirmed == true && mounted) {
      await _save();
    }
  }

  Future<void> _save() async {
    final outfit = widget.outfit;
    outfit.name = _name.isEmpty ? outfit.name : _name;
    outfit.clothingItemUids = _selectedItemUids.toList();
    outfit.occasion = _selectedOccasion;
    outfit.season = _selectedSeason;
    outfit.notes = _notes.isEmpty ? null : _notes;

    await context.read<OutfitProvider>().updateOutfit(outfit);

    if (mounted) {
      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.outfitUpdated)),
      );
      Navigator.pop(context);
    }
  }
}
