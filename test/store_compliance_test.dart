import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import 'package:gardrop/design_system/gardrop_theme.dart';
import 'package:gardrop/providers/auth_provider.dart';
import 'package:gardrop/providers/billing_provider.dart';
import 'package:gardrop/providers/calendar_provider.dart';
import 'package:gardrop/providers/custom_tags_provider.dart';
import 'package:gardrop/providers/outfit_provider.dart';
import 'package:gardrop/providers/profile_provider.dart';
import 'package:gardrop/providers/wardrobe_provider.dart';
import 'package:gardrop/screens/settings/settings_screen.dart';
import 'package:gardrop/services/ai_consent_service.dart';
import 'package:gardrop/services/api_service.dart';
import 'package:gardrop/widgets/ai_consent_dialog.dart';
import 'package:gardrop/widgets/billing/credit_packs_sheet.dart';
import 'package:gardrop/widgets/billing/ruella_plus_sheet.dart';
import 'package:gardrop/widgets/report_ai_content_button.dart';

void main() {
  tearDown(() {
    ApiService.httpClient = null;
    ApiService.aiConsentGate = null;
    ApiService.setCustomBaseUrl(null);
    AiConsentService.clearLocal();
  });

  group('Store paywall compliance (Apple 2.3.10 & 3.1.2, Play Subscriptions)', () {
    testWidgets('RuellaPlusSheet mentions only App Store on iOS and has close button', (
      tester,
    ) async {
      final bp = BillingProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: bp,
          child: MaterialApp(
            theme: gardropLightTheme(),
            home: const Scaffold(body: RuellaPlusSheet()),
          ),
        ),
      );

      expect(find.byIcon(LucideIcons.x), findsOneWidget);
      expect(find.textContaining('App Store'), findsOneWidget);
      expect(find.textContaining('Google Play'), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('RuellaPlusSheet mentions only Google Play on Android', (
      tester,
    ) async {
      final bp = BillingProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: bp,
          child: MaterialApp(
            theme: gardropLightTheme(),
            home: const Scaffold(body: RuellaPlusSheet()),
          ),
        ),
      );

      expect(find.byIcon(LucideIcons.x), findsOneWidget);
      expect(find.textContaining('Google Play'), findsOneWidget);
      expect(find.textContaining('App Store'), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('CreditPacksSheet renders close button and legal links', (
      tester,
    ) async {
      final bp = BillingProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: bp,
          child: MaterialApp(
            theme: gardropLightTheme(),
            home: const Scaffold(body: CreditPacksSheet()),
          ),
        ),
      );

      expect(find.byIcon(LucideIcons.x), findsOneWidget);
      expect(find.text('Kullanım Koşulları'), findsOneWidget);
      expect(find.text('Gizlilik Politikası'), findsOneWidget);
    });
  });

  group('Third-party AI consent gate (Apple 5.1.2(i) & Play Prominent Disclosure)', () {
    testWidgets('AiConsentDialog names Google Cloud Vertex AI and returns explicit choice', (
      tester,
    ) async {
      bool? outcome;
      await tester.pumpWidget(
        MaterialApp(
          theme: gardropLightTheme(),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  outcome = await showAiConsentDialog(ctx);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Google Cloud Vertex AI (Gemini)'), findsOneWidget);
      expect(find.text('Gizlilik Politikası'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ai_consent_decline_button')));
      await tester.pumpAndSettle();
      expect(outcome, isFalse);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ai_consent_grant_button')));
      await tester.pumpAndSettle();
      expect(outcome, isTrue);
    });

    test('ApiService blocks AI calls when aiConsentGate declines and passes background flag', () async {
      ApiService.setCustomBaseUrl('https://api.test.local');
      bool? seenBackground;
      var httpCalled = false;
      ApiService.httpClient = MockClient((req) async {
        httpCalled = true;
        return http.Response('{}', 200);
      });
      ApiService.aiConsentGate = ({required bool isBackground}) async {
        seenBackground = isBackground;
        return false;
      };

      await expectLater(
        ApiService.getStyleDna(),
        throwsA(isA<AiConsentDeclinedException>()),
      );
      expect(seenBackground, isFalse);
      expect(httpCalled, isFalse);

      await expectLater(
        ApiService.nameOutfit(pieceUids: const ['a', 'b']),
        throwsA(isA<AiConsentDeclinedException>()),
      );
      expect(seenBackground, isTrue);
      expect(httpCalled, isFalse);
    });

    test('ApiService maps 403 ai_consent_required to AiConsentDeclinedException', () async {
      ApiService.setCustomBaseUrl('https://api.test.local');
      ApiService.httpClient = MockClient((req) async {
        return http.Response('{"code":"ai_consent_required"}', 403);
      });

      await expectLater(
        ApiService.analyzeWardrobeGaps(),
        throwsA(isA<AiConsentDeclinedException>()),
      );
    });
  });

  group('AI content reporting (Play AI-Generated Content & Apple 1.2)', () {
    testWidgets('ReportAiContentButton submits report payload', (tester) async {
      ApiService.setCustomBaseUrl('https://api.test.local');
      String? postedPath;
      String? postedBody;
      ApiService.httpClient = MockClient((req) async {
        postedPath = req.url.path;
        postedBody = req.body;
        return http.Response('{"ok":true,"id":7}', 201);
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: gardropLightTheme(),
          home: const Scaffold(
            body: ReportAiContentButton(
              feature: 'mannequin',
              contentSnippet: 'test snippet',
            ),
          ),
        ),
      );

      await tester.tap(find.text('Sonucu Bildir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bildir'));
      await tester.pumpAndSettle();

      expect(postedPath, '/api/ai/report');
      expect(postedBody, contains('"feature":"mannequin"'));
      expect(postedBody, contains('"contentSnippet":"test snippet"'));
      expect(find.text('Geri bildirimin iletildi, teşekkürler.'), findsOneWidget);
    });
  });

  group('SettingsScreen compliance rows', () {
    testWidgets('renders subscription management, AI consent toggle, and support contact', (
      tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => AuthProvider(
                initialAuthenticated: true,
                initialUid: 'uid-compliance',
              ),
            ),
            ChangeNotifierProvider(create: (_) => BillingProvider()),
            ChangeNotifierProvider(create: (_) => WardrobeProvider()),
            ChangeNotifierProvider(create: (_) => OutfitProvider()),
            ChangeNotifierProvider(create: (_) => CalendarProvider()),
            ChangeNotifierProvider(create: (_) => CustomTagsProvider()),
            ChangeNotifierProvider(create: (_) => ProfileProvider()),
          ],
          child: MaterialApp(
            theme: gardropLightTheme(),
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Aboneliği Yönet'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Aboneliği Yönet'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Yapay Zeka Veri İzni'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Yapay Zeka Veri İzni'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Destek & İletişim'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Destek & İletişim'), findsOneWidget);
      expect(find.text('ruella.app'), findsOneWidget);
      expect(find.text('engineermyusuf@gmail.com'), findsNothing);
    });
  });
}
