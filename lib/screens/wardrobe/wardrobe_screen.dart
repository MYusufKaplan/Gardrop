import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/weather_service.dart';
import '../../utils/currency_format.dart';
import '../../widgets/hanger_peek_sheet.dart';
import '../../widgets/server_image.dart';
import '../../widgets/skeleton_grid.dart';
import '../add_item/add_item_screen.dart';
import '../outfits/smart_suggest_screen.dart';
import 'clothing_detail_screen.dart';
import 'evaluate_addition_screen.dart';

class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({super.key});

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen> {
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  WeatherSnapshot? _weather;
  bool _showWishlist = false;
  bool _compactGrid = false;
  bool _showSearch = false;
  bool _dismissedStarterStrip = false;

  @override
  void initState() {
    super.initState();
    _loadWeather();
    final existing = context.read<WardrobeProvider>().searchQuery;
    if (existing.isNotEmpty) {
      _searchController.text = existing;
      _showSearch = true;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadWeather() async {
    final w = await WeatherService.fetchCurrentWeather();
    if (mounted && w != null) {
      setState(() => _weather = w);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final provider = context.watch<WardrobeProvider>();
    final ownedCount = provider.ownedItems.length;
    final wishlistCount = provider.wishlistItems.length;
    final activeFilterCount = provider.activeFilterCount;
    final searchOpen = _showSearch || provider.searchQuery.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Ruella',
          style: GardropTypography.editorial(
            context,
            fontSize: 24,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          if (!_showWishlist) ...[
            IconButton(
              tooltip: searchOpen
                  ? context.l10n.wardrobeCloseSearch
                  : context.l10n.commonSearch,
              icon: Icon(
                searchOpen ? LucideIcons.x : LucideIcons.search,
                size: 19,
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                if (searchOpen) {
                  _searchController.clear();
                  provider.setSearchQuery('');
                  _searchFocusNode.unfocus();
                  setState(() => _showSearch = false);
                } else {
                  setState(() => _showSearch = true);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _searchFocusNode.requestFocus();
                  });
                }
              },
            ),
            Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  tooltip: context.l10n.commonFilter,
                  icon: const Icon(LucideIcons.slidersHorizontal, size: 19),
                  onPressed: () => _showFilterSheet(context),
                ),
                if (activeFilterCount > 0)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: cs.secondary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const GardropSettingsAvatarButton(),
        ],
      ),
      body: Column(
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: (!_showWishlist && searchOpen)
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      onChanged: provider.setSearchQuery,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        filled: false,
                        hintText: context.l10n.wardrobeSearchHint,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                        prefixIcon: Icon(
                          LucideIcons.search,
                          size: 15,
                          color: cs.onSurfaceVariant,
                        ),
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        suffixIcon: provider.searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(LucideIcons.x, size: 14),
                                onPressed: () {
                                  _searchController.clear();
                                  provider.setSearchQuery('');
                                },
                              )
                            : null,
                        border: UnderlineInputBorder(
                          borderSide: BorderSide(color: cs.outlineVariant),
                        ),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: cs.outlineVariant),
                        ),
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: cs.onSurface,
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          AtelierTabRow<bool>(
            selected: _showWishlist,
            onChanged: (v) {
              setState(() => _showWishlist = v);
              if (v) {
                AnalyticsService.logEvent('wishlist_viewed', category: 'wardrobe');
              }
            },
            segments: [
              (
                value: false,
                label: context.l10n.wardrobeMyCloset,
                count: ownedCount > 0 ? ownedCount : null,
              ),
              (
                value: true,
                label: context.l10n.wardrobeWishlist,
                count: wishlistCount > 0 ? wishlistCount : null,
              ),
            ],
            trailing: IconButton(
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              tooltip: _compactGrid
                  ? context.l10n.wardrobeGrid2
                  : context.l10n.wardrobeGrid3,
              icon: Icon(
                _compactGrid ? LucideIcons.layoutGrid : LucideIcons.grid,
                size: 17,
                color: cs.onSurfaceVariant,
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() => _compactGrid = !_compactGrid);
              },
            ),
          ),
          Expanded(
            child: _showWishlist
                ? _WishlistView(compactGrid: _compactGrid)
                : Column(
                    children: [
                      if (_weather != null) _WeatherWhisper(weather: _weather!),
                      if (ownedCount > 0 &&
                          ownedCount < 5 &&
                          !_dismissedStarterStrip)
                        _StarterProgressStrip(
                          ownedCount: ownedCount,
                          onDismiss: () =>
                              setState(() => _dismissedStarterStrip = true),
                        ),
                      const _CategoryRail(),
                      Expanded(
                        child: _ClothingGrid(
                          compactGrid: _compactGrid,
                          onClearSearch: () {
                            _searchController.clear();
                            provider.setSearchQuery('');
                            setState(() => _showSearch = false);
                          },
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  void _showFilterSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _WardrobeFilterSheet(),
    );
  }
}

class _WeatherWhisper extends StatelessWidget {
  final WeatherSnapshot weather;

  const _WeatherWhisper({required this.weather});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return InkWell(
      onTap: () {
        Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute(
            builder: (_) => SmartSuggestScreen(weather: weather),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: cs.outlineVariant, width: 1),
          ),
        ),
        child: Row(
          children: [
            Text(
              '${weather.tempC.toStringAsFixed(0)}°C',
              style: tt.bodySmall?.copyWith(
                color: cs.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                weather.stylistNote,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              context.l10n.wardrobeWeatherCta,
              style: GardropTypography.eyebrow(
                context,
                fontSize: 9.5,
                color: cs.secondary,
              ).copyWith(letterSpacing: 1.0),
            ),
          ],
        ),
      ),
    );
  }
}

