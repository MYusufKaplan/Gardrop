import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../models/clothing_item.dart';
import '../../providers/wardrobe_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../services/api_service.dart';
import '../../services/color_harmony_service.dart';
import '../add_item/add_item_screen.dart';
import '../outfits/smart_suggest_screen.dart';
import '../wardrobe/clothing_detail_screen.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  Map<String, dynamic>? _gapAnalysis;
  bool _isAnalyzingGaps = false;
  Map<String, dynamic>? _styleDna;
  bool _isLoadingDna = false;

  @override
  Widget build(BuildContext context) {
    final wardrobe = context.watch<WardrobeProvider>();
    final outfits = context.watch<OutfitProvider>();

    final allItems = wardrobe.ownedItems;
    final wishlistUids = wardrobe.wishlistUids;
    final allOutfits = outfits.allOutfits
        .where((o) => !o.clothingItemUids.any(wishlistUids.contains))
        .toList();

    // Kategori dağılımı
    final categoryCount = <String, int>{};
    for (final item in allItems) {
      categoryCount[item.category] = (categoryCount[item.category] ?? 0) + 1;
    }

    // Renk dağılımı
    final colorCount = <String, int>{};
    for (final item in allItems) {
      for (final color in item.colors) {
        colorCount[color.name] = (colorCount[color.name] ?? 0) + 1;
      }
    }
    final sortedColors = colorCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // En çok giyilenler
    final mostWorn = [...allItems]
      ..sort((a, b) => b.timesWorn.compareTo(a.timesWorn));

    // En az giyilenler
    final leastWorn = [...allItems]
      ..sort((a, b) => a.timesWorn.compareTo(b.timesWorn));

    // Toplam değer
    final totalValue = allItems.fold<double>(
      0,
      (sum, item) => sum + (item.price ?? 0),
    );

    // Ortalama giyim başına maliyet (#14)
    final pricedItems = allItems.where((i) => i.price != null && i.price! > 0);
    final totalPricedCost = pricedItems.fold<double>(0, (s, i) => s + i.price!);
    final totalPricedWears = pricedItems.fold<int>(0, (s, i) => s + i.timesWorn);
    final avgCpw = totalPricedWears > 0 ? totalPricedCost / totalPricedWears : null;

    return Scaffold(
      appBar: AppBar(title: const Text('İstatistikler')),
      body: allItems.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    LucideIcons.barChart2,
                    size: 80,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Henüz istatistik yok',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Kıyafet ekledikçe burada istatistiklerin görünecek',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                ],
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                // Genel özet
                _SummaryCards(
                  totalItems: allItems.length,
                  totalOutfits: allOutfits.length,
                  totalValue: totalValue,
                  archivedCount: wardrobe.allItems
                      .where((i) => i.isArchived)
                      .length,
                ),

                const SizedBox(height: 24),

                // Kategori dağılımı
                Text(
                  'Kategori Dağılımı',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                ...Categories.all
                    .where((c) => categoryCount.containsKey(c))
                    .map((category) {
                      final count = categoryCount[category]!;
                      final percentage = count / allItems.length;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _BarRow(
                          label: category,
                          count: count,
                          percentage: percentage,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      );
                    }),

                const SizedBox(height: 24),

                // Renk dağılımı
                if (sortedColors.isNotEmpty) ...[
                  Text(
                    'Renk Dağılımı',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  ...sortedColors.take(10).map((entry) {
                    final percentage = entry.value / allItems.length;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _BarRow(
                        label: entry.key,
                        count: entry.value,
                        percentage: percentage.clamp(0.0, 1.0),
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                    );
                  }),
                ],

                const SizedBox(height: 24),

                // En çok giyilenler
                if (mostWorn.any((i) => i.timesWorn > 0)) ...[
                  Text(
                    'En Çok Giyilenler',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  ...mostWorn
                      .where((i) => i.timesWorn > 0)
                      .take(5)
                      .map(
                        (item) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(item.name),
                          subtitle: Text(item.category),
                          trailing: Text(
                            '${item.timesWorn} kez',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                          ),
                        ),
                      ),
                ],

                const SizedBox(height: 24),

                // Hiç giyilmeyenler
                if (leastWorn.any((i) => i.timesWorn == 0)) ...[
                  Text(
                    'Hiç Giyilmeyenler',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${leastWorn.where((i) => i.timesWorn == 0).length} parça hiç giyilmemiş',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...leastWorn
                      .where((i) => i.timesWorn == 0)
                      .take(5)
                      .map(
                        (item) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(item.name),
                          subtitle: Text(item.category),
                          trailing: TextButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      SmartSuggestScreen(pinnedItem: item),
                                ),
                              );
                            },
                            child: const Text('Kombin Öner'),
                          ),
                        ),
                      ),
                ],

                const SizedBox(height: 24),

                // Giyim başına maliyet (en verimli parçalar)
                if (allItems.any(
                  (i) => i.price != null && i.timesWorn > 0,
                )) ...[
                  Row(
                    children: [
                      Text(
                        'Giyim Başına Maliyet',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const Spacer(),
                      if (avgCpw != null)
                        Chip(
                          label: Text(
                            'Ort. ₺${avgCpw.toStringAsFixed(1)}/giyim',
                            style: const TextStyle(fontSize: 12),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'En verimli parçaların (fiyat ÷ giyilme)',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...(() {
                    final withCost =
                        allItems
                            .where((i) => i.price != null && i.timesWorn > 0)
                            .toList()
                          ..sort(
                            (a, b) => (a.price! / a.timesWorn).compareTo(
                              b.price! / b.timesWorn,
                            ),
                          );
                    return withCost.take(5).map((item) {
                      final costPerWear = item.price! / item.timesWorn;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.name),
                        subtitle: Text(
                          '${item.timesWorn} kez giyildi • ₺${item.price!.toStringAsFixed(0)}',
                        ),
                        trailing: Text(
                          '₺${costPerWear.toStringAsFixed(1)}/giyim',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      );
                    });
                  })(),
                ],

                const SizedBox(height: 24),

                // Mevsimsel özet
                Builder(
                  builder: (context) {
                    final now = DateTime.now();
                    final currentSeason = _getCurrentSeason(now.month);
                    final seasonItems = allItems
                        .where(
                          (i) =>
                              i.seasons.contains(currentSeason) ||
                              i.seasons.isEmpty,
                        )
                        .toList();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bu Mevsim: $currentSeason',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${seasonItems.length} parça bu mevsime uygun',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          children: Categories.all
                              .map((cat) {
                                final count = seasonItems
                                    .where((i) => i.category == cat)
                                    .length;
                                if (count == 0) return null;
                                return Chip(
                                  label: Text('$cat: $count'),
                                  visualDensity: VisualDensity.compact,
                                );
                              })
                              .whereType<Widget>()
                              .toList(),
                        ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 24),

                // Uzun süredir giyilmeyenler
                Builder(
                  builder: (context) {
                    final now = DateTime.now();
                    final forgotten =
                        allItems.where((i) {
                            if (i.timesWorn == 0) {
                              return false; // Zaten "hiç giyilmeyenler"de
                            }
                            final daysSinceAdded = now
                                .difference(i.updatedAt)
                                .inDays;
                            return daysSinceAdded > 30;
                          }).toList()
                          ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));

                    if (forgotten.isEmpty) return const SizedBox.shrink();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Unutulan Parçalar',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '30+ gündür giyilmemiş',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.outline,
                              ),
                        ),
                        const SizedBox(height: 8),
                        ...forgotten.take(5).map((item) {
                          final days = now.difference(item.updatedAt).inDays;
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(item.name),
                            subtitle: Text('${item.category} • $days gün'),
                            trailing: TextButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        SmartSuggestScreen(pinnedItem: item),
                                  ),
                                );
                              },
                              child: const Text('Kombin Öner'),
                            ),
                          );
                        }),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 24),

                // #15 Görsel Renk Haritası (Hue × Açıklık)
                if (allItems.any((i) => i.colors.isNotEmpty)) ...[
                  Text(
                    'Gardırop Renk Haritası',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sol şerit nötrler, sağ alan ise ton × açıklık dağılımını gösterir',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _WardrobeColorMap(items: allItems),
                  const SizedBox(height: 24),
                ],

                // #7 Kişisel Stil DNA Kartı
                _buildStyleDnaCard(),
                const SizedBox(height: 24),

                // AI Gardırop Eksikleri (#8)
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              LucideIcons.sparkles,
                              size: 18,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'AI Gardırop Eksikleri',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            FilledButton.tonal(
                              onPressed: _isAnalyzingGaps
                                  ? null
                                  : _analyzeGaps,
                              child: Text(
                                _isAnalyzingGaps
                                    ? 'Analiz...'
                                    : _gapAnalysis == null
                                    ? 'Analiz Et'
                                    : 'Yenile',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (_gapAnalysis == null)
                          Text(
                            'Gardırobundaki renk ve kategori dengesini inceleyip en çok yeni kombin açacak eksik parçaları bul.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.outline,
                                ),
                          )
                        else ...[
                          Text(_gapAnalysis!['summary'] as String? ?? ''),
                          const SizedBox(height: 10),
                          ...((_gapAnalysis!['gaps'] as List<dynamic>? ??
                                  const [])
                              .whereType<Map<String, dynamic>>()
                              .map((gap) {
                                final title = gap['title'] as String? ?? '';
                                final reason = gap['reason'] as String? ?? '';
                                final est =
                                    (gap['estimatedNewOutfits'] as num?)
                                        ?.toInt() ??
                                    0;
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                title,
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.titleSmall,
                                              ),
                                            ),
                                            if (est > 0)
                                              Chip(
                                                label: Text('+$est kombin'),
                                                visualDensity:
                                                    VisualDensity.compact,
                                              ),
                                          ],
                                        ),
                                        if (reason.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            reason,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.bodySmall,
                                          ),
                                        ],
                                        const SizedBox(height: 8),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: OutlinedButton.icon(
                                            onPressed: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) => AddItemScreen(
                                                    initialIsWishlist: true,
                                                    initialName: title,
                                                    initialCategory:
                                                        gap['category']
                                                            as String?,
                                                    initialSubCategory:
                                                        gap['subCategory']
                                                            as String?,
                                                    initialFit:
                                                        gap['fit'] as String?,
                                                    initialFabric:
                                                        gap['fabric']
                                                            as String?,
                                                    initialColorName:
                                                        gap['colorName']
                                                            as String?,
                                                    initialColorHex:
                                                        gap['colorHex']
                                                            as String?,
                                                  ),
                                                ),
                                              );
                                            },
                                            icon: const Icon(
                                              LucideIcons.shoppingBag,
                                              size: 16,
                                            ),
                                            label: const Text(
                                              'Wishlist\'e Ekle',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              })),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
    );
  }

  Future<void> _analyzeGaps() async {
    setState(() => _isAnalyzingGaps = true);
    try {
      final res = await ApiService.analyzeWardrobeGaps();
      if (mounted) {
        setState(() => _gapAnalysis = res);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Analiz hatası: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzingGaps = false);
    }
  }

  Widget _buildStyleDnaCard() {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  LucideIcons.fingerprint,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Stil DNA\'m',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                FilledButton.tonal(
                  onPressed: _isLoadingDna ? null : _loadStyleDna,
                  child: Text(
                    _isLoadingDna
                        ? 'Çıkarılıyor...'
                        : _styleDna == null
                        ? 'Oluştur'
                        : 'Yenile',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (_styleDna == null)
              Text(
                'Favori kombinlerinden ve en çok giydiğin parçalardan kişisel stil profilini çıkar.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              )
            else ...[
              Text(
                _styleDna!['archetype'] as String? ?? '',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(_styleDna!['summary'] as String? ?? ''),
              const SizedBox(height: 10),
              if ((_styleDna!['signatureColors'] as List<dynamic>?)
                      ?.isNotEmpty ==
                  true) ...[
                Text(
                  'İmza Renklerin',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: (_styleDna!['signatureColors'] as List<dynamic>)
                      .whereType<Map<String, dynamic>>()
                      .map((c) {
                        final hex = (c['hex'] as String? ?? '808080')
                            .replaceAll('#', '');
                        final v = int.tryParse('FF$hex', radix: 16);
                        return Chip(
                          avatar: CircleAvatar(
                            backgroundColor: v != null ? Color(v) : Colors.grey,
                            radius: 10,
                          ),
                          label: Text(c['name'] as String? ?? ''),
                          visualDensity: VisualDensity.compact,
                        );
                      })
                      .toList(),
                ),
                const SizedBox(height: 8),
              ],
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ...((_styleDna!['favoriteFits'] as List<dynamic>? ?? const [])
                      .map((f) => Chip(
                            label: Text('Kesim: $f'),
                            visualDensity: VisualDensity.compact,
                          ))),
                  ...((_styleDna!['favoriteFabrics'] as List<dynamic>? ??
                          const [])
                      .map((f) => Chip(
                            label: Text('Doku: $f'),
                            visualDensity: VisualDensity.compact,
                          ))),
                ],
              ),
              if ((_styleDna!['styleTips'] as List<dynamic>?)?.isNotEmpty ==
                  true) ...[
                const SizedBox(height: 10),
                ...(_styleDna!['styleTips'] as List<dynamic>).map(
                  (t) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      '• $t',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _loadStyleDna() async {
    setState(() => _isLoadingDna = true);
    try {
      final res = await ApiService.getStyleDna();
      if (mounted) setState(() => _styleDna = res);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Stil DNA hatası: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingDna = false);
    }
  }

  static String _getCurrentSeason(int month) {
    if (month >= 3 && month <= 5) return 'İlkbahar';
    if (month >= 6 && month <= 8) return 'Yaz';
    if (month >= 9 && month <= 11) return 'Sonbahar';
    return 'Kış';
  }
}

class _SummaryCards extends StatelessWidget {
  final int totalItems;
  final int totalOutfits;
  final double totalValue;
  final int archivedCount;

  const _SummaryCards({
    required this.totalItems,
    required this.totalOutfits,
    required this.totalValue,
    required this.archivedCount,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.6,
      children: [
        _StatCard(
          icon: LucideIcons.shirt,
          label: 'Toplam Kıyafet',
          value: '$totalItems',
          color: Colors.blue,
        ),
        _StatCard(
          icon: LucideIcons.sparkles,
          label: 'Toplam Kombin',
          value: '$totalOutfits',
          color: Colors.purple,
        ),
        _StatCard(
          icon: LucideIcons.banknote,
          label: 'Toplam Değer',
          value: '₺${totalValue.toStringAsFixed(0)}',
          color: Colors.green,
        ),
        _StatCard(
          icon: LucideIcons.archive,
          label: 'Arşivde',
          value: '$archivedCount',
          color: Colors.orange,
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarRow extends StatelessWidget {
  final String label;
  final int count;
  final double percentage;
  final Color color;

  const _BarRow({
    required this.label,
    required this.count,
    required this.percentage,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 100,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percentage,
              backgroundColor: color.withValues(alpha: 0.1),
              color: color,
              minHeight: 16,
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 30,
          child: Text(
            '$count',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}

/// #15 Gardırop Renk Haritası — OKLCH ton × açıklık dağılımını çizer.
class _WardrobeColorMap extends StatelessWidget {
  final List<ClothingItem> items;

  const _WardrobeColorMap({required this.items});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dots = <({ClothingItem item, Color color, double x, double y})>[];

    for (final item in items) {
      if (item.colorHexValues.isEmpty) continue;
      final hex = item.colorHexValues.first.replaceAll('#', '');
      final val = int.tryParse('FF$hex', radix: 16);
      if (val == null) continue;
      try {
        final ok = ColorHarmonyService.hexToOKLCH(hex);
        final isNeutral = ColorHarmonyService.isNeutralOKLCH(ok);
        final x = isNeutral ? 0.08 : (0.18 + (ok.h / 360.0) * 0.78);
        final y = (1.0 - ok.l).clamp(0.08, 0.92);
        dots.add((item: item, color: Color(val), x: x, y: y));
      } catch (_) {}
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            SizedBox(
              height: 170,
              width: double.infinity,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  const h = 170.0;
                  return Stack(
                    children: [
                      CustomPaint(
                        size: Size(w, h),
                        painter: _ColorMapBgPainter(
                          dividerColor: cs.outlineVariant,
                          labelColor: cs.onSurfaceVariant,
                        ),
                      ),
                      ...dots.map(
                        (d) => Positioned(
                          left: (d.x * w - 9).clamp(0.0, w - 18),
                          top: (d.y * h - 9).clamp(0.0, h - 18),
                          child: Tooltip(
                            message:
                                '${d.item.name} (${d.item.colorNames.join(", ")})',
                            child: GestureDetector(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ClothingDetailScreen(item: d.item),
                                ),
                              ),
                              child: Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: d.color,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: cs.surface,
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.25),
                                      blurRadius: 3,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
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

class _ColorMapBgPainter extends CustomPainter {
  final Color dividerColor;
  final Color labelColor;

  _ColorMapBgPainter({required this.dividerColor, required this.labelColor});

  @override
  void paint(Canvas canvas, Size size) {
    final neutralRect = Rect.fromLTWH(0, 0, size.width * 0.15, size.height);
    canvas.drawRect(
      neutralRect,
      Paint()..color = dividerColor.withValues(alpha: 0.2),
    );

    final spectrumRect = Rect.fromLTWH(
      size.width * 0.16,
      size.height - 8,
      size.width * 0.84,
      8,
    );
    const hues = [
      Color(0xFFFF0000),
      Color(0xFFFFFF00),
      Color(0xFF00FF00),
      Color(0xFF00FFFF),
      Color(0xFF0000FF),
      Color(0xFFFF00FF),
      Color(0xFFFF0000),
    ];
    canvas.drawRRect(
      RRect.fromRectAndRadius(spectrumRect, const Radius.circular(4)),
      Paint()
        ..shader = const LinearGradient(colors: hues).createShader(spectrumRect),
    );

    final tp = TextPainter(
      text: TextSpan(
        text: 'Nötr',
        style: TextStyle(color: labelColor, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset((size.width * 0.15 - tp.width) / 2, size.height - 16));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
