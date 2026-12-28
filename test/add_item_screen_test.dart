import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:gardrop/design_system/gardrop_theme.dart';
import 'package:gardrop/providers/custom_tags_provider.dart';
import 'package:gardrop/providers/profile_provider.dart';
import 'package:gardrop/providers/wardrobe_provider.dart';
import 'package:gardrop/screens/add_item/add_item_screen.dart';

Widget _wrapAddItem({bool initialIsWishlist = false}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => ProfileProvider()),
      ChangeNotifierProvider(create: (_) => CustomTagsProvider()),
      ChangeNotifierProvider(create: (_) => WardrobeProvider()),
    ],
    child: MaterialApp(
      theme: gardropLightTheme(),
      home: AddItemScreen(initialIsWishlist: initialIsWishlist),
    ),
  );
}

void main() {
  testWidgets('default AddItemScreen shows link fetch card', (tester) async {
    await tester.pumpWidget(_wrapAddItem());
    await tester.pumpAndSettle();

    expect(find.text('Linkten Otomatik Çek'), findsOneWidget);
    expect(find.text('https://... ürün linki yapıştır'), findsOneWidget);
    expect(find.text('Çek'), findsOneWidget);
  });

  testWidgets('link fetch card remains visible across mode toggle', (
    tester,
  ) async {
    await tester.pumpWidget(_wrapAddItem());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Wishlist'));
    await tester.pumpAndSettle();
    expect(find.text('Linkten Otomatik Çek'), findsOneWidget);
    expect(find.text('Çek'), findsOneWidget);

    await tester.tap(find.text('Dolabıma Ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Linkten Otomatik Çek'), findsOneWidget);
    expect(find.text('Çek'), findsOneWidget);
  });

  testWidgets('tapping Çek with empty URL shows validation snackbar', (
    tester,
  ) async {
    await tester.pumpWidget(_wrapAddItem());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Çek'));
    await tester.pumpAndSettle();

    expect(find.text('Lütfen bir ürün linki gir'), findsOneWidget);
  });
}
