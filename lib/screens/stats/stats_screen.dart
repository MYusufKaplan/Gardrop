import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../providers/wardrobe_provider.dart';
import '../../providers/outfit_provider.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final wardrobe = context.watch<WardrobeProvider>();
    final outfits = context.watch<OutfitProvider>();

    final allItems = wardrobe.allItems.where((i) => !i.isArchived).toList();
    final allOutfits = outfits.allOutfits;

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

    return Scaffold(
      appBar: AppBar(title: const Text('İstatistikler')),
      body: allItems.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.bar_chart,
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
          : ListView(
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
                        ),
                      ),
                ],

                const SizedBox(height: 24),

                // Giyim başına maliyet (en verimli parçalar)
                if (allItems.any(
                  (i) => i.price != null && i.timesWorn > 0,
                )) ...[
                  Text(
                    'Giyim Başına Maliyet',
                    style: Theme.of(context).textTheme.titleMedium,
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
                            subtitle: Text(item.category),
                            trailing: Text(
                              '$days gün',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: Colors.orange),
                            ),
                          );
                        }),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 32),
              ],
            ),
    );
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
          icon: Icons.checkroom,
          label: 'Toplam Kıyafet',
          value: '$totalItems',
          color: Colors.blue,
        ),
        _StatCard(
          icon: Icons.style,
          label: 'Toplam Kombin',
          value: '$totalOutfits',
          color: Colors.purple,
        ),
        _StatCard(
          icon: Icons.attach_money,
          label: 'Toplam Değer',
          value: '₺${totalValue.toStringAsFixed(0)}',
          color: Colors.green,
        ),
        _StatCard(
          icon: Icons.archive,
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
