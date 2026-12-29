import '../l10n/l10n_helper.dart';
import '../models/clothing_item.dart';
import 'color_harmony_service.dart';
import 'preference_learning_service.dart';

class OutfitScoreBreakdown {
  final double colorHarmony;
  final double proportion;
  final double pattern;
  final double formality;
  final double silhouette;
  final double fabric;
  final double elongation;
  final double seasonAffinity;
  final double? tasteScore;
  final double tasteAlpha;
  final double composite;
  final int displayScore;
  final List<String> highlights;

  const OutfitScoreBreakdown({
    required this.colorHarmony,
    required this.proportion,
    required this.pattern,
    required this.formality,
    required this.silhouette,
    required this.fabric,
    required this.elongation,
    required this.seasonAffinity,
    required this.tasteScore,
    required this.tasteAlpha,
    required this.composite,
    required this.displayScore,
    required this.highlights,
  });
}

/// Renk uyumu, oran, desen, resmiyet, silüet, kumaş/doku, dikey uzama ve beğeni
/// öğrenimini birleştiren çok kriterli kombin puanlama servisi.
class OutfitScoringService {
  static const Map<String, double> _categoryAreaWeight = {
    'Elbise': 0.65,
    'Dış Giyim': 0.45,
    'Alt Giyim': 0.35,
    'Üst Giyim': 0.30,
    'Spor Giyim': 0.35,
    'Eşarp': 0.12,
    'Ayakkabı': 0.10,
    'Çanta': 0.08,
    'Aksesuar': 0.03,
    'Diğer': 0.15,
  };

  static double areaWeightFor(ClothingItem item) {
    return _categoryAreaWeight[item.category] ?? 0.20;
  }

  /// Detaylı kırılım ile kapsamlı puan hesapla.
  static OutfitScoreBreakdown evaluate({
    required List<ClothingItem> pieces,
    String? season,
    String? occasion,
    UserTasteProfile? tasteProfile,
  }) {
    final weights = pieces.map(areaWeightFor).toList();
    final itemColorHexes = pieces.map((p) => p.colorHexValues).toList();
    final itemColorFractions = pieces.map((p) => p.colorFractions).toList();
    final rawColorScore = ColorHarmonyService.combinationScore(
      itemColorHexes,
      itemWeights: weights,
      itemColorFractions: itemColorFractions,
    );

    // Tesettür modunda eşarp ↔ üst/elbise/dış giyim çerçeveleme uyumu bonusu
    double colorHarmony = (rawColorScore / 1.4).clamp(0.0, 1.0);
    final scarf = _firstInCategory(pieces, 'Eşarp');
    final framingPiece =
        _firstInCategory(pieces, 'Üst Giyim') ??
        _firstInCategory(pieces, 'Elbise') ??
        _firstInCategory(pieces, 'Dış Giyim');
    if (scarf != null &&
        framingPiece != null &&
        scarf.colorHexValues.isNotEmpty &&
        framingPiece.colorHexValues.isNotEmpty) {
      final framePair = ColorHarmonyService.pairScore(
        scarf.colorHexValues.first,
        framingPiece.colorHexValues.first,
      );
      final normalizedFrame = (framePair / 1.1).clamp(0.0, 1.0);
      colorHarmony = (0.80 * colorHarmony + 0.20 * normalizedFrame).clamp(
        0.0,
        1.0,
      );
    }

    final proportion = proportionScore(pieces);
    final pattern = patternScore(pieces);
    final formality = formalityScore(pieces, occasion: occasion);
    final silhouette = silhouetteScore(pieces, occasion: occasion);
    final fabric = fabricScore(pieces, season: season);
    final elongation = elongationScore(pieces);
    final seasonAffinity = seasonColorScore(pieces, season);

    final fashionScore =
        colorHarmony * 0.30 +
        proportion * 0.13 +
        pattern * 0.11 +
        formality * 0.13 +
        silhouette * 0.10 +
        fabric * 0.08 +
        elongation * 0.07 +
        seasonAffinity * 0.08;

    double? tasteScore;
    final alpha = tasteProfile?.blendAlpha ?? 0.0;
    double composite = fashionScore;

    if (tasteProfile != null && alpha > 0) {
      tasteScore = tasteProfile.scoreOutfit(pieces);
      composite = (1.0 - alpha) * fashionScore + alpha * tasteScore;
    }

    final highlights = <String>[];
    if (colorHarmony >= 0.85) {
      highlights.add(
        AppLocale.pick('Renk harmonisi çok güçlü', 'Very strong color harmony'),
      );
    }
    if (proportion >= 0.90) {
      highlights.add(
        AppLocale.pick(
          '60-30-10 renk dengesi ideal',
          'Ideal 60-30-10 color balance',
        ),
      );
    }
    if (elongation >= 0.90) {
      highlights.add(
        AppLocale.pick(
          'Dikey silüet uzatan ton geçişi',
          'Elongating tonal flow',
        ),
      );
    }
    if (silhouette >= 0.95) {
      highlights.add(
        AppLocale.pick(
          'Dengeli kesim / hacim uyumu',
          'Balanced cut and proportion',
        ),
      );
    }
    if (fabric >= 0.92 && pieces.any((p) => p.fabric != null)) {
      highlights.add(
        AppLocale.pick(
          'Zengin doku ve kumaş uyumu',
          'Rich texture and fabric pairing',
        ),
      );
    }
    if (formality >= 0.90) {
      highlights.add(
        AppLocale.pick(
          'Ortam ve resmiyet tutarlı',
          'Consistent formality for the occasion',
        ),
      );
    }
    if (pattern >= 0.85 &&
        pieces.any((p) => p.patterns.any((pt) => pt != 'Düz'))) {
      highlights.add(
        AppLocale.pick('Temiz desen dengesi', 'Clean pattern balance'),
      );
    }
    if (tasteScore != null && tasteScore >= 0.72) {
      highlights.add(
        AppLocale.pick(
          'Beğendiğiniz tarza yakın',
          'Matches your saved taste',
        ),
      );
    }

    return OutfitScoreBreakdown(
      colorHarmony: colorHarmony,
      proportion: proportion,
      pattern: pattern,
      formality: formality,
      silhouette: silhouette,
      fabric: fabric,
      elongation: elongation,
      seasonAffinity: seasonAffinity,
      tasteScore: tasteScore,
      tasteAlpha: alpha,
      composite: composite.clamp(0.0, 1.0),
      displayScore: displayFromComposite(composite),
      highlights: highlights,
    );
  }

