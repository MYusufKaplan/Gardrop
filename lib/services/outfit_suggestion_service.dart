import 'dart:math';

import 'package:uuid/uuid.dart';

import '../models/clothing_item.dart';
import '../models/outfit.dart';
import 'color_harmony_service.dart';
import 'outfit_scoring_service.dart';
import 'preference_learning_service.dart';

enum SuggestionMode { bruteForce, colorFirst, anchorMatch }

class OutfitSuggestionService {
  static final _random = Random();

  static List<ScoredOutfit> suggestOutfits({
    required List<ClothingItem> allItems,
    String? targetSeason,
    String? targetOccasion,
    bool hijabiMode = false,
    bool includeOuterwear = false,
    bool includeBag = false,
    bool rainSafe = false,
    ClothingItem? pinnedItem,
    List<Outfit> ratedOutfits = const [],
    Set<String>? savedCombinationKeys,
    int count = 5,
    SuggestionMode mode = SuggestionMode.bruteForce,
  }) {
    // Normal gardırop parçalarını filtrele (wishlist dışı & arşivsiz)
    var eligible = allItems
        .where((i) => !i.isArchived && !i.isWishlist)
        .toList();

    if (targetSeason != null) {
      eligible = eligible
          .where(
            (i) =>
                i.seasons.isEmpty ||
                i.seasons.contains('Tüm Mevsimler') ||
                i.seasons.contains(targetSeason),
          )
          .toList();
    }
    if (targetOccasion != null) {
      eligible = eligible
          .where((i) => i.occasions.isEmpty || i.occasions.contains(targetOccasion))
          .toList();
    }

    List<ClothingItem> forCategory(String cat) {
      if (pinnedItem != null && pinnedItem.category == cat) {
        return [pinnedItem];
      }
      return eligible.where((i) => i.category == cat).toList();
    }

    final tops = forCategory('Üst Giyim');
    final bottoms = forCategory('Alt Giyim');
    final dresses = forCategory('Elbise');
    final outerwear = forCategory('Dış Giyim');
    var shoes = forCategory('Ayakkabı');
    if (rainSafe && pinnedItem?.category != 'Ayakkabı') {
      final safeShoes = shoes.where((s) {
        final t = '${s.subCategory ?? ''} ${s.name}'.toLowerCase();
        return !t.contains('sandalet') &&
            !t.contains('terlik') &&
            !t.contains('espadril') &&
            !t.contains('süet');
      }).toList();
      if (safeShoes.isNotEmpty) {
        shoes = safeShoes;
      }
    }
    final headscarves = forCategory('Eşarp');
    final bags = forCategory('Çanta');

    if (hijabiMode && headscarves.isEmpty) return [];

    // Sabitlenen parça Elbise ise sadece elbise tabanı, Üst/Alt ise ayrık taban
    final bool allowSeparates =
        (pinnedItem == null || pinnedItem.category != 'Elbise') &&
        tops.isNotEmpty &&
        bottoms.isNotEmpty;
    final bool allowDresses =
        (pinnedItem == null ||
            (pinnedItem.category != 'Üst Giyim' &&
                pinnedItem.category != 'Alt Giyim')) &&
        dresses.isNotEmpty;

    if (!allowSeparates && !allowDresses) return [];

    final excluded = savedCombinationKeys ?? <String>{};
    final tasteItems = pinnedItem != null ? [...allItems, pinnedItem] : allItems;
    final tasteProfile = PreferenceLearningService.buildProfile(
      ratedOutfits,
      tasteItems,
    );

    final useOuterwear =
        includeOuterwear || pinnedItem?.category == 'Dış Giyim';
    final useBag = includeBag || pinnedItem?.category == 'Çanta';

    switch (mode) {
      case SuggestionMode.bruteForce:
        return _beamSearch(
          tops: allowSeparates ? tops : const [],
          bottoms: allowSeparates ? bottoms : const [],
          dresses: allowDresses ? dresses : const [],
          outerwear: useOuterwear ? outerwear : const [],
          shoes: shoes,
          headscarves: headscarves,
          bags: useBag ? bags : const [],
          hijabiMode: hijabiMode || pinnedItem?.category == 'Eşarp',
          pinnedItem: pinnedItem,
          excluded: excluded,
          count: count,
          season: targetSeason,
          occasion: targetOccasion,
          tasteProfile: tasteProfile,
        );
      case SuggestionMode.colorFirst:
        return _colorFirst(
          tops: allowSeparates ? tops : const [],
          bottoms: allowSeparates ? bottoms : const [],
          dresses: allowDresses ? dresses : const [],
          outerwear: useOuterwear ? outerwear : const [],
          shoes: shoes,
          headscarves: headscarves,
          bags: useBag ? bags : const [],
          hijabiMode: hijabiMode || pinnedItem?.category == 'Eşarp',
          pinnedItem: pinnedItem,
          excluded: excluded,
          count: count,
          season: targetSeason,
          occasion: targetOccasion,
          tasteProfile: tasteProfile,
        );
      case SuggestionMode.anchorMatch:
        return _anchorMatch(
          tops: allowSeparates ? tops : const [],
          bottoms: allowSeparates ? bottoms : const [],
          dresses: allowDresses ? dresses : const [],
          outerwear: useOuterwear ? outerwear : const [],
          shoes: shoes,
          headscarves: headscarves,
          bags: useBag ? bags : const [],
          hijabiMode: hijabiMode || pinnedItem?.category == 'Eşarp',
          pinnedItem: pinnedItem,
          excluded: excluded,
          count: count,
          season: targetSeason,
          occasion: targetOccasion,
          tasteProfile: tasteProfile,
        );
    }
  }

