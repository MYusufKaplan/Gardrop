import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../design_system/gardrop_components.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../models/outfit.dart';
import '../../utils/currency_format.dart';
import '../outfit_collage.dart';
import '../server_image.dart';
import 'atelier_share_sheet.dart';

/// 1) Fitting-Room Vote Card ("Alayım mı?" — Kabin Kararı).
class FittingRoomVoteShareCard extends StatelessWidget {
  final Uint8List candidateBytes;
  final String itemName;
  final String verdict;
  final int fitScore;
  final int outfitCount;
  final String quote;
  final List<ClothingItem> companionItems;
  final AtelierPosterTheme theme;

  const FittingRoomVoteShareCard({
    super.key,
    required this.candidateBytes,
    required this.itemName,
    required this.verdict,
    required this.fitScore,
    required this.outfitCount,
    required this.quote,
    required this.companionItems,
    this.theme = AtelierPosterTheme.espresso,
  });

  @override
  Widget build(BuildContext context) {
    final p = AtelierPosterPalette.of(theme);
    final comps = companionItems.take(3).toList();

    return AtelierPosterCanvas(
      theme: theme,
      eyebrow: context.l10n.shareVoteEyebrow,
      stamp: '$fitScore/100',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 214,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.well,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Image.memory(candidateBytes, fit: BoxFit.contain),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  verdict.isNotEmpty ? verdict : itemName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 25,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w500,
                    color: p.ink,
                    height: 1.05,
                  ),
                ),
              ),
              if (outfitCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    context.l10n.shareVotePlusOutfits(outfitCount),
                    style: GoogleFonts.dmMono(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w500,
                      color: p.accent,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: 26,
            height: 1.5,
            alignment: Alignment.centerLeft,
            color: p.accent,
          ),
          const SizedBox(height: 8),
          Text(
            quote.isNotEmpty
                ? quote
                : context.l10n.shareVoteFallbackQuote(itemName),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.2,
              height: 1.42,
              color: p.muted,
            ),
          ),
          const Spacer(),
          if (comps.isNotEmpty) ...[
            Text(
              context.l10n.shareVoteMatchesEyebrow,
              style: GoogleFonts.dmMono(
                fontSize: 8.5,
                letterSpacing: 1.2,
                color: p.muted,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < comps.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 84,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: p.well,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: ServerImage(
                        imagePath: comps[i].imagePath,
                        thumbnail: true,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 2) Editorial OOTD Poster (Mannequin or Head-to-Toe Collage).
class EditorialOotdShareCard extends StatelessWidget {
  final Outfit outfit;
  final List<ClothingItem> items;
  final bool showMannequin;
  final AtelierPosterTheme theme;

  const EditorialOotdShareCard({
    super.key,
    required this.outfit,
    required this.items,
    required this.showMannequin,
    this.theme = AtelierPosterTheme.parchment,
  });

  @override
  Widget build(BuildContext context) {
    final p = AtelierPosterPalette.of(theme);
    final meta = [
      if (outfit.occasion != null && outfit.occasion!.isNotEmpty)
        context.locTaxonomy(outfit.occasion!),
      if (outfit.season != null && outfit.season!.isNotEmpty)
        context.locTaxonomy(outfit.season!),
    ].join('  ·  ');
    final canShowMannequin =
        showMannequin &&
        outfit.mannequinImagePath != null &&
        outfit.mannequinImagePath!.isNotEmpty;
    final thumbs = items.take(5).toList();

    return AtelierPosterCanvas(
      theme: theme,
      eyebrow: meta.isNotEmpty ? meta : context.l10n.shareOotdEyebrow,
      stamp: context.l10n.commonPiecesUpper(items.length),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 332,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: p.well,
              borderRadius: BorderRadius.circular(6),
            ),
            clipBehavior: Clip.antiAlias,
            child: canShowMannequin
                ? ServerImage(
                    imagePath: outfit.mannequinImagePath!,
                    fit: BoxFit.contain,
                  )
                : OutfitCollage(
                    items: items,
                    height: null,
                    layout: OutfitCollageLayout.headToToe,
                    showLabels: false,
                  ),
          ),
          const SizedBox(height: 16),
          Text(
            outfit.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.playfairDisplay(
              fontSize: 26,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w500,
              color: p.ink,
              height: 1.08,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(width: 26, height: 1.5, color: p.accent),
              const SizedBox(width: 10),
              Text(
                context.l10n.shareOotdMeta(items.length),
                style: GoogleFonts.dmMono(
                  fontSize: 8.5,
                  letterSpacing: 1.2,
                  color: p.muted,
                ),
              ),
            ],
          ),
          const Spacer(),
          if (thumbs.isNotEmpty)
            Row(
              children: [
                for (var i = 0; i < thumbs.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      height: 62,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: p.well,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: ServerImage(
                        imagePath: thumbs[i].imagePath,
                        thumbnail: true,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

/// 3) Style DNA "Closet Wrapped" Share Poster.
class ClosetWrappedShareCard extends StatelessWidget {
  final List<ClothingItem> ownedItems;
  final int outfitCount;
  final double totalValue;
  final String? archetype;
  final bool hidePrice;
  final AtelierPosterTheme theme;

  const ClosetWrappedShareCard({
    super.key,
    required this.ownedItems,
    required this.outfitCount,
    required this.totalValue,
    this.archetype,
    this.hidePrice = false,
    this.theme = AtelierPosterTheme.espresso,
  });

  @override
  Widget build(BuildContext context) {
    final p = AtelierPosterPalette.of(theme);
    final catCounts = <String, int>{};
    for (final item in ownedItems) {
      catCounts[item.category] = (catCounts[item.category] ?? 0) + 1;
    }
    final sortedCats = catCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topCategory = sortedCats.isEmpty
        ? '—'
        : context.locTaxonomy(sortedCats.first.key);
    final top3Cats = sortedCats.take(3).toList();
    final totalOwned = ownedItems.isEmpty ? 1 : ownedItems.length;
    final barColors = [p.accent, p.gold, p.muted];

    final mostWorn = [...ownedItems]
      ..sort((a, b) => b.timesWorn.compareTo(a.timesWorn));
    final top3 = mostWorn.take(3).toList();

    final colorAnalysis = ColorDnaAnalyzer.analyze(ownedItems);

    return AtelierPosterCanvas(
      theme: theme,
      eyebrow: context.l10n.shareWrappedEyebrow(DateTime.now().year),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            (archetype != null && archetype!.trim().isNotEmpty)
                ? archetype!
                : context.l10n.shareWrappedFallbackTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.playfairDisplay(
              fontSize: 27,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w500,
              color: p.ink,
              height: 1.06,
            ),
          ),
          const SizedBox(height: 10),
          Container(width: 28, height: 1.5, color: p.accent),
          const SizedBox(height: 12),

          // Inline hairline metrics
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: Border.symmetric(
                horizontal: BorderSide(color: p.hairline, width: 1),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _PosterMetric(
                    value: '${ownedItems.length}',
                    label: context.l10n.commonPieceUpper,
                    palette: p,
                  ),
                ),
                Container(width: 1, height: 30, color: p.hairline),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: _PosterMetric(
                      value: '$outfitCount',
                      label: context.l10n.commonOutfitUpper,
                      palette: p,
                    ),
                  ),
                ),
                Container(width: 1, height: 30, color: p.hairline),
                Expanded(
                  flex: hidePrice ? 2 : 2,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: _PosterMetric(
                      value: hidePrice
                          ? topCategory
                          : formatCurrency(totalValue, isEnglish: context.isEn),
                      label: hidePrice
                          ? context.l10n.shareWrappedTopCategory
                          : context.l10n.shareWrappedValue,
                      palette: p,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.shareWrappedColorDna,
                  style: GoogleFonts.dmMono(
                    fontSize: 8.5,
                    letterSpacing: 1.2,
                    color: p.muted,
                  ),
                ),
              ),
              if (colorAnalysis.length > 0)
                Text(
                  context.l10n.statsTonesUpper(colorAnalysis.length),
                  style: GoogleFonts.dmMono(
                    fontSize: 8.0,
                    letterSpacing: 1.0,
                    color: p.muted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          _PosterColorRibbon(analysis: colorAnalysis, palette: p),

          if (top3Cats.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              context.l10n.statsCategoriesEyebrow,
              style: GoogleFonts.dmMono(
                fontSize: 8.5,
                letterSpacing: 1.2,
                color: p.muted,
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < top3Cats.length; i++) ...[
              if (i > 0) const SizedBox(height: 7),
              SizedBox(
                height: 20,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.locTaxonomy(top3Cats[i].key),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w500,
                              color: p.ink,
                              height: 1.1,
                            ),
                          ),
                        ),
                        Text(
                          context.l10n.shareWrappedCategoryRow(
                            top3Cats[i].value,
                            ((top3Cats[i].value / totalOwned) * 100).round(),
                          ),
                          style: GoogleFonts.dmMono(
                            fontSize: 8,
                            color: p.muted,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3.5),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final ratio = (top3Cats[i].value / totalOwned).clamp(
                          0.06,
                          1.0,
                        );
                        return Stack(
                          children: [
                            Container(
                              height: 4,
                              width: constraints.maxWidth,
                              decoration: BoxDecoration(
                                color: p.well,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            Container(
                              height: 4,
                              width: constraints.maxWidth * ratio,
                              decoration: BoxDecoration(
                                color: barColors[i % barColors.length],
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],

          const Spacer(),
          Text(
            context.l10n.statsMostWornEyebrow,
            style: GoogleFonts.dmMono(
              fontSize: 8.5,
              letterSpacing: 1.2,
              color: p.muted,
            ),
          ),
          const SizedBox(height: 8),
          if (top3.isNotEmpty)
            Row(
              children: [
                for (var i = 0; i < top3.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 120,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: p.well,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ServerImage(
                                imagePath: top3[i].imagePath,
                                thumbnail: true,
                                fit: BoxFit.contain,
                              ),
                              Positioned(
                                top: 2,
                                left: 2,
                                child: Text(
                                  '0${i + 1}',
                                  style: GoogleFonts.dmMono(
                                    fontSize: 8.5,
                                    color: p.accent,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          top3[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: p.ink,
                          ),
                        ),
                        Text(
                          context.l10n.commonWornTimesShort(top3[i].timesWorn),
                          style: GoogleFonts.dmMono(
                            fontSize: 8,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

/// 4) Monthly OOTD Calendar Poster (up to 9 logged days in a 3×3 editorial grid).
class MonthlyOotdShareCard extends StatelessWidget {
  final String monthLabel;
  final List<({int day, Outfit outfit, List<ClothingItem> pieces})> entries;
  final AtelierPosterTheme theme;

  const MonthlyOotdShareCard({
    super.key,
    required this.monthLabel,
    required this.entries,
    this.theme = AtelierPosterTheme.parchment,
  });

  @override
  Widget build(BuildContext context) {
    final p = AtelierPosterPalette.of(theme);
    final gridEntries = entries.take(9).toList();

    return AtelierPosterCanvas(
      theme: theme,
      eyebrow: context.l10n.shareMonthlyEyebrow(entries.length),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            monthLabel,
            style: GoogleFonts.playfairDisplay(
              fontSize: 28,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w500,
              color: p.ink,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 8),
          Container(width: 26, height: 1.5, color: p.accent),
          const SizedBox(height: 14),
          Expanded(
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 0.74,
              ),
              itemCount: gridEntries.length,
              itemBuilder: (_, idx) {
                final entry = gridEntries[idx];
                final hasMannequin =
                    entry.outfit.mannequinImagePath != null &&
                    entry.outfit.mannequinImagePath!.isNotEmpty;
                return Container(
                  decoration: BoxDecoration(
                    color: p.well,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      hasMannequin
                          ? ServerImage(
                              imagePath: entry.outfit.mannequinImagePath!,
                              thumbnail: true,
                              fit: BoxFit.cover,
                            )
                          : OutfitCollage(
                              items: entry.pieces,
                              height: null,
                              showLabels: false,
                            ),
                      Positioned(
                        top: 5,
                        left: 5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: p.bg.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            '${entry.day}'.padLeft(2, '0'),
                            style: GoogleFonts.dmMono(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w500,
                              color: p.ink,
                            ),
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
}

class _PosterMetric extends StatelessWidget {
  final String value;
  final String label;
  final AtelierPosterPalette palette;

  const _PosterMetric({
    required this.value,
    required this.label,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.playfairDisplay(
            fontSize: 17,
            fontWeight: FontWeight.w500,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: GoogleFonts.dmMono(
            fontSize: 7.5,
            letterSpacing: 1.0,
            color: palette.muted,
          ),
        ),
      ],
    );
  }
}

class _PosterColorRibbon extends StatelessWidget {
  final ColorDnaAnalysis analysis;
  final AtelierPosterPalette palette;

  const _PosterColorRibbon({required this.analysis, required this.palette});

  @override
  Widget build(BuildContext context) {
    if (analysis.isEmpty) {
      return Container(height: 13, color: palette.well);
    }

    final legendSegments = analysis.byWeight.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return Container(
              height: 13,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                border: Border.all(
                  color: palette.hairline,
                  width: 0.75,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: CustomPaint(
                size: Size(width, 13),
                painter: ColorDnaSpectrumPainter(
                  entries: analysis.bySpectrum,
                  accentColor: palette.accent,
                  minSegmentWidth: 1.5,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final s in legendSegments)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: s.color,
                      borderRadius: BorderRadius.circular(1.5),
                      border: Border.all(
                        color: palette.hairline,
                        width: 0.75,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${s.label} ${s.formatCompactPct()}',
                    style: GoogleFonts.dmMono(
                      fontSize: 8.0,
                      letterSpacing: 0.45,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
