import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../models/clothing_item.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/color_harmony_service.dart';
import '../../services/outfit_suggestion_service.dart';
import '../../services/weather_service.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';
import 'suggestion_detail_screen.dart';

class SmartSuggestScreen extends StatefulWidget {
  final ClothingItem? pinnedItem;
  final bool wishlistMode;
  final WeatherSnapshot? weather;

  const SmartSuggestScreen({
    super.key,
    this.pinnedItem,
    this.wishlistMode = false,
    this.weather,
  });

  @override
  State<SmartSuggestScreen> createState() => _SmartSuggestScreenState();
}

class _SmartSuggestScreenState extends State<SmartSuggestScreen> {
  String? _targetSeason;
  String? _targetOccasion;
  bool _hijabiMode = false;
  bool _includeOuterwear = false;
  bool _includeBag = false;
  bool _includeAccessories = true;
  bool _rainSafe = false;
  bool _swipeView = false;
  int _swipeIndex = 0;
  SuggestionMode _mode = SuggestionMode.bruteForce;
  final List<ScoredOutfit> _suggestions = [];
  final Map<String, int> _wishlistRatings = {};
  bool _isGenerating = false;
  bool _exhausted = false;

  /// Önerilerden hariç tutulan kıyafet uid'leri
  final Set<String> _excludedItemUids = {};

