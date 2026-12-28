import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gardrop/constants/categories.dart';
import 'package:gardrop/models/clothing_item.dart';
import 'package:gardrop/models/outfit.dart';
import 'package:gardrop/providers/wardrobe_provider.dart';
import 'package:gardrop/services/api_service.dart';
import 'package:gardrop/services/color_harmony_service.dart';
import 'package:gardrop/services/outfit_scoring_service.dart';
import 'package:gardrop/services/outfit_suggestion_service.dart';
import 'package:gardrop/services/preference_learning_service.dart';
import 'package:gardrop/services/weather_service.dart';
import 'package:gardrop/services/wishlist_score_service.dart';

ClothingItem _makeItem({
  required String uid,
  required String name,
  required String category,
  String? subCategory,
  String? fit,
  String? fabric,
  List<String> hexes = const ['111111'],
  List<String> patterns = const ['Düz'],
  double? price,
  bool isWishlist = false,
}) {
  final now = DateTime(2026, 1, 1);
  return ClothingItem(
    uid: uid,
    name: name,
    imagePath: 'test.png',
    category: category,
    subCategory: subCategory,
    fit: fit,
    fabric: fabric,
    colors: hexes.map((h) => ClothingColor(name: h, hex: h)).toList(),
    patterns: patterns,
    price: price,
    isWishlist: isWishlist,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('ColorHarmonyService OKLCH & Templates', () {
    test('hexToOKLCH identifies black, white, and red accurately', () {
      final black = ColorHarmonyService.hexToOKLCH('000000');
      final white = ColorHarmonyService.hexToOKLCH('FFFFFF');
      final red = ColorHarmonyService.hexToOKLCH('E53935');

      expect(black.l, lessThan(0.05));
      expect(white.l, greaterThan(0.98));
      expect(ColorHarmonyService.isNeutralOKLCH(black), isTrue);
      expect(ColorHarmonyService.isNeutralOKLCH(white), isTrue);
      expect(ColorHarmonyService.isNeutralOKLCH(red), isFalse);
    });

    test('templateHarmonyScore rewards analogous over clashing trios', () {
      final analogous = [
        ColorHarmonyService.hexToOKLCH('D32F2F'),
        ColorHarmonyService.hexToOKLCH('E65100'),
      ];
      final clash = [
        ColorHarmonyService.hexToOKLCH('D32F2F'),
        ColorHarmonyService.hexToOKLCH('7CB342'),
        ColorHarmonyService.hexToOKLCH('8E24AA'),
      ];

      final sAnalog = ColorHarmonyService.templateHarmonyScore(
        analogous,
        [0.35, 0.30],
      );
      final sClash = ColorHarmonyService.templateHarmonyScore(
        clash,
        [0.35, 0.30, 0.30],
      );

      expect(sAnalog, greaterThan(sClash));
    });
  });

  group('OutfitScoringService', () {
    test('rewards fitted+loose silhouette balance over double oversize', () {
      final fittedTop = _makeItem(
        uid: 't1',
        name: 'Gömlek',
        category: 'Üst Giyim',
        fit: 'Dar',
      );
      final widePant = _makeItem(
        uid: 'b1',
        name: 'Pantolon',
        category: 'Alt Giyim',
        fit: 'Bol / Oversize',
      );
      final wideTop = _makeItem(
        uid: 't2',
        name: 'Kazak',
        category: 'Üst Giyim',
        fit: 'Bol / Oversize',
      );

      expect(
        OutfitScoringService.silhouetteScore([fittedTop, widePant]),
        1.0,
      );
      expect(
        OutfitScoringService.silhouetteScore(
          [wideTop, widePant],
          occasion: 'İş',
        ),
        lessThan(0.7),
      );
    });

    test('blocks hard formality conflicts like Terlik + Blazer', () {
      final blazer = _makeItem(
        uid: 'o1',
        name: 'Siyah Blazer',
        category: 'Dış Giyim',
        subCategory: 'Ceket',
      );
      final slipper = _makeItem(
        uid: 's1',
        name: 'Plaj Terlik',
        category: 'Ayakkabı',
        subCategory: 'Terlik',
      );

      expect(OutfitScoringService.hasHardConflict([blazer, slipper]), isTrue);
    });

    test('uses vertical elongation and does NOT apply sandwich rule', () {
      final whiteTop = _makeItem(
        uid: 't1',
        name: 'Beyaz Gömlek',
        category: 'Üst Giyim',
        hexes: ['FFFFFF'],
      );
      final blackPant = _makeItem(
        uid: 'b1',
        name: 'Siyah Pantolon',
        category: 'Alt Giyim',
        hexes: ['111111'],
      );
      final blackShoe = _makeItem(
        uid: 's1',
        name: 'Siyah Bot',
        category: 'Ayakkabı',
        hexes: ['141414'],
      );
      final whiteShoe = _makeItem(
        uid: 's2',
        name: 'Beyaz Sneaker',
        category: 'Ayakkabı',
        hexes: ['FAFAFA'],
      );

      // Elongation rewards matching bottom+shoes (black+black) over sandwiching (white top + white shoes)
      final elongated = OutfitScoringService.elongationScore([
        whiteTop,
        blackPant,
        blackShoe,
      ]);
      final sandwiched = OutfitScoringService.elongationScore([
        whiteTop,
        blackPant,
        whiteShoe,
      ]);

      expect(elongated, greaterThan(sandwiched));
    });
  });

  group('PreferenceLearningService', () {
    test('starts with blendAlpha 0 when no outfits are rated and scales up', () {
      final t1 = _makeItem(uid: 't1', name: 'Gömlek', category: 'Üst Giyim', hexes: ['FFFFFF']);
      final b1 = _makeItem(uid: 'b1', name: 'Pantolon', category: 'Alt Giyim', hexes: ['1C2833']);
      final t2 = _makeItem(uid: 't2', name: 'Kırmızı Bluz', category: 'Üst Giyim', hexes: ['C62828']);

      final emptyProfile = PreferenceLearningService.buildProfile([], [t1, b1, t2]);
      expect(emptyProfile.blendAlpha, 0.0);

      final now = DateTime(2026, 1, 1);
      final ratedOutfits = [
        for (int i = 0; i < 6; i++)
          Outfit(
            uid: 'o$i',
            name: 'Kombin $i',
            clothingItemUids: ['t1', 'b1'],
            rating: 5,
            createdAt: now,
            updatedAt: now,
          ),
        for (int i = 6; i < 12; i++)
          Outfit(
            uid: 'o$i',
            name: 'Kombin $i',
            clothingItemUids: ['t2', 'b1'],
            rating: 1,
            createdAt: now,
            updatedAt: now,
          ),
      ];

      final learned = PreferenceLearningService.buildProfile(
        ratedOutfits,
        [t1, b1, t2],
      );
      expect(learned.ratedCount, 12);
      expect(learned.blendAlpha, closeTo(0.35, 0.001));
      expect(learned.scoreOutfit([t1, b1]), greaterThan(learned.scoreOutfit([t2, b1])));

      final partial = PreferenceLearningService.buildProfile(
        ratedOutfits.take(6).toList(),
        [t1, b1, t2],
      );
      expect(partial.blendAlpha, closeTo(6 / 30.0, 0.001));
    });
  });

  group('OutfitSuggestionService', () {
    test('suggestOutfits excludes wishlist items unless pinned', () {
      final ownedTop = _makeItem(uid: 't1', name: 'Beyaz Tişört', category: 'Üst Giyim', hexes: ['FFFFFF']);
      final ownedBottom = _makeItem(uid: 'b1', name: 'Jean', category: 'Alt Giyim', hexes: ['3B5998']);
      final wishTop = _makeItem(
        uid: 'w1',
        name: 'Aday Ceket',
        category: 'Dış Giyim',
        hexes: ['D4A373'],
        isWishlist: true,
      );

      final normal = OutfitSuggestionService.suggestOutfits(
        allItems: [ownedTop, ownedBottom, wishTop],
        includeOuterwear: true,
      );
      expect(normal, isNotEmpty);
      expect(normal.any((s) => s.pieces.any((p) => p.uid == 'w1')), isFalse);

      final pinned = OutfitSuggestionService.suggestOutfits(
        allItems: [ownedTop, ownedBottom, wishTop],
        pinnedItem: wishTop,
      );
      expect(pinned, isNotEmpty);
      expect(pinned.every((s) => s.pieces.any((p) => p.uid == 'w1')), isTrue);
    });
  });

  group('WishlistScoreService', () {
    test('handles unrated items and computes worth-buying score with cost', () {
      final wish = _makeItem(
        uid: 'w1',
        name: 'Trençkot',
        category: 'Dış Giyim',
        price: 1500,
        isWishlist: true,
      );
      final emptyCard = WishlistScoreService.evaluate(item: wish, allOutfits: []);
      expect(emptyCard.ratedCount, 0);
      expect(emptyCard.finalScore, 0);
      expect(emptyCard.verdictLabel, 'Henüz Puanlanmadı');

      final now = DateTime(2026, 1, 1);
      final rated = [
        for (int i = 0; i < 10; i++)
          Outfit(
            uid: 'wo$i',
            name: 'Deneme $i',
            clothingItemUids: ['w1', 'b$i'],
            rating: 5,
            createdAt: now,
            updatedAt: now,
          ),
      ];

      final goodCard = WishlistScoreService.evaluate(item: wish, allOutfits: rated);
      expect(goodCard.ratedCount, 10);
      expect(goodCard.averageRating, 5.0);
      expect(goodCard.costPerOutfit, 150.0);
      expect(goodCard.finalScore, greaterThanOrEqualTo(80));
      expect(goodCard.verdictLabel, 'Kesinlikle Al');

      final expensiveWish = _makeItem(
        uid: 'w1',
        name: 'Pahalı Ceket',
        category: 'Dış Giyim',
        price: 15000,
        isWishlist: true,
      );
      final priceyCard = WishlistScoreService.evaluate(
        item: expensiveWish,
        allOutfits: rated.take(2).toList(),
      );
      expect(priceyCard.finalScore, lessThan(goodCard.finalScore));
    });
  });

  group('Fabric, Swap & Weather', () {
    test('fabricScore rewards knit+satin and penalizes linen+wool clash', () {
      final knit = _makeItem(
        uid: 'f1',
        name: 'Kazak',
        category: 'Üst Giyim',
        fabric: 'Yün / Triko',
      );
      final satin = _makeItem(
        uid: 'f2',
        name: 'Saten Etek',
        category: 'Alt Giyim',
        fabric: 'Saten / İpek',
      );
      final linen = _makeItem(
        uid: 'f3',
        name: 'Keten Pantolon',
        category: 'Alt Giyim',
        fabric: 'Keten',
      );

      final good = OutfitScoringService.fabricScore([knit, satin]);
      final clash = OutfitScoringService.fabricScore(
        [knit, linen],
        season: 'Kış',
      );
      expect(good, greaterThan(0.9));
      expect(clash, lessThan(0.4));
    });

    test('findBestSwaps returns same-category alternatives sorted by score', () {
      final top = _makeItem(
        uid: 't1',
        name: 'Beyaz Gömlek',
        category: 'Üst Giyim',
        hexes: ['FFFFFF'],
      );
      final oldShoe = _makeItem(
        uid: 's1',
        name: 'Kırmızı Sandalet',
        category: 'Ayakkabı',
        subCategory: 'Sandalet',
        hexes: ['E53935'],
      );
      final blackLoafer = _makeItem(
        uid: 's2',
        name: 'Siyah Loafer',
        category: 'Ayakkabı',
        subCategory: 'Loafer',
        hexes: ['111111'],
      );
      final bottom = _makeItem(
        uid: 'b1',
        name: 'Siyah Pantolon',
        category: 'Alt Giyim',
        hexes: ['111111'],
      );

      final swaps = OutfitScoringService.findBestSwaps(
        currentPieces: [top, bottom, oldShoe],
        pieceToReplace: oldShoe,
        ownedItems: [top, bottom, oldShoe, blackLoafer],
      );
      expect(swaps.length, 1);
      expect(swaps.first.item.uid, 's2');
    });

    test('WeatherService.describeWmoCode identifies rainy vs sunny codes', () {
      final sunny = WeatherService.describeWmoCode(0);
      final rainy = WeatherService.describeWmoCode(63);
      expect(sunny.isRainy, isFalse);
      expect(rainy.isRainy, isTrue);
    });

    test('WeatherSnapshot.stylistNote produces warm notes across conditions', () {
      WeatherSnapshot wx(double temp, bool rainy) => WeatherSnapshot(
            city: 'Istanbul',
            tempC: temp,
            maxTempC: temp + 2,
            minTempC: temp - 2,
            weatherCode: rainy ? 63 : 0,
            conditionText: rainy ? 'Yağmurlu' : 'Açık',
            isRainy: rainy,
            recommendedSeason: WeatherService.recommendSeasonForTemp(temp),
            needsOuterwear: temp < 19 || rainy,
          );

      expect(wx(10, true).stylistNote, contains('bot'));
      expect(wx(16, true).stylistNote, contains('süetlerden'));
      expect(wx(5, false).stylistNote, contains('kaban'));
      expect(wx(14, false).stylistNote, contains('trençkotluk'));
      expect(wx(21, false).stylistNote, contains('Ilık'));
      expect(wx(28, false).stylistNote, contains('Sıcak'));
    });
  });

  group('Weighted ClothingColor', () {
    test('serialize and deserialize handle legacy and weighted formats', () {
      final legacy = ClothingColor.deserialize('Lacivert:1C2833');
      expect(legacy.name, 'Lacivert');
      expect(legacy.hex, '1C2833');
      expect(legacy.percentage, isNull);
      expect(legacy.role, isNull);
      expect(legacy.serialize(), 'Lacivert:1C2833');

      final weighted = ClothingColor.deserialize('Lacivert:1C2833:82:primary');
      expect(weighted.name, 'Lacivert');
      expect(weighted.hex, '1C2833');
      expect(weighted.percentage, 82);
      expect(weighted.role, 'primary');
      expect(weighted.roleLabelTr, 'Ana');
      expect(weighted.serialize(), 'Lacivert:1C2833:82:primary');
    });

    test('proportionScore uses per-color percentages accurately', () {
      final now = DateTime(2026, 1, 1);
      final hoodie = ClothingItem(
        uid: 'h1',
        name: 'Lacivert Kırmızı Hoodie',
        imagePath: 'h1.jpg',
        category: 'Üst Giyim',
        colors: const [
          ClothingColor(name: 'Lacivert', hex: '26324A', percentage: 60, role: 'primary'),
          ClothingColor(name: 'Kırmızı', hex: 'C62828', percentage: 36, role: 'secondary'),
          ClothingColor(name: 'Sarı', hex: 'FBC02D', percentage: 4, role: 'accent'),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final blackPants = ClothingItem(
        uid: 'p1',
        name: 'Siyah Pantolon',
        imagePath: 'p1.jpg',
        category: 'Alt Giyim',
        colors: const [
          ClothingColor(name: 'Siyah', hex: '111111', percentage: 100, role: 'primary'),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final score = OutfitScoringService.proportionScore([hoodie, blackPants]);
      expect(score, 1.0);
    });
  });

  group('Ephemeral Candidate Item', () {
    test('isEphemeral flag and scoring/suggestion work with local bytes', () {
      final now = DateTime(2026, 1, 1);
      final candidate = ClothingItem(
        uid: '__ephemeral__candidate',
        name: 'Aday Bej Trençkot',
        imagePath: '',
        category: 'Dış Giyim',
        colors: const [
          ClothingColor(name: 'Bej', hex: 'D4C4A8', percentage: 100, role: 'primary'),
        ],
        isWishlist: true,
        createdAt: now,
        updatedAt: now,
        localImageBytes: Uint8List.fromList([1, 2, 3]),
      );

      expect(candidate.isEphemeral, isTrue);

      final ownedTop = _makeItem(
        uid: 't1',
        name: 'Beyaz Gömlek',
        category: 'Üst Giyim',
        hexes: ['FFFFFF'],
      );
      final ownedBottom = _makeItem(
        uid: 'b1',
        name: 'Siyah Pantolon',
        category: 'Alt Giyim',
        hexes: ['111111'],
      );
      expect(ownedTop.isEphemeral, isFalse);

      final breakdown = OutfitScoringService.evaluate(
        pieces: [candidate, ownedTop, ownedBottom],
      );
      expect(breakdown.displayScore, inInclusiveRange(0, 100));

      final suggestions = OutfitSuggestionService.suggestOutfits(
        allItems: [ownedTop, ownedBottom],
        pinnedItem: candidate,
        count: 5,
      );
      expect(suggestions, isNotEmpty);
      expect(
        suggestions.every((s) => s.pieces.any((p) => p.isEphemeral)),
        isTrue,
      );
    });
  });

  group('Accessories in Kombin Builders', () {
    test('itemFormality classifies accessory subcategories accurately', () {
      final hat = _makeItem(
        uid: 'a-hat',
        name: 'Hasır Şapka',
        category: 'Aksesuar',
        subCategory: 'Şapka',
      );
      final glasses = _makeItem(
        uid: 'a-gls',
        name: 'Güneş Gözlüğü',
        category: 'Aksesuar',
        subCategory: 'Gözlük',
      );
      final watch = _makeItem(
        uid: 'a-wtc',
        name: 'Klasik Saat',
        category: 'Aksesuar',
        subCategory: 'Saat',
      );
      final necklace = _makeItem(
        uid: 'a-nck',
        name: 'Minimal Kolye',
        category: 'Aksesuar',
        subCategory: 'Kolye',
      );
      expect(OutfitScoringService.itemFormality(hat), 2);
      expect(OutfitScoringService.itemFormality(glasses), 2);
      expect(OutfitScoringService.itemFormality(watch), 3);
      expect(OutfitScoringService.itemFormality(necklace), 3);
    });

    test('recommends distinct accessories by default, respects toggle and pin', () {
      final top = _makeItem(
        uid: 't1',
        name: 'Beyaz Gömlek',
        category: 'Üst Giyim',
        hexes: ['FFFFFF'],
      );
      final bottom = _makeItem(
        uid: 'b1',
        name: 'Siyah Pantolon',
        category: 'Alt Giyim',
        hexes: ['111111'],
      );
      final shoe = _makeItem(
        uid: 's1',
        name: 'Siyah Loafer',
        category: 'Ayakkabı',
        subCategory: 'Loafer',
        hexes: ['111111'],
      );
      final neck1 = _makeItem(
        uid: 'a1',
        name: 'Altın Kolye',
        category: 'Aksesuar',
        subCategory: 'Kolye',
        hexes: ['C8B08A'],
      );
      final neck2 = _makeItem(
        uid: 'a2',
        name: 'Gümüş Kolye',
        category: 'Aksesuar',
        subCategory: 'Kolye',
        hexes: ['CCCCCC'],
      );
      final watch = _makeItem(
        uid: 'a3',
        name: 'Siyah Saat',
        category: 'Aksesuar',
        subCategory: 'Saat',
        hexes: ['222222'],
      );
      final belt = _makeItem(
        uid: 'a4',
        name: 'Siyah Kemer',
        category: 'Aksesuar',
        subCategory: 'Kemer',
        hexes: ['1A1A1A'],
      );
      final wardrobe = [top, bottom, shoe, neck1, neck2, watch, belt];

      // Recommended by default across all modes, capped at 2 distinct subcategories.
      for (final mode in SuggestionMode.values) {
        final results = OutfitSuggestionService.suggestOutfits(
          allItems: wardrobe,
          mode: mode,
          count: 5,
        );
        expect(results, isNotEmpty, reason: 'mode=$mode');
        expect(
          results.any((r) => r.pieces.any((p) => p.category == 'Aksesuar')),
          isTrue,
          reason: 'expected recommended accessory in mode=$mode',
        );
        for (final r in results) {
          final accs = r.pieces.where((p) => p.category == 'Aksesuar').toList();
          expect(accs.length, lessThanOrEqualTo(2), reason: 'mode=$mode');
          final subs = accs
              .map((a) => a.subCategory?.toLowerCase())
              .whereType<String>()
              .toList();
          expect(subs.toSet().length, subs.length, reason: 'duplicate sub in mode=$mode');
        }
      }

      // Toggle off excludes accessories.
      final noAcc = OutfitSuggestionService.suggestOutfits(
        allItems: wardrobe,
        includeAccessories: false,
        count: 5,
      );
      expect(noAcc, isNotEmpty);
      expect(
        noAcc.every((r) => r.pieces.every((p) => p.category != 'Aksesuar')),
        isTrue,
      );

      // Pinned accessory works in beamSearch and never duplicates subcategory.
      final pinned = OutfitSuggestionService.suggestOutfits(
        allItems: wardrobe,
        pinnedItem: neck1,
        mode: SuggestionMode.bruteForce,
        count: 5,
      );
      expect(pinned, isNotEmpty);
      for (final r in pinned) {
        expect(r.pieces.any((p) => p.uid == 'a1'), isTrue);
        expect(r.pieces.any((p) => p.uid == 'a2'), isFalse);
        expect(
          r.pieces.where((p) => p.category == 'Aksesuar').length,
          lessThanOrEqualTo(2),
        );
      }

      // Base outfits still returned cleanly when no accessories exist.
      final bare = OutfitSuggestionService.suggestOutfits(
        allItems: [top, bottom, shoe],
        count: 5,
      );
      expect(bare, isNotEmpty);
    });

    test('expanded accessory taxonomy, formality, and neck scarf + headscarf pairing', () {
      final menSubs = Categories.subCategoriesFor('Aksesuar', isMen: true)!;
      for (final s in ['Atkı', 'Fular', 'Boyunluk', 'Bere', 'Eldiven', 'Kravat', 'Papyon', 'Broş']) {
        expect(menSubs, contains(s));
      }
      for (final s in ['Küpe', 'Halhal', 'Saç Aksesuarı']) {
        expect(menSubs, isNot(contains(s)));
      }

      for (final s in ['Bere', 'Boyunluk', 'Halhal']) {
        expect(
          OutfitScoringService.itemFormality(
            _makeItem(uid: s, name: s, category: 'Aksesuar', subCategory: s),
          ),
          2,
        );
      }
      for (final s in ['Atkı', 'Fular', 'Eldiven']) {
        expect(
          OutfitScoringService.itemFormality(
            _makeItem(uid: s, name: s, category: 'Aksesuar', subCategory: s),
          ),
          3,
        );
      }
      for (final s in ['Kravat', 'Papyon', 'Broş']) {
        expect(
          OutfitScoringService.itemFormality(
            _makeItem(uid: s, name: s, category: 'Aksesuar', subCategory: s),
          ),
          4,
        );
      }

      // Neck scarf (Aksesuar/Atkı) pairs cleanly alongside headscarf (Eşarp) in hijabiMode.
      final top = _makeItem(uid: 't1', name: 'Krem Kazak', category: 'Üst Giyim', hexes: ['F5F0E6']);
      final bottom = _makeItem(uid: 'b1', name: 'Siyah Pantolon', category: 'Alt Giyim', hexes: ['111111']);
      final shoe = _makeItem(uid: 's1', name: 'Siyah Bot', category: 'Ayakkabı', subCategory: 'Bot', hexes: ['111111']);
      final headscarf = _makeItem(uid: 'h1', name: 'Bej Şal', category: 'Eşarp', subCategory: 'Şal', hexes: ['D4C4A8']);
      final neckScarf = _makeItem(uid: 'a-atki', name: 'Ekru Atkı', category: 'Aksesuar', subCategory: 'Atkı', hexes: ['ECE6DC']);

      final results = OutfitSuggestionService.suggestOutfits(
        allItems: [top, bottom, shoe, headscarf, neckScarf],
        hijabiMode: true,
        count: 5,
      );
      expect(results, isNotEmpty);
      expect(
        results.any(
          (r) =>
              r.pieces.any((p) => p.uid == 'h1') &&
              r.pieces.any((p) => p.uid == 'a-atki'),
        ),
        isTrue,
      );
    });
  });

  group('WardrobeProvider filter & sort state', () {
    test('tracks season, sort, activeFilterCount, and clearFilters cleanly', () {
      final wp = WardrobeProvider();
      expect(wp.sort, WardrobeSort.newest);
      expect(wp.hasActiveFilters, isFalse);
      expect(wp.activeFilterCount, 0);

      wp.setSeason('Kış');
      wp.setSort(WardrobeSort.mostWorn);
      wp.setShowFavoritesOnly(true);
      expect(wp.selectedSeason, 'Kış');
      expect(wp.sort, WardrobeSort.mostWorn);
      expect(wp.hasActiveFilters, isTrue);
      expect(wp.activeFilterCount, 3);

      wp.clearFilters();
      expect(wp.selectedSeason, isNull);
      expect(wp.sort, WardrobeSort.newest);
      expect(wp.showFavoritesOnly, isFalse);
      expect(wp.hasActiveFilters, isFalse);
      expect(wp.activeFilterCount, 0);
    });
  });

  group('ApiService legacy cookie & Bearer auth', () {
    tearDown(() => ApiService.setAuthToken(null));

    test('extractSessionCookie parses gardrop_session and returns null when absent', () {
      const header =
          'gardrop_session=yusra.deadbeef1234; Path=/; HttpOnly; Secure; SameSite=Lax';
      expect(ApiService.extractSessionCookie(header), 'yusra.deadbeef1234');
      expect(
        ApiService.extractSessionCookie('other=1, gardrop_session=abc.def; Path=/'),
        'abc.def',
      );
      expect(ApiService.extractSessionCookie('other=1; Path=/'), isNull);
      expect(ApiService.extractSessionCookie(null), isNull);
      expect(ApiService.extractSessionCookie(''), isNull);
    });

    test('authHeaders sets both Bearer and Cookie headers and clears cleanly', () {
      ApiService.setAuthToken('yusra.sig123');
      final headers = ApiService.authHeaders(jsonContent: true);
      expect(headers['Content-Type'], 'application/json');
      expect(headers['Authorization'], 'Bearer yusra.sig123');
      expect(headers['Cookie'], 'gardrop_session=yusra.sig123');

      ApiService.setAuthToken(null);
      final cleared = ApiService.authHeaders();
      expect(cleared.containsKey('Authorization'), isFalse);
      expect(cleared.containsKey('Cookie'), isFalse);
    });
  });
}
