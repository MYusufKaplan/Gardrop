// Export the four illustrative outfits with the same scorer as the app.
// Regenerate with flutter test --dart-define=EXPORT_STORY=true test/landing_story_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gardrop/models/clothing_item.dart';
import 'package:gardrop/services/outfit_scoring_service.dart';

ClothingItem piece(
  String id,
  String category,
  String subtype,
  String fabric,
  String hex, {
  String? stripe,
}) {
  final date = DateTime.utc(2026);
  return ClothingItem(
    uid: id,
    imagePath: '',
    name: subtype,
    category: category,
    subCategory: subtype,
    fit: 'Normal',
    fabric: fabric,
    patterns: [stripe == null ? 'Düz' : 'Çizgili'],
    colors: [
      ClothingColor(name: hex, hex: hex, percentage: stripe == null ? 100 : 70),
      if (stripe != null)
        ClothingColor(name: stripe, hex: stripe, percentage: 30),
    ],
    createdAt: date,
    updatedAt: date,
  );
}

Map<String, Object> look(List<ClothingItem> clothes, String occasion) {
  const season = 'İlkbahar';
  final score = OutfitScoringService.evaluate(
    pieces: clothes,
    occasion: occasion,
    season: season,
  );
  num points(double value) => num.parse((value * 100).toStringAsFixed(4));
  return {
    'items': clothes.map((item) => item.uid).toList(),
    'occasion': occasion,
    'season': season,
    'score': score.displayScore,
    'total': points(score.composite),
    'factors': {
      'harmony': points(score.colorHarmony),
      'proportion': points(score.proportion),
      'formality': points(score.formality),
      'pattern': points(score.pattern),
      'silhouette': points(score.silhouette),
      'fabric': points(score.fabric),
      'season': points(score.seasonAffinity),
      'elongation': points(score.elongation),
    },
  };
}

void main() {
  test('The landing story uses the app scores for the featured outfits', () {
    final shirt = piece(
      'shirt',
      'Üst Giyim',
      'Gömlek',
      'Pamuk',
      'F5F3EF',
      stripe: '26324A',
    );
    final pants = piece('navy', 'Alt Giyim', 'Pantolon', 'Pamuk', '26324A');
    final shoes = piece(
      'loafers',
      'Ayakkabı',
      'Düz Ayakkabı',
      'Deri',
      '482E25',
    );
    final trench = piece('trench', 'Dış Giyim', 'Trençkot', 'Pamuk', 'C29B72');
    final camel = piece('camel', 'Dış Giyim', 'Blazer', 'Yün', 'C29B72');
    final knit = piece('knit', 'Üst Giyim', 'Kazak', 'Yün', 'F5F3EF');
    final jeans = piece('jeans', 'Alt Giyim', 'Jean', 'Denim', '466585');
    final sneakers = piece(
      'sneakers',
      'Ayakkabı',
      'Spor Ayakkabı',
      'Deri',
      'F5F3EF',
    );
    final ela = look([shirt, pants, shoes, trench], 'İş');
    final su = [
      look([shirt, pants, shoes, camel], 'İş'),
      look([knit, jeans, sneakers, camel], 'Günlük'),
      look([knit, pants, shoes, camel], 'İş'),
    ];
    final file = File('landing/src/story/looks.json');
    final data = {'ela': ela, 'su': su};
    expect(ela['score'], 91);
    if (const bool.fromEnvironment('EXPORT_STORY')) {
      file.writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(data)}\n',
      );
    }
    expect(jsonDecode(file.readAsStringSync()), data);
  });
}
