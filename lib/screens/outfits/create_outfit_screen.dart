import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../models/clothing_item.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/outfit_scoring_service.dart';
import '../../services/preference_learning_service.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';

/// #11 Baştan Ayağa Görsel Slot Kombin Oluşturucu + Canlı Puanlama + #2 Otomatik İsimlendirme.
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
  final _nameController = TextEditingController();
  final _notesController = TextEditingController();
  final Set<String> _selectedItemUids = {};
  final Set<String> _lockedItemUids = {};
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
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wardrobeProvider = context.watch<WardrobeProvider>();
    final outfitProvider = context.watch<OutfitProvider>();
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yeni Kombin Oluştur'),
        actions: [
          if (liveScore != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Chip(
                label: Text(
                  'Uyum: $liveScore',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: liveScore >= 70
                        ? Colors.green
                        : liveScore >= 50
                        ? Colors.orange
                        : Colors.red,
                  ),
                ),
                visualDensity: VisualDensity.compact,
              ),
            ),
          TextButton(
            onPressed: _selectedItemUids.length >= 2 ? _save : null,
            child: const Text('Kaydet'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Üst form (Kombin adı + Ortam/Mevsim)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Kombin Adı (boşsa AI isimlendirir)',
                    hintText: 'ör. Ofis Kombini',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedOccasion,
                        decoration: const InputDecoration(
                          labelText: 'Kullanım',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('Seçilmedi'),
                          ),
                          ...Occasions.all.map(
                            (o) => DropdownMenuItem(value: o, child: Text(o)),
                          ),
                        ],
                        onChanged: (v) => setState(() => _selectedOccasion = v),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedSeason,
                        decoration: const InputDecoration(
                          labelText: 'Mevsim',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('Seçilmedi'),
                          ),
                          ...Seasons.all.map(
                            (s) => DropdownMenuItem(value: s, child: Text(s)),
                          ),
                        ],
                        onChanged: (v) => setState(() => _selectedSeason = v),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Baştan Ayağa Canlı Önizleme (#11)
          if (selectedItems.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text(
                        'Baştan Ayağa Önizleme (${selectedItems.length} parça)',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () =>
                            setState(() => _selectedItemUids.clear()),
                        child: const Text('Temizle'),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 170,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 140,
                          child: OutfitCollage(
                            items: selectedItems,
                            height: 170,
                            layout: OutfitCollageLayout.headToToe,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            children: [
                              Expanded(
                                child: ListView(
                                  children: selectedItems.map((item) {
                                    final locked = _lockedItemUids.contains(
                                      item.uid,
                                    );
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Chip(
                                        avatar: InkWell(
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            setState(() {
                                              if (locked) {
                                                _lockedItemUids.remove(item.uid);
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
                                                ? Theme.of(
                                                    context,
                                                  ).colorScheme.primary
                                                : null,
                                          ),
                                        ),
                                        label: Text(
                                          item.name,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        deleteIcon: const Icon(
                                          LucideIcons.x,
                                          size: 14,
                                        ),
                                        onDeleted: () => setState(() {
                                          _selectedItemUids.remove(item.uid);
                                          _lockedItemUids.remove(item.uid);
                                        }),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () =>
                                      _shuffleUnlocked(selectedItems),
                                  icon: const Icon(LucideIcons.dices, size: 15),
                                  label: const Text('Kilitsizleri Karıştır'),
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (widget.showRatingPicker ||
              selectedItems.any((i) => i.isWishlist)) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Text('Puanla:', style: Theme.of(context).textTheme.titleSmall),
                  const Spacer(),
                  ...List.generate(5, (i) {
                    final filled = i < _rating;
                    return IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: '${i + 1} yıldız',
                      icon: Icon(
                        filled
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: filled
                            ? Colors.amber
                            : Theme.of(context).colorScheme.outline,
                        size: 26,
                      ),
                      onPressed: () {
                        setState(() {
                          _rating = _rating == i + 1 ? 0 : i + 1;
                        });
                      },
                    );
                  }),
                ],
              ),
            ),
          ],

          // Baştan Ayağa Slot Filtresi
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                ..._headToToeSlots
                    .where(
                      (cat) =>
                          !context.watch<ProfileProvider>().isMen ||
                          !Categories.womenOnlyCategories.contains(cat),
                    )
                    .map((cat) {
                  final hasInSlot = selectedItems.any((i) => i.category == cat);
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      avatar: hasInSlot
                          ? const Icon(
                              LucideIcons.check,
                              size: 14,
                              color: Colors.green,
                            )
                          : null,
                      label: Text(cat),
                      selected: _filterCategory == cat,
                      onSelected: (_) => setState(
                        () => _filterCategory = _filterCategory == cat
                            ? null
                            : cat,
                      ),
                    ),
                  );
                }),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('Tümü'),
                    selected: _filterCategory == null,
                    onSelected: (_) => setState(() => _filterCategory = null),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // Kıyafet seçim ızgarası
          Expanded(
            child: filteredItems.isEmpty
                ? const Center(child: Text('Bu slotta kıyafet yok'))
                : GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 150,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                    itemCount: filteredItems.length,
                    itemBuilder: (context, index) {
                      final item = filteredItems[index];
                      final isSelected = _selectedItemUids.contains(item.uid);

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isSelected) {
                              _selectedItemUids.remove(item.uid);
                            } else {
                              _selectedItemUids.add(item.uid);
                            }
                          });
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: isSelected
                                ? Border.all(
                                    color: Theme.of(context).colorScheme.primary,
                                    width: 3,
                                  )
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              isSelected ? 7 : 10,
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ServerImage(
                                  imagePath: item.imagePath,
                                  fit: BoxFit.cover,
                                ),
                                if (item.isWishlist)
                                  Positioned(
                                    bottom: 4,
                                    left: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primaryContainer,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Wishlist',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onPrimaryContainer,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (isSelected)
                                  Container(
                                    color: Theme.of(context).colorScheme.primary
                                        .withValues(alpha: 0.3),
                                    child: const Center(
                                      child: Icon(
                                        LucideIcons.checkCircle,
                                        color: Colors.white,
                                        size: 30,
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
        const SnackBar(
          content: Text('Karıştırmak için en az 1 kilitsiz parça olmalı'),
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

  Future<void> _save() async {
    final userTyped = _nameController.text.trim();
    final userProvidedName = userTyped.isNotEmpty;
    final name = userProvidedName
        ? userTyped
        : 'Kombin ${DateTime.now().day}/${DateTime.now().month}';

    final provider = context.read<OutfitProvider>();
    final created = await provider.createOutfit(
      name: name,
      clothingItemUids: _selectedItemUids.toList(),
      occasion: _selectedOccasion,
      season: _selectedSeason,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      rating: _rating,
    );

    if (!userProvidedName) {
      provider.autoNameIfDefault(created, userProvidedName: false);
    }

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Kombin kaydedildi ✓')));
      Navigator.pop(context);
    }
  }
}
