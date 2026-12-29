import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:gardrop/design_system/gardrop_theme.dart';
import 'package:gardrop/models/clothing_item.dart';
import 'package:gardrop/providers/wardrobe_provider.dart';
import 'package:gardrop/widgets/tag_audit_review_sheet.dart';

class _FakeAuditWardrobeProvider extends WardrobeProvider {
  final List<ClothingItem> _seed;
  final List<String> updatedUids = [];

  _FakeAuditWardrobeProvider(this._seed);

  @override
  List<ClothingItem> get allItems => _seed;

  @override
  Future<void> updateItem(ClothingItem item) async {
    updatedUids.add(item.uid);
    notifyListeners();
  }
}

ClothingItem _item({
  required int id,
  required String uid,
  required String name,
  required String category,
  String? subCategory,
  String? fit,
  String? fabric,
  List<String> seasons = const [],
  List<String> occasions = const [],
  List<String> patterns = const [],
}) {
  final now = DateTime(2026, 12, 29);
  return ClothingItem(
    id: id,
    uid: uid,
    name: name,
    imagePath: '',
    category: category,
    subCategory: subCategory,
    fit: fit,
    fabric: fabric,
    seasons: seasons,
    occasions: occasions,
    patterns: patterns,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  test('auditFieldLabel returns localized Turkish labels without raw keys', () {
    expect(auditFieldLabel('subCategory'), 'Alt Kategori');
    expect(auditFieldLabel('fit'), 'Kesim');
    expect(auditFieldLabel('fabric'), 'Kumaş');
    expect(auditFieldLabel('season'), 'Mevsim');
    expect(auditFieldLabel('occasion'), 'Kullanım');
    expect(auditFieldLabel('pattern'), 'Desen');
    expect(auditFieldLabel('unknownField'), 'Etiket');
  });

  test('sanitizeAuditReason replaces leaked field keys in Turkish', () {
    expect(
      sanitizeAuditReason('Geçerli subCategory seçilmelidir'),
      'Geçerli alt kategori seçilmelidir',
    );
    expect(
      sanitizeAuditReason('sub_category, fabric ve season gözden geçirilmeli.'),
      'Alt kategori, kumaş ve mevsim gözden geçirilmeli.',
    );
    expect(
      sanitizeAuditReason('occasion, pattern ve category uyuşmuyor.'),
      'Kullanım alanı, desen ve kategori uyuşmuyor.',
    );
  });

  test('filterActionableAuditIssues drops no-ops, slash prefixes, and unknown UIDs', () {
    final shoe = _item(
      id: 1,
      uid: 'shoe-1',
      name: 'Puma Speedcat',
      category: 'Ayakkabı',
      subCategory: 'Spor Ayakkabı',
    );
    final coat = _item(
      id: 2,
      uid: 'coat-1',
      name: 'Siyah Kimono',
      category: 'Dış Giyim',
      subCategory: 'Trençkot',
      seasons: ['Yaz', 'İlkbahar'],
    );
    final byUid = {'shoe-1': shoe, 'coat-1': coat};

    final filtered = filterActionableAuditIssues([
      {
        'itemUid': 'shoe-1',
        'field': 'subCategory',
        'currentValue': 'Ayakkabı/Spor Ayakkabı',
        'suggestedValue': 'Spor Ayakkabı',
        'reason': 'Geçerli subCategory seçilmelidir',
      },
      {
        'itemUid': 'coat-1',
        'field': 'season',
        'currentValue': 'Yaz,İlkbahar',
        'suggestedValue': 'İlkbahar, Yaz',
        'reason': 'Aynı mevsimler',
      },
      {
        'itemUid': 'missing-1',
        'field': 'fabric',
        'currentValue': 'Pamuk',
        'suggestedValue': 'Keten',
        'reason': 'Bilinmiyor',
      },
      {
        'itemUid': 'coat-1',
        'field': 'subCategory',
        'currentValue': 'Dış Giyim/Trençkot',
        'suggestedValue': 'Dış Giyim/Ceket',
        'reason': 'Geçerli subCategory seçilmelidir',
      },
    ], byUid);

    expect(filtered, hasLength(1));
    expect(filtered.first.item.uid, 'coat-1');
    expect(filtered.first.currentValue, 'Trençkot');
    expect(filtered.first.suggestedValue, 'Ceket');
    expect(filtered.first.reason, 'Geçerli alt kategori seçilmelidir');
  });

  testWidgets('sheet renders Turkish labels, hides raw keys, and handles apply/dismiss/batch', (tester) async {
    final coat = _item(
      id: 1,
      uid: 'coat-1',
      name: 'Siyah Kimono',
      category: 'Dış Giyim',
      subCategory: 'Trençkot',
      fabric: 'Pamuk',
      seasons: ['Yaz'],
    );
    final suit = _item(
      id: 2,
      uid: 'suit-1',
      name: 'Kahverengi Takım',
      category: 'Elbise',
      subCategory: 'Tulum',
      occasions: ['Resmi'],
      patterns: ['Düz'],
    );
    final shoe = _item(
      id: 3,
      uid: 'shoe-1',
      name: 'Puma Speedcat',
      category: 'Ayakkabı',
      subCategory: 'Spor Ayakkabı',
    );
    final provider = _FakeAuditWardrobeProvider([coat, suit, shoe]);

    final issues = <Map<String, dynamic>>[
      {
        'itemUid': 'shoe-1',
        'field': 'subCategory',
        'currentValue': 'Ayakkabı/Spor Ayakkabı',
        'suggestedValue': 'Spor Ayakkabı',
        'reason': 'Geçerli subCategory seçilmelidir',
      },
      {
        'itemUid': 'coat-1',
        'field': 'subCategory',
        'currentValue': 'Dış Giyim/Trençkot',
        'suggestedValue': 'Ceket',
        'reason': 'Geçerli subCategory seçilmelidir',
      },
      {
        'itemUid': 'coat-1',
        'field': 'fabric',
        'currentValue': 'Pamuk',
        'suggestedValue': 'Keten',
        'reason': 'Kumaş etiketi güncellenmeli.',
      },
      {
        'itemUid': 'suit-1',
        'field': 'occasion',
        'currentValue': 'Resmi',
        'suggestedValue': 'Günlük',
        'reason': 'Kullanım alanı daha uygun.',
      },
    ];

    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider<WardrobeProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: gardropDarkTheme(),
          home: Scaffold(
            body: TagAuditReviewSheet(initialIssues: issues),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('subCategory'), findsNothing);
    expect(find.text('Puma Speedcat'), findsNothing);
    expect(find.text('Alt Kategori'), findsOneWidget);
    expect(find.text('Kumaş'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Kullanım'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Kullanım'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Geçerli alt kategori seçilmelidir'),
      -150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Geçerli alt kategori seçilmelidir'), findsOneWidget);
    expect(find.text('AKILLI DENETİM · 3 ÖNERİ'), findsOneWidget);
    expect(find.text('Tümünü Onayla'), findsOneWidget);

    // Dismiss the first card (coat-1 subCategory)
    await tester.tap(find.text('Yoksay').first);
    await tester.pumpAndSettle();
    expect(coat.subCategory, 'Trençkot');
    expect(find.text('AKILLI DENETİM · 2 KALDI'), findsOneWidget);

    // Apply the next card (coat-1 fabric)
    await tester.tap(find.text('Uygula').first);
    await tester.pumpAndSettle();
    expect(coat.fabric, 'Keten');
    expect(provider.updatedUids, ['coat-1']);
    expect(find.text('1 düzeltme uygulandı'), findsOneWidget);
    expect(find.text('AKILLI DENETİM · 1 KALDI'), findsOneWidget);

    // Reset sheet with 2 items to test batch Tümünü Onayla
    await tester.pumpWidget(
      ChangeNotifierProvider<WardrobeProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: Scaffold(
            body: TagAuditReviewSheet(
              key: const ValueKey('batch-sheet'),
              initialIssues: [
                {
                  'itemUid': 'coat-1',
                  'field': 'season',
                  'currentValue': 'Yaz',
                  'suggestedValue': 'Sonbahar, Kış',
                  'reason': 'Mevsim etiketi uyumlu değil.',
                },
                {
                  'itemUid': 'suit-1',
                  'field': 'pattern',
                  'currentValue': 'Düz',
                  'suggestedValue': 'Çizgili',
                  'reason': 'Desen daha net.',
                },
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mevsim'), findsOneWidget);
    expect(find.text('Desen'), findsOneWidget);
    await tester.tap(find.text('Tümünü Onayla'));
    await tester.pumpAndSettle();

    expect(coat.seasons, ['Sonbahar', 'Kış']);
    expect(suit.patterns, ['Çizgili']);
    expect(find.text('Denetim tamamlandı'), findsOneWidget);
    expect(find.text('2 etiket güncellendi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
