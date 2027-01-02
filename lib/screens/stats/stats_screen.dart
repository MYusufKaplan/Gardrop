import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../constants/categories.dart';
import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../providers/billing_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/api_service.dart';
import '../../services/color_harmony_service.dart';
import '../../utils/currency_format.dart';
import '../../widgets/billing/billing_prompt_helper.dart';
import '../../widgets/billing/credit_badge.dart';
import '../../widgets/report_ai_content_button.dart';
import '../../widgets/server_image.dart';
import '../../widgets/share_cards/atelier_share_cards.dart';
import '../../widgets/share_cards/atelier_share_sheet.dart';
import '../add_item/add_item_screen.dart';
import '../outfits/smart_suggest_screen.dart';
import '../wardrobe/clothing_detail_screen.dart';

class StatsScreen extends StatefulWidget {
  final Map<String, dynamic>? debugInitialGapAnalysis;
  final Future<bool> Function(Uri uri)? debugUrlLauncher;

  const StatsScreen({
    super.key,
    this.debugInitialGapAnalysis,
    this.debugUrlLauncher,
  });

  /// Builds a Turkish Google Search URL for a Dolap Boşlukları suggestion.
  static Uri buildGapGoogleSearchUri(
    Map<String, dynamic> gap, {
    bool isMen = false,
  }) {
    String lowerTr(String s) =>
        s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

    final title = (gap['title'] as String? ?? '').trim();
    final colorName = (gap['colorName'] as String? ?? '').trim();
    final fabric = (gap['fabric'] as String? ?? '').trim();
    final fit = (gap['fit'] as String? ?? '').trim();
    final subCategory = (gap['subCategory'] as String? ?? '').trim();
    final category = (gap['category'] as String? ?? '').trim();

    final parts = <String>[];
    if (title.isNotEmpty) {
      parts.add(title);
      if (colorName.isNotEmpty &&
          !lowerTr(parts.join(' ')).contains(lowerTr(colorName))) {
        parts.add(colorName);
      }
      if (fabric.isNotEmpty &&
          !lowerTr(parts.join(' ')).contains(lowerTr(fabric))) {
        parts.add(fabric);
      }
    } else {
      for (final token in [colorName, fit, fabric, subCategory, category]) {
        if (token.isNotEmpty) parts.add(token);
      }
    }

    var query = parts.join(' ').trim();
    final lowerQuery = lowerTr(query);
    final genderWord = isMen ? 'erkek' : 'kadın';
    if (query.isNotEmpty &&
        !lowerQuery.contains('kadın') &&
        !lowerQuery.contains('erkek')) {
      query = '$query $genderWord';
    }
    if (query.isEmpty) {
      query = 'kıyafet';
    }

    return Uri.https('www.google.com', '/search', {'q': query, 'hl': 'tr'});
  }

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  Map<String, dynamic>? _gapAnalysis;
  bool _isAnalyzingGaps = false;
  Map<String, dynamic>? _styleDna;
  bool _isLoadingDna = false;

