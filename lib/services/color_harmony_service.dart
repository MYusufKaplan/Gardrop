import 'dart:math' as math;

import '../l10n/l10n_helper.dart';

/// Renk uyumu servisi — OKLCH algısal renk uzayı, Matsuda harmoni şablonları
/// ve HSL renk çarkı analizine dayalı.
///
/// Doğrudan hex değerleriyle çalışır. İsim çözümlemesi yapmaz.
class ColorHarmonyService {
  // ─── HSL Dönüşüm (Geriye Uyumluluk) ───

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

  // ─── OKLCH Algısal Renk Uzayı ───

  static double _srgbToLinear(double v) {
    return v <= 0.04045
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }

  static double _cbrt(double x) {
    if (x == 0) return 0.0;
    return x < 0
        ? -math.pow(-x, 1.0 / 3.0).toDouble()
        : math.pow(x, 1.0 / 3.0).toDouble();
  }

  /// Hex string (#RRGGBB veya RRGGBB) → OKLCH algısal renk
  static OKLCHColor hexToOKLCH(String hex) {
    var clean = hex.replaceAll('#', '').trim();
    if (clean.length == 6) clean = 'FF$clean';
    final value = int.parse(clean, radix: 16);
    final r = _srgbToLinear(((value >> 16) & 0xFF) / 255.0);
    final g = _srgbToLinear(((value >> 8) & 0xFF) / 255.0);
    final b = _srgbToLinear((value & 0xFF) / 255.0);

    final l_ = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
    final m_ = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
    final s_ = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;

    final lCbrt = _cbrt(l_);
    final mCbrt = _cbrt(m_);
    final sCbrt = _cbrt(s_);

    final bigL = 0.2104542553 * lCbrt + 0.7936177850 * mCbrt - 0.0040720468 * sCbrt;
    final okA = 1.9779984951 * lCbrt - 2.4285922050 * mCbrt + 0.4505937099 * sCbrt;
    final okB = 0.0259040371 * lCbrt + 0.7827717662 * mCbrt - 0.8086757660 * sCbrt;

    final c = math.sqrt(okA * okA + okB * okB);
    var h = math.atan2(okB, okA) * 180.0 / math.pi;
    if (h < 0) h += 360.0;

    return OKLCHColor(
      l: bigL.clamp(0.0, 1.0),
      c: c,
      h: h,
      a: okA,
      b: okB,
    );
  }

  /// OKLab uzayında algısal mesafe (ΔE_OK)
  static double perceptualDeltaE(OKLCHColor a, OKLCHColor b) {
    final dl = a.l - b.l;
    final da = a.a - b.a;
    final db = a.b - b.b;
    return math.sqrt(dl * dl + da * da + db * db);
  }

  /// OKLCH uzayında moda nötrü kontrolü
  static bool isNeutralOKLCH(OKLCHColor c) {
    // Akromatik / gri tonları
    if (c.c < 0.04) return true;
    // Çok koyu (siyaha yakın)
    if (c.l < 0.18) return true;
    // Çok açık (beyaza/ekruya yakın)
    if (c.l > 0.93) return true;
    // Bej / camel / taş / haki nötrleri
    if (c.h >= 55 && c.h <= 115 && c.c < 0.09 && c.l >= 0.45 && c.l <= 0.90) {
      return true;
    }
    // Lacivert (navy)
    if (c.h >= 240 && c.h <= 280 && c.c < 0.14 && c.l >= 0.18 && c.l <= 0.38) {
      return true;
    }
    // Denim mavisi
    if (c.h >= 230 && c.h <= 265 && c.c < 0.12 && c.l >= 0.38 && c.l <= 0.68) {
      return true;
    }
    return false;
  }

  /// OKLCH uzayında sıcak mı soğuk alt ton mu? (1 = sıcak, -1 = soğuk, 0 = nötr)
  static int undertoneSign(OKLCHColor c) {
    if (isNeutralOKLCH(c)) return 0;
    // Sıcak: ~0°-115° (kırmızı, turuncu, sarı, toprak) ve >330° (sıcak bordo/kırmızı)
    if (c.h <= 115 || c.h >= 330) return 1;
    // Soğuk: 150°-295° (yeşil-teal-mavi-mor)
    if (c.h >= 150 && c.h <= 295) return -1;
    return 0;
  }

