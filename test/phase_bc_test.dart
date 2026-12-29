import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:gardrop/design_system/gardrop_theme.dart';
import 'package:gardrop/models/clothing_item.dart';
import 'package:gardrop/models/outfit.dart';
import 'package:gardrop/providers/profile_provider.dart';
import 'package:gardrop/screens/onboarding/welcome_onboarding_screen.dart';
import 'package:gardrop/services/daily_looks_service.dart';
import 'package:gardrop/services/trip_capsule_service.dart';
import 'package:gardrop/widgets/share_cards/atelier_share_cards.dart';
import 'package:gardrop/widgets/share_cards/atelier_share_sheet.dart';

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

ClothingItem _item({
  required int id,
  required String uid,
  required String name,
  required String category,
  required String hex,
  int timesWorn = 2,
  double? price = 1500,
  List<String> seasons = const ['Tüm Mevsimler'],
}) {
  final now = DateTime(2026, 12, 28);
  return ClothingItem(
    id: id,
    uid: uid,
    name: name,
    category: category,
    imagePath: '',
    colors: [ClothingColor(name: 'Renk$id', hex: hex, percentage: 100)],
    seasons: seasons,
    timesWorn: timesWorn,
    price: price,
    createdAt: now,
    updatedAt: now,
  );
}

List<ClothingItem> _sampleWardrobe() => [
  _item(id: 1, uid: 't1', name: 'Ekru Gömlek', category: 'Üst Giyim', hex: 'F5F3EF', timesWorn: 8),
  _item(id: 2, uid: 't2', name: 'Lacivert Kazak', category: 'Üst Giyim', hex: '1E2A42', timesWorn: 5),
  _item(id: 3, uid: 't3', name: 'Vizon Bluz', category: 'Üst Giyim', hex: 'B7A492', timesWorn: 3),
  _item(id: 4, uid: 'b1', name: 'Bej Pantolon', category: 'Alt Giyim', hex: 'D2C1AE', timesWorn: 10),
  _item(id: 5, uid: 'b2', name: 'Siyah Pantolon', category: 'Alt Giyim', hex: '1E1C1A', timesWorn: 6),
  _item(id: 6, uid: 'o1', name: 'Kamel Kaban', category: 'Dış Giyim', hex: 'B58E65', timesWorn: 4, seasons: const ['Kış', 'Sonbahar']),
  _item(id: 7, uid: 's1', name: 'Kahve Loafer', category: 'Ayakkabı', hex: '5C4030', timesWorn: 9),
  _item(id: 8, uid: 'c1', name: 'Taba Çanta', category: 'Çanta', hex: '9C6244', timesWorn: 7),
  _item(id: 9, uid: 'e1', name: 'Krem Şal', category: 'Eşarp', hex: 'EAE1D3', timesWorn: 4),
];

