import '../l10n/l10n_helper.dart';
import '../models/clothing_item.dart';
import '../models/outfit.dart';
import 'outfit_suggestion_service.dart';
import 'weather_service.dart';

class DailyLookPick {
  final String badge;
  final ScoredOutfit outfit;

  const DailyLookPick({required this.badge, required this.outfit});
}

/// Zero-API-cost daily 3-outfit weather-aware look generator with simple memory cache.
class DailyLooksService {
  static List<String> get _badges => [
    AppLocale.pick('01 · GÜNÜN FAVORİSİ', '01 · TODAY’S FAVORITE'),
    AppLocale.pick('02 · RAHAT & ŞIK', '02 · EASY & POLISHED'),
    AppLocale.pick('03 · ALTERNATİF', '03 · ALTERNATIVE'),
  ];

  static String? _cachedKey;
  static List<DailyLookPick> _cachedPicks = const [];

  static void clearCache() {
    _cachedKey = null;
    _cachedPicks = const [];
  }

  static List<DailyLookPick> forToday({
    required List<ClothingItem> ownedItems,
    required List<Outfit> ratedOutfits,
    Set<String> recentlyWornUids = const {},
    WeatherSnapshot? weather,
    bool hijabiMode = false,
    bool forceRefresh = false,
  }) {
    final now = DateTime.now();
    final dateKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final tempBucket = weather == null ? 'none' : (weather.tempC / 3).round().toString();
    final cacheKey =
        '$dateKey|${AppLocale.languageCode}|$tempBucket|${ownedItems.length}|$hijabiMode|${recentlyWornUids.length}|${ratedOutfits.length}';

    if (!forceRefresh && _cachedKey == cacheKey && _cachedPicks.isNotEmpty) {
      return _cachedPicks;
    }

    final candidates = OutfitSuggestionService.suggestOutfits(
      allItems: ownedItems,
      targetSeason: weather?.recommendedSeason,
      includeOuterwear: weather?.needsOuterwear ?? false,
      rainSafe: weather?.isRainy ?? false,
      hijabiMode: hijabiMode,
      ratedOutfits: ratedOutfits,
      count: 14,
    );

    // Fallback without strict season filter if wardrobe is small
    final pool = candidates.isNotEmpty
        ? candidates
        : OutfitSuggestionService.suggestOutfits(
            allItems: ownedItems,
            includeOuterwear: weather?.needsOuterwear ?? false,
            hijabiMode: hijabiMode,
            ratedOutfits: ratedOutfits,
            count: 14,
          );

    if (pool.isEmpty) return const [];

    final picks = <ScoredOutfit>[];
    final usedCoreUids = <String>{};
    final remaining = List<ScoredOutfit>.from(pool);

    while (picks.length < 3 && remaining.isNotEmpty) {
      ScoredOutfit? best;
      double bestScore = -9999;

      for (final cand in remaining) {
        var score = cand.displayScore.toDouble();
        for (final p in cand.pieces) {
          final isCore =
              p.category == 'Üst Giyim' ||
              p.category == 'Alt Giyim' ||
              p.category == 'Elbise';
          if (isCore && usedCoreUids.contains(p.uid)) {
            score -= 18;
          }
          if (isCore && recentlyWornUids.contains(p.uid)) {
            score -= 8;
          }
        }
        if (score > bestScore) {
          bestScore = score;
          best = cand;
        }
      }

      if (best == null) break;
      remaining.remove(best);
      picks.add(best);
      for (final p in best.pieces) {
        if (p.category == 'Üst Giyim' ||
            p.category == 'Alt Giyim' ||
            p.category == 'Elbise') {
          usedCoreUids.add(p.uid);
        }
      }
    }

    final result = [
      for (var i = 0; i < picks.length; i++)
        DailyLookPick(badge: _badges[i], outfit: picks[i]),
    ];

    _cachedKey = cacheKey;
    _cachedPicks = result;
    return result;
  }
}