  // ─── BEAM SEARCH + CONSTRAINT PRUNING + MMR ÇEŞİTLİLİK ───

  static const int _beamWidth = 40;

  static List<ScoredOutfit> _beamSearch({
    required List<ClothingItem> tops,
    required List<ClothingItem> bottoms,
    required List<ClothingItem> dresses,
    required List<ClothingItem> outerwear,
    required List<ClothingItem> shoes,
    required List<ClothingItem> headscarves,
    required List<ClothingItem> bags,
    required bool hijabiMode,
    required ClothingItem? pinnedItem,
    required Set<String> excluded,
    required int count,
    required String? season,
    required String? occasion,
    required UserTasteProfile tasteProfile,
  }) {
    List<ScoredOutfit> beam = [];

    // Aşama 1: Taban (Üst + Alt veya Elbise)
    for (final top in tops) {
      for (final bottom in bottoms) {
        final pieces = [top, bottom];
        if (!OutfitScoringService.hasHardConflict(pieces)) {
          beam.add(_scoreOutfit(pieces, season, occasion, tasteProfile));
        }
      }
    }
    for (final dress in dresses) {
      beam.add(_scoreOutfit([dress], season, occasion, tasteProfile));
    }

    beam = _pruneBeam(beam, _beamWidth * 2);

    // Aşama 2: Ayakkabı
    if (shoes.isNotEmpty) {
      beam = _expandSlot(
        beam,
        shoes,
        season,
        occasion,
        tasteProfile,
        optional: pinnedItem?.category != 'Ayakkabı',
      );
    }

    // Aşama 3: Dış Giyim (isteğe bağlı veya sabitlenmişse)
    if (outerwear.isNotEmpty) {
      beam = _expandSlot(
        beam,
        outerwear,
        season,
        occasion,
        tasteProfile,
        optional: pinnedItem?.category != 'Dış Giyim',
      );
    }

    // Aşama 4: Eşarp (tesettür modunda zorunlu)
    if (hijabiMode && headscarves.isNotEmpty) {
      beam = _expandSlot(
        beam,
        headscarves,
        season,
        occasion,
        tasteProfile,
        optional: false,
      );
    }

    // Aşama 5: Çanta
    if (bags.isNotEmpty) {
      beam = _expandSlot(
        beam,
        bags,
        season,
        occasion,
        tasteProfile,
        optional: pinnedItem?.category != 'Çanta',
      );
    }

    // Hariç tutulanları ve düşük kaliteli kombinleri ele
    final candidates = beam.where((s) {
      if (pinnedItem != null && !s.pieces.any((p) => p.uid == pinnedItem.uid)) {
        return false;
      }
      final key = (s.pieces.map((p) => p.uid).toList()..sort()).join(',');
      if (excluded.contains(key)) return false;
      return s.displayScore >= 30;
    }).toList();

    return _selectDiverseMMR(candidates, count, pinnedUid: pinnedItem?.uid);
  }