  /// Geriye uyumlu composite skor hesaplayıcı
  static double compositeScore({
    required List<ClothingItem> pieces,
    required double colorRawScore,
    String? season,
    String? occasion,
    UserTasteProfile? tasteProfile,
  }) {
    final breakdown = evaluate(
      pieces: pieces,
      season: season,
      occasion: occasion,
      tasteProfile: tasteProfile,
    );
    return breakdown.composite;
  }

  /// Convert composite (0.0–1.0) to display (0–100)
  static int displayFromComposite(double composite) {
    return (composite * 100).clamp(0, 100).round();
  }

  // ─── #17 Tek Parça Değişim Motoru ───

  /// Verilen kombindeki `pieceToReplace` yerine gardıroptan en uyumlu alternatifleri döner.
  static List<({ClothingItem item, OutfitScoreBreakdown breakdown})>
  findBestSwaps({
    required List<ClothingItem> currentPieces,
    required ClothingItem pieceToReplace,
    required List<ClothingItem> ownedItems,
    String? season,
    String? occasion,
    UserTasteProfile? tasteProfile,
    int limit = 5,
  }) {
    final currentUids = currentPieces.map((p) => p.uid).toSet();
    final candidates = ownedItems.where(
      (i) =>
          !i.isArchived &&
          !i.isWishlist &&
          i.category == pieceToReplace.category &&
          !currentUids.contains(i.uid),
    );

    final results = <({ClothingItem item, OutfitScoreBreakdown breakdown})>[];
    for (final cand in candidates) {
      final swapped = currentPieces
          .map((p) => p.uid == pieceToReplace.uid ? cand : p)
          .toList();
      if (hasHardConflict(swapped)) continue;
      final breakdown = evaluate(
        pieces: swapped,
        season: season,
        occasion: occasion,
        tasteProfile: tasteProfile,
      );
      results.add((item: cand, breakdown: breakdown));
    }

    results.sort(
      (a, b) => b.breakdown.composite.compareTo(a.breakdown.composite),
    );
    return results.take(limit).toList();
  }

  // ─── #9 Kumaş & Doku Uyumu ───

