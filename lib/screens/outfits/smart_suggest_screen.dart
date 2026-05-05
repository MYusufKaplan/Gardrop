import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/color_harmony_service.dart';
import '../../services/outfit_suggestion_service.dart';
import '../../widgets/outfit_collage.dart';
import 'suggestion_detail_screen.dart';

class SmartSuggestScreen extends StatefulWidget {
  const SmartSuggestScreen({super.key});

  @override
  State<SmartSuggestScreen> createState() => _SmartSuggestScreenState();
}

class _SmartSuggestScreenState extends State<SmartSuggestScreen> {
  String? _targetSeason;
  String? _targetOccasion;
  bool _hijabiMode = false;
  final List<ScoredOutfit> _suggestions = [];
  bool _isGenerating = false;
  bool _exhausted = false;

  /// Önerilerden hariç tutulan kıyafet uid'leri
  final Set<String> _excludedItemUids = {};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Akıllı Öneri'),
        actions: [
          if (_excludedItemUids.isNotEmpty)
            Badge(
              label: Text('${_excludedItemUids.length}'),
              child: IconButton(
                icon: const Icon(Icons.person_off),
                onPressed: _showExcludedSheet,
                tooltip: 'Hariç Tutulanlar',
              ),
            ),
          IconButton(
            icon: const Icon(Icons.person_off_outlined),
            onPressed: _showExcludePickerSheet,
            tooltip: 'Kıyafet Hariç Tut',
          ),
        ],
      ),
      body: Column(
        children: [
          // Filtreler
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _targetOccasion,
                    decoration: const InputDecoration(
                      labelText: 'Kullanım',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Hepsi')),
                      ...Occasions.all.map(
                        (o) => DropdownMenuItem(value: o, child: Text(o)),
                      ),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _targetOccasion = v;
                        _reset();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _targetSeason,
                    decoration: const InputDecoration(
                      labelText: 'Mevsim',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Hepsi')),
                      ...Seasons.all.map(
                        (s) => DropdownMenuItem(value: s, child: Text(s)),
                      ),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _targetSeason = v;
                        _reset();
                      });
                    },
                  ),
                ),
              ],
            ),
          ),

          // Tesettür modu toggle
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.checkroom, size: 20),
                const SizedBox(width: 8),
                const Text('Tesettür Modu'),
                const Spacer(),
                Switch(
                  value: _hijabiMode,
                  onChanged: (v) {
                    setState(() {
                      _hijabiMode = v;
                      _reset();
                    });
                  },
                ),
              ],
            ),
          ),

          const Divider(),

          // Öneriler listesi
          Expanded(
            child: _suggestions.isEmpty && !_isGenerating
                ? _buildEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _suggestions.length + 1, // +1 for bottom button
                    itemBuilder: (context, index) {
                      if (index == _suggestions.length) {
                        return _buildLoadMoreButton();
                      }
                      return _SuggestionCard(
                        suggestion: _suggestions[index],
                        index: index + 1,
                        onSave: () => _saveOutfit(_suggestions[index]),
                        occasion: _targetOccasion,
                        season: _targetSeason,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadMoreButton() {
    if (_exhausted) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'Tüm olası kombinler gösterildi',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: OutlinedButton.icon(
          onPressed: _isGenerating ? null : _generateMore,
          icon: _isGenerating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add),
          label: Text(
            _suggestions.isEmpty ? 'Öneriler Oluştur' : 'Daha Fazla Öneri',
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.auto_awesome,
            size: 64,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 16),
          Text(
            'Filtreleri seç ve öneriler oluştur',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _generateMore,
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Öneriler Oluştur'),
          ),
        ],
      ),
    );
  }

  void _reset() {
    _suggestions.clear();
    _exhausted = false;
  }

  void _generateMore() {
    setState(() => _isGenerating = true);

    final allItems = context.read<WardrobeProvider>().allItems;

    // Hariç tutulanları çıkar
    final items = allItems
        .where((i) => !_excludedItemUids.contains(i.uid))
        .toList();

    // Kaydedilmiş kombinlerin key'lerini topla (§2.5)
    final savedKeys = context
        .read<OutfitProvider>()
        .allOutfits
        .map((o) => (List<String>.from(o.clothingItemUids)..sort()).join(','))
        .toSet();

    // Zaten gösterilen önerilerin key'lerini de hariç tut
    final shownKeys = _suggestions
        .map((s) => (s.pieces.map((p) => p.uid).toList()..sort()).join(','))
        .toSet();

    final allExcludedKeys = {...savedKeys, ...shownKeys};

    Future.delayed(const Duration(milliseconds: 50), () {
      final newSuggestions = OutfitSuggestionService.suggestOutfits(
        allItems: items,
        targetSeason: _targetSeason,
        targetOccasion: _targetOccasion,
        hijabiMode: _hijabiMode,
        savedCombinationKeys: allExcludedKeys,
        count: 5,
      );

      if (mounted) {
        setState(() {
          if (newSuggestions.isEmpty) {
            _exhausted = true;
          } else {
            _suggestions.addAll(newSuggestions);
          }
          _isGenerating = false;
        });
      }
    });
  }

  Future<void> _saveOutfit(ScoredOutfit suggestion) async {
    final provider = context.read<OutfitProvider>();
    await provider.createOutfit(
      name: 'Akıllı Öneri',
      clothingItemUids: suggestion.pieces.map((p) => p.uid).toList(),
      occasion: _targetOccasion,
      season: _targetSeason,
    );

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Kombin kaydedildi ✓')));
    }
  }

  /// Hariç tutulan kıyafetleri göster ve yönet
  void _showExcludedSheet() {
    final wardrobeProvider = context.read<WardrobeProvider>();
    final excludedItems = wardrobeProvider.allItems
        .where((i) => _excludedItemUids.contains(i.uid))
        .toList();

    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Text(
                    'Hariç Tutulan Kıyafetler',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _excludedItemUids.clear();
                        _reset();
                      });
                      Navigator.pop(ctx);
                    },
                    child: const Text('Tümünü Kaldır'),
                  ),
                ],
              ),
            ),
            if (excludedItems.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Hariç tutulan kıyafet yok'),
              )
            else
              SizedBox(
                height: 120,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: excludedItems.length,
                  itemBuilder: (context, index) {
                    final item = excludedItems[index];
                    return Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _excludedItemUids.remove(item.uid);
                            _reset();
                          });
                          Navigator.pop(ctx);
                        },
                        child: Column(
                          children: [
                            Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.file(
                                    File(item.imagePath),
                                    width: 70,
                                    height: 70,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const Positioned(
                                  top: 2,
                                  right: 2,
                                  child: CircleAvatar(
                                    radius: 10,
                                    backgroundColor: Colors.red,
                                    child: Icon(
                                      Icons.close,
                                      size: 12,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              width: 70,
                              child: Text(
                                item.name,
                                style: Theme.of(context).textTheme.labelSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  /// Hariç tutulacak kıyafet seç
  void _showExcludePickerSheet() {
    final wardrobeProvider = context.read<WardrobeProvider>();
    final availableItems = wardrobeProvider.allItems
        .where((i) => !i.isArchived && !_excludedItemUids.contains(i.uid))
        .toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Hariç Tutulacak Kıyafeti Seç',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Expanded(
              child: GridView.builder(
                controller: scrollController,
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: availableItems.length,
                itemBuilder: (context, index) {
                  final item = availableItems[index];
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _excludedItemUids.add(item.uid);
                        _reset();
                      });
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text('${item.name} hariç tutuldu'),
                          action: SnackBarAction(
                            label: 'Geri Al',
                            onPressed: () {
                              setState(() {
                                _excludedItemUids.remove(item.uid);
                                _reset();
                              });
                            },
                          ),
                        ),
                      );
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        File(item.imagePath),
                        fit: BoxFit.cover,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  final ScoredOutfit suggestion;
  final int index;
  final VoidCallback onSave;
  final String? occasion;
  final String? season;

  const _SuggestionCard({
    required this.suggestion,
    required this.index,
    required this.onSave,
    this.occasion,
    this.season,
  });

  @override
  Widget build(BuildContext context) {
    final harmonyText = ColorHarmonyService.describeHarmony(
      suggestion.displayScore,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SuggestionDetailScreen(
                pieces: suggestion.pieces,
                displayScore: suggestion.displayScore,
                occasion: occasion,
                season: season,
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OutfitCollage(items: suggestion.pieces, height: 220),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Öneri #$index',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        harmonyText,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                      const Spacer(),
                      _ScoreBadge(score: suggestion.displayScore),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    children: suggestion.pieces
                        .expand((p) => p.colors.take(1))
                        .map((c) => c.name)
                        .toSet()
                        .map(
                          (colorName) => Chip(
                            label: Text(colorName),
                            visualDensity: VisualDensity.compact,
                            labelStyle: const TextStyle(fontSize: 11),
                            padding: EdgeInsets.zero,
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onSave,
                      icon: const Icon(Icons.save, size: 18),
                      label: const Text('Kombini Kaydet'),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        '$score',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
    );
  }
}
