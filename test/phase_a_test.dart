import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:gardrop/design_system/gardrop_components.dart';
import 'package:gardrop/design_system/gardrop_theme.dart';
import 'package:gardrop/models/clothing_item.dart';
import 'package:gardrop/providers/outfit_provider.dart';
import 'package:gardrop/providers/wardrobe_provider.dart';
import 'package:gardrop/screens/outfits/outfit_reel_screen.dart';
import 'package:gardrop/utils/currency_format.dart';
import 'package:gardrop/widgets/before_after_slider.dart';

ClothingItem _sampleItem({
  required int id,
  required String uid,
  required String name,
  required String category,
  required String hex,
}) {
  final now = DateTime(2026, 12, 28);
  return ClothingItem(
    id: id,
    uid: uid,
    name: name,
    category: category,
    imagePath: '',
    colors: [ClothingColor(name: 'Renk', hex: hex, percentage: 100)],
    createdAt: now,
    updatedAt: now,
  );
}

class _FakeWardrobeProvider extends WardrobeProvider {
  final List<ClothingItem> _seeded;
  _FakeWardrobeProvider(this._seeded);

  @override
  List<ClothingItem> get ownedItems => _seeded;

  @override
  List<ClothingItem> get allItems => _seeded;
}

class _FakeOutfitProvider extends OutfitProvider {}

void main() {
  group('formatTry', () {
    test('formats whole amounts with Turkish thousands separator', () {
      expect(formatTry(0), '₺0');
      expect(formatTry(450), '₺450');
      expect(formatTry(17310), '₺17.310');
      expect(formatTry(1250000), '₺1.250.000');
    });

    test('formats decimals with comma and negative amounts', () {
      expect(formatTry(1450.5, decimals: 1), '₺1.450,5');
      expect(formatTry(-250), '-₺250');
      expect(formatTry(-1234.56, decimals: 2), '-₺1.234,56');
    });
  });

  testWidgets('BeforeAfterRevealSlider renders labels and drags cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: gardropLightTheme(),
        home: const Scaffold(
          body: SizedBox(
            width: 300,
            height: 260,
            child: BeforeAfterRevealSlider(
              animateIntro: false,
              before: ColoredBox(color: Color(0xFFCCCCCC)),
              after: ColoredBox(color: Color(0xFFEDEBE8)),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Orijinal'), findsOneWidget);
    expect(find.text('Stüdyo'), findsOneWidget);

    final sliderFinder = find.byType(BeforeAfterRevealSlider);
    await tester.drag(sliderFinder, const Offset(-100, 0));
    await tester.pump();
    await tester.drag(sliderFinder, const Offset(160, 0));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('OutfitReelScreen renders reels, toggles lock, and shuffles', (
    tester,
  ) async {
    final items = [
      _sampleItem(
        id: 1,
        uid: 'top-1',
        name: 'Ekru Gömlek',
        category: 'Üst Giyim',
        hex: 'F5F3EF',
      ),
      _sampleItem(
        id: 2,
        uid: 'top-2',
        name: 'Lacivert Kazak',
        category: 'Üst Giyim',
        hex: '1F2A44',
      ),
      _sampleItem(
        id: 3,
        uid: 'bot-1',
        name: 'Bej Pantolon',
        category: 'Alt Giyim',
        hex: 'D6C6B2',
      ),
      _sampleItem(
        id: 4,
        uid: 'bot-2',
        name: 'Siyah Jean',
        category: 'Alt Giyim',
        hex: '1A1918',
      ),
      _sampleItem(
        id: 5,
        uid: 'shoe-1',
        name: 'Kahve Loafer',
        category: 'Ayakkabı',
        hex: '6B4423',
      ),
    ];

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<WardrobeProvider>.value(
            value: _FakeWardrobeProvider(items),
          ),
          ChangeNotifierProvider<OutfitProvider>.value(
            value: _FakeOutfitProvider(),
          ),
        ],
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: const OutfitReelScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kombin Karıştırıcı'), findsOneWidget);
    expect(find.text('Canlı Uyum'), findsOneWidget);
    expect(find.text('Karıştır'), findsOneWidget);
    expect(find.text('Kombini Kaydet'), findsOneWidget);

    // Toggle lock on first slot
    await tester.tap(find.text('Kilitle').first);
    await tester.pump();
    expect(find.text('Kilitli'), findsOneWidget);

    // Trigger shuffle and drain stagger timers
    await tester.tap(find.text('Karıştır'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('AtelierColorDnaRibbon renders proportions and handles empty', (
    tester,
  ) async {
    final items = [
      _sampleItem(
        id: 1,
        uid: 'c1',
        name: 'Gömlek',
        category: 'Üst Giyim',
        hex: 'EDE8DE',
      ),
      ClothingItem(
        id: 2,
        uid: 'c2',
        name: 'Kazak',
        category: 'Üst Giyim',
        imagePath: '',
        colors: const [
          ClothingColor(name: 'Lacivert', hex: '1E2A42', percentage: 100),
        ],
        createdAt: DateTime(2026, 12, 28),
        updatedAt: DateTime(2026, 12, 28),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: gardropLightTheme(),
        home: Scaffold(
          body: Column(
            children: [
              AtelierColorDnaRibbon(items: items),
              const AtelierColorDnaRibbon(items: []),
            ],
          ),
        ),
      ),
    );

    expect(find.textContaining('Renk 50%'), findsOneWidget);
    expect(find.textContaining('Lacivert 50%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AtelierTabRow switches active segment cleanly', (tester) async {
    var current = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: gardropLightTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => AtelierTabRow<int>(
              selected: current,
              onChanged: (v) => setState(() => current = v),
              segments: const [
                (value: 0, label: 'Dolabım', count: 10),
                (value: 1, label: 'Wishlist', count: 2),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Dolabım'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    await tester.tap(find.text('Wishlist'));
    await tester.pump();
    expect(current, 1);
    expect(tester.takeException(), isNull);
  });
}