  /// Tercih öğrenimi için yorumlanabilir moda renk kovası
  static String colorBucket(String hex) {
    OKLCHColor c;
    try {
      c = hexToOKLCH(hex);
    } catch (_) {
      return 'neutral_mid';
    }

    if (c.l < 0.22 && c.c < 0.06) return 'neutral_dark';
    if (c.l > 0.88 && c.c < 0.05) return 'neutral_light';
    if (c.c < 0.04) return 'neutral_mid';
    if (c.h >= 230 && c.h <= 280 && c.c < 0.14 && c.l < 0.68) {
      return 'navy_denim';
    }
    if (c.h >= 40 && c.h <= 105 && c.c < 0.11 && c.l >= 0.30 && c.l <= 0.82) {
      return 'earth_warm';
    }
    if (c.h >= 350 || c.h < 35) return 'red_burgundy';
    if (c.h >= 35 && c.h < 105) return 'orange_yellow';
    if (c.h >= 105 && c.h < 185) return 'green_olive';
    if (c.h >= 185 && c.h < 275) return 'blue_teal';
    return 'purple_pink';
  }

  // Matsuda / Cohen-Or Harmoni Şablonları: (sektör açısı listesi, yarı genişlik)
  static const _templates = <({List<double> centers, double halfWidth, double penalty})>[
    (centers: [0.0], halfWidth: 12.0, penalty: 0.0), // i: Monokromatik
    (centers: [0.0], halfWidth: 25.0, penalty: 0.02), // V: Analog
    (centers: [0.0, 180.0], halfWidth: 15.0, penalty: 0.04), // I: Komplementer
    (centers: [0.0, 150.0, 210.0], halfWidth: 15.0, penalty: 0.06), // Y: Split-Comp
    (centers: [0.0, 120.0, 240.0], halfWidth: 15.0, penalty: 0.07), // T: Triadik
    (centers: [0.0, 90.0, 180.0, 270.0], halfWidth: 15.0, penalty: 0.09), // X: Tetradik
  ];

  /// Matsuda / Cohen-Or harmoni şablonları ile alan ağırlıklı renk uyumu (0.0–1.0)
  static double templateHarmonyScore(
    List<OKLCHColor> colors,
    List<double> weights,
  ) {
    if (colors.isEmpty) return 0.75;

    final chromaticColors = <OKLCHColor>[];
    final chromaticWeights = <double>[];
    for (int i = 0; i < colors.length; i++) {
      if (!isNeutralOKLCH(colors[i])) {
        chromaticColors.add(colors[i]);
        chromaticWeights.add(i < weights.length ? weights[i] : 1.0);
      }
    }

    double templateScore;
    if (chromaticColors.length <= 1) {
      // Nötrler + en fazla 1 kromatik vurgu: klasik ve risksiz uyum
      templateScore = 0.95;
    } else {
      double bestScore = 0.0;
      final totalW = chromaticWeights.fold<double>(0.0, (a, b) => a + b);

      for (final template in _templates) {
        double minWeightedDeviation = double.infinity;

        for (int alphaDeg = 0; alphaDeg < 360; alphaDeg += 5) {
          double weightedDev = 0.0;
          for (int i = 0; i < chromaticColors.length; i++) {
            final hue = chromaticColors[i].h;
            double bestSectorDist = double.infinity;
            for (final center in template.centers) {
              final target = (alphaDeg + center) % 360.0;
              final dist = hueDifference(hue, target);
              final outside = math.max(0.0, dist - template.halfWidth);
              if (outside < bestSectorDist) {
                bestSectorDist = outside;
              }
            }
            weightedDev += bestSectorDist * chromaticWeights[i];
          }
          final avgDev = totalW > 0 ? weightedDev / totalW : 0.0;
          if (avgDev < minWeightedDeviation) {
            minWeightedDeviation = avgDev;
          }
        }

        final candidate =
            math.exp(-minWeightedDeviation / 22.0) - template.penalty;
        if (candidate > bestScore) {
          bestScore = candidate;
        }
      }

      // Çok fazla farklı kromatik renk uyarısı (3+ farklı belirgin ton)
      if (chromaticColors.length >= 4) {
        bestScore *= 0.85;
      }
      templateScore = bestScore.clamp(0.0, 1.0);
    }

    // Değer (açıklık kontrastı) ve alt ton/kroma tutarlılığı
    double valueCoherence = 0.8;
    if (colors.length >= 2) {
      double minL = 1.0;
      double maxL = 0.0;
      double minC = 1.0;
      double maxC = 0.0;
      int warm = 0;
      int cool = 0;

      for (final col in colors) {
        if (col.l < minL) minL = col.l;
        if (col.l > maxL) maxL = col.l;
        if (!isNeutralOKLCH(col)) {
          if (col.c < minC) minC = col.c;
          if (col.c > maxC) maxC = col.c;
          final sign = undertoneSign(col);
          if (sign > 0) warm++;
          if (sign < 0) cool++;
        }
      }

      final lSpread = maxL - minL;
      // Tatlı nokta: belirgin ton derinliği veya temiz monokrom
      final lBonus = lSpread >= 0.25 ? 1.0 : (lSpread >= 0.12 ? 0.82 : 0.68);
      final cDiff = maxC > minC ? (maxC - minC) : 0.0;
      final cBonus = (1.0 - (cDiff * 2.2)).clamp(0.5, 1.0);
      final undertonePenalty = (warm > 0 && cool > 0 && lSpread < 0.30)
          ? 0.12
          : 0.0;

      valueCoherence = (0.55 * lBonus + 0.45 * cBonus - undertonePenalty)
          .clamp(0.0, 1.0);
    }

    return (0.75 * templateScore + 0.25 * valueCoherence).clamp(0.0, 1.0);
  }

