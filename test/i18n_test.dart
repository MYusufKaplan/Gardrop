import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'package:gardrop/design_system/gardrop_theme.dart';
import 'package:gardrop/l10n/l10n_helper.dart';
import 'package:gardrop/providers/auth_provider.dart';
import 'package:gardrop/providers/billing_provider.dart';
import 'package:gardrop/providers/calendar_provider.dart';
import 'package:gardrop/providers/custom_tags_provider.dart';
import 'package:gardrop/providers/outfit_provider.dart';
import 'package:gardrop/providers/profile_provider.dart';
import 'package:gardrop/providers/wardrobe_provider.dart';
import 'package:gardrop/screens/auth/login_screen.dart';
import 'package:gardrop/screens/settings/settings_screen.dart';
import 'package:gardrop/widgets/ai_consent_dialog.dart';
import 'package:gardrop/widgets/billing/credit_packs_sheet.dart';
import 'package:gardrop/widgets/billing/ruella_plus_sheet.dart';

Widget _localizedApp(
  Locale locale,
  Widget child, {
  List<SingleChildWidget>? providers,
}) {
  AppLocale.syncResolved(locale);
  final app = MaterialApp(
    theme: gardropLightTheme(),
    locale: locale,
    supportedLocales: const [Locale('en'), Locale('tr')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  );
  if (providers == null || providers.isEmpty) return app;
  return MultiProvider(providers: providers, child: app);
}

void main() {
  tearDown(() {
    AppLocale.syncResolved(const Locale('tr'));
  });

  group('TaxonomyL10n', () {
    test('translates canonical Turkish categories, seasons, occasions, and colors to English', () {
      expect(TaxonomyL10n.label('Üst Giyim', isEnglish: true), 'Tops');
      expect(TaxonomyL10n.label('Alt Giyim', isEnglish: true), 'Bottoms');
      expect(TaxonomyL10n.label('Dış Giyim', isEnglish: true), 'Outerwear');
      expect(TaxonomyL10n.label('Trençkot', isEnglish: true), 'Trench Coat');
      expect(TaxonomyL10n.label('Sonbahar', isEnglish: true), 'Autumn');
      expect(TaxonomyL10n.label('Günlük', isEnglish: true), 'Casual');
      expect(TaxonomyL10n.color('Lacivert', isEnglish: true), 'Navy');
      expect(TaxonomyL10n.color('Bej', isEnglish: true), 'Beige');
      // Turkish stays untouched
      expect(TaxonomyL10n.label('Üst Giyim', isEnglish: false), 'Üst Giyim');
      expect(TaxonomyL10n.color('Lacivert', isEnglish: false), 'Lacivert');
    });
  });

  group('Bilingual UI rendering (en & tr)', () {
    testWidgets('LoginScreen renders English slogan and CTA in en locale', (tester) async {
      await tester.pumpWidget(
        _localizedApp(
          const Locale('en'),
          const LoginScreen(),
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: AuthProvider()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Rediscover your wardrobe'), findsOneWidget);
      expect(find.textContaining('Google'), findsOneWidget);
    });

    testWidgets('LoginScreen renders Turkish slogan in tr locale', (tester) async {
      await tester.pumpWidget(
        _localizedApp(
          const Locale('tr'),
          const LoginScreen(),
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: AuthProvider()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dolabını yeniden keşfet'), findsOneWidget);
    });

    testWidgets('RuellaPlusSheet and CreditPacksSheet localize in en locale', (tester) async {
      final bp = BillingProvider();
      await tester.pumpWidget(
        _localizedApp(
          const Locale('en'),
          const Scaffold(body: RuellaPlusSheet()),
          providers: [ChangeNotifierProvider<BillingProvider>.value(value: bp)],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Terms of Service'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);

      await tester.pumpWidget(
        _localizedApp(
          const Locale('en'),
          const Scaffold(body: CreditPacksSheet()),
          providers: [ChangeNotifierProvider<BillingProvider>.value(value: bp)],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Terms of Service'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);
    });

    testWidgets('AiConsentDialog renders in English', (tester) async {
      await tester.pumpWidget(
        _localizedApp(
          const Locale('en'),
          Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showAiConsentDialog(ctx),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Privacy Policy'), findsOneWidget);
      expect(find.textContaining('Google Cloud Vertex AI (Gemini)'), findsOneWidget);
      expect(find.text('Gizlilik Politikası'), findsNothing);
    });

    testWidgets('SettingsScreen exposes language selector and switches mode', (tester) async {
      final profile = ProfileProvider();
      await tester.pumpWidget(
        _localizedApp(
          const Locale('en'),
          const SettingsScreen(),
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: AuthProvider()),
            ChangeNotifierProvider<BillingProvider>.value(value: BillingProvider()),
            ChangeNotifierProvider<CalendarProvider>.value(value: CalendarProvider()),
            ChangeNotifierProvider<CustomTagsProvider>.value(value: CustomTagsProvider()),
            ChangeNotifierProvider<OutfitProvider>.value(value: OutfitProvider()),
            ChangeNotifierProvider<ProfileProvider>.value(value: profile),
            ChangeNotifierProvider<WardrobeProvider>.value(value: WardrobeProvider()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      final selector = find.byKey(const ValueKey('language_mode_selector'));
      await tester.scrollUntilVisible(
        selector,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(selector, findsOneWidget);
      expect(find.text('Language'), findsOneWidget);
      await tester.tap(find.descendant(of: selector, matching: find.text('Türkçe')));
      await tester.pumpAndSettle();
      expect(profile.languageMode, AppLanguageMode.tr);
    });
  });
}