  static List<ScoredOutfit> _expandSlot(
    List<ScoredOutfit> currentBeam,
    List<ClothingItem> slotItems,
    String? season,
    String? occasion,
    UserTasteProfile tasteProfile, {
    required bool optional,
  }) {
    final next = <ScoredOutfit>[];
    for (final base in currentBeam) {
      if (optional) {
        next.add(base);
      }
      for (final item in slotItems) {
        final pieces = [...base.pieces, item];
        if (OutfitScoringService.hasHardConflict(pieces)) continue;
        next.add(_scoreOutfit(pieces, season, occasion, tasteProfile));
      }
    }
    return _pruneBeam(next, _beamWidth);
  }

  static List<ScoredOutfit> _pruneBeam(List<ScoredOutfit> list, int limit) {
    list.sort((a, b) => b.breakdown.composite.compareTo(a.breakdown.composite));
    if (list.length <= limit) return list;
    return list.sublist(0, limit);
  }

  /// Maximal Marginal Relevance (MMR) ile hem yüksek puanlı hem de çeşitli öneriler seçer
  static List<ScoredOutfit> _selectDiverseMMR(
    List<ScoredOutfit> candidates,
    int count, {
    String? pinnedUid,
    double lambda = 0.75,
  }) {
    if (candidates.isEmpty) return [];
    final pool = List<ScoredOutfit>.from(candidates)
      ..sort((a, b) => b.breakdown.composite.compareTo(a.breakdown.composite));

    final selected = <ScoredOutfit>[];
    final seenKeys = <String>{};

    while (selected.length < count && pool.isNotEmpty) {
      int bestIdx = 0;
      double bestMMR = -double.infinity;

      for (int i = 0; i < pool.length; i++) {
        final cand = pool[i];
        final key = (cand.pieces.map((p) => p.uid).toList()..sort()).join(',');
        if (seenKeys.contains(key)) continue;

        double maxSim = 0.0;
        if (selected.isNotEmpty) {
          for (final sel in selected) {
            final sim = _jaccardSimilarity(
              cand.pieces,
              sel.pieces,
              pinnedUid: pinnedUid,
            );
            if (sim > maxSim) maxSim = sim;
          }
        }

        final mmr =
            lambda * cand.breakdown.composite - (1.0 - lambda) * maxSim;
        if (mmr > bestMMR) {
          bestMMR = mmr;
          bestIdx = i;
        }
      }

      final chosen = pool.removeAt(bestIdx);
      final chosenKey =
          (chosen.pieces.map((p) => p.uid).toList()..sort()).join(',');
      if (seenKeys.add(chosenKey)) {
        selected.add(chosen);
      }
    }

    return selected;
  }

  static double _jaccardSimilarity(
    List<ClothingItem> a,
    List<ClothingItem> b, {
    String? pinnedUid,
  }) {
    final setA = a
        .map((p) => p.uid)
        .where((uid) => uid != pinnedUid)
        .toSet();
    final setB = b
        .map((p) => p.uid)
        .where((uid) => uid != pinnedUid)
        .toSet();
    if (setA.isEmpty || setB.isEmpty) return 0.0;
    final intersection = setA.intersection(setB).length;
    final union = setA.union(setB).length;
    return union > 0 ? intersection / union : 0.0;
  }