  // ─── Nötr ve Toprak Tonu Tespiti (HSL - Geriye Uyumluluk) ───

  /// Bir renk nötr mü? (§3.2)
  static bool isNeutral(HSLColor hsl) {
    if (hsl.s < 12) return true;
    if (hsl.l < 12) return true;
    if (hsl.l > 92) return true;
    if (hsl.h >= 30 &&
        hsl.h <= 50 &&
        hsl.s < 30 &&
        hsl.l >= 40 &&
        hsl.l <= 85) {
      return true;
    }
    if (hsl.h >= 215 &&
        hsl.h <= 245 &&
        hsl.s >= 15 &&
        hsl.s <= 50 &&
        hsl.l >= 10 &&
        hsl.l <= 30) {
      return true;
    }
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

  // ─── Uyum Sınıflandırma (HSL - Geriye Uyumluluk) ───

  static double harmonyBaseScore(double deltaHue) {
    if (deltaHue <= 15) return 1.0;
    if (deltaHue <= 45) return 0.9;
    if (deltaHue <= 75) return 0.9 - (deltaHue - 45) / 30 * 0.45;
    if (deltaHue <= 105) return 0.45 + (deltaHue - 75) / 30 * 0.15;
    if (deltaHue <= 135) return 0.6;
    if (deltaHue <= 165) return 0.7;
    return 0.8;
  }

  static double saturationBonus(double s1, double s2) {
    final satDiff = (s1 - s2).abs() / 100;
    return 0.2 * (1 - satDiff);
  }

  static double lightnessBonus(double l1, double l2) {
    final lightDiff = (l1 - l2).abs() / 100;
    return (0.2 * lightDiff).clamp(0.0, 0.2);
  }

  // ─── Çift Puanlama ───

  static double pairScore(String hexA, String hexB) {
    OKLCHColor okA, okB;
    try {
      okA = hexToOKLCH(hexA);
      okB = hexToOKLCH(hexB);
    } catch (_) {
      return 0.6;
    }

    if (isNeutralOKLCH(okA) || isNeutralOKLCH(okB)) {
      // Açıklık kontrastı olan nötr çiftler ekstra temiz durur
      final lDiff = (okA.l - okB.l).abs();
      return (0.85 + 0.15 * lDiff).clamp(0.85, 1.0);
    }

    final hslA = hexToHSL(hexA);
    final hslB = hexToHSL(hexB);
    if (isEarthTone(hslA) && isEarthTone(hslB)) return 0.85;

    final deltaHue = hueDifference(okA.h, okB.h);
    final base = harmonyBaseScore(deltaHue);
    final lDiff = (okA.l - okB.l).abs();
    final chromaSim = (1.0 - (okA.c - okB.c).abs() * 3.0).clamp(0.0, 0.2);
    final lightBonus = (0.2 * lDiff).clamp(0.0, 0.2);

    return (base + chromaSim * 0.5 + lightBonus).clamp(0.0, 1.2);
  }

  // ─── Kombin Puanlama ───

  /// Birden fazla parçanın renk uyumu puanı (0.0 - 1.4 arası ham puan)
  static double combinationScore(
    List<List<String>> itemColors, {
    List<double>? itemWeights,
    List<List<double>>? itemColorFractions,
  }) {
    if (itemColors.length < 2) return 1.0;

    final weightedColors = <OKLCHColor>[];
    final weightedValues = <double>[];

    for (int i = 0; i < itemColors.length; i++) {
      final colors = itemColors[i];
      final w =
          itemWeights != null && i < itemWeights.length ? itemWeights[i] : 1.0;
      if (colors.isEmpty) {
        weightedColors.add(
          const OKLCHColor(l: 0.55, c: 0.0, h: 0.0, a: 0, b: 0),
        );
        weightedValues.add(w);
        continue;
      }
      final fracs =
          (itemColorFractions != null &&
              i < itemColorFractions.length &&
              itemColorFractions[i].length == colors.length)
          ? itemColorFractions[i]
          : List<double>.filled(colors.length, 1.0 / colors.length);
      for (int c = 0; c < colors.length; c++) {
        try {
          weightedColors.add(hexToOKLCH(colors[c]));
        } catch (_) {
          weightedColors.add(
            const OKLCHColor(l: 0.55, c: 0.0, h: 0.0, a: 0, b: 0),
          );
        }
        weightedValues.add(w * fracs[c]);
      }
    }

    final template = templateHarmonyScore(weightedColors, weightedValues);

    // Anlamlı ağırlıktaki renk çiftleri arası çatışma + vurgu tekrarı (accent echo) bonusu
    double minScore = double.infinity;
    bool hasAccentEcho = false;

    for (int i = 0; i < itemColors.length; i++) {
      final fracsA =
          (itemColorFractions != null &&
              i < itemColorFractions.length &&
              itemColorFractions[i].length == itemColors[i].length)
          ? itemColorFractions[i]
          : List<double>.filled(
              itemColors[i].length,
              itemColors[i].isEmpty ? 1.0 : 1.0 / itemColors[i].length,
            );
      for (int j = i + 1; j < itemColors.length; j++) {
        final fracsB =
            (itemColorFractions != null &&
                j < itemColorFractions.length &&
                itemColorFractions[j].length == itemColors[j].length)
            ? itemColorFractions[j]
            : List<double>.filled(
                itemColors[j].length,
                itemColors[j].isEmpty ? 1.0 : 1.0 / itemColors[j].length,
              );
        for (int a = 0; a < itemColors[i].length; a++) {
          for (int b = 0; b < itemColors[j].length; b++) {
            final hexA = itemColors[i][a];
            final hexB = itemColors[j][b];
            final combinedFrac = fracsA[a] * fracsB[b];
            if (combinedFrac >= 0.12 || (a == 0 && b == 0)) {
              final s = pairScore(hexA, hexB);
              if (s < minScore) minScore = s;
            }
            if (!hasAccentEcho && (a > 0 || b > 0)) {
              try {
                final okA = hexToOKLCH(hexA);
                final okB = hexToOKLCH(hexB);
                if (!isNeutralOKLCH(okA) &&
                    !isNeutralOKLCH(okB) &&
                    hueDifference(okA.h, okB.h) <= 25) {
                  hasAccentEcho = true;
                }
              } catch (_) {}
            }
          }
        }
      }
    }

    final clashPenalty =
        (minScore < double.infinity && minScore < 0.4)
            ? (0.4 - minScore) * 0.45
            : 0.0;
    final echoBonus = hasAccentEcho ? 0.06 : 0.0;

    // 0.0 - 1.4 skalasına dönüştür (mevcut arayüzlerle tam uyum için)
    return ((template * 1.4) - clashPenalty + echoBonus).clamp(0.0, 1.4);
  }

  /// Normalize edilmiş puan (0-100)
  static int displayScore(double rawScore) {
    return (rawScore / 1.4 * 100).clamp(0, 100).round();
  }

  /// Uyum açıklaması (aktif dile göre)
  static String describeHarmony(int displayScore) {
    if (displayScore >= 80) {
      return AppLocale.pick('Mükemmel uyum', 'Excellent harmony');
    }
    if (displayScore >= 65) {
      return AppLocale.pick('İyi uyum', 'Good harmony');
    }
    if (displayScore >= 50) {
      return AppLocale.pick('Kabul edilebilir', 'Acceptable');
    }
    if (displayScore >= 30) {
      return AppLocale.pick('Zayıf uyum', 'Weak harmony');
    }
    return AppLocale.pick('Uyumsuz', 'Clashing');
  }
}

/// HSL renk değeri
class HSLColor {
  final double h; // 0-360
  final double s; // 0-100
  final double l; // 0-100

  const HSLColor({required this.h, required this.s, required this.l});
}

/// OKLCH algısal renk değeri
class OKLCHColor {
  final double l; // 0.0 - 1.0
  final double c; // ~0.0 - 0.4
  final double h; // 0 - 360
  final double a;
  final double b;

  const OKLCHColor({
    required this.l,
    required this.c,
    required this.h,
    required this.a,
    required this.b,
  });
}
