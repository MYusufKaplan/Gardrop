import 'package:flutter_test/flutter_test.dart';
import 'package:gardrop/models/clothing_item.dart';
import 'package:gardrop/models/outfit.dart';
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
}