  // ─── RENK ÖNCE (COLOR-FIRST) ───

  static List<ScoredOutfit> _colorFirst({
    required List<ClothingItem> tops,
    required List<ClothingItem> bottoms,
    required List<ClothingItem> dresses,
    required List<ClothingItem> outerwear,
    required List<ClothingItem> shoes,
    required List<ClothingItem> headscarves,
    required List<ClothingItem> bags,
    required bool hijabiMode,
    required ClothingItem? pinnedItem,
    required Set<String> excluded,
    required int count,
    required String? season,
    required String? occasion,
    required UserTasteProfile tasteProfile,
  }) {
    final results = <ScoredOutfit>[];
    final allAnchors = pinnedItem != null
        ? [pinnedItem]
        : ([...tops, ...dresses]..shuffle(_random));

    for (final anchor in allAnchors.take(30)) {
      final pieces = <ClothingItem>[anchor];

      if (anchor.category == 'Üst Giyim' && bottoms.isNotEmpty) {
        pieces.add(_bestMatch(anchor, bottoms));
      } else if (anchor.category == 'Alt Giyim' && tops.isNotEmpty) {
        pieces.add(_bestMatch(anchor, tops));
      } else if (anchor.category != 'Elbise' &&
          anchor.category != 'Üst Giyim' &&
          anchor.category != 'Alt Giyim') {
        if (tops.isNotEmpty && bottoms.isNotEmpty) {
          final t = _bestMatch(anchor, tops);
          pieces.add(t);
          pieces.add(_bestMatch(t, bottoms));
        } else if (dresses.isNotEmpty) {
          pieces.add(_bestMatch(anchor, dresses));
        }
      }

      if (anchor.category != 'Ayakkabı' && shoes.isNotEmpty) {
        pieces.add(_bestMatch(anchor, shoes));
      }
      if (anchor.category != 'Dış Giyim' && outerwear.isNotEmpty) {
        pieces.add(_bestMatch(anchor, outerwear));
      }
      if (hijabiMode && anchor.category != 'Eşarp' && headscarves.isNotEmpty) {
        pieces.add(_bestMatch(anchor, headscarves));
      }
      if (anchor.category != 'Çanta' && bags.isNotEmpty) {
        pieces.add(_bestMatch(anchor, bags));
      }

      if (OutfitScoringService.hasHardConflict(pieces)) continue;
      final key = (pieces.map((p) => p.uid).toList()..sort()).join(',');
      if (excluded.contains(key)) continue;

      results.add(_scoreOutfit(pieces, season, occasion, tasteProfile));
    }

    return _selectDiverseMMR(results, count, pinnedUid: pinnedItem?.uid);
  }

  static ClothingItem _bestMatch(
    ClothingItem anchor,
    List<ClothingItem> candidates,
  ) {
    double bestScore = -1;
    ClothingItem best = candidates.first;
    for (final c in candidates) {
      final score = ColorHarmonyService.pairScore(
        anchor.colorHexValues.isNotEmpty ? anchor.colorHexValues.first : '808080',
        c.colorHexValues.isNotEmpty ? c.colorHexValues.first : '808080',
      );
      if (score > bestScore) {
        bestScore = score;
        best = c;
      }
    }
    return best;
  }

  // ─── ANKRAJ (ANCHOR-AND-MATCH) ───

