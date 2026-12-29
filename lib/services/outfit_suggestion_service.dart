import 'dart:math';

import 'package:uuid/uuid.dart';

import '../l10n/l10n_helper.dart';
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
    bool includeAccessories = true,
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
    final accessories = eligible
        .where((i) => i.category == 'Aksesuar' && i.uid != pinnedItem?.uid)
        .toList();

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
    final useAccessories =
        includeAccessories || pinnedItem?.category == 'Aksesuar';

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
          accessories: useAccessories ? accessories : const [],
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
          accessories: useAccessories ? accessories : const [],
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
          accessories: useAccessories ? accessories : const [],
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
    required List<ClothingItem> accessories,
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

    // Aşama 6: Aksesuar (isteğe bağlı, önerilen — en fazla 2 adet, farklı alt kategori)
    if (accessories.isNotEmpty || pinnedItem?.category == 'Aksesuar') {
      beam = _expandAccessories(
        beam,
        accessories,
        pinnedItem,
        season,
        occasion,
        tasteProfile,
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

  static bool _hasDistinctAccessorySubs(ClothingItem a, ClothingItem b) {
    final subA = a.subCategory?.trim();
    final subB = b.subCategory?.trim();
    return subA != null &&
        subA.isNotEmpty &&
        subB != null &&
        subB.isNotEmpty &&
        subA.toLowerCase() != subB.toLowerCase();
  }

  static List<ScoredOutfit> _expandAccessories(
    List<ScoredOutfit> currentBeam,
    List<ClothingItem> accessories,
    ClothingItem? pinnedItem,
    String? season,
    String? occasion,
    UserTasteProfile tasteProfile,
  ) {
    final next = <ScoredOutfit>[];

    if (pinnedItem?.category == 'Aksesuar') {
      for (final base in currentBeam) {
        final withPinned = [...base.pieces, pinnedItem!];
        if (OutfitScoringService.hasHardConflict(withPinned)) continue;
        final s1 = _scoreOutfit(withPinned, season, occasion, tasteProfile);
        next.add(s1);

        final secondVariants = <ScoredOutfit>[];
        for (final a2 in accessories) {
          if (!_hasDistinctAccessorySubs(pinnedItem, a2)) continue;
          final pieces2 = [...withPinned, a2];
          if (OutfitScoringService.hasHardConflict(pieces2)) continue;
          final s2 = _scoreOutfit(pieces2, season, occasion, tasteProfile);
          if (s2.breakdown.composite >= s1.breakdown.composite - 0.015 &&
              s2.breakdown.colorHarmony >= 0.60) {
            secondVariants.add(s2);
          }
        }
        secondVariants.sort(
          (a, b) => b.breakdown.composite.compareTo(a.breakdown.composite),
        );
        next.addAll(secondVariants.take(2));
      }
      return _pruneBeam(next, _beamWidth);
    }

    for (final base in currentBeam) {
      final variants = <ScoredOutfit>[];
      final qualifyingSingles = <(int index, ClothingItem item, ScoredOutfit scored)>[];

      for (int i = 0; i < accessories.length; i++) {
        final a1 = accessories[i];
        final pieces1 = [...base.pieces, a1];
        if (OutfitScoringService.hasHardConflict(pieces1)) continue;
        final s1 = _scoreOutfit(pieces1, season, occasion, tasteProfile);
        if (s1.breakdown.composite >= base.breakdown.composite - 0.035 &&
            s1.breakdown.colorHarmony >= 0.55) {
          qualifyingSingles.add((i, a1, s1));
          variants.add(s1);
        }
      }

      for (final single in qualifyingSingles) {
        for (int j = single.$1 + 1; j < accessories.length; j++) {
          final a2 = accessories[j];
          if (!_hasDistinctAccessorySubs(single.$2, a2)) continue;
          final pieces2 = [...base.pieces, single.$2, a2];
          if (OutfitScoringService.hasHardConflict(pieces2)) continue;
          final s2 = _scoreOutfit(pieces2, season, occasion, tasteProfile);
          if (s2.breakdown.composite >= single.$3.breakdown.composite - 0.015 &&
              s2.breakdown.colorHarmony >= 0.60) {
            variants.add(s2);
          }
        }
      }

      if (variants.isNotEmpty) {
        variants.sort(
          (a, b) => b.breakdown.composite.compareTo(a.breakdown.composite),
        );
        next.addAll(variants.take(3));
      } else {
        // Uyumlu aksesuar yoksa taban kombini olduğu gibi koru
        next.add(base);
      }
    }

    return _pruneBeam(next, _beamWidth);
  }

  static List<ClothingItem> _pickRecommendedAccessories(
    List<ClothingItem> currentPieces,
    List<ClothingItem> accessories,
    String? season,
    String? occasion,
    UserTasteProfile tasteProfile, {
    required bool randomizeTopN,
  }) {
    if (accessories.isEmpty) return const [];
    final existing = currentPieces
        .where((p) => p.category == 'Aksesuar')
        .toList();
    if (existing.length >= 2) return const [];

    final base = _scoreOutfit(currentPieces, season, occasion, tasteProfile);

    if (existing.length == 1) {
      final first = existing.first;
      final candidates = <(ClothingItem item, ScoredOutfit scored)>[];
      for (final a2 in accessories) {
        if (a2.uid == first.uid || !_hasDistinctAccessorySubs(first, a2)) {
          continue;
        }
        final pieces2 = [...currentPieces, a2];
        if (OutfitScoringService.hasHardConflict(pieces2)) continue;
        final s2 = _scoreOutfit(pieces2, season, occasion, tasteProfile);
        if (s2.breakdown.composite >= base.breakdown.composite - 0.015 &&
            s2.breakdown.colorHarmony >= 0.60) {
          candidates.add((a2, s2));
        }
      }
      if (candidates.isEmpty) return const [];
      candidates.sort(
        (a, b) => b.$2.breakdown.composite.compareTo(a.$2.breakdown.composite),
      );
      final pickPool = randomizeTopN
          ? candidates.take(3).toList()
          : [candidates.first];
      return [pickPool[_random.nextInt(pickPool.length)].$1];
    }

    final firstCandidates = <(ClothingItem item, ScoredOutfit scored)>[];
    for (final a1 in accessories) {
      final pieces1 = [...currentPieces, a1];
      if (OutfitScoringService.hasHardConflict(pieces1)) continue;
      final s1 = _scoreOutfit(pieces1, season, occasion, tasteProfile);
      if (s1.breakdown.composite >= base.breakdown.composite - 0.035 &&
          s1.breakdown.colorHarmony >= 0.55) {
        firstCandidates.add((a1, s1));
      }
    }
    if (firstCandidates.isEmpty) return const [];
    firstCandidates.sort(
      (a, b) => b.$2.breakdown.composite.compareTo(a.$2.breakdown.composite),
    );
    final firstPool = randomizeTopN
        ? firstCandidates.take(3).toList()
        : [firstCandidates.first];
    final chosenFirst = firstPool[_random.nextInt(firstPool.length)];

    final secondCandidates = <(ClothingItem item, ScoredOutfit scored)>[];
    for (final a2 in accessories) {
      if (a2.uid == chosenFirst.$1.uid ||
          !_hasDistinctAccessorySubs(chosenFirst.$1, a2)) {
        continue;
      }
      final pieces2 = [...currentPieces, chosenFirst.$1, a2];
      if (OutfitScoringService.hasHardConflict(pieces2)) continue;
      final s2 = _scoreOutfit(pieces2, season, occasion, tasteProfile);
      if (s2.breakdown.composite >= chosenFirst.$2.breakdown.composite - 0.015 &&
          s2.breakdown.colorHarmony >= 0.60) {
        secondCandidates.add((a2, s2));
      }
    }
    if (secondCandidates.isEmpty) return [chosenFirst.$1];
    secondCandidates.sort(
      (a, b) => b.$2.breakdown.composite.compareTo(a.$2.breakdown.composite),
    );
    final secondPool = randomizeTopN
        ? secondCandidates.take(3).toList()
        : [secondCandidates.first];
    final chosenSecond = secondPool[_random.nextInt(secondPool.length)];
    return [chosenFirst.$1, chosenSecond.$1];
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
    required List<ClothingItem> accessories,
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
      if (accessories.isNotEmpty) {
        pieces.addAll(
          _pickRecommendedAccessories(
            pieces,
            accessories,
            season,
            occasion,
            tasteProfile,
            randomizeTopN: false,
          ),
        );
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
    required List<ClothingItem> accessories,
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
      if (accessories.isNotEmpty) {
        pieces.addAll(
          _pickRecommendedAccessories(
            pieces,
            accessories,
            season,
            occasion,
            tasteProfile,
            randomizeTopN: true,
          ),
        );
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

  Outfit toOutfit({String? name, int rating = 0}) {
    final now = DateTime.now();
    return Outfit(
      uid: const Uuid().v4(),
      name: name ?? AppLocale.pick('Akıllı Öneri', 'Smart Suggestion'),
      clothingItemUids: pieces.map((p) => p.uid).toList(),
      rating: rating,
      createdAt: now,
      updatedAt: now,
    );
  }
}