  static const _lightSummerFabrics = {'Keten', 'Şifon'};
  static const _heavyWinterFabrics = {'Yün / Triko', 'Kadife'};
  static const _complementaryTexturePairs = <Set<String>>{
    {'Yün / Triko', 'Saten / İpek'},
    {'Yün / Triko', 'Deri'},
    {'Yün / Triko', 'Denim'},
    {'Pamuk', 'Denim'},
    {'Pamuk', 'Deri'},
    {'Saten / İpek', 'Denim'},
    {'Saten / İpek', 'Deri'},
    {'Keten', 'Pamuk'},
  };

  /// Kumaş mevsim tutarlılığı ve doku kontrastı puanı (0.0–1.0)
  static double fabricScore(List<ClothingItem> pieces, {String? season}) {
    final fabrics = pieces
        .map((p) => p.fabric)
        .whereType<String>()
        .where((f) => f.isNotEmpty)
        .toList();

    if (fabrics.isEmpty) return 0.85;

    double score = 0.85;
    final hasLight = fabrics.any(_lightSummerFabrics.contains);
    final hasHeavy = fabrics.any(_heavyWinterFabrics.contains);

    // Keten/Şifon + Yün/Kadife aynı kombinde mevsime aykırı çarpışma
    if (hasLight && hasHeavy) {
      score -= 0.35;
    }

    if (season != null) {
      if (season.contains('Kış') && hasLight) {
        score -= 0.25;
      }
      if (season.contains('Yaz') && hasHeavy) {
        score -= 0.30;
      }
      if (season.contains('Kış') && hasHeavy) {
        score += 0.08;
      }
      if (season.contains('Yaz') && hasLight) {
        score += 0.08;
      }
    }

    // Zengin doku kontrastı bonusu (farklı ama uyumlu kumaş çiftleri)
    bool hasTexturePair = false;
    for (int i = 0; i < fabrics.length; i++) {
      for (int j = i + 1; j < fabrics.length; j++) {
        if (fabrics[i] == fabrics[j]) continue;
        final pair = {fabrics[i], fabrics[j]};
        if (_complementaryTexturePairs.any(
          (p) => p.length == pair.length && p.containsAll(pair),
        )) {
          hasTexturePair = true;
          break;
        }
      }
      if (hasTexturePair) break;
    }
    if (hasTexturePair) {
      score += 0.12;
    }

    return score.clamp(0.15, 1.0);
  }

  // ─── Desen Karıştırma (Smart Pattern Mixing) ───

  static const _boldPatterns = {
    'Çiçekli',
    'Ekose',
    'Kareli',
    'Geometrik',
    'Hayvan Deseni',
    'Soyut',
    'Kamuflaj',
    'Batik',
    'Paisley',
  };

  static const _subtlePatterns = {'Çizgili', 'Puantiyeli'};

  static bool _hasBoldPattern(ClothingItem item) =>
      item.patterns.any(_boldPatterns.contains);

  static bool _hasSubtlePattern(ClothingItem item) =>
      item.patterns.any(_subtlePatterns.contains);

  static bool _sharesColorBucket(ClothingItem a, ClothingItem b) {
    if (a.colorHexValues.isEmpty || b.colorHexValues.isEmpty) return false;
    final bucketsA =
        a.colorHexValues.map(ColorHarmonyService.colorBucket).toSet();
    final bucketsB =
        b.colorHexValues.map(ColorHarmonyService.colorBucket).toSet();
    return bucketsA.intersection(bucketsB).isNotEmpty;
  }

  static double patternScore(List<ClothingItem> pieces) {
    final boldItems = pieces.where(_hasBoldPattern).toList();
    final subtleItems = pieces
        .where((p) => !_hasBoldPattern(p) && _hasSubtlePattern(p))
        .toList();

    final scarf = _firstInCategory(pieces, 'Eşarp');
    final topOrDress =
        _firstInCategory(pieces, 'Üst Giyim') ??
        _firstInCategory(pieces, 'Elbise');
    if (scarf != null &&
        topOrDress != null &&
        _hasBoldPattern(scarf) &&
        _hasBoldPattern(topOrDress)) {
      return 0.20;
    }

    if (boldItems.isEmpty && subtleItems.length <= 1) return 1.0;
    if (boldItems.length == 1 && subtleItems.isEmpty) return 1.0;
    if (boldItems.length == 1 && subtleItems.length == 1) {
      return _sharesColorBucket(boldItems.first, subtleItems.first) ? 0.88 : 0.60;
    }
    if (boldItems.isEmpty && subtleItems.length == 2) {
      return _sharesColorBucket(subtleItems[0], subtleItems[1]) ? 0.85 : 0.65;
    }
    if (boldItems.length == 2) {
      return _sharesColorBucket(boldItems[0], boldItems[1]) ? 0.50 : 0.25;
    }
    return 0.15;
  }