  @override
  void initState() {
    super.initState();
    _gapAnalysis = widget.debugInitialGapAnalysis;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final wardrobe = context.watch<WardrobeProvider>();
    final outfits = context.watch<OutfitProvider>();

    final allItems = wardrobe.ownedItems;
    final wishlistUids = wardrobe.wishlistUids;
    final allOutfits = outfits.allOutfits
        .where((o) => !o.clothingItemUids.any(wishlistUids.contains))
        .toList();

    final categoryCount = <String, int>{};
    for (final item in allItems) {
      categoryCount[item.category] = (categoryCount[item.category] ?? 0) + 1;
    }

    final colorCount = <String, int>{};
    for (final item in allItems) {
      for (final color in item.colors) {
        colorCount[color.name] = (colorCount[color.name] ?? 0) + 1;
      }
    }
    final sortedColors = colorCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final mostWorn = [...allItems]
      ..sort((a, b) => b.timesWorn.compareTo(a.timesWorn));
    final leastWorn = [...allItems]
      ..sort((a, b) => a.timesWorn.compareTo(b.timesWorn));

    final totalValue = allItems.fold<double>(
      0,
      (sum, item) => sum + (item.price ?? 0),
    );
    final pricedItems = allItems.where((i) => i.price != null && i.price! > 0);
    final totalPricedCost = pricedItems.fold<double>(0, (s, i) => s + i.price!);
    final totalPricedWears = pricedItems.fold<int>(0, (s, i) => s + i.timesWorn);
    final avgCpw =
        totalPricedWears > 0 ? totalPricedCost / totalPricedWears : null;

    final now = DateTime.now();
    final forgotten =
        allItems.where((i) {
            if (i.timesWorn == 0) return false;
            return now.difference(i.updatedAt).inDays > 30;
          }).toList()
          ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));

    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.l10n.statsTitle,
          style: GardropTypography.editorial(
            context,
            fontSize: 24,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          if (allItems.isNotEmpty)
            IconButton(
              icon: const Icon(LucideIcons.share2, size: 19),
              tooltip: context.l10n.statsShareSummary,
              onPressed: () {
                showAtelierShareSheet(
                  context,
                  title: context.l10n.statsShareSummary,
                  filePrefix: 'ruella_dolap_ozeti',
                  initialTheme: AtelierPosterTheme.espresso,
                  toggles: [
                    (key: 'hidePrice', label: context.l10n.statsHidePrice, initial: false),
                  ],
                  cardBuilder: (theme, options) => ClosetWrappedShareCard(
                    ownedItems: allItems,
                    outfitCount: allOutfits.length,
                    totalValue: totalValue,
                    archetype: _styleDna?['archetype'] as String?,
                    hidePrice: options['hidePrice'] ?? false,
                    theme: theme,
                  ),
                );
              },
            ),
          const GardropSettingsAvatarButton(),
        ],
      ),
      body: allItems.isEmpty
          ? GardropEmptyState(
              icon: LucideIcons.barChart2,
              iconColor: cs.secondary,
              title: context.l10n.statsEmptyTitle,
              message: context.l10n.statsEmptyMsg,
              primaryAction: FilledButton.icon(
                onPressed: () {
                  Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute(builder: (_) => const AddItemScreen()),
                  );
                },
                icon: const Icon(LucideIcons.plus, size: 17),
                label: Text(context.l10n.statsAddPiece),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    0,
                    6,
                    0,
                    96 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    // 1) Almanac Valuation Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.statsValuationEyebrow,
                            style: GardropTypography.eyebrow(context),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            formatCurrency(totalValue, isEnglish: context.isEn),
                            style: GardropTypography.numericEditorial(
                              context,
                              fontSize: 44,
                            ).copyWith(height: 1.02),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.only(top: 12),
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: cs.outlineVariant,
                                  width: 1,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _AlmanacMetric(
                                    value: '${allItems.length}',
                                    label: context.l10n.commonPieceUpper,
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 30,
                                  color: cs.outlineVariant,
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 14),
                                    child: _AlmanacMetric(
                                      value: '${allOutfits.length}',
                                      label: context.l10n.commonOutfitUpper,
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 30,
                                  color: cs.outlineVariant,
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 14),
                                    child: _AlmanacMetric(
                                      value:
                                          '${wardrobe.allItems.where((i) => i.isArchived).length}',
                                      label: context.l10n.commonArchiveUpper,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const AtelierHairlineRule(),

                    // 2) Proportional Color DNA Ribbon
                    Builder(
                      builder: (context) {
                        final toneCount =
                            ColorDnaAnalyzer.analyze(allItems).length;
                        if (toneCount == 0) return const SizedBox.shrink();
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                16,
                                16,
                                16,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          context.l10n.statsPaletteEyebrow,
                                          style: GardropTypography.eyebrow(
                                            context,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        context.l10n.statsTonesUpper(toneCount),
                                        style: GardropTypography.eyebrow(
                                          context,
                                          fontSize: 9.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  AtelierColorDnaRibbon(items: allItems),
                                ],
                              ),
                            ),
                            const AtelierHairlineRule(),
                          ],
                        );
                      },
                    ),

                    // 3) Dramatic Matte Espresso Stil DNA Folio Spread
                    _buildStyleDnaFolio(),

                    // 4) Full-bleed Warm Linen Dolap Boşlukları Band
                    _buildGapsBand(),

                    // 5) En Çok Giyilenler (Numbered Editorial Index)
                    if (mostWorn.any((i) => i.timesWorn > 0)) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.statsMostWornEyebrow,
                              style: GardropTypography.eyebrow(context),
                            ),
                            const SizedBox(height: 4),
                            ...(() {
                              final top = mostWorn
                                  .where((i) => i.timesWorn > 0)
                                  .take(5)
                                  .toList();
                              return List.generate(top.length, (idx) {
                                final item = top[idx];
                                return AtelierIndexRow(
                                  number: '${idx + 1}'.padLeft(2, '0'),
                                  title: item.name,
                                  subtitle: context.locTaxonomy(item.category),
                                  serifTitle: false,
                                  showDivider: idx < top.length - 1,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                  leadingThumb: SizedBox(
                                    width: 38,
                                    height: 46,
                                    child: GardropStudioWell(
                                      radius: 4,
                                      padding: const EdgeInsets.all(3),
                                      child: ServerImage(
                                        imagePath: item.imagePath,
                                        thumbnail: true,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                  trailing: Text(
                                    context.l10n.commonWornTimesUpper(item.timesWorn),
                                    style: GardropTypography.eyebrow(
                                      context,
                                      fontSize: 9.5,
                                      color: cs.onSurfaceVariant,
                                    ).copyWith(letterSpacing: 0.6),
                                  ),
                                  onTap: () {
                                    Navigator.of(
                                      context,
                                      rootNavigator: true,
                                    ).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ClothingDetailScreen(item: item),
                                      ),
                                    );
                                  },
                                );
                              });
                            })(),
                          ],
                        ),
                      ),
                      const AtelierHairlineRule(),
                    ],

                    // Henüz Hiç Giyilmemişler
                    if (leastWorn.any((i) => i.timesWorn == 0)) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.statsUnwornEyebrow,
                              style: GardropTypography.eyebrow(context),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.statsUnwornMsg(
                                leastWorn.where((i) => i.timesWorn == 0).length,
                              ),
                              style: tt.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...leastWorn
                                .where((i) => i.timesWorn == 0)
                                .take(5)
                                .map(
                                  (item) => _ItemStatRow(
                                    item: item,
                                    subtitle: context.locTaxonomy(item.category),
                                    trailing: TextButton(
                                      onPressed: () {
                                        Navigator.of(
                                          context,
                                          rootNavigator: true,
                                        ).push(
                                          MaterialPageRoute(
                                            builder: (_) => SmartSuggestScreen(
                                              pinnedItem: item,
                                            ),
                                          ),
                                        );
                                      },
                                      child: Text(context.l10n.statsSuggestOutfit),
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ),
                      const AtelierHairlineRule(),
                    ],

                    // Giyim Başına Maliyet
                    if (allItems.any(
                      (i) => i.price != null && i.timesWorn > 0,
                    )) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    context.l10n.statsCpwEyebrow,
                                    style: GardropTypography.eyebrow(context),
                                  ),
                                ),
                                if (avgCpw != null)
                                  Text(
                                    context.l10n.statsCpwAvg(
                                      formatCurrency(
                                        avgCpw,
                                        decimals: 1,
                                        isEnglish: context.isEn,
                                      ),
                                    ),
                                    style: GardropTypography.eyebrow(
                                      context,
                                      fontSize: 9.5,
                                      color: cs.tertiary,
                                    ).copyWith(letterSpacing: 0.6),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.statsCpwSub,
                              style: tt.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...(() {
                              final withCost =
                                  allItems
                                      .where(
                                        (i) =>
                                            i.price != null && i.timesWorn > 0,
                                      )
                                      .toList()
                                    ..sort(
                                      (a, b) => (a.price! / a.timesWorn)
                                          .compareTo(b.price! / b.timesWorn),
                                    );
                              return withCost
                                  .take(5)
                                  .map(
                                    (item) => _ItemStatRow(
                                      item: item,
                                      subtitle:
                                          '${context.l10n.commonWornTimesShort(item.timesWorn)} • ${formatCurrency(item.price!, isEnglish: context.isEn)}',
                                      trailing: Text(
                                        formatCurrency(
                                          item.price! / item.timesWorn,
                                          decimals: 1,
                                          isEnglish: context.isEn,
                                        ),
                                        style: tt.labelLarge?.copyWith(
                                          color: cs.tertiary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList();
                            })(),
                          ],
                        ),
                      ),
                      const AtelierHairlineRule(),
                    ],

                    // Uzun süredir dolapta bekleyenler
                    if (forgotten.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.statsForgottenEyebrow,
                              style: GardropTypography.eyebrow(context),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.statsForgottenSub,
                              style: tt.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...forgotten.take(5).map((item) {
                              final days =
                                  now.difference(item.updatedAt).inDays;
                              return _ItemStatRow(
                                item: item,
                                subtitle:
                                    '${context.locTaxonomy(item.category)} • ${context.l10n.commonDaysCount(days)}',
                                trailing: TextButton(
                                  onPressed: () {
                                    Navigator.of(
                                      context,
                                      rootNavigator: true,
                                    ).push(
                                      MaterialPageRoute(
                                        builder: (_) => SmartSuggestScreen(
                                          pinnedItem: item,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Text(context.l10n.statsSuggestOutfit),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                      const AtelierHairlineRule(),
                    ],

                    // Gardırop Renk Haritası
                    if (allItems.any((i) => i.colors.isNotEmpty)) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.statsColorMapEyebrow,
                              style: GardropTypography.eyebrow(context),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.statsColorMapSub,
                              style: tt.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _WardrobeColorMap(items: allItems),
                          ],
                        ),
                      ),
                      const AtelierHairlineRule(),
                    ],

                    // Kategori Dağılımı
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.statsCategoriesEyebrow,
                            style: GardropTypography.eyebrow(context),
                          ),
                          const SizedBox(height: 12),
                          ...Categories.all
                              .where((c) => categoryCount.containsKey(c))
                              .map((category) {
                                final count = categoryCount[category]!;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 9),
                                  child: _BarRow(
                                    label: context.locTaxonomy(category),
                                    count: count,
                                    percentage: count / allItems.length,
                                    color: cs.primary,
                                  ),
                                );
                              }),
                        ],
                      ),
                    ),
                    const AtelierHairlineRule(),

                    // Renk Dağılımı
                    if (sortedColors.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.statsColorsEyebrow,
                              style: GardropTypography.eyebrow(context),
                            ),
                            const SizedBox(height: 12),
                            ...sortedColors.take(8).map((entry) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 9),
                                child: _BarRow(
                                  label: context.locColor(entry.key),
                                  count: entry.value,
                                  percentage: (entry.value / allItems.length)
                                      .clamp(0.0, 1.0),
                                  color: cs.secondary,
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                      const AtelierHairlineRule(),
                    ],

                    // Mevsimsel Özet
                    Builder(
                      builder: (context) {
                        final currentSeason = _getCurrentSeason(now.month);
                        final seasonItems = allItems
                            .where(
                              (i) =>
                                  i.seasons.contains(currentSeason) ||
                                  i.seasons.isEmpty,
                            )
                            .toList();
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.statsThisSeasonEyebrow(
                                  context.isEn
                                      ? context
                                            .locTaxonomy(currentSeason)
                                            .toUpperCase()
                                      : GardropTypography.toUpperTr(
                                          currentSeason,
                                        ),
                                ),
                                style: GardropTypography.eyebrow(context),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                context.l10n.statsSeasonCount(
                                  seasonItems.length,
                                ),
                                style: tt.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: Categories.all
                                    .map((cat) {
                                      final count = seasonItems
                                          .where((i) => i.category == cat)
                                          .length;
                                      if (count == 0) return null;
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            GardropRadii.chip,
                                          ),
                                          border: Border.all(
                                            color: cs.outlineVariant,
                                          ),
                                        ),
                                        child: Text(
                                          '${context.locTaxonomy(cat)}  ·  $count',
                                          style: tt.labelSmall?.copyWith(
                                            color: cs.onSurface,
                                          ),
                                        ),
                                      );
                                    })
                                    .whereType<Widget>()
                                    .toList(),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildGapsBand() {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bandBg = isDark ? GardropColors.darkCard : GardropColors.lightSubtle;

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: bandBg,
        border: Border.symmetric(
          horizontal: BorderSide(color: cs.outlineVariant, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.statsGapsEyebrow,
                  style: GardropTypography.eyebrow(context),
                ),
              ),
              InkWell(
                onTap: _isAnalyzingGaps ? null : _analyzeGaps,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Builder(
                        builder: (ctx) {
                          final b = BillingProvider.maybeOf(ctx);
                          if (b == null || b.isPlus) {
                            return const SizedBox.shrink();
                          }
                          return const Padding(
                            padding: EdgeInsets.only(right: 6),
                            child: PlusPill(),
                          );
                        },
                      ),
                      Text(
                        _isAnalyzingGaps
                            ? context.l10n.statsGapsAnalyzing
                            : _gapAnalysis == null
                            ? context.l10n.statsGapsAnalyze
                            : context.l10n.stylistRefresh,
                        style: tt.labelMedium?.copyWith(
                          color: cs.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            context.l10n.statsGapsTitle,
            style: GardropTypography.editorial(
              context,
              fontSize: 19,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          if (_gapAnalysis == null)
            Text(
              context.l10n.statsGapsEmpty,
              style: tt.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
                height: 1.4,
              ),
            )
          else ...[
            Text(
              _gapAnalysis!['summary'] as String? ?? '',
              style: tt.bodySmall?.copyWith(color: cs.onSurface, height: 1.42),
            ),
            const SizedBox(height: 10),
            ...((_gapAnalysis!['gaps'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>()
                .toList()
                .asMap()
                .entries
                .map((entry) {
                  final gap = entry.value;
                  final title = gap['title'] as String? ?? '';
                  final reason = gap['reason'] as String? ?? '';
                  final est =
                      (gap['estimatedNewOutfits'] as num?)?.toInt() ?? 0;
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: cs.outlineVariant, width: 1),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(title, style: tt.titleSmall),
                            ),
                            if (est > 0)
                              Text(
                                context.l10n.statsGapsOutfitDelta(est),
                                style: GardropTypography.eyebrow(
                                  context,
                                  fontSize: 9.5,
                                  color: cs.secondary,
                                ).copyWith(letterSpacing: 0.6),
                              ),
                          ],
                        ),
                        if (reason.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            reason,
                            style: tt.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            onPressed: () => _searchGapOnGoogle(gap),
                            icon: const Icon(LucideIcons.search, size: 14),
                            label: Text(context.l10n.statsSearchGoogle),
                          ),
                        ),
                      ],
                    ),
                  );
                })),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: ReportAiContentButton(
                feature: 'wardrobe_gaps',
                contentSnippet: _gapAnalysis!['summary'] as String?,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStyleDnaFolio() {
    final tt = Theme.of(context).textTheme;

    return AtelierEspressoFolio(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      eyebrow: context.l10n.statsDnaEyebrow,
      action: InkWell(
        onTap: _isLoadingDna ? null : _loadStyleDna,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Builder(
                builder: (ctx) {
                  final b = BillingProvider.maybeOf(ctx);
                  if (b == null || b.isPlus) return const SizedBox.shrink();
                  return const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: PlusPill(),
                  );
                },
              ),
              Text(
                _isLoadingDna
                    ? context.l10n.statsDnaLoading
                    : _styleDna == null
                    ? context.l10n.statsDnaGenerate
                    : context.l10n.stylistRefresh,
                style: tt.labelMedium?.copyWith(
                  color: GardropColors.darkAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
      child: _styleDna == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.statsDnaEmptyTitle,
                  style: GardropTypography.italicEditorial(
                    context,
                    fontSize: 22,
                    fontWeight: FontWeight.w400,
                    color: GardropColors.espressoInk,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  context.l10n.statsDnaEmptySub,
                  style: tt.bodySmall?.copyWith(
                    color: GardropColors.espressoMuted,
                    height: 1.42,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _styleDna!['archetype'] as String? ?? '',
                  style: GardropTypography.italicEditorial(
                    context,
                    fontSize: 23,
                    fontWeight: FontWeight.w400,
                    color: GardropColors.espressoInk,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _styleDna!['summary'] as String? ?? '',
                  style: tt.bodySmall?.copyWith(
                    color: GardropColors.espressoMuted,
                    height: 1.42,
                  ),
                ),
                if ((_styleDna!['signatureColors'] as List<dynamic>?)
                        ?.isNotEmpty ==
                    true) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: (_styleDna!['signatureColors'] as List<dynamic>)
                        .whereType<Map<String, dynamic>>()
                        .map((c) {
                          final hex = (c['hex'] as String? ?? '808080')
                              .replaceAll('#', '');
                          final v = int.tryParse('FF$hex', radix: 16);
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: v != null ? Color(v) : Colors.grey,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white24,
                                    width: 0.8,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                c['name'] as String? ?? '',
                                style: tt.labelSmall?.copyWith(
                                  color: GardropColors.espressoInk,
                                ),
                              ),
                            ],
                          );
                        })
                        .toList(),
                  ),
                ],
                if ((_styleDna!['styleTips'] as List<dynamic>?)?.isNotEmpty ==
                    true) ...[
                  const SizedBox(height: 10),
                  ...(_styleDna!['styleTips'] as List<dynamic>).map(
                    (t) => Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '· $t',
                        style: tt.bodySmall?.copyWith(
                          color: GardropColors.espressoMuted,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: ReportAiContentButton(
                    feature: 'style_dna',
                    contentSnippet: _styleDna!['summary'] as String?,
                    onDark: true,
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _searchGapOnGoogle(Map<String, dynamic> gap) async {
    AnalyticsService.logEvent('gap_search_clicked', category: 'stats');
    var isMen = false;
    try {
      isMen = context.read<ProfileProvider>().isMen;
    } catch (_) {}
    final uri = StatsScreen.buildGapGoogleSearchUri(gap, isMen: isMen);
    var launched = false;
    try {
      if (widget.debugUrlLauncher != null) {
        launched = await widget.debugUrlLauncher!(uri);
      } else {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (!launched) {
          launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
        }
      }
    } catch (_) {
      launched = false;
    }
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.commonBrowserOpenFailed)),
      );
    }
  }

  Future<void> _analyzeGaps() async {
    AnalyticsService.logEvent('ai_wardrobe_gaps', category: 'ai');
    setState(() => _isAnalyzingGaps = true);
    try {
      final res = await ApiService.analyzeWardrobeGaps();
      if (mounted) setState(() => _gapAnalysis = res);
    } catch (e) {
      if (mounted && !handleBillingException(context, e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.statsAnalyzeError('$e'))),
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzingGaps = false);
    }
  }

  Future<void> _loadStyleDna() async {
    AnalyticsService.logEvent('ai_style_dna', category: 'ai');
    setState(() => _isLoadingDna = true);
    try {
      final res = await ApiService.getStyleDna();
      if (mounted) setState(() => _styleDna = res);
    } catch (e) {
      if (mounted && !handleBillingException(context, e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.statsDnaError('$e'))),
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

class _ItemStatRow extends StatelessWidget {
  final ClothingItem item;
  final String subtitle;
  final Widget trailing;

  const _ItemStatRow({
    required this.item,
    required this.subtitle,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute(builder: (_) => ClothingDetailScreen(item: item)),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: GardropStudioWell(
                radius: 10,
                padding: const EdgeInsets.all(3),
                child: ServerImage(
                  imagePath: item.imagePath,
                  thumbnail: true,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _AlmanacMetric extends StatelessWidget {
  final String value;
  final String label;

  const _AlmanacMetric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: cs.onSurface,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: GardropTypography.eyebrow(context, fontSize: 9),
        ),
      ],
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
          width: 96,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: percentage.clamp(0.0, 1.0),
              backgroundColor: color.withValues(alpha: 0.12),
              color: color,
              minHeight: 6,
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 28,
          child: Text(
            '$count',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}

/// Gardırop Renk Haritası — OKLCH ton × açıklık dağılımını çizer.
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

    return SizedBox(
      height: 164,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          const h = 164.0;
          return Stack(
            children: [
              CustomPaint(
                size: Size(w, h),
                painter: _ColorMapBgPainter(
                  dividerColor: cs.outlineVariant,
                  labelColor: cs.onSurfaceVariant,
                  neutralLabel: context.l10n.statsNeutralLabel,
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
                      onTap: () => Navigator.of(context, rootNavigator: true).push(
                        MaterialPageRoute(
                          builder: (_) => ClothingDetailScreen(item: d.item),
                        ),
                      ),
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: d.color,
                          shape: BoxShape.circle,
                          border: Border.all(color: cs.surface, width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.22),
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
    );
  }
}

class _ColorMapBgPainter extends CustomPainter {
  final Color dividerColor;
  final Color labelColor;
  final String neutralLabel;

  _ColorMapBgPainter({
    required this.dividerColor,
    required this.labelColor,
    required this.neutralLabel,
  });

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
        text: neutralLabel,
        style: TextStyle(color: labelColor, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset((size.width * 0.15 - tp.width) / 2, size.height - 18));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
