import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:gardrop/design_system/gardrop_components.dart';
import 'package:gardrop/design_system/gardrop_theme.dart';
import 'package:gardrop/models/clothing_item.dart';
import 'package:gardrop/providers/auth_provider.dart';
import 'package:gardrop/providers/outfit_provider.dart';
import 'package:gardrop/providers/profile_provider.dart';
import 'package:gardrop/providers/wardrobe_provider.dart';
import 'package:gardrop/screens/stats/stats_screen.dart';
import 'package:gardrop/screens/wardrobe/clothing_detail_screen.dart';
import 'package:gardrop/screens/wardrobe/evaluate_addition_screen.dart';
import 'package:gardrop/widgets/hanger_peek_sheet.dart';

// Valid 1x1 transparent PNG bytes
final _tinyPng = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

ClothingItem _sampleItem({
  required int id,
  required String uid,
  required String name,
  required String category,
  String? subCategory,
  required String hex,
  int timesWorn = 5,
  double? price = 2000,
  bool isFavorite = false,
}) {
  final now = DateTime(2026, 12, 28);
  return ClothingItem(
    id: id,
    uid: uid,
    name: name,
    category: category,
    subCategory: subCategory,
    imagePath: '',
    colors: [
      ClothingColor(name: 'Kamel', hex: hex, percentage: 82, role: 'primary'),
      const ClothingColor(
        name: 'Kemik',
        hex: 'ECE4D8',
        percentage: 18,
        role: 'secondary',
      ),
    ],
    timesWorn: timesWorn,
    price: price,
    isFavorite: isFavorite,
    createdAt: now,
    updatedAt: now,
  );
}

class _FakeWardrobeProvider extends WardrobeProvider {
  final List<ClothingItem> _seed;
  int incrementCount = 0;
  int favToggles = 0;

  _FakeWardrobeProvider(this._seed);

  @override
  List<ClothingItem> get allItems => _seed;

  @override
  List<ClothingItem> get ownedItems =>
      _seed.where((i) => !i.isWishlist && !i.isArchived).toList();

  @override
  Future<void> incrementWorn(ClothingItem item) async {
    incrementCount++;
    final idx = _seed.indexWhere((i) => i.uid == item.uid);
    if (idx >= 0) {
      final cur = _seed[idx];
      _seed[idx] = ClothingItem(
        id: cur.id,
        uid: cur.uid,
        name: cur.name,
        category: cur.category,
        subCategory: cur.subCategory,
        imagePath: cur.imagePath,
        colors: cur.colors,
        timesWorn: cur.timesWorn + 1,
        price: cur.price,
        isFavorite: cur.isFavorite,
        createdAt: cur.createdAt,
        updatedAt: cur.updatedAt,
      );
      notifyListeners();
    }
  }

  @override
  Future<void> toggleFavorite(ClothingItem item) async {
    favToggles++;
    final idx = _seed.indexWhere((i) => i.uid == item.uid);
    if (idx >= 0) {
      final cur = _seed[idx];
      _seed[idx] = ClothingItem(
        id: cur.id,
        uid: cur.uid,
        name: cur.name,
        category: cur.category,
        subCategory: cur.subCategory,
        imagePath: cur.imagePath,
        colors: cur.colors,
        timesWorn: cur.timesWorn,
        price: cur.price,
        isFavorite: !cur.isFavorite,
        createdAt: cur.createdAt,
        updatedAt: cur.updatedAt,
      );
      notifyListeners();
    }
  }
}

