/// Renk uyumu servisi — HSL renk çarkı teorisine dayalı.
///
/// Doğrudan hex değerleriyle çalışır. İsim çözümlemesi yapmaz.
class ColorHarmonyService {
  // ─── HSL Dönüşüm ───

  /// Hex string (#RRGGBB veya RRGGBB) → HSL
  static HSLColor hexToHSL(String hex) {
    hex = hex.replaceAll('#', '');
    if (hex.length == 6) hex = 'FF$hex';
    final value = int.parse(hex, radix: 16);
    final r = ((value >> 16) & 0xFF) / 255.0;
    final g = ((value >> 8) & 0xFF) / 255.0;
    final b = (value & 0xFF) / 255.0;

    final maxC = [r, g, b].reduce((a, c) => a > c ? a : c);
    final minC = [r, g, b].reduce((a, c) => a < c ? a : c);
    final delta = maxC - minC;

    // Lightness
    final l = (maxC + minC) / 2;

    // Saturation
    double s = 0;
    if (delta != 0) {
      s = delta / (1 - (2 * l - 1).abs());
    }

    // Hue
    double h = 0;
    if (delta != 0) {
      if (maxC == r) {
        h = 60 * (((g - b) / delta) % 6);
      } else if (maxC == g) {
        h = 60 * (((b - r) / delta) + 2);
      } else {
        h = 60 * (((r - g) / delta) + 4);
      }
    }
    if (h < 0) h += 360;

    return HSLColor(h: h, s: s * 100, l: l * 100);
  }

  // ─── Nötr ve Toprak Tonu Tespiti ───

  /// Bir renk nötr mü? (§3.2)
  static bool isNeutral(HSLColor hsl) {
    // Düşük doygunluk → gri tonları
    if (hsl.s < 12) return true;
    // Çok koyu → siyaha yakın
    if (hsl.l < 12) return true;
    // Çok açık → beyaza yakın
    if (hsl.l > 92) return true;
    // Bej/haki/ten
    if (hsl.h >= 30 &&
        hsl.h <= 50 &&
        hsl.s < 30 &&
        hsl.l >= 40 &&
        hsl.l <= 85) {
      return true;
    }
    // Lacivert
    if (hsl.h >= 215 &&
        hsl.h <= 245 &&
        hsl.s >= 15 &&
        hsl.s <= 50 &&
        hsl.l >= 10 &&
        hsl.l <= 30) {
      return true;
    }
    // Denim mavisi
    if (hsl.h >= 200 &&
        hsl.h <= 230 &&
        hsl.s >= 30 &&
        hsl.s <= 60 &&
        hsl.l >= 40 &&
        hsl.l <= 60) {
      return true;
    }
    return false;
  }

  /// Bir renk toprak tonu mu? (§3.3)
  static bool isEarthTone(HSLColor hsl) {
    return hsl.h >= 0 &&
        hsl.h <= 50 &&
        hsl.s >= 15 &&
        hsl.s <= 60 &&
        hsl.l >= 20 &&
        hsl.l <= 55;
  }

  // ─── Hue Farkı ───

  /// Dairesel hue farkı (0-180°) (§3.4)
  static double hueDifference(double h1, double h2) {
    final diff = (h1 - h2).abs();
    return diff > 180 ? 360 - diff : diff;
  }

  // ─── Uyum Sınıflandırma ───

  /// Harmony base score (§3.5)
  static double harmonyBaseScore(double deltaHue) {
    if (deltaHue <= 15) return 1.0; // Monochromatic
    if (deltaHue <= 45) return 0.9; // Analogous
    if (deltaHue >= 105 && deltaHue <= 135) return 0.6; // Triadic
    if (deltaHue >= 136 && deltaHue <= 165) return 0.7; // Split-complementary
    if (deltaHue >= 166) return 0.8; // Complementary
    // 46-104°: Clash zone
    return 0.0;
  }