class _StarterProgressStrip extends StatelessWidget {
  final int ownedCount;
  final VoidCallback onDismiss;

  const _StarterProgressStrip({
    required this.ownedCount,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final remaining = (5 - ownedCount).clamp(0, 5);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(
        color: isDark ? GardropColors.darkCard : GardropColors.lightSubtle,
        border: Border(
          bottom: BorderSide(color: cs.outlineVariant, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.wardrobeStarterEyebrow(ownedCount),
                  style: GardropTypography.eyebrow(context, fontSize: 9.2),
                ),
              ),
              InkWell(
                onTap: () {
                  Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute(builder: (_) => const AddItemScreen()),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    context.l10n.wardrobeStarterAdd,
                    style: tt.labelSmall?.copyWith(
                      color: cs.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              IconButton(
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  LucideIcons.x,
                  size: 14,
                  color: cs.onSurfaceVariant,
                ),
                onPressed: onDismiss,
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: (ownedCount / 5).clamp(0.0, 1.0),
              minHeight: 2.5,
              backgroundColor: cs.outlineVariant,
              color: cs.secondary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            context.l10n.wardrobeStarterMsg(remaining),
            style: tt.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
              fontSize: 11.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryRail extends StatelessWidget {
  const _CategoryRail();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WardrobeProvider>();
    final isMen = context.watch<ProfileProvider>().isMen;
    final usedCategories = provider.allItems.map((i) => i.category).toSet();
    final visibleCategories = Categories.all.where(
      (c) =>
          !isMen ||
          !Categories.womenOnlyCategories.contains(c) ||
          usedCategories.contains(c),
    );

    return AtelierCategoryRail(
      selected: provider.selectedCategory,
      onSelected: (cat) {
        provider.setCategory(cat);
        AnalyticsService.logEvent(
          'wardrobe_filtered',
          category: 'wardrobe',
          params: {'filter': 'category', 'value': cat ?? 'all'},
        );
      },
      items: [
        (value: null, label: context.l10n.commonAll, onLongPress: null),
        for (final category in visibleCategories)
          (value: category, label: context.locTaxonomy(category), onLongPress: null),
      ],
    );
  }
}

class _ClothingGrid extends StatelessWidget {
  final bool compactGrid;
  final VoidCallback onClearSearch;

  const _ClothingGrid({
    required this.compactGrid,
    required this.onClearSearch,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WardrobeProvider>();
    if (provider.isLoading) {
      return SkeletonGrid(
        itemCount: compactGrid ? 9 : 6,
        crossAxisCount: compactGrid ? 3 : 2,
        childAspectRatio: compactGrid ? 0.70 : 0.72,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      );
    }

    final items = provider.items;
    final hasQueryOrFilter =
        provider.hasActiveFilters ||
        provider.searchQuery.isNotEmpty ||
        provider.selectedCategory != null;

    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: provider.loadItems,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: constraints.maxHeight,
              child: hasQueryOrFilter
                  ? GardropEmptyState(
                      icon: LucideIcons.search,
                      title: context.l10n.wardrobeNoMatchTitle,
                      message: context.l10n.wardrobeNoMatchMsg,
                      primaryAction: OutlinedButton(
                        onPressed: () {
                          onClearSearch();
                          provider.setCategory(null);
                          provider.clearFilters();
                        },
                        child: Text(context.l10n.commonClearFilters),
                      ),
                    )
                  : GardropEmptyState(
                      icon: LucideIcons.shirt,
                      title: context.l10n.wardrobeEmptyTitle,
                      message: context.l10n.wardrobeEmptyMsg,
                      primaryAction: FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context, rootNavigator: true).push(
                            MaterialPageRoute(
                              builder: (_) => const AddItemScreen(),
                            ),
                          );
                        },
                        icon: const Icon(LucideIcons.plus, size: 17),
                        label: Text(context.l10n.onboardingAddFirst),
                      ),
                    ),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: provider.loadItems,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final crossAxisCount = w >= 1100
              ? 5
              : w >= 840
              ? 4
              : w >= 600
              ? 3
              : (compactGrid ? 3 : 2);
          return GridView.builder(
            padding: EdgeInsets.fromLTRB(
              16,
              6,
              16,
              96 + MediaQuery.paddingOf(context).bottom,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: compactGrid ? 8 : 11,
              mainAxisSpacing: compactGrid ? 12 : 16,
              childAspectRatio: compactGrid ? 0.66 : 0.70,
            ),
                  itemCount: items.length,
                  itemBuilder: (context, index) => _ClothingCard(
                    item: items[index],
                    railItems: items,
                    compact: compactGrid,
                  ),
          );
        },
      ),
    );
  }
}

class _WishlistView extends StatelessWidget {
  final bool compactGrid;