  // ─── Resmiyet Taksonomisi & Sert Engeller ───

  static const _formalityMap = <String, int>{
    'Tayt': 1, 'Spor Tayt': 1, 'Spor Sütyeni': 1, 'Spor Tişört': 1,
    'Eşofman Altı': 1, 'Jogger': 1, 'Spor': 1, 'Terlik': 1,
    'Tişört': 2, 'Şort': 2, 'Sandalet': 2, 'Espadril': 2, 'Converse': 2,
    'Sweatshirt': 2, 'Crop Top': 2, 'Atlet': 2, 'Jean': 2, 'Spor Ayakkabı': 2,
    'Sneaker': 2, 'Sırt Çantası': 2, 'Yağmurluk': 2, 'Mini Elbise': 2,
    'Şapka': 2, 'Bere': 2, 'Boyunluk': 2, 'Gözlük': 2, 'Halhal': 2,
    'Gömlek': 3, 'Bluz': 3, 'Chino': 3, 'Pantolon': 3, 'Etek': 3,
    'Loafer': 3, 'Oxford': 3, 'Midi Elbise': 3, 'Midi': 3, 'Maxi Elbise': 3,
    'Tulum': 3, 'Kazak': 3, 'Hırka': 3, 'Bot': 3, 'Chelsea': 3,
    'Mokasen': 3, 'Düz Ayakkabı': 3, 'Babet': 3, 'Ceket': 3, 'Mont': 3,
    'Yelek': 3, 'Omuz Çantası': 3, 'Pamuk Eşarp': 3, 'Şal': 3,
    'Saat': 3, 'Kemer': 3, 'Kolye': 3, 'Küpe': 3, 'Bileklik': 3, 'Yüzük': 3,
    'Atkı': 3, 'Fular': 3, 'Eldiven': 3, 'Saç Aksesuarı': 3,
    'Blazer': 4, 'Kumaş Pantolon': 4, 'Topuklu': 4, 'Kalem': 4,
    'Trençkot': 4, 'Kaban': 4, 'Palto': 4, 'Stiletto': 4, 'Platform': 4,
    'El Çantası': 4, 'İpek Eşarp': 4, 'Şifon': 4,
    'Broş': 4, 'Kravat': 4, 'Papyon': 4,
    'Gece': 5, 'Saten': 5, 'Dantelli': 5, 'Resmi': 5, 'Gala': 5,
    'Clutch': 5,
  };

  static const _occasionTargetFormality = <String, double>{
    'Ev': 1.0,
    'Spor': 1.2,
    'Tatil': 2.0,
    'Günlük': 2.4,
    'Randevu': 3.3,
    'İş': 3.6,
    'Parti': 4.0,
    'Resmi': 4.6,
  };

  static int itemFormality(ClothingItem item) {
    final text = '${item.subCategory ?? ''} ${item.name}';
    for (final entry in _formalityMap.entries) {
      if (text.contains(entry.key)) {
        return entry.value;
      }
    }
    if (item.category == 'Spor Giyim') return 1;
    if (item.category == 'Elbise') return 3;
    return 3;
  }

  static bool hasHardConflict(List<ClothingItem> pieces) {
    if (pieces.length < 2) return false;
    final levels = pieces.map(itemFormality).toList();
    final minF = levels.reduce((a, b) => a < b ? a : b);
    final maxF = levels.reduce((a, b) => a > b ? a : b);
    if (maxF - minF >= 4) return true;

    final texts =
        pieces.map((p) => '${p.subCategory ?? ''} ${p.name}'.toLowerCase()).toList();
    final hasSlipperOrTrack = texts.any(
      (t) =>
          t.contains('terlik') ||
          t.contains('eşofman') ||
          t.contains('spor tayt'),
    );
    final hasFormalOrHeels = texts.any(
      (t) =>
          t.contains('blazer') ||
          t.contains('topuklu') ||
          t.contains('stiletto') ||
          t.contains('gece') ||
          t.contains('gala'),
    );
    if (hasSlipperOrTrack && hasFormalOrHeels) return true;

    final scarf = _firstInCategory(pieces, 'Eşarp');
    final topOrDress =
        _firstInCategory(pieces, 'Üst Giyim') ??
        _firstInCategory(pieces, 'Elbise');
    if (scarf != null &&
        topOrDress != null &&
        _hasBoldPattern(scarf) &&
        _hasBoldPattern(topOrDress)) {
      return true;
    }

    return false;
  }

