import 'dart:math';

import '../l10n/l10n_helper.dart';
import '../models/clothing_item.dart';
import '../models/outfit.dart';
import 'color_harmony_service.dart';
import 'outfit_scoring_service.dart';
import 'preference_learning_service.dart';

class TripDayLook {
  final int day;
  final List<ClothingItem> pieces;
  final int score;

  const TripDayLook({
    required this.day,
    required this.pieces,
    required this.score,
  });
}

class TripCapsulePlan {
  final List<ClothingItem> packedItems;
  final List<TripDayLook> dayLooks;
  final String summary;

  const TripCapsulePlan({
    required this.packedItems,
    required this.dayLooks,
    required this.summary,
  });
}

/// Zero-API-cost local travel capsule optimizer and day-by-day outfit planner.
class TripCapsuleService {
  static TripCapsulePlan generate({
    required List<ClothingItem> ownedItems,
    required int days,
    required String season,
    String? occasion,
    required bool hijabiMode,
    List<Outfit> ratedOutfits = const [],
  }) {
    final safeDays = days.clamp(2, 10);
    var eligible = ownedItems
        .where((i) => !i.isArchived && !i.isWishlist)
        .toList();

    // Soft season filtering
    final seasonal = eligible
        .where(
          (i) =>
              i.seasons.isEmpty ||
              i.seasons.contains('Tüm Mevsimler') ||
              i.seasons.contains(season),
        )
        .toList();
    if (_hasEnoughBase(seasonal)) {
      eligible = seasonal;
    }

    // Soft occasion filtering
    if (occasion != null && occasion.isNotEmpty) {
      final occFiltered = eligible
          .where((i) => i.occasions.isEmpty || i.occasions.contains(occasion))
          .toList();
      if (_hasEnoughBase(occFiltered)) {
        eligible = occFiltered;
      }
    }

    if (!_hasEnoughBase(eligible)) {
      return TripCapsulePlan(
        packedItems: const [],
        dayLooks: const [],
        summary: AppLocale.pick(
          'Valiz kapsülü için yeterli temel parça bulunamadı.',
          'Not enough core pieces found for a travel capsule.',
        ),
      );
    }

    List<ClothingItem> byCat(String cat) =>
        eligible.where((i) => i.category == cat).toList();

    // Pick anchor bottoms first (neutral/versatile colors tend to anchor capsules best)
    final allBottoms = byCat('Alt Giyim');
    final allTops = byCat('Üst Giyim');
    final allDresses = byCat('Elbise');
    final allShoes = byCat('Ayakkabı');
    final allOuter = byCat('Dış Giyim');
    final allBags = byCat('Çanta');
    final allScarves = byCat('Eşarp');

    final packed = <ClothingItem>[];

    double harmonyWithPacked(ClothingItem cand) {
      if (packed.isEmpty || cand.colorHexValues.isEmpty) {
        return cand.isFavorite ? 0.5 : 0.0;
      }
      double sum = 0;
      int n = 0;
      for (final p in packed) {
        if (p.colorHexValues.isEmpty) continue;
        sum += ColorHarmonyService.pairScore(
          cand.colorHexValues.first,
          p.colorHexValues.first,
        );
        n++;
      }
      final avg = n == 0 ? 0.0 : sum / n;
      return avg + (cand.isFavorite ? 0.12 : 0.0);
    }

    List<ClothingItem> pickHarmonious(List<ClothingItem> pool, int target) {
      if (pool.isEmpty || target <= 0) return const [];
      final sorted = List<ClothingItem>.from(pool)
        ..sort((a, b) {
          final favDiff = (b.isFavorite ? 1 : 0) - (a.isFavorite ? 1 : 0);
          if (favDiff != 0) return favDiff;
          return b.timesWorn.compareTo(a.timesWorn);
        });
      final chosen = <ClothingItem>[];
      while (chosen.length < target && sorted.isNotEmpty) {
        sorted.sort((a, b) => harmonyWithPacked(b).compareTo(harmonyWithPacked(a)));
        final next = sorted.removeAt(0);
        chosen.add(next);
        packed.add(next);
      }
      return chosen;
    }

    final targetBottoms = max(1, (safeDays / 2).ceil()).clamp(1, 3);
    final targetTops = min(safeDays, max(2, (safeDays * 0.65).ceil()));
    final targetDresses = allDresses.isNotEmpty && safeDays >= 3 ? 1 : 0;
    final targetShoes = min(2, allShoes.length).clamp(0, safeDays >= 4 ? 2 : 1);
    final needsOuter = season == 'Sonbahar' || season == 'Kış';
    final targetOuter = needsOuter && allOuter.isNotEmpty ? 1 : 0;
    final targetBags = allBags.isNotEmpty ? 1 : 0;
    final targetScarves = hijabiMode ? min(2, max(1, allScarves.length)) : 0;

    final bottoms = pickHarmonious(allBottoms, targetBottoms);
    final tops = pickHarmonious(allTops, targetTops);
    final dresses = pickHarmonious(allDresses, targetDresses);
    final shoes = pickHarmonious(allShoes, targetShoes);
    final outer = pickHarmonious(allOuter, targetOuter);
    final bags = pickHarmonious(allBags, targetBags);
    final scarves = pickHarmonious(allScarves, targetScarves);

    final taste = PreferenceLearningService.buildProfile(
      ratedOutfits,
      ownedItems,
    );

    // Build all valid candidate outfits strictly from packedItems
    final candidateSets = <List<ClothingItem>>[];
    for (final top in tops) {
      for (final bot in bottoms) {
        final base = <ClothingItem>[
          top,
          bot,
          if (shoes.isNotEmpty) shoes[(candidateSets.length) % shoes.length],
          if (outer.isNotEmpty) outer.first,
          if (bags.isNotEmpty) bags.first,
          if (scarves.isNotEmpty)
            scarves[candidateSets.length % scarves.length],
        ];
        candidateSets.add(base);
      }
    }
    for (final dress in dresses) {
      candidateSets.add(<ClothingItem>[
        dress,
        if (shoes.isNotEmpty) shoes.first,
        if (outer.isNotEmpty) outer.first,
        if (bags.isNotEmpty) bags.first,
        if (scarves.isNotEmpty) scarves.first,
      ]);
    }

    if (candidateSets.isEmpty) {
      return TripCapsulePlan(
        packedItems: packed,
        dayLooks: const [],
        summary: AppLocale.pick(
          '${packed.length} parça seçildi.',
          '${packed.length} pieces selected.',
        ),
      );
    }

    // Score each candidate set
    final scored = candidateSets
        .map(
          (pieces) => (
            pieces: pieces,
            score: OutfitScoringService.evaluate(
              pieces: pieces,
              season: season,
              occasion: occasion,
              tasteProfile: taste,
            ).displayScore,
          ),
        )
        .toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    // Pick `safeDays` daily looks avoiding back-to-back exact repeats
    final dayLooks = <TripDayLook>[];
    String? prevSig;
    for (var day = 1; day <= safeDays; day++) {
      final pick = scored.firstWhere(
        (c) => _sig(c.pieces) != prevSig,
        orElse: () => scored[(day - 1) % scored.length],
      );
      dayLooks.add(TripDayLook(day: day, pieces: pick.pieces, score: pick.score));
      prevSig = _sig(pick.pieces);
      // Rotate chosen item slightly to encourage variety across multi-day trips
      scored.remove(pick);
      scored.add(pick);
    }

    return TripCapsulePlan(
      packedItems: packed,
      dayLooks: dayLooks,
      summary: AppLocale.pick(
        '${packed.length} uyumlu parça ile $safeDays günlük hazır seyahat planı.',
        '$safeDays-day travel plan built from ${packed.length} versatile pieces.',
      ),
    );
  }

  static bool _hasEnoughBase(List<ClothingItem> items) {
    final hasTop = items.any((i) => i.category == 'Üst Giyim');
    final hasBot = items.any((i) => i.category == 'Alt Giyim');
    final hasDress = items.any((i) => i.category == 'Elbise');
    return (hasTop && hasBot) || hasDress;
  }

  static String _sig(List<ClothingItem> pieces) {
    final uids = pieces.map((e) => e.uid).toList()..sort();
    return uids.join(',');
  }
}
