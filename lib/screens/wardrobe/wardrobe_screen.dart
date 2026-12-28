import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../models/clothing_item.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/weather_service.dart';
import '../../widgets/quick_wear_log_sheet.dart';
import '../../widgets/server_image.dart';
import '../../widgets/skeleton_grid.dart';
import '../add_item/add_item_screen.dart';
import '../add_item/bulk_upload_screen.dart';
import '../outfits/smart_suggest_screen.dart';
import '../outfits/voice_stylist_screen.dart';
import 'clothing_detail_screen.dart';
import 'evaluate_addition_screen.dart';

class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({super.key});

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen> {
  WeatherSnapshot? _weather;

  @override
  void initState() {
    super.initState();
    _loadWeather();
  }

  Future<void> _loadWeather() async {
    final w = await WeatherService.fetchCurrentWeather();
    if (mounted && w != null) {
      setState(() => _weather = w);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wishlistCount = context.watch<WardrobeProvider>().wishlistItems.length;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gardırobum'),
          actions: [
            IconButton(
              icon: const Icon(LucideIcons.searchCheck),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const EvaluateAdditionScreen(),
                  ),
                );
              },
              tooltip: 'Dolabıma Yakışır mı?',
            ),
            IconButton(
              icon: const Icon(LucideIcons.layers),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BulkUploadScreen()),
                );
              },
              tooltip: 'Toplu Ekle',
            ),
            IconButton(
              icon: const Icon(LucideIcons.search),
              onPressed: () => _showSearch(context),
              tooltip: 'Ara',
            ),
            PopupMenuButton<String>(
              icon: const Icon(LucideIcons.filter),
              tooltip: 'Filtrele',
              onSelected: (value) {
                final provider = context.read<WardrobeProvider>();
                if (value == 'favorites') {
                  provider.setShowFavoritesOnly(!provider.showFavoritesOnly);
                } else if (value == 'archived') {
                  provider.setShowArchived(!provider.showArchived);
                }
              },
              itemBuilder: (context) {
                final provider = context.read<WardrobeProvider>();
                return [
                  CheckedPopupMenuItem(
                    value: 'favorites',
                    checked: provider.showFavoritesOnly,
                    child: const Text('Sadece Favoriler'),
                  ),
                  CheckedPopupMenuItem(
                    value: 'archived',
                    checked: provider.showArchived,
                    child: const Text('Arşivlenmiş'),
                  ),
                ];
              },
            ),
          ],
          bottom: TabBar(
            tabs: [
              const Tab(text: 'Gardırop'),
              Tab(
                text: wishlistCount > 0
                    ? 'Wishlist ($wishlistCount)'
                    : 'Wishlist',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            Column(
              children: [
                if (_weather != null) _WeatherBanner(weather: _weather!),
                _CategoryChips(),
                const Expanded(child: _ClothingGrid()),
              ],
            ),
            const _WishlistView(),
          ],
        ),
      ),
    );
  }

  void _showSearch(BuildContext context) {
    showSearch(context: context, delegate: _ClothingSearchDelegate());
  }
}

class _WeatherBanner extends StatelessWidget {
  final WeatherSnapshot weather;

  const _WeatherBanner({required this.weather});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            cs.surfaceContainerLow,
            cs.primary.withValues(alpha: 0.14),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: cs.primary.withValues(alpha: 0.28),
          width: 1,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 540;
          final weatherInfo = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  weather.isRainy ? LucideIcons.cloudRain : LucideIcons.sun,
                  size: 20,
                  color: cs.primary,
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${weather.city} • ${weather.tempC.toStringAsFixed(0)}°C',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: cs.onSurface,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${weather.conditionText} • ${weather.recommendedSeason}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          final actions = Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          VoiceStylistScreen(initialWeather: weather),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.mic, size: 16),
                label: const Text('Sesli Stilist'),
              ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SmartSuggestScreen(weather: weather),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.sparkles, size: 16),
                label: const Text('Bugün Ne Giysem?'),
              ),
              OutlinedButton.icon(
                onPressed: () => showQuickWearLogSheet(context),
                icon: const Icon(LucideIcons.calendarCheck, size: 16),
                label: const Text('Bugün Giydim'),
              ),
            ],
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                weatherInfo,
                const SizedBox(height: 10),
                actions,
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: weatherInfo),
              const SizedBox(width: 12),
              actions,
            ],
          );
        },
      ),
    );
  }
}

class _CategoryChips extends StatelessWidget {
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