  static List<ScoredOutfit> _anchorMatch({
    required List<ClothingItem> tops,
    required List<ClothingItem> bottoms,
    required List<ClothingItem> dresses,
    required List<ClothingItem> outerwear,
    required List<ClothingItem> shoes,
    required List<ClothingItem> headscarves,
    required List<ClothingItem> bags,
    required bool hijabiMode,
    required ClothingItem? pinnedItem,
    required Set<String> excluded,
    required int count,
    required String? season,
    required String? occasion,
    required UserTasteProfile tasteProfile,
  }) {
    final results = <ScoredOutfit>[];
    final anchors = pinnedItem != null
        ? List.generate(count * 5, (_) => pinnedItem)
        : (<ClothingItem>[...tops, ...bottoms, ...dresses]..shuffle(_random));

    for (final anchor in anchors.take(count * 5)) {
      final pieces = <ClothingItem>[anchor];

      if (anchor.category == 'Üst Giyim' && bottoms.isNotEmpty) {
        pieces.add(_topNMatch(anchor, bottoms, 3));
      } else if (anchor.category == 'Alt Giyim' && tops.isNotEmpty) {
        pieces.add(_topNMatch(anchor, tops, 3));
      } else if (anchor.category != 'Elbise' &&
          anchor.category != 'Üst Giyim' &&
          anchor.category != 'Alt Giyim') {
        if (tops.isNotEmpty && bottoms.isNotEmpty) {
          final t = _topNMatch(anchor, tops, 3);
          pieces.add(t);
          pieces.add(_topNMatch(t, bottoms, 3));
        } else if (dresses.isNotEmpty) {
          pieces.add(_topNMatch(anchor, dresses, 3));
        }
      }

      if (anchor.category != 'Ayakkabı' && shoes.isNotEmpty) {
        pieces.add(_topNMatch(anchor, shoes, 3));
      }
      if (anchor.category != 'Dış Giyim' && outerwear.isNotEmpty) {
        pieces.add(_topNMatch(anchor, outerwear, 3));
      }
      if (hijabiMode && anchor.category != 'Eşarp' && headscarves.isNotEmpty) {
        pieces.add(_topNMatch(anchor, headscarves, 3));
      }
      if (anchor.category != 'Çanta' && bags.isNotEmpty) {
        pieces.add(_topNMatch(anchor, bags, 3));
      }

      if (OutfitScoringService.hasHardConflict(pieces)) continue;
      final key = (pieces.map((p) => p.uid).toList()..sort()).join(',');
      if (excluded.contains(key)) continue;

      results.add(_scoreOutfit(pieces, season, occasion, tasteProfile));
    }

    return _selectDiverseMMR(results, count, pinnedUid: pinnedItem?.uid);
  }

  static ClothingItem _topNMatch(
    ClothingItem anchor,
    List<ClothingItem> candidates,
    int n,
  ) {
    final scored = candidates.map((c) {
      final score = ColorHarmonyService.pairScore(
        anchor.colorHexValues.isNotEmpty ? anchor.colorHexValues.first : '808080',
        c.colorHexValues.isNotEmpty ? c.colorHexValues.first : '808080',
      );
      return (item: c, score: score);
    }).toList();
    scored.sort((a, b) => b.score.compareTo(a.score));
    final topN = scored.take(n).toList();
    return topN[_random.nextInt(topN.length)].item;
  }

  // ─── Puanlama Yardımcıları ───

  static ScoredOutfit _scoreOutfit(
    List<ClothingItem> pieces,
    String? season,
    String? occasion,
    UserTasteProfile tasteProfile,
  ) {
    final breakdown = OutfitScoringService.evaluate(
      pieces: pieces,
      season: season,
      occasion: occasion,
      tasteProfile: tasteProfile,
    );

    return ScoredOutfit(
      pieces: pieces,
      rawColorScore: breakdown.colorHarmony * 1.4,
      displayScore: breakdown.displayScore,
      breakdown: breakdown,
    );
  }
}

class ScoredOutfit {
  final List<ClothingItem> pieces;
  final double rawColorScore;
  final int displayScore;
  final OutfitScoreBreakdown breakdown;

  const ScoredOutfit({
    required this.pieces,
    required this.rawColorScore,
    required this.displayScore,
    required this.breakdown,
  });

  Outfit toOutfit({String name = 'Akıllı Öneri', int rating = 0}) {
    final now = DateTime.now();
    return Outfit(
      uid: const Uuid().v4(),
      name: name,
      clothingItemUids: pieces.map((p) => p.uid).toList(),
      rating: rating,
      createdAt: now,
      updatedAt: now,
    );
  }
}