  static double formalityScore(List<ClothingItem> pieces, {String? occasion}) {
    if (pieces.isEmpty) return 1.0;
    final levels = pieces.map(itemFormality).toList();
    final maxL = levels.reduce((a, b) => a > b ? a : b);
    final minL = levels.reduce((a, b) => a < b ? a : b);
    final spread = maxL - minL;

    double spreadScore;
    if (spread <= 1) {
      spreadScore = 1.0;
    } else if (spread == 2) {
      spreadScore = 0.70;
    } else if (spread == 3) {
      spreadScore = 0.35;
    } else {
      spreadScore = 0.10;
    }

    if (occasion == null || !_occasionTargetFormality.containsKey(occasion)) {
      return spreadScore;
    }

    final target = _occasionTargetFormality[occasion]!;
    final avg = levels.reduce((a, b) => a + b) / levels.length;
    final dist = (avg - target).abs();
    final occasionMatch = (1.0 - dist / 2.5).clamp(0.2, 1.0);

    return (0.55 * spreadScore + 0.45 * occasionMatch).clamp(0.0, 1.0);
  }

  // ─── Silüet / Hacim Dengesi (Fit) ───

  static double silhouetteScore(List<ClothingItem> pieces, {String? occasion}) {
    final top = _firstInCategory(pieces, 'Üst Giyim');
    final bottom = _firstInCategory(pieces, 'Alt Giyim');
    final dress = _firstInCategory(pieces, 'Elbise');
    final outer = _firstInCategory(pieces, 'Dış Giyim');

    String? fitA;
    String? fitB;

    if (top != null && bottom != null) {
      fitA = top.fit;
      fitB = bottom.fit;
    } else if (dress != null && outer != null) {
      fitA = dress.fit;
      fitB = outer.fit;
    }

    if (fitA == null || fitB == null) return 0.85;

    final isTightA = fitA == 'Dar';
    final isTightB = fitB == 'Dar';
    final isLooseA = fitA == 'Bol / Oversize';
    final isLooseB = fitB == 'Bol / Oversize';

    if ((isTightA && isLooseB) || (isLooseA && isTightB)) {
      return 1.0;
    }
    if (fitA == 'Normal' || fitB == 'Normal') {
      return 0.90;
    }
    if (isTightA && isTightB) {
      return 0.78;
    }
    if (occasion == 'Günlük' || occasion == 'Spor') return 0.75;
    return 0.58;
  }

  // ─── Dikey Uzama (Vertical Elongation — Sandviç Kuralı YOK) ───

  static double elongationScore(List<ClothingItem> pieces) {
    final bottom = _firstInCategory(pieces, 'Alt Giyim');
    final shoe = _firstInCategory(pieces, 'Ayakkabı');
    final top = _firstInCategory(pieces, 'Üst Giyim');
    final dress = _firstInCategory(pieces, 'Elbise');

    double best = 0.75;

    if (bottom != null &&
        shoe != null &&
        bottom.colorHexValues.isNotEmpty &&
        shoe.colorHexValues.isNotEmpty) {
      try {
        final lB = ColorHarmonyService.hexToOKLCH(bottom.colorHexValues.first).l;
        final lS = ColorHarmonyService.hexToOKLCH(shoe.colorHexValues.first).l;
        final diff = (lB - lS).abs();
        if (diff <= 0.18) {
          best = 1.0;
        } else if (diff <= 0.35) {
          best = 0.82;
        } else {
          best = 0.65;
        }
      } catch (_) {}
    }

    if (top != null &&
        bottom != null &&
        top.colorHexValues.isNotEmpty &&
        bottom.colorHexValues.isNotEmpty) {
      try {
        final lT = ColorHarmonyService.hexToOKLCH(top.colorHexValues.first).l;
        final lB = ColorHarmonyService.hexToOKLCH(bottom.colorHexValues.first).l;
        if ((lT - lB).abs() <= 0.20) {
          best = best < 0.95 ? 0.95 : best;
        }
      } catch (_) {}
    }

    if (dress != null &&
        shoe != null &&
        dress.colorHexValues.isNotEmpty &&
        shoe.colorHexValues.isNotEmpty) {
      try {
        final lD = ColorHarmonyService.hexToOKLCH(dress.colorHexValues.first).l;
        final lS = ColorHarmonyService.hexToOKLCH(shoe.colorHexValues.first).l;
        if ((lD - lS).abs() <= 0.22) {
          best = 0.95;
        }
      } catch (_) {}
    }

    return best;
  }