  @override
  void initState() {
    super.initState();
    _hijabiMode = context.read<ProfileProvider>().hijabiMode;
    if (widget.pinnedItem?.category == 'Dış Giyim') {
      _includeOuterwear = true;
    }
    if (widget.pinnedItem?.category == 'Çanta') {
      _includeBag = true;
    }
    if (widget.pinnedItem?.category == 'Aksesuar') {
      _includeAccessories = true;
    }
    if (widget.weather != null) {
      _targetSeason = widget.weather!.recommendedSeason;
      _includeOuterwear = widget.weather!.needsOuterwear;
      _rainSafe = widget.weather!.isRainy;
    }
    if (widget.wishlistMode) {
      _swipeView = true;
    }
    if (widget.wishlistMode || widget.weather != null || widget.pinnedItem != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _generateMore();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.wishlistMode
              ? 'Wishlist Kombin Denemesi'
              : widget.weather != null
              ? 'Bugün Ne Giysem?'
              : widget.pinnedItem != null
              ? 'Parça ile Öneri'
              : 'Akıllı Öneri',
        ),
        actions: [
          IconButton(
            icon: Icon(_swipeView ? LucideIcons.list : LucideIcons.layers),
            onPressed: () => setState(() => _swipeView = !_swipeView),
            tooltip: _swipeView ? 'Liste Görünümü' : 'Kart (Kaydır) Görünümü',
          ),
          if (_excludedItemUids.isNotEmpty)
            Badge(
              label: Text('${_excludedItemUids.length}'),
              child: IconButton(
                icon: const Icon(LucideIcons.userX),
                onPressed: _showExcludedSheet,
                tooltip: 'Hariç Tutulanlar',
              ),
            ),
          IconButton(
            icon: const Icon(LucideIcons.userX),
            onPressed: _showExcludePickerSheet,
            tooltip: 'Kıyafet Hariç Tut',
          ),
        ],
      ),
      body: Column(
        children: [
          if (widget.weather != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    widget.weather!.isRainy
                        ? LucideIcons.cloudRain
                        : LucideIcons.sun,
                    size: 16,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${widget.weather!.city}: ${widget.weather!.tempC.toStringAsFixed(0)}°C, ${widget.weather!.conditionText}'
                      '${_rainSafe ? ' • Yağmura uygun ayakkabılar seçildi' : ''}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          if (widget.pinnedItem != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: ServerImage(
                      imagePath: widget.pinnedItem!.imagePath,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.pinnedItem!.name,
                          style: Theme.of(context).textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          widget.wishlistMode
                              ? 'Sadece giyeceğin kombinleri yıldızla puanla'
                              : 'Sabitlenen parça: ${widget.pinnedItem!.category}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          // Tek satır Kompakt Filtre Çubuğu (kombinler ekranın üstünde görünsün)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        if (_targetOccasion != null)
                          _activeFilterPill(_targetOccasion!),
                        if (_targetSeason != null)
                          _activeFilterPill(_targetSeason!),
                        if (_hijabiMode && !context.watch<ProfileProvider>().isMen)
                          _activeFilterPill('Tesettür'),
                        if (_includeOuterwear) _activeFilterPill('Dış Giyim'),
                        if (_includeBag) _activeFilterPill('Çanta'),
                        if (!_includeAccessories)
                          _activeFilterPill('Aksesuarsız'),
                        _activeFilterPill(
                          _mode == SuggestionMode.bruteForce
                              ? 'Tam Arama'
                              : _mode == SuggestionMode.anchorMatch
                              ? 'Ankraj'
                              : 'Renk Önce',
                          neutral: true,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 36),
                  ),
                  onPressed: _showSuggestFiltersSheet,
                  icon: const Icon(LucideIcons.slidersHorizontal, size: 15),
                  label: const Text('Filtreler'),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // Öneriler listesi / Kart kaydırma görünümü (#16)
          Expanded(
            child: _suggestions.isEmpty && !_isGenerating
                ? _buildEmptyState()
                : _swipeView
                ? _buildSwipeDeck()
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final crossAxisCount = w >= 1100
                          ? 4
                          : w >= 760
                          ? 3
                          : 2;
                      return CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                            sliver: SliverGrid(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: crossAxisCount,
                                    childAspectRatio: 0.46,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                  ),
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final suggestion = _suggestions[index];
                                  final key =
                                      (suggestion.pieces
                                              .map((p) => p.uid)
                                              .toList()
                                            ..sort())
                                          .join(',');
                                  return _SuggestionCard(
                                    suggestion: suggestion,
                                    index: index + 1,
                                    onSave: () => _saveOutfit(suggestion),
                                    wishlistMode: widget.wishlistMode,
                                    currentRating: _wishlistRatings[key] ?? 0,
                                    onRate: widget.wishlistMode
                                        ? (rating) => _rateWishlistSuggestion(
                                            suggestion,
                                            key,
                                            rating,
                                          )
                                        : null,
                                    occasion: _targetOccasion,
                                    season: _targetSeason,
                                  );
                                },
                                childCount: _suggestions.length,
                              ),
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: _buildLoadMoreButton(),
                            ),
                          ),
                        ],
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
              : const Icon(LucideIcons.plus),
          label: Text(
            _suggestions.isEmpty ? 'Öneriler Oluştur' : 'Daha Fazla Öneri',
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              LucideIcons.sparkles,
              size: 64,
              color: cs.secondary,
            ),
            const SizedBox(height: 16),
            Text(
              'Filtrelerini seç, hazır olduğunda dolabından birkaç fikir çıkaralım',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: cs.secondary,
                foregroundColor: cs.onSecondary,
              ),
              onPressed: _generateMore,
              icon: const Icon(LucideIcons.sparkles),
              label: const Text('Öneriler Oluştur'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _activeFilterPill(String label, {bool neutral = false}) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: neutral
            ? GardropStudioWell.defaultColor(context)
            : cs.secondaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: neutral
              ? cs.outlineVariant
              : cs.secondary.withValues(alpha: 0.28),
        ),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: neutral ? cs.onSurfaceVariant : cs.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  void _showSuggestFiltersSheet() {
    final isMen = context.read<ProfileProvider>().isMen;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          void update(VoidCallback fn) {
            setSheetState(fn);
            setState(() {
              _reset();
            });
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Öneri Filtreleri',
                      style: Theme.of(ctx).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _targetOccasion,
                            decoration: const InputDecoration(
                              labelText: 'Kullanım',
                            ),
                            isExpanded: true,
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('Hepsi'),
                              ),
                              ...Occasions.all.map(
                                (o) => DropdownMenuItem(
                                  value: o,
                                  child: Text(o),
                                ),
                              ),
                            ],
                            onChanged: (v) =>
                                update(() => _targetOccasion = v),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _targetSeason,
                            decoration: const InputDecoration(
                              labelText: 'Mevsim',
                            ),
                            isExpanded: true,
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('Hepsi'),
                              ),
                              ...Seasons.all.map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(s),
                                ),
                              ),
                            ],
                            onChanged: (v) => update(() {
                              _targetSeason = v;
                              if (v == 'Sonbahar' || v == 'Kış') {
                                _includeOuterwear = true;
                              }
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Parçalar',
                      style: Theme.of(ctx).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (!isMen)
                          FilterChip(
                            label: const Text('Tesettür'),
                            showCheckmark: false,
                            selected: _hijabiMode,
                            onSelected: (v) => update(() => _hijabiMode = v),
                          ),
                        FilterChip(
                          label: const Text('Dış Giyim'),
                          showCheckmark: false,
                          selected: _includeOuterwear,
                          onSelected: (v) =>
                              update(() => _includeOuterwear = v),
                        ),
                        FilterChip(
                          label: const Text('Çanta'),
                          showCheckmark: false,
                          selected: _includeBag,
                          onSelected: (v) => update(() => _includeBag = v),
                        ),
                        FilterChip(
                          label: const Text('Aksesuar'),
                          showCheckmark: false,
                          selected: _includeAccessories,
                          onSelected: (v) =>
                              update(() => _includeAccessories = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Öneri Modu',
                      style: Theme.of(ctx).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    GardropPillSegment<SuggestionMode>(
                      padding: EdgeInsets.zero,
                      selected: _mode,
                      onChanged: (m) => update(() => _mode = m),
                      segments: const [
                        (
                          value: SuggestionMode.bruteForce,
                          label: 'Tam Arama',
                          icon: null,
                        ),
                        (
                          value: SuggestionMode.anchorMatch,
                          label: 'Ankraj',
                          icon: null,
                        ),
                        (
                          value: SuggestionMode.colorFirst,
                          label: 'Renk Önce',
                          icon: null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Theme.of(ctx).colorScheme.secondary,
                          foregroundColor: Theme.of(
                            ctx,
                          ).colorScheme.onSecondary,
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _generateMore();
                        },
                        icon: const Icon(LucideIcons.sparkles, size: 17),
                        label: const Text('Önerileri Yenile'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _reset() {
    _suggestions.clear();
    _swipeIndex = 0;
    _exhausted = false;
  }

  Widget _buildSwipeDeck() {
    if (_swipeIndex >= _suggestions.length) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                LucideIcons.checkCircle2,
                size: 56,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 12),
              Text(
                _exhausted
                    ? 'Tüm olası kombinler incelendi'
                    : 'Bu turdaki kombinler tamamlandı',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              if (!_exhausted)
                FilledButton.icon(
                  onPressed: _isGenerating ? null : _generateMore,
                  icon: const Icon(LucideIcons.sparkles),
                  label: const Text('Daha Fazla Getir'),
                ),
              if (_swipeIndex > 0) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => setState(() => _swipeIndex--),
                  icon: const Icon(LucideIcons.undo2),
                  label: const Text('Öncekine Dön'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final suggestion = _suggestions[_swipeIndex];
    final key = (suggestion.pieces.map((p) => p.uid).toList()..sort()).join(',');
    final rating = _wishlistRatings[key] ?? 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Kart ${_swipeIndex + 1} / ${_suggestions.length}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
              const Spacer(),
              if (_swipeIndex > 0)
                TextButton.icon(
                  onPressed: () => setState(() => _swipeIndex--),
                  icon: const Icon(LucideIcons.undo2, size: 16),
                  label: const Text('Geri Al'),
                ),
            ],
          ),
          Expanded(
            child: Dismissible(
              key: ValueKey('swipe_${key}_$_swipeIndex'),
              direction: DismissDirection.horizontal,
              confirmDismiss: (direction) async {
                HapticFeedback.lightImpact();
                if (direction == DismissDirection.startToEnd) {
                  if (widget.wishlistMode) {
                    await _rateWishlistSuggestion(suggestion, key, 4);
                  } else {
                    await _saveOutfit(suggestion);
                  }
                }
                _advanceSwipe();
                return false;
              },
              background: Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.only(left: 24),
                decoration: BoxDecoration(
                  color: GardropColors.success(context).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      LucideIcons.heart,
                      color: GardropColors.success(context),
                      size: 32,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.wishlistMode ? '4★ Giyerim' : 'Kaydet',
                      style: TextStyle(
                        color: GardropColors.success(context),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              secondaryBackground: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 24),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.x, color: Colors.red, size: 32),
                    SizedBox(height: 4),
                    Text(
                      'Geç',
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SuggestionDetailScreen(
                          pieces: suggestion.pieces,
                          displayScore: suggestion.displayScore,
                          breakdown: suggestion.breakdown,
                          wishlistMode: widget.wishlistMode,
                          occasion: _targetOccasion,
                          season: _targetSeason,
                        ),
                      ),
                    );
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: OutfitCollage(
                          items: suggestion.pieces,
                          height: null,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  ColorHarmonyService.describeHarmony(
                                    suggestion.displayScore,
                                  ),
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                const Spacer(),
                                _ScoreBadge(score: suggestion.displayScore),
                              ],
                            ),
                            if (suggestion.breakdown.highlights.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                suggestion.breakdown.highlights
                                    .take(2)
                                    .join(' • '),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                    ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (widget.wishlistMode) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _advanceSwipe,
                  icon: const Icon(LucideIcons.x, size: 16),
                  label: const Text('Giyilmez'),
                ),
                const SizedBox(width: 12),
                ...List.generate(5, (i) {
                  final filled = i < rating;
                  return IconButton(
                    icon: Icon(
                      filled
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: filled
                          ? GardropColors.warning(context)
                          : Theme.of(context).colorScheme.outline,
                      size: 30,
                    ),
                    onPressed: () async {
                      await _rateWishlistSuggestion(suggestion, key, i + 1);
                      _advanceSwipe();
                    },
                  );
                }),
              ],
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _advanceSwipe,
                    icon: const Icon(LucideIcons.x),
                    label: const Text('Geç'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      await _saveOutfit(suggestion);
                      _advanceSwipe();
                    },
                    icon: const Icon(LucideIcons.heart),
                    label: const Text('Kaydet'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _advanceSwipe() {
    setState(() => _swipeIndex++);
    if (!_exhausted &&
        !_isGenerating &&
        _suggestions.length - _swipeIndex <= 2) {
      _generateMore();
    }
  }

  void _generateMore() {
    setState(() => _isGenerating = true);

    final wardrobeProvider = context.read<WardrobeProvider>();
    final outfitProvider = context.read<OutfitProvider>();
    final ownedItems = wardrobeProvider.ownedItems;

    // Hariç tutulanları çıkar
    final items = ownedItems
        .where((i) => !_excludedItemUids.contains(i.uid))
        .toList();

    // Kaydedilmiş kombinlerin key'lerini topla (§2.5)
    final savedKeys = outfitProvider.allOutfits
        .map((o) => (List<String>.from(o.clothingItemUids)..sort()).join(','))
        .toSet();

    // Zaten gösterilen önerilerin key'lerini de hariç tut
    final shownKeys = _suggestions
        .map((s) => (s.pieces.map((p) => p.uid).toList()..sort()).join(','))
        .toSet();

    final allExcludedKeys = {...savedKeys, ...shownKeys};

    final isMen = context.read<ProfileProvider>().isMen;

    Future.delayed(const Duration(milliseconds: 50), () {
      final newSuggestions = OutfitSuggestionService.suggestOutfits(
        allItems: items,
        targetSeason: _targetSeason,
        targetOccasion: _targetOccasion,
        hijabiMode: isMen ? false : _hijabiMode,
        includeOuterwear: _includeOuterwear,
        includeBag: _includeBag,
        includeAccessories: _includeAccessories,
        rainSafe: _rainSafe,
        pinnedItem: widget.pinnedItem,
        ratedOutfits: outfitProvider.allOutfits,
        savedCombinationKeys: allExcludedKeys,
        count: 5,
        mode: _mode,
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

  Future<void> _rateWishlistSuggestion(
    ScoredOutfit suggestion,
    String key,
    int rating,
  ) async {
    final current = _wishlistRatings[key] ?? 0;
    final nextRating = current == rating ? 0 : rating;
    setState(() {
      _wishlistRatings[key] = nextRating;
    });

    final provider = context.read<OutfitProvider>();
    await provider.upsertRatedOutfit(
      clothingItemUids: suggestion.pieces.map((p) => p.uid).toList(),
      rating: nextRating,
      name: '${widget.pinnedItem?.name ?? 'Wishlist'} Kombini',
      occasion: _targetOccasion,
      season: _targetSeason,
    );
  }

  Future<void> _saveOutfit(ScoredOutfit suggestion) async {
    final provider = context.read<OutfitProvider>();
    final created = await provider.createOutfit(
      name: 'Akıllı Öneri',
      clothingItemUids: suggestion.pieces.map((p) => p.uid).toList(),
      occasion: _targetOccasion,
      season: _targetSeason,
    );
    provider.autoNameIfDefault(created, userProvidedName: false);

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
                                  child: ServerImage(
                                    imagePath: item.imagePath,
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
                                      LucideIcons.x,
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
    final availableItems = wardrobeProvider.ownedItems
        .where((i) => !_excludedItemUids.contains(i.uid))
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
                      child: ServerImage(
                        imagePath: item.imagePath,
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
  final bool wishlistMode;
  final int currentRating;
  final ValueChanged<int>? onRate;
  final String? occasion;
  final String? season;

  const _SuggestionCard({
    required this.suggestion,
    required this.index,
    required this.onSave,
    this.wishlistMode = false,
    this.currentRating = 0,
    this.onRate,
    this.occasion,
    this.season,
  });

  @override
  Widget build(BuildContext context) {
    final harmonyText = ColorHarmonyService.describeHarmony(
      suggestion.displayScore,
    );

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SuggestionDetailScreen(
                pieces: suggestion.pieces,
                displayScore: suggestion.displayScore,
                breakdown: suggestion.breakdown,
                wishlistMode: wishlistMode,
                occasion: occasion,
                season: season,
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Builder(
                builder: (context) {
                  final cal = context.watch<CalendarProvider>();
                  final outfits = context.read<OutfitProvider>().allOutfits;
                  final repeated = cal.recentlyWornMainPieces(
                    suggestion.pieces,
                    outfits,
                  );
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      OutfitCollage(items: suggestion.pieces, height: null),
                      if (repeated.isNotEmpty)
                        Positioned(
                          top: 6,
                          left: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: GardropColors.warning(
                                context,
                              ).withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Yakında giyildi',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '#$index • $harmonyText',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(width: 4),
                      _ScoreBadge(score: suggestion.displayScore),
                    ],
                  ),
                  if (suggestion.breakdown.highlights.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      suggestion.breakdown.highlights.take(2).join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  if (wishlistMode && onRate != null)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (i) {
                        final filled = i < currentRating;
                        return IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 26,
                            minHeight: 26,
                          ),
                          iconSize: 18,
                          icon: Icon(
                            filled
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: filled
                                ? GardropColors.warning(context)
                                : Theme.of(context).colorScheme.outline,
                          ),
                          onPressed: () => onRate!(i + 1),
                        );
                      }),
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: onSave,
                        icon: const Icon(LucideIcons.save, size: 15),
                        label: const Text(
                          'Kaydet',
                          style: TextStyle(fontSize: 12),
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
}

class _ScoreBadge extends StatelessWidget {
  final int score;

  const _ScoreBadge({required this.score});

  @override
  Widget build(BuildContext context) {
    final color = score >= 70
        ? GardropColors.success(context)
        : score >= 50
        ? GardropColors.warning(context)
        : Theme.of(context).colorScheme.error;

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
