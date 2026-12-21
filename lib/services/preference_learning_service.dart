import '../models/clothing_item.dart';
import '../models/outfit.dart';
import 'color_harmony_service.dart';

/// Kullanıcının geçmiş kombin puanlarından öğrenen, cihaz içi Bayesian tercih modeli.
class UserTasteProfile {
  final int ratedCount;
  final double blendAlpha;
  final Map<String, ({double weightedSum, double totalWeight})> _itemPairStats;
  final Map<String, ({double weightedSum, double totalWeight})> _bucketPairStats;
  final double preferredNeutralRatio;
  final double preferredLightnessContrast;

  const UserTasteProfile({
    required this.ratedCount,
    required this.blendAlpha,
    required Map<String, ({double weightedSum, double totalWeight})>
        itemPairStats,
    required Map<String, ({double weightedSum, double totalWeight})>
        bucketPairStats,
    required this.preferredNeutralRatio,
    required this.preferredLightnessContrast,
  }) : _itemPairStats = itemPairStats,
       _bucketPairStats = bucketPairStats;

  static const empty = UserTasteProfile(
    ratedCount: 0,
    blendAlpha: 0.0,
    itemPairStats: {},
    bucketPairStats: {},
    preferredNeutralRatio: 0.60,
    preferredLightnessContrast: 0.35,
  );

  static const double _prior = 0.50;
  static const double _priorWeight = 3.0;

  double _bayesianScore(
    Map<String, ({double weightedSum, double totalWeight})> map,
    String key,
  ) {
    final stat = map[key];
    if (stat == null) return _prior;
    return (stat.weightedSum + _prior * _priorWeight) /
        (stat.totalWeight + _priorWeight);
  }

  /// Verilen parçalar için öğrenilmiş zevk puanı (0.0 - 1.0)
  double scoreOutfit(List<ClothingItem> pieces) {
    if (ratedCount == 0 || pieces.length < 2) return _prior;

    double pairAffinitySum = 0.0;
    int pairCount = 0;
    double bucketAffinitySum = 0.0;
    int bucketCount = 0;

    for (int i = 0; i < pieces.length; i++) {
      for (int j = i + 1; j < pieces.length; j++) {
        final pairKey = PreferenceLearningService.pairKey(
          pieces[i].uid,
          pieces[j].uid,
        );
        pairAffinitySum += _bayesianScore(_itemPairStats, pairKey);
        pairCount++;

        final hexA = pieces[i].colorHexValues.isNotEmpty
            ? pieces[i].colorHexValues.first
            : '808080';
        final hexB = pieces[j].colorHexValues.isNotEmpty
            ? pieces[j].colorHexValues.first
            : '808080';
        final bKey = PreferenceLearningService.pairKey(
          ColorHarmonyService.colorBucket(hexA),
          ColorHarmonyService.colorBucket(hexB),
        );
        bucketAffinitySum += _bayesianScore(_bucketPairStats, bKey);
        bucketCount++;
      }
    }

    final bucketScore = bucketCount > 0 ? bucketAffinitySum / bucketCount : _prior;
    final itemPairScore = pairCount > 0 ? pairAffinitySum / pairCount : _prior;

    // Stil ekseni uyumu (nötr oranı + açıklık kontrastı)
    final neutralRatio = PreferenceLearningService.computeNeutralRatio(pieces);
    final contrast = PreferenceLearningService.computeLightnessContrast(pieces);
    final neutralMatch =
        (1.0 - (neutralRatio - preferredNeutralRatio).abs() * 1.4).clamp(0.0, 1.0);
    final contrastMatch =
        (1.0 - (contrast - preferredLightnessContrast).abs() * 1.4).clamp(0.0, 1.0);
    final styleAxisScore = 0.55 * neutralMatch + 0.45 * contrastMatch;

    return (0.50 * bucketScore + 0.25 * itemPairScore + 0.25 * styleAxisScore)
        .clamp(0.0, 1.0);
  }
}

class PreferenceLearningService {
  static String pairKey(String a, String b) =>
      a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';