void main() {
  testWidgets('ProfileProvider paper tone mode resolves daylight vs candlelight cleanly', (
    tester,
  ) async {
    final profile = ProfileProvider();
    profile.setPaperToneMode(PaperToneMode.auto);
    expect(profile.isCandlelightAt(DateTime(2026, 12, 28, 14, 0)), isFalse);
    expect(profile.isCandlelightAt(DateTime(2026, 12, 28, 21, 0)), isTrue);
    expect(profile.isCandlelightAt(DateTime(2026, 12, 28, 5, 30)), isTrue);

    profile.setPaperToneMode(PaperToneMode.daylight);
    expect(profile.isCandlelightAt(DateTime(2026, 12, 28, 22, 0)), isFalse);

    profile.setPaperToneMode(PaperToneMode.candlelight);
    expect(profile.isCandlelightAt(DateTime(2026, 12, 28, 10, 0)), isTrue);

    expect(
      gardropLightTheme(candlelight: false).scaffoldBackgroundColor,
      GardropColors.lightCanvas,
    );
    expect(
      gardropLightTheme(candlelight: true).scaffoldBackgroundColor,
      GardropColors.lightCandleCanvas,
    );
  });

  test('ClothingDetailScreen.findBestMatches picks distinct compatible categories', () {
    final anchor = _sampleItem(
      id: 1,
      uid: 'o1',
      name: 'Kamel Trençkot',
      category: 'Dış Giyim',
      subCategory: 'Trençkot',
      hex: 'B58E65',
    );
    final items = [
      anchor,
      _sampleItem(id: 2, uid: 't1', name: 'Ekru Gömlek', category: 'Üst Giyim', hex: 'F5F3EF'),
      _sampleItem(id: 3, uid: 't2', name: 'Lacivert Kazak', category: 'Üst Giyim', hex: '1E2A42'),
      _sampleItem(id: 4, uid: 'b1', name: 'Bej Pantolon', category: 'Alt Giyim', hex: 'D2C1AE'),
      _sampleItem(id: 5, uid: 's1', name: 'Kahve Loafer', category: 'Ayakkabı', subCategory: 'Loafer', hex: '5C4030'),
      _sampleItem(id: 6, uid: 'o2', name: 'Siyah Kaban', category: 'Dış Giyim', subCategory: 'Kaban', hex: '1A1918'),
    ];

    final matches = ClothingDetailScreen.findBestMatches(anchor, items);
    expect(matches.length, 3);
    expect(matches.every((m) => m.category != anchor.category), isTrue);
    expect(matches.map((m) => m.category).toSet().length, 3);
  });

  testWidgets('ClothingDetailScreen navigates hanger rail and renders Hangtag passport', (
    tester,
  ) async {
    final items = [
      _sampleItem(id: 1, uid: 'o1', name: 'Kamel Trençkot', category: 'Dış Giyim', hex: 'B58E65', timesWorn: 6, price: 2000),
      _sampleItem(id: 2, uid: 't1', name: 'Ekru Gömlek', category: 'Üst Giyim', hex: 'F5F3EF', timesWorn: 8, price: 1500),
      _sampleItem(id: 3, uid: 'b1', name: 'Bej Pantolon', category: 'Alt Giyim', hex: 'D2C1AE', timesWorn: 10, price: 1200),
    ];
    final wardrobe = _FakeWardrobeProvider(items);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<WardrobeProvider>.value(value: wardrobe),
          ChangeNotifierProvider<OutfitProvider>(create: (_) => OutfitProvider()),
        ],
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: ClothingDetailScreen(item: items.first, railItems: items),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ASKI 01 / 03'), findsOneWidget);
    expect(find.text('Kamel Trençkot'), findsOneWidget);
    expect(find.text('AMORTİ İLERLEMESİ'), findsOneWidget);
    expect(find.text('EN İYİ EŞLEŞMELER'), findsOneWidget);

    await tester.tap(find.byTooltip('Sonraki parça'));
    await tester.pumpAndSettle();

    expect(find.text('ASKI 02 / 03'), findsOneWidget);
    expect(find.text('Ekru Gömlek'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('showHangerPeekSheet renders 01-04 actions, toggles favorite, and stamps worn', (
    tester,
  ) async {
    final item = _sampleItem(
      id: 1,
      uid: 't1',
      name: 'Ekru İpek Gömlek',
      category: 'Üst Giyim',
      hex: 'F5F3EF',
    );
    final wardrobe = _FakeWardrobeProvider([item]);

    await tester.pumpWidget(
      ChangeNotifierProvider<WardrobeProvider>.value(
        value: wardrobe,
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showHangerPeekSheet(context, item: item),
                  child: const Text('OPEN_PEEK'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OPEN_PEEK'));
    await tester.pumpAndSettle();

    expect(find.text('01'), findsOneWidget);
    expect(find.text('Bununla Kombin Kur'), findsOneWidget);
    expect(find.text('02'), findsOneWidget);
    expect(find.text('Bugün Giydim'), findsOneWidget);
    expect(find.text('03'), findsOneWidget);
    expect(find.text('Favorile'), findsOneWidget);
    expect(find.text('04'), findsOneWidget);
    expect(find.text('Düzenle'), findsOneWidget);

    await tester.tap(find.text('Favorile'));
    await tester.pump();
    expect(wardrobe.favToggles, 1);
    expect(find.text('Favoriden Çıkar'), findsOneWidget);

    await tester.tap(find.text('Bugün Giydim'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(wardrobe.incrementCount, 1);
    expect(find.text('Kaydedildi'), findsOneWidget);

    // Let auto-close timer finish cleanly so no pending timer remains.
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('EvaluateAdditionScreen preloads shared image bytes without auto-opening picker', (
    tester,
  ) async {
    final wardrobe = _FakeWardrobeProvider([]);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ProfileProvider>(create: (_) => ProfileProvider()),
          ChangeNotifierProvider<WardrobeProvider>.value(value: wardrobe),
          ChangeNotifierProvider<OutfitProvider>(create: (_) => OutfitProvider()),
        ],
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: EvaluateAdditionScreen(
            initialImageBytes: _tinyPng,
            initialFilename: 'shared_blazer.jpg',
            autoAnalyze: false,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(Image), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AtelierColorDnaRibbon wraps all 6 Turkish color labels without truncation', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 29);
    final colors = [
      ('Siyah', '141312', 25),
      ('Kahverengi', '6E4F3A', 9),
      ('Lacivert', '1E2A42', 5),
      ('Kırık Beyaz', 'F5F3EF', 4),
      ('Zümrüt Yeşili', '2B5C47', 4),
      ('Bordo', '5E1F2A', 3),
    ];
    final items = [
      for (var i = 0; i < colors.length; i++)
        ClothingItem(
          id: i + 1,
          uid: 'c-$i',
          name: 'Parça $i',
          category: 'Üst Giyim',
          imagePath: '',
          colors: [
            ClothingColor(
              name: colors[i].$1,
              hex: colors[i].$2,
              percentage: colors[i].$3,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: gardropDarkTheme(),
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: AtelierColorDnaRibbon(items: items),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final c in colors) {
      expect(find.textContaining(c.$1), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  test('ColorDnaAnalyzer averages RGB by weight, sorts Spektrum Akışı, and drops Diğer', () {
    final now = DateTime(2026, 12, 29);
    ClothingItem makeItem(int id, String name, String hex, int pct) =>
        ClothingItem(
          id: id,
          uid: 'a-$id',
          name: 'Parça $id',
          category: 'Üst Giyim',
          imagePath: '',
          colors: [ClothingColor(name: name, hex: hex, percentage: pct)],
          createdAt: now,
          updatedAt: now,
        );

    final analysis = ColorDnaAnalyzer.analyze([
      makeItem(1, 'Kahverengi', '7E6B5D', 20),
      makeItem(2, 'Kahverengi', '3B2723', 80),
      makeItem(3, 'Beyaz', 'FFFFFF', 50),
      makeItem(4, 'Siyah', '111111', 50),
      makeItem(5, 'Gri', '808080', 50),
      makeItem(6, 'Mavi', '1E5AA8', 40),
      makeItem(7, 'Yeşil', '2E8B57', 40),
      makeItem(8, 'Kırmızı', 'C62828', 40),
    ]);

    expect(analysis.length, 7);
    expect(analysis.byWeight.any((e) => e.label == 'Diğer'), isFalse);

    final brown = analysis.byWeight.firstWhere((e) => e.label == 'Kahverengi');
    expect(brown.hex, isNot('7E6B5D'));
    expect(brown.itemCount, 2);
    // Weighted average of (126,107,93)*0.2 + (59,39,35)*0.8 = (72.4, 52.6, 46.6) -> 48352F
    final r = int.parse(brown.hex.substring(0, 2), radix: 16);
    final g = int.parse(brown.hex.substring(2, 4), radix: 16);
    final b = int.parse(brown.hex.substring(4, 6), radix: 16);
    expect((r - 72).abs(), lessThanOrEqualTo(1));
    expect((g - 53).abs(), lessThanOrEqualTo(1));
    expect((b - 47).abs(), lessThanOrEqualTo(1));

    // Neutrals come first (dark -> light), then chromatic hues ascending (red -> green -> blue)
    final labels = analysis.bySpectrum.map((e) => e.label).toList();
    expect(labels.sublist(0, 3), ['Siyah', 'Gri', 'Beyaz']);
    expect(labels.indexOf('Kırmızı'), lessThan(labels.indexOf('Yeşil')));
    expect(labels.indexOf('Yeşil'), lessThan(labels.indexOf('Mavi')));
  });

  testWidgets('AtelierColorDnaRibbon Option A shows all 20 colors and updates inspector on tap', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 29);
    // Total weight = 400 -> rare item weight 1 = 0.25%
    final palette = [
      ('Siyah', '141312', 100),
      ('Kahverengi', '4E382D', 50),
      ('Lacivert', '1D293D', 40),
      ('Kırık Beyaz', 'F2F0EC', 35),
      ('Bordo', '551D29', 30),
      ('Mürdüm', '4B2A3C', 25),
      ('Gri', '737475', 20),
      ('Gümüş', 'BEC0C2', 18),
      ('Antrasit', '343639', 15),
      ('Beyaz', 'FEFEFE', 14),
      ('Pembe', 'F295C2', 12),
      ('Kırmızı', 'BF2223', 10),
      ('Mavi', '5579C0', 8),
      ('Haki', '575D48', 6),
      ('Altın Sarısı', 'D1B058', 5),
      ('Krem', 'F0E8DB', 4),
      ('Taba', 'B37744', 3),
      ('Kiremit', 'B3543D', 2),
      ('Turkuaz', '1EA2BE', 2),
      ('Antik Bronz', '8C7338', 1),
    ];
    final items = [
      for (var i = 0; i < palette.length; i++)
        ClothingItem(
          id: i + 1,
          uid: 'm-$i',
          name: 'Parça $i',
          category: 'Üst Giyim',
          imagePath: '',
          colors: [
            ClothingColor(
              name: palette[i].$1,
              hex: palette[i].$2,
              percentage: palette[i].$3,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: gardropDarkTheme(),
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: AtelierColorDnaRibbon(items: items),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Diğer'), findsNothing);
    expect(find.textContaining('TAM KARTELA'), findsOneWidget);
    expect(find.textContaining(' 0%'), findsNothing);

    final rareTile = find.bySemanticsLabel('Antik Bronz 0,25%');
    expect(rareTile, findsOneWidget);
    await tester.tap(rareTile);
    await tester.pumpAndSettle();

    expect(find.textContaining('ANTİK BRONZ'), findsOneWidget);
    expect(find.textContaining('0,25%'), findsOneWidget);
    expect(find.textContaining('1 PARÇA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('StatsScreen.buildGapGoogleSearchUri builds Turkish deduplicated query', () {
    final uri = StatsScreen.buildGapGoogleSearchUri({
      'title': 'Ekru Keten Blazer',
      'colorName': 'Ekru',
      'fabric': 'keten',
    });
    expect(uri.host, 'www.google.com');
    expect(uri.path, '/search');
    expect(uri.queryParameters['hl'], 'tr');
    expect(uri.queryParameters['q'], 'Ekru Keten Blazer kadın');

    final menUri = StatsScreen.buildGapGoogleSearchUri(
      {
        'title': 'Lacivert Trençkot',
        'colorName': 'Lacivert',
        'fabric': 'Pamuk',
      },
      isMen: true,
    );
    expect(menUri.queryParameters['q'], 'Lacivert Trençkot Pamuk erkek');

    final fallbackUri = StatsScreen.buildGapGoogleSearchUri({
      'title': '',
      'colorName': 'Bej',
      'fit': 'Oversize',
      'fabric': 'Yün',
      'subCategory': 'Kaban',
      'category': 'Dış Giyim',
    });
    expect(
      fallbackUri.queryParameters['q'],
      'Bej Oversize Yün Kaban Dış Giyim kadın',
    );
  });

  testWidgets('StatsScreen Dolap Boşlukları opens Google Search instead of Wishlist', (
    tester,
  ) async {
    Uri? launchedUri;
    final items = [
      _sampleItem(
        id: 1,
        uid: 's1',
        name: 'Kamel Kazak',
        category: 'Üst Giyim',
        hex: 'B58E65',
      ),
    ];

    final gapData = {
      'summary': 'Dolabın sıcak nötrlerde güçlü.',
      'gaps': [
        {
          'title': 'Ekru Bol Paça Pantolon',
          'reason': 'Mevcut kazaklarla 10 yeni kombin açar.',
          'estimatedNewOutfits': 10,
          'colorName': 'Ekru',
          'fabric': 'Keten',
        },
      ],
    };

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<WardrobeProvider>.value(
            value: _FakeWardrobeProvider(items),
          ),
          ChangeNotifierProvider<OutfitProvider>.value(
            value: OutfitProvider(),
          ),
          ChangeNotifierProvider<ProfileProvider>.value(
            value: ProfileProvider(),
          ),
          ChangeNotifierProvider<AuthProvider>.value(
            value: AuthProvider(),
          ),
        ],
        child: MaterialApp(
          theme: gardropDarkTheme(),
          home: StatsScreen(
            debugInitialGapAnalysis: gapData,
            debugUrlLauncher: (uri) async {
              launchedUri = uri;
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Wishlist'e Ekle"), findsNothing);
    final btn = find.text("Google'da Ara");
    await tester.scrollUntilVisible(btn, 200);
    await tester.pumpAndSettle();
    expect(btn, findsOneWidget);

    await tester.tap(btn);
    await tester.pumpAndSettle();

    expect(launchedUri, isNotNull);
    expect(launchedUri!.host, 'www.google.com');
    expect(launchedUri!.queryParameters['hl'], 'tr');
    expect(
      launchedUri!.queryParameters['q'],
      'Ekru Bol Paça Pantolon Keten kadın',
    );
    expect(tester.takeException(), isNull);
  });
}