void main() {
  test('DailyLooksService returns up to 3 looks and enforces hijabiMode', () {
    DailyLooksService.clearCache();
    final items = _sampleWardrobe();
    final looks = DailyLooksService.forToday(
      ownedItems: items,
      ratedOutfits: const [],
      hijabiMode: true,
      forceRefresh: true,
    );
    expect(looks.length, greaterThanOrEqualTo(1));
    expect(looks.length, lessThanOrEqualTo(3));
    for (final pick in looks) {
      expect(pick.outfit.pieces.any((p) => p.category == 'Eşarp'), isTrue);
    }

    final emptyLooks = DailyLooksService.forToday(
      ownedItems: const [],
      ratedOutfits: const [],
      forceRefresh: true,
    );
    expect(emptyLooks, isEmpty);
  });

  test('TripCapsuleService builds cohesive winter hijabi capsule strictly from packedItems', () {
    final items = _sampleWardrobe();
    final plan = TripCapsuleService.generate(
      ownedItems: items,
      days: 4,
      season: 'Kış',
      hijabiMode: true,
    );
    expect(plan.packedItems, isNotEmpty);
    expect(plan.dayLooks.length, 4);
    expect(plan.packedItems.any((p) => p.category == 'Dış Giyim'), isTrue);
    expect(plan.packedItems.any((p) => p.category == 'Eşarp'), isTrue);

    final packedUids = plan.packedItems.map((e) => e.uid).toSet();
    for (final day in plan.dayLooks) {
      for (final piece in day.pieces) {
        expect(packedUids.contains(piece.uid), isTrue);
      }
    }
  });

  for (final theme in AtelierPosterTheme.values) {
    testWidgets('All 4 share cards render cleanly in ${theme.name} theme', (
      tester,
    ) async {
      final items = _sampleWardrobe();
      final now = DateTime(2026, 12, 28);
      final outfit = Outfit(
        id: 1,
        uid: 'out-1',
        name: 'Ofis Klasik',
        clothingItemUids: ['t1', 'b1', 's1'],
        occasion: 'İş',
        season: 'Sonbahar',
        createdAt: now,
        updatedAt: now,
      );

      final cards = <Widget>[
        FittingRoomVoteShareCard(
          candidateBytes: _tinyPng,
          itemName: 'Kamel Ceket',
          verdict: 'Kesinlikle al',
          fitScore: 86,
          outfitCount: 7,
          quote: 'Mevcut dolabınla harika uyum sağlıyor.',
          companionItems: items.take(3).toList(),
          theme: theme,
        ),
        EditorialOotdShareCard(
          outfit: outfit,
          items: items.take(4).toList(),
          showMannequin: false,
          theme: theme,
        ),
        ClosetWrappedShareCard(
          ownedItems: items,
          outfitCount: 5,
          totalValue: 17310,
          archetype: 'Sıcak Nötr Minimalist',
          hidePrice: false,
          theme: theme,
        ),
        ClosetWrappedShareCard(
          ownedItems: items,
          outfitCount: 5,
          totalValue: 17310,
          archetype: 'Sıcak Nötr Minimalist ve Zamansız Şehir Klasikleri',
          hidePrice: true,
          theme: theme,
        ),
        MonthlyOotdShareCard(
          monthLabel: 'Aralık 2026',
          entries: [
            (day: 1, outfit: outfit, pieces: items.take(3).toList()),
            (day: 8, outfit: outfit, pieces: items.take(3).toList()),
          ],
          theme: theme,
        ),
      ];

      for (final card in cards) {
        await tester.pumpWidget(
          MaterialApp(
            theme: gardropLightTheme(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: FittedBox(child: card),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('RUELLA.APP'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('WelcomeOnboardingScreen navigates across all 3 slides', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<ProfileProvider>.value(
        value: ProfileProvider(),
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: const WelcomeOnboardingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dolabın artık tek bir sakin atölyede'), findsOneWidget);
    await tester.tap(find.text('BAŞLA'));
    await tester.pumpAndSettle();

    expect(find.text('Ruella\'yı sana göre ayarlayalım'), findsOneWidget);
    await tester.tap(find.text('DEVAM ET'));
    await tester.pumpAndSettle();

    expect(find.text('Önce en sık giydiğin 5 parçayla başla, gerisi kolay'), findsOneWidget);
    expect(find.text('İlk Parçayı Ekle'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ClosetWrappedShareCard renders 25-color Spektrum Akışı without Diğer or overflow', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 29);
    // 25 distinct colors including tiny <0.5% accents
    final palette = [
      ('Siyah', '141312', 250),
      ('Kahverengi', '4E382D', 100),
      ('Lacivert', '1D293D', 80),
      ('Kırık Beyaz', 'F2F0EC', 70),
      ('Bordo', '551D29', 60),
      ('Mürdüm', '4B2A3C', 50),
      ('Gri', '737475', 45),
      ('Gümüş', 'BEC0C2', 40),
      ('Antrasit', '343639', 38),
      ('Beyaz', 'FEFEFE', 35),
      ('Pembe', 'F295C2', 32),
      ('Kırmızı', 'BF2223', 30),
      ('Mavi', '5579C0', 28),
      ('Haki', '575D48', 25),
      ('Altın Sarısı', 'D1B058', 22),
      ('Krem', 'F0E8DB', 20),
      ('Taba', 'B37744', 18),
      ('Kiremit', 'B3543D', 10),
      ('Turkuaz', '1EA2BE', 8),
      ('Hardal', 'C4A46C', 4),
      ('Zeytin', '7E9B48', 3),
      ('Fuşya', 'E60067', 3),
      ('Bronz', 'A58B6F', 2),
      ('Mor', '8B2F87', 2),
      ('Antik Bronz', '8C7338', 1),
    ];
    final items = [
      for (var i = 0; i < palette.length; i++)
        ClothingItem(
          id: i + 1,
          uid: 'sp-$i',
          name: 'Parça $i',
          category: i % 3 == 0
              ? 'Üst Giyim'
              : i % 3 == 1
                  ? 'Çanta'
                  : 'Ayakkabı',
          imagePath: '',
          colors: [
            ClothingColor(
              name: palette[i].$1,
              hex: palette[i].$2,
              percentage: palette[i].$3,
            ),
          ],
          price: 500,
          timesWorn: i < 3 ? 5 - i : 0,
          createdAt: now,
          updatedAt: now,
        ),
    ];

    for (final theme in AtelierPosterTheme.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: gardropLightTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: FittedBox(
                child: ClosetWrappedShareCard(
                  ownedItems: items,
                  outfitCount: 38,
                  totalValue: 12500,
                  archetype: 'Sıcak Nötr Minimalist ve Zamansız Şehir Klasikleri',
                  hidePrice: false,
                  theme: theme,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('25 TON'), findsOneWidget);
      expect(find.textContaining('Diğer'), findsNothing);
      expect(find.textContaining(' 0%'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
