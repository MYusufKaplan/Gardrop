import 'dart:math';

import '../models/clothing_item.dart';
import '../models/outfit.dart';
import 'color_harmony_service.dart';
import 'package:uuid/uuid.dart';

/// Akıllı kombin öneri servisi (§2-4 spesifikasyonuna uygun).
///
/// Kurallar:
/// - Slot kuralları: top+bottom VEYA dress (§2.1)
/// - Mevsim filtresi: tüm parçalar aynı mevsimi paylaşmalı (§2.2)
/// - Kullanım filtresi: tüm parçalar seçilen kullanımı içermeli (§2.3)
/// - Tesettür modu: her kombinde 1 eşarp zorunlu (§2.4)
/// - Kaydedilmiş kombinleri hariç tut (§2.5)
/// - Renk uyumu: HSL tabanlı, clash zone cezalı (§3)
class OutfitSuggestionService {
  static final _random = Random();

  /// Akıllı kombin öner
  static List<ScoredOutfit> suggestOutfits({
    required List<ClothingItem> allItems,
    String? targetSeason,
    String? targetOccasion,
    bool hijabiMode = false,
    Set<String>? savedCombinationKeys,
    int count = 5,
  }) {
    // Sadece aktif parçaları kullan
    var eligible = allItems.where((i) => !i.isArchived).toList();

    // Mevsim filtresi (§2.2)
    if (targetSeason != null) {
      eligible = eligible
          .where((i) => i.seasons.isEmpty || i.seasons.contains(targetSeason))
          .toList();
    }

    // Kullanım filtresi (§2.3)
    if (targetOccasion != null) {
      eligible = eligible
          .where(
            (i) => i.occasions.isEmpty || i.occasions.contains(targetOccasion),
          )
          .toList();
    }

    // Kategorilere ayır
    final tops = eligible.where((i) => i.category == 'Üst Giyim').toList();
    final bottoms = eligible.where((i) => i.category == 'Alt Giyim').toList();
    final dresses = eligible.where((i) => i.category == 'Elbise').toList();
    final outerwear = eligible.where((i) => i.category == 'Dış Giyim').toList();
    final shoes = eligible.where((i) => i.category == 'Ayakkabı').toList();
    final bags = eligible.where((i) => i.category == 'Çanta').toList();
    final accessories = eligible
        .where((i) => i.category == 'Aksesuar')
        .toList();
    final headscarves = eligible.where((i) => i.category == 'Eşarp').toList();

    // Tesettür modu kontrolü (§2.4)
    if (hijabiMode && headscarves.isEmpty) {
      return []; // Eşarp yoksa öneri üretilemez
    }

    // Temel yapıları kontrol et
    final hasSeparates = tops.isNotEmpty && bottoms.isNotEmpty;
    final hasDresses = dresses.isNotEmpty;
    if (!hasSeparates && !hasDresses) return [];

    final results = <ScoredOutfit>[];
    final seenKeys = <String>{...(savedCombinationKeys ?? {})};

    // Performans: önce temel kombinleri üret, sonra aksesuar ekle (§5)
    final maxAttempts = count * 80;

    for (
      int attempt = 0;
      attempt < maxAttempts && results.length < count;
      attempt++
    ) {
      final pieces = <ClothingItem>[];

      // Structure A veya B seç (§2.1)
      final useDress =
          hasDresses && (!hasSeparates || _random.nextDouble() > 0.5);

      if (useDress) {
        pieces.add(_weightedRandom(dresses));
      } else {
        pieces.add(_weightedRandom(tops));
        pieces.add(_weightedRandom(bottoms));
      }

      // Ayakkabı (önerilen)
      if (shoes.isNotEmpty) {
        pieces.add(_weightedRandom(shoes));
      }

      // Dış giyim (%35 ihtimal)
      if (outerwear.isNotEmpty && _random.nextDouble() > 0.65) {
        pieces.add(_weightedRandom(outerwear));
      }

      // Çanta (%30 ihtimal)
      if (bags.isNotEmpty && _random.nextDouble() > 0.7) {
        pieces.add(_weightedRandom(bags));
      }

      // Aksesuar (max 2, §5)
      if (accessories.isNotEmpty) {
        final accCount = _random.nextInt(3); // 0, 1, veya 2
        final usedAccIds = <String>{};
        for (int a = 0; a < accCount && a < accessories.length; a++) {
          final acc = _weightedRandom(accessories);
          if (!usedAccIds.contains(acc.uid)) {
            pieces.add(acc);
            usedAccIds.add(acc.uid);
          }
        }
      }

      // Tesettür modu: eşarp ekle (§2.4)
      if (hijabiMode) {
        pieces.add(_weightedRandom(headscarves));
      }

      // Tekrar kontrolü (§2.5)
      final key = (pieces.map((p) => p.uid).toList()..sort()).join(',');
      if (seenKeys.contains(key)) continue;
      seenKeys.add(key);

      // Puanla
      final scored = _scoreOutfit(pieces);

      // Minimum eşik: çok kötü kombinleri eleme
      if (scored.displayScore >= 25) {
        results.add(scored);
      }
    }

    // En yüksek puanlıları döndür
    results.sort((a, b) => b.displayScore.compareTo(a.displayScore));
    return results.take(count).toList();
  }

  /// Az giyilmiş parçalara ağırlık vererek rastgele seç
  static ClothingItem _weightedRandom(List<ClothingItem> items) {
    if (items.length == 1) return items.first;

    final maxWorn = items.map((i) => i.timesWorn).reduce(max) + 1;
    final weights = items
        .map((i) => (maxWorn - i.timesWorn + 1).toDouble())
        .toList();
    final totalWeight = weights.reduce((a, b) => a + b);

    var roll = _random.nextDouble() * totalWeight;
    for (int i = 0; i < items.length; i++) {
      roll -= weights[i];
      if (roll <= 0) return items[i];
    }
    return items.last;
  }

  /// Bir kombin adayını puanla (§3)
  static ScoredOutfit _scoreOutfit(List<ClothingItem> pieces) {
    // Hex renk listelerini topla (ilk = dominant)
    final itemColorHexes = pieces.map((p) => p.colorHexValues).toList();

    // Renk uyumu puanı (§3.9)
    final rawColorScore = ColorHarmonyService.combinationScore(itemColorHexes);
    final colorDisplayScore = ColorHarmonyService.displayScore(rawColorScore);

    return ScoredOutfit(
      pieces: pieces,
      rawColorScore: rawColorScore,
      displayScore: colorDisplayScore,
    );
  }
}

/// Puanlanmış kombin önerisi
class ScoredOutfit {
  final List<ClothingItem> pieces;
  final double rawColorScore;
  final int displayScore; // 0-100

  const ScoredOutfit({
    required this.pieces,
    required this.rawColorScore,
    required this.displayScore,
  });

  Outfit toOutfit() {
    final now = DateTime.now();
    return Outfit(
      uid: const Uuid().v4(),
      name: 'Akıllı Öneri',
      clothingItemUids: pieces.map((p) => p.uid).toList(),
      createdAt: now,
      updatedAt: now,
    );
  }
}
