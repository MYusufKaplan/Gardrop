import 'dart:math' as math;

import '../l10n/l10n_helper.dart';
import '../models/clothing_item.dart';
import '../models/outfit.dart';

class WishlistScorecard {
  final int ratedCount;
  final double averageRating;
  final double? price;
  final double? costPerOutfit;
  final double outfitPowerScore;
  final double? costEfficiencyScore;
  final int finalScore;
  final String verdictLabel;

  const WishlistScorecard({
    required this.ratedCount,
    required this.averageRating,
    required this.price,
    required this.costPerOutfit,
    required this.outfitPowerScore,
    required this.costEfficiencyScore,
    required this.finalScore,
    required this.verdictLabel,
  });
}

/// Wishlist parçasının giyilebilir kombin sayısı, ortalama puanı ve fiyatına
/// göre "Alınmaya Değer mi?" zihinsel değer karnesini hesaplar.
class WishlistScoreService {
  static WishlistScorecard evaluate({
    required ClothingItem item,
    required List<Outfit> allOutfits,
    double benchmarkCostPerOutfit = 300.0,
  }) {
    final rated = allOutfits
        .where((o) => o.rating > 0 && o.clothingItemUids.contains(item.uid))
        .toList();

    final count = rated.length;
    if (count == 0) {
      return WishlistScorecard(
        ratedCount: 0,
        averageRating: 0.0,
        price: item.price,
        costPerOutfit: null,
        outfitPowerScore: 0.0,
        costEfficiencyScore: null,
        finalScore: 0,
        verdictLabel: AppLocale.pick('Henüz Puanlanmadı', 'Not Rated Yet'),
      );
    }

    final totalStars = rated.fold<int>(0, (sum, o) => sum + o.rating);
    final avgRating = totalStars / count;
    final qualityWeightedPower = count * (avgRating / 5.0);

    final sKombin = 100.0 * (1.0 - math.exp(-qualityWeightedPower / 5.0));

    final price = item.price;
    double? costPerOutfit;
    double? sFiyat;
    int finalScore;

    if (price != null && price > 0) {
      costPerOutfit = price / count;
      final cEff = price / math.max(qualityWeightedPower, 0.5);
      final ratio = cEff / benchmarkCostPerOutfit;
      sFiyat = 100.0 / (1.0 + ratio * ratio);
      finalScore = (0.60 * sKombin + 0.40 * sFiyat).round().clamp(0, 100);
    } else {
      finalScore = sKombin.round().clamp(0, 100);
    }

    final String verdict;
    if (finalScore >= 80) {
      verdict = AppLocale.pick('Kesinlikle Al', 'Definitely Buy');
    } else if (finalScore >= 60) {
      verdict = AppLocale.pick('Almaya Değer', 'Worth Buying');
    } else if (finalScore >= 40) {
      verdict = AppLocale.pick('Düşünülebilir', 'Worth Considering');
    } else {
      verdict = AppLocale.pick('Vazgeç', 'Skip It');
    }

    return WishlistScorecard(
      ratedCount: count,
      averageRating: avgRating,
      price: price,
      costPerOutfit: costPerOutfit,
      outfitPowerScore: sKombin,
      costEfficiencyScore: sFiyat,
      finalScore: finalScore,
      verdictLabel: verdict,
    );
  }
}