  const _WishlistView({required this.compactGrid});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final provider = context.watch<WardrobeProvider>();
    final wishlistItems = provider.wishlistItems;

    if (wishlistItems.isEmpty) {
      return GardropEmptyState(
        icon: LucideIcons.shoppingBag,
        iconColor: cs.secondary,
        title: context.l10n.wardrobeWishlistEmptyTitle,
        message: context.l10n.wardrobeWishlistEmptyMsg,
        primaryAction: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: cs.secondary,
            foregroundColor: cs.onSecondary,
          ),
          onPressed: () {
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(
                builder: (_) => const EvaluateAdditionScreen(),
              ),
            );
          },
          icon: const Icon(LucideIcons.searchCheck, size: 17),
          label: Text(context.l10n.wardrobeEvaluateBtn),
        ),
        secondaryAction: OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(
                builder: (_) => const AddItemScreen(initialIsWishlist: true),
              ),
            );
          },
          icon: const Icon(LucideIcons.plus, size: 17),
          label: Text(context.l10n.wardrobeAddToWishlist),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.of(context, rootNavigator: true).push(
                      MaterialPageRoute(
                        builder: (_) => const EvaluateAdditionScreen(),
                      ),
                    );
                  },
                  icon: Icon(
                    LucideIcons.searchCheck,
                    size: 16,
                    color: cs.secondary,
                  ),
                  label: Text(
                    context.l10n.wardrobeEvaluateBtn,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const AddItemScreen(initialIsWishlist: true),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.plus, size: 16),
                label: Text(context.l10n.commonAdd),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: provider.loadItems,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final crossAxisCount = w >= 1100
                    ? 5
                    : w >= 840
                    ? 4
                    : w >= 600
                    ? 3
                    : (compactGrid ? 3 : 2);
                return GridView.builder(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    96 + MediaQuery.paddingOf(context).bottom,
                  ),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: compactGrid ? 8 : 11,
                    mainAxisSpacing: compactGrid ? 12 : 16,
                    childAspectRatio: compactGrid ? 0.66 : 0.70,
                  ),
                  itemCount: wishlistItems.length,
                  itemBuilder: (context, index) => _ClothingCard(
                    item: wishlistItems[index],
                    railItems: wishlistItems,
                    showPriceBadge: true,
                    compact: compactGrid,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ClothingCard extends StatelessWidget {
  final ClothingItem item;
  final List<ClothingItem>? railItems;
  final bool showPriceBadge;
  final bool compact;

  const _ClothingCard({
    required this.item,
    this.railItems,
    this.showPriceBadge = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final provider = context.read<WardrobeProvider>();

    return InkWell(
      borderRadius: BorderRadius.circular(GardropRadii.gallery),
      onTap: () {
        Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'clothing_detail'),
            builder: (_) => ClothingDetailScreen(
              item: item,
              railItems: railItems,
            ),
          ),
        );
      },
      onLongPress: () {
        HapticFeedback.mediumImpact();
        showHangerPeekSheet(context, item: item);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: 'clothing-${item.uid}',
                  child: GardropStudioWell(
                    radius: GardropRadii.gallery,
                    padding: EdgeInsets.all(compact ? 4 : 7),
                    child: ServerImage(
                      imagePath: item.imagePath,
                      thumbnail: true,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      provider.toggleFavorite(item);
                    },
                    child: Container(
                      width: compact ? 26 : 30,
                      height: compact ? 26 : 30,
                      decoration: BoxDecoration(
                        color: item.isFavorite
                            ? Colors.black.withValues(alpha: 0.56)
                            : Colors.black.withValues(alpha: 0.24),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        item.isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: item.isFavorite
                            ? const Color(0xFFE06C6C)
                            : Colors.white,
                        size: compact ? 13 : 15,
                      ),
                    ),
                  ),
                ),
                if (showPriceBadge && item.price != null)
                  Positioned(
                    bottom: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.68),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        formatCurrency(item.price!, isEnglish: context.isEn),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(2, compact ? 5 : 7, 2, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: compact ? 11.5 : 12.5,
                    color: cs.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (!compact) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.locTaxonomy(item.subCategory ?? item.category),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: cs.onSurfaceVariant),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (item.colors.isNotEmpty)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: item.colors.take(3).map((c) {
                            final v = int.tryParse(
                              'FF${c.hex.replaceAll('#', '')}',
                              radix: 16,
                            );
                            return Container(
                              margin: const EdgeInsets.only(left: 3),
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: v != null ? Color(v) : Colors.grey,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: cs.outlineVariant,
                                  width: 0.7,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WardrobeFilterSheet extends StatelessWidget {
  const _WardrobeFilterSheet();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WardrobeProvider>();
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(context.l10n.wardrobeFilterSortTitle, style: tt.titleMedium),
                const Spacer(),
                if (provider.hasActiveFilters)
                  TextButton(
                    onPressed: provider.clearFilters,
                    child: Text(context.l10n.commonClear),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(context.l10n.wardrobeSortLabel, style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final opt in [
                  (WardrobeSort.newest, context.l10n.wardrobeSortNewest),
                  (WardrobeSort.mostWorn, context.l10n.wardrobeSortMostWorn),
                  (WardrobeSort.leastWorn, context.l10n.wardrobeSortLeastWorn),
                  (WardrobeSort.name, context.l10n.wardrobeSortName),
                ])
                  ChoiceChip(
                    label: Text(opt.$2),
                    showCheckmark: false,
                    selected: provider.sort == opt.$1,
                    onSelected: (_) => provider.setSort(opt.$1),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(context.l10n.commonSeason, style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: Text(context.l10n.commonAllOption),
                  showCheckmark: false,
                  selected: provider.selectedSeason == null,
                  onSelected: (_) => provider.setSeason(null),
                ),
                ...Seasons.all
                    .where((s) => s != 'Tüm Mevsimler')
                    .map(
                      (s) => ChoiceChip(
                        label: Text(context.locTaxonomy(s)),
                        showCheckmark: false,
                        selected: provider.selectedSeason == s,
                        onSelected: (_) => provider.setSeason(
                          provider.selectedSeason == s ? null : s,
                        ),
                      ),
                    ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.l10n.wardrobeFavoritesOnly),
              value: provider.showFavoritesOnly,
              onChanged: provider.setShowFavoritesOnly,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.l10n.wardrobeShowArchived),
              value: provider.showArchived,
              onChanged: provider.setShowArchived,
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.l10n.commonApply),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