  /// Doygunluk benzerlik bonusu (§3.6)
  static double saturationBonus(double s1, double s2) {
    final satDiff = (s1 - s2).abs() / 100;
    return 0.2 * (1 - satDiff);
  }

  /// Açıklık kontrast bonusu (§3.7)
  static double lightnessBonus(double l1, double l2) {
    final lightDiff = (l1 - l2).abs() / 100;
    return (0.2 * lightDiff).clamp(0.0, 0.2);
  }

  // ─── Çift Puanlama ───

  /// İki hex renk arasındaki uyum puanı (§3.8)
  /// Hex formatı: 6 karakter RGB (ör. "E53935")
  static double pairScore(String hexA, String hexB) {
    HSLColor hslA, hslB;
    try {
      hslA = hexToHSL(hexA);
      hslB = hexToHSL(hexB);
    } catch (_) {
      // Geçersiz hex → orta puan
      return 0.6;
    }

    // Nötr çift → sabit 0.85
    if (isNeutral(hslA) || isNeutral(hslB)) return 0.85;

    // Toprak tonu çifti → sabit 0.80
    if (isEarthTone(hslA) && isEarthTone(hslB)) return 0.80;

    // Uyum hesapla
    final deltaHue = hueDifference(hslA.h, hslB.h);
    final base = harmonyBaseScore(deltaHue);
    final satBonus = saturationBonus(hslA.s, hslB.s);
    final lightBonus = lightnessBonus(hslA.l, hslB.l);

    return base + satBonus + lightBonus;
  }

  // ─── Kombin Puanlama ───

  /// Birden fazla parçanın renk uyumu puanı (§3.9)
  ///
  /// [itemColors]: Her parçanın renk listesi (ilk renk = dominant)
  /// Döndürür: 0.0 - 1.4 arası ham puan
  static double combinationScore(List<List<String>> itemColors) {
    if (itemColors.length < 2) return 1.0;

    double weightedSum = 0;
    double totalWeight = 0;
    double minScore = double.infinity;

    for (int i = 0; i < itemColors.length; i++) {
      for (int j = i + 1; j < itemColors.length; j++) {
        final colorsA = itemColors[i];
        final colorsB = itemColors[j];

        for (int ci = 0; ci < colorsA.length; ci++) {
          for (int cj = 0; cj < colorsB.length; cj++) {
            final score = pairScore(colorsA[ci], colorsB[cj]);

            // Dominance weighting: ilk renk = 2.0, diğerleri = 1.0
            final weightA = ci == 0 ? 2.0 : 1.0;
            final weightB = cj == 0 ? 2.0 : 1.0;
            final pairWeight = weightA * weightB;

            weightedSum += score * pairWeight;
            totalWeight += pairWeight;

            if (score < minScore) minScore = score;
          }
        }
      }
    }

    if (totalWeight == 0) return 0.7;

    final weightedAvg = weightedSum / totalWeight;

    // Clash penalty: en kötü çift 0.4'ün altındaysa ceza
    final clashPenalty = minScore < 0.4 ? (0.4 - minScore) * 0.5 : 0.0;

    return weightedAvg - clashPenalty;
  }

  /// Normalize edilmiş puan (0-100) (§3.10)
  static int displayScore(double rawScore) {
    return (rawScore / 1.4 * 100).clamp(0, 100).round();
  }

  /// Uyum açıklaması (Türkçe)
  static String describeHarmony(int displayScore) {
    if (displayScore >= 80) return 'Mükemmel uyum';
    if (displayScore >= 65) return 'İyi uyum';
    if (displayScore >= 50) return 'Kabul edilebilir';
    if (displayScore >= 30) return 'Zayıf uyum';
    return 'Uyumsuz';
  }
}

/// HSL renk değeri
class HSLColor {
  final double h; // 0-360
  final double s; // 0-100
  final double l; // 0-100

  const HSLColor({required this.h, required this.s, required this.l});
}