    return SizedBox(
      height: 50,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: const Text('Tümü'),
              selected: provider.selectedCategory == null,
              onSelected: (_) => provider.setCategory(null),
            ),
          ),
          ...visibleCategories.map(
            (category) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(category),
                selected: provider.selectedCategory == category,
                onSelected: (_) => provider.setCategory(
                  provider.selectedCategory == category ? null : category,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClothingGrid extends StatelessWidget {
  const _ClothingGrid();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WardrobeProvider>();
    if (provider.isLoading) {
      return const SkeletonGrid(itemCount: 8, childAspectRatio: 0.68);
    }
    final items = provider.items;

    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              LucideIcons.shirt,
              size: 80,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              'Gardırobun boş',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'İlk kıyafetini eklemek için + butonuna bas',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.68,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) => _ClothingCard(item: items[index]),
    );
  }
}

class _WishlistView extends StatelessWidget {
  const _WishlistView();

  @override
  Widget build(BuildContext context) {
    final wishlistItems = context.watch<WardrobeProvider>().wishlistItems;

    if (wishlistItems.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                LucideIcons.shoppingBag,
                size: 80,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 16),
              Text(
                'Wishlist boş',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Almayı düşündüğün parçaları ekleyip gardırobunla kaç kombin çıkaracağını görebilirsin',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AddItemScreen(initialIsWishlist: true),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.plus),
                label: const Text('Wishlist\'e Ekle'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const EvaluateAdditionScreen(),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.searchCheck, size: 18),
                label: const Text('Alınır mı? Hızlı Kontrol'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const AddItemScreen(initialIsWishlist: true),
                      ),
                    );
                  },
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('Wishlist\'e Parça Ekle'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const EvaluateAdditionScreen(),
                      ),
                    );
                  },
                  icon: const Icon(LucideIcons.searchCheck, size: 18),
                  label: const Text('Alınır mı? Hızlı Kontrol'),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.68,
            ),
            itemCount: wishlistItems.length,
            itemBuilder: (context, index) {
              final item = wishlistItems[index];
              return _ClothingCard(item: item, showPriceBadge: true);
            },
          ),
        ),
      ],
    );
  }
}

class _ClothingCard extends StatelessWidget {
  final ClothingItem item;
  final bool showPriceBadge;

  const _ClothingCard({required this.item, this.showPriceBadge = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ClothingDetailScreen(item: item)),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ServerImage(
                    imagePath: item.imagePath,
                    fit: BoxFit.cover,
                  ),
                  if (showPriceBadge && item.price != null)
                    Positioned(
                      bottom: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '₺${item.price!.toStringAsFixed(0)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  if (item.isFavorite)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.favorite_rounded,
                          color: Colors.redAccent,
                          size: 14,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: cs.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.subCategory ?? item.category,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (item.colors.isNotEmpty)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: item.colors.take(3).map((c) {
                            final v = int.tryParse('FF${c.hex}', radix: 16);
                            return Container(
                              margin: const EdgeInsets.only(left: 3),
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: v != null ? Color(v) : Colors.grey,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: cs.outlineVariant,
                                  width: 0.8,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                    ],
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

class _ClothingSearchDelegate extends SearchDelegate<ClothingItem?> {
  _ClothingSearchDelegate() : super(searchFieldLabel: 'Kıyafet ara...');

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      IconButton(icon: const Icon(LucideIcons.x), onPressed: () => query = ''),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(LucideIcons.arrowLeft),
      onPressed: () => close(context, null),
    );
  }

  @override
  Widget buildResults(BuildContext context) => _buildSearchResults(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildSearchResults(context);

  Widget _buildSearchResults(BuildContext context) {
    final provider = context.read<WardrobeProvider>();
    final allItems = provider.allItems.where((item) {
      if (query.isEmpty) return false;
      final q = query.toLowerCase();
      return item.name.toLowerCase().contains(q) ||
          item.category.toLowerCase().contains(q) ||
          (item.brand?.toLowerCase().contains(q) ?? false);
    }).toList();

    if (allItems.isEmpty) {
      return const Center(child: Text('Sonuç bulunamadı'));
    }

    return ListView.builder(
      itemCount: allItems.length,
      itemBuilder: (context, index) {
        final item = allItems[index];
        return ListTile(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: ServerImage(
              imagePath: item.imagePath,
              width: 50,
              height: 50,
              fit: BoxFit.cover,
            ),
          ),
          title: Text(item.name),
          subtitle: Text(item.category),
          onTap: () {
            close(context, item);
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ClothingDetailScreen(item: item),
              ),
            );
          },
        );
      },
    );
  }
}