  // ─── Alan Ağırlıklı 60-30-10 Renk Oranı ───

  static double proportionScore(List<ClothingItem> pieces) {
    if (pieces.isEmpty) return 0.7;

    double neutralArea = 0.0;
    double chromaticArea = 0.0;
    final bucketAreas = <String, double>{};

    for (final p in pieces) {
      final area = areaWeightFor(p);
      if (p.colorHexValues.isEmpty) {
        neutralArea += area;
        continue;
      }
      final fracs = p.colorFractions;
      for (int i = 0; i < p.colorHexValues.length; i++) {
        final hex = p.colorHexValues[i];
        final w = area * fracs[i];
        try {
          final ok = ColorHarmonyService.hexToOKLCH(hex);
          if (ColorHarmonyService.isNeutralOKLCH(ok)) {
            neutralArea += w;
          } else {
            chromaticArea += w;
            final bucket = ColorHarmonyService.colorBucket(hex);
            bucketAreas[bucket] = (bucketAreas[bucket] ?? 0.0) + w;
          }
        } catch (_) {
          neutralArea += w;
        }
      }
    }

    final totalArea = neutralArea + chromaticArea;
    if (totalArea <= 0) return 0.7;
    final neutralRatio = neutralArea / totalArea;
    final distinctChromaticBuckets = bucketAreas.entries
        .where((e) => (e.value / totalArea) >= 0.06)
        .map((e) => e.key)
        .toSet();

    if (neutralRatio >= 0.50 &&
        neutralRatio <= 0.85 &&
        distinctChromaticBuckets.length <= 2) {
      return 1.0;
    }
    if (neutralRatio >= 0.40 && distinctChromaticBuckets.length <= 2) {
      return 0.88;
    }
    if (distinctChromaticBuckets.isEmpty) {
      return 0.80;
    }
    if (distinctChromaticBuckets.length >= 3) {
      return 0.45;
    }
    return 0.68;
  }

  // ─── Mevsim-Renk İlişkisi ───

  static double seasonColorScore(List<ClothingItem> pieces, String? season) {
    if (season == null || season == 'Tüm Mevsimler') return 0.78;

    double warmWeight = 0.0;
    double coolWeight = 0.0;
    double totalChromaticWeight = 0.0;
    double weightedLSum = 0.0;
    double totalWeight = 0.0;

    for (final p in pieces) {
      if (p.colorHexValues.isEmpty) continue;
      final fracs = p.colorFractions;
      for (int i = 0; i < p.colorHexValues.length; i++) {
        final w = fracs[i];
        try {
          final ok = ColorHarmonyService.hexToOKLCH(p.colorHexValues[i]);
          weightedLSum += ok.l * w;
          totalWeight += w;
          if (ColorHarmonyService.isNeutralOKLCH(ok)) continue;
          totalChromaticWeight += w;
          final sign = ColorHarmonyService.undertoneSign(ok);
          if (sign > 0) warmWeight += w;
          if (sign < 0) coolWeight += w;
        } catch (_) {}
      }
    }

    if (totalChromaticWeight <= 0) {
      final meanL = totalWeight > 0 ? weightedLSum / totalWeight : 0.5;
      if (season.contains('Yaz') && meanL >= 0.55) return 0.90;
      if (season.contains('Kış') && meanL <= 0.55) return 0.90;
      return 0.78;
    }

    final warmRatio = warmWeight / totalChromaticWeight;
    final coolRatio = coolWeight / totalChromaticWeight;

    if (season.contains('Sonbahar') || season.contains('Kış')) {
      if (warmRatio >= 0.5) return 1.0;
      if (warmRatio >= 0.3) return 0.75;
      if (coolRatio >= 0.5) return 0.50;
      return 0.70;
    }

    if (season.contains('İlkbahar') || season.contains('Yaz')) {
      if (coolRatio >= 0.5) return 1.0;
      if (coolRatio >= 0.3) return 0.75;
      if (warmRatio >= 0.5) return 0.50;
      return 0.70;
    }

    return 0.78;
  }

  static ClothingItem? _firstInCategory(
    List<ClothingItem> pieces,
    String category,
  ) {
    for (final p in pieces) {
      if (p.category == category) return p;
    }
    return null;
  }
}