  static double computeNeutralRatio(List<ClothingItem> pieces) {
    if (pieces.isEmpty) return 0.5;
    int neutrals = 0;
    for (final p in pieces) {
      if (p.colorHexValues.isEmpty) {
        neutrals++;
        continue;
      }
      try {
        final oklch = ColorHarmonyService.hexToOKLCH(p.colorHexValues.first);
        if (ColorHarmonyService.isNeutralOKLCH(oklch)) neutrals++;
      } catch (_) {
        neutrals++;
      }
    }
    return neutrals / pieces.length;
  }

  static double computeLightnessContrast(List<ClothingItem> pieces) {
    if (pieces.length < 2) return 0.3;
    double minL = 1.0;
    double maxL = 0.0;
    for (final p in pieces) {
      final hex = p.colorHexValues.isNotEmpty ? p.colorHexValues.first : '808080';
      try {
        final l = ColorHarmonyService.hexToOKLCH(hex).l;
        if (l < minL) minL = l;
        if (l > maxL) maxL = l;
      } catch (_) {}
    }
    return (maxL - minL).clamp(0.0, 1.0);
  }

  /// Puanlanmış kombinlerden kullanıcı zevk profili oluşturur.
  static UserTasteProfile buildProfile(
    List<Outfit> outfits,
    List<ClothingItem> allItems,
  ) {
    final rated = outfits.where((o) => o.rating > 0).toList();
    if (rated.isEmpty) return UserTasteProfile.empty;

    final byUid = <String, ClothingItem>{
      for (final item in allItems) item.uid: item,
    };

    final itemPairStats = <String, ({double weightedSum, double totalWeight})>{};
    final bucketPairStats =
        <String, ({double weightedSum, double totalWeight})>{};

    double favoredNeutralSum = 0.0;
    double favoredContrastSum = 0.0;
    double favoredWeightSum = 0.0;

    for (final outfit in rated) {
      final pieces = outfit.clothingItemUids
          .map((uid) => byUid[uid])
          .whereType<ClothingItem>()
          .toList();
      if (pieces.length < 2) continue;

      final baseSignal = (outfit.rating - 1) / 4.0;
      final bonus =
          (outfit.isFavorite ? 0.05 : 0.0) + (outfit.timesWorn >= 2 ? 0.03 : 0.0);
      final signal = (baseSignal + bonus).clamp(0.0, 1.0);

      for (int i = 0; i < pieces.length; i++) {
        for (int j = i + 1; j < pieces.length; j++) {
          final pKey = pairKey(pieces[i].uid, pieces[j].uid);
          final prevP =
              itemPairStats[pKey] ?? (weightedSum: 0.0, totalWeight: 0.0);
          itemPairStats[pKey] = (
            weightedSum: prevP.weightedSum + signal,
            totalWeight: prevP.totalWeight + 1.0,
          );

          final hexA = pieces[i].colorHexValues.isNotEmpty
              ? pieces[i].colorHexValues.first
              : '808080';
          final hexB = pieces[j].colorHexValues.isNotEmpty
              ? pieces[j].colorHexValues.first
              : '808080';
          final bKey = pairKey(
            ColorHarmonyService.colorBucket(hexA),
            ColorHarmonyService.colorBucket(hexB),
          );
          final prevB =
              bucketPairStats[bKey] ?? (weightedSum: 0.0, totalWeight: 0.0);
          bucketPairStats[bKey] = (
            weightedSum: prevB.weightedSum + signal,
            totalWeight: prevB.totalWeight + 1.0,
          );
        }
      }

      if (outfit.rating >= 4) {
        final w = outfit.rating == 5 ? 1.5 : 1.0;
        favoredNeutralSum += computeNeutralRatio(pieces) * w;
        favoredContrastSum += computeLightnessContrast(pieces) * w;
        favoredWeightSum += w;
      }
    }

    final preferredNeutral = favoredWeightSum > 0
        ? favoredNeutralSum / favoredWeightSum
        : 0.60;
    final preferredContrast = favoredWeightSum > 0
        ? favoredContrastSum / favoredWeightSum
        : 0.35;

    final blendAlpha = (rated.length / 30.0).clamp(0.0, 0.35);

    return UserTasteProfile(
      ratedCount: rated.length,
      blendAlpha: blendAlpha,
      itemPairStats: itemPairStats,
      bucketPairStats: bucketPairStats,
      preferredNeutralRatio: preferredNeutral,
      preferredLightnessContrast: preferredContrast,
    );
  }
}
