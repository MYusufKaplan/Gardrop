import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'package:gardrop/design_system/gardrop_theme.dart';
import 'package:gardrop/providers/auth_provider.dart';
import 'package:gardrop/providers/billing_provider.dart';
import 'package:gardrop/providers/calendar_provider.dart';
import 'package:gardrop/providers/custom_tags_provider.dart';
import 'package:gardrop/providers/outfit_provider.dart';
import 'package:gardrop/providers/profile_provider.dart';
import 'package:gardrop/providers/wardrobe_provider.dart';
import 'package:gardrop/screens/admin/admin_dashboard_screen.dart';
import 'package:gardrop/screens/settings/settings_screen.dart';
import 'package:gardrop/services/analytics_service.dart';
import 'package:gardrop/services/api_service.dart';

void main() {
  tearDown(() async {
    AnalyticsService.disposeForTesting();
    await AnalyticsService.setEnabled(true);
    ApiService.httpClient = null;
    ApiService.setCustomBaseUrl(null);
  });

  group('AnalyticsService sanitization & opt-out', () {
    test('strips PII keys and converts booleans to 1/0', () {
      final clean = AnalyticsService.sanitizeParams({
        'category': 'Üst Giyim',
        'is_wishlist': true,
        'has_price': false,
        'count': 3,
        'email': 'nope@example.com',
        'password': 'secret',
        'token': 'tok',
        'notes': 'private',
        'utterance': 'voice text',
      });
      expect(clean['category'], 'Üst Giyim');
      expect(clean['is_wishlist'], 1);
      expect(clean['has_price'], 0);
      expect(clean['count'], 3);
      expect(clean.containsKey('email'), isFalse);
      expect(clean.containsKey('password'), isFalse);
      expect(clean.containsKey('token'), isFalse);
      expect(clean.containsKey('notes'), isFalse);
      expect(clean.containsKey('utterance'), isFalse);
    });

    test('suppresses events when opted out', () async {
      final seen = <String>[];
      AnalyticsService.testEventHook = (name, category, params) {
        seen.add(name);
      };

      AnalyticsService.logEvent('item_added', category: 'wardrobe');
      expect(seen, ['item_added']);

      await AnalyticsService.setEnabled(false);
      AnalyticsService.logEvent('outfit_created', category: 'outfit');
      expect(seen, ['item_added']);
    });

    test('AnalyticsRouteObserver normalizes routes cleanly', () {
      expect(AnalyticsRouteObserver.normalizeRouteName('/wardrobe'), 'wardrobe');
      expect(
        AnalyticsRouteObserver.normalizeRouteName('/stylist?tab=1'),
        'stylist_hub',
      );
      expect(AnalyticsRouteObserver.normalizeRouteName('/add'), 'add_item');
      expect(
        AnalyticsRouteObserver.normalizeRouteName('/welcome'),
        'onboarding',
      );
      expect(
        AnalyticsRouteObserver.normalizeRouteName('/admin'),
        'admin_dashboard',
      );
      expect(AnalyticsRouteObserver.normalizeRouteName('/'), isNull);
    });
  });

  group('ProfileProvider & SettingsScreen analytics opt-out', () {
    test('setAnalyticsOptOut updates AnalyticsService and sends PUT /api/profile', () async {
      ApiService.setCustomBaseUrl('https://api.test.local');
      String? putBody;
      ApiService.httpClient = MockClient((req) async {
        putBody = req.body;
        return http.Response(
          json.encode({
            'user': 'u1',
            'gender': 'women',
            'aiConsent': '',
            'analyticsOptOut': true,
            'isAdmin': false,
          }),
          200,
        );
      });

      final profile = ProfileProvider();
      await profile.setAnalyticsOptOut(true);

      expect(profile.analyticsOptOut, isTrue);
      expect(AnalyticsService.isOptedOut, isTrue);
      expect(putBody, contains('"analyticsOptOut":true'));
    });

    testWidgets('SettingsScreen displays analytics opt-out switch', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => AuthProvider(
                initialAuthenticated: true,
                initialUid: 'u-settings',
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
        find.text('Kullanım Analitiği ve Hata Raporları'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Kullanım Analitiği ve Hata Raporları'),
        findsOneWidget,
      );
    });
  });

  group('AdminDashboardScreen new analytics tabs', () {
    Map<String, dynamic> mockUsage() => {
      'range': 'month',
      'month': '2027-01',
      'periodLabel': '2027-01',
      'pricingVersion': '2026-12-v1',
      'availableMonths': ['2027-01'],
      'summary': {'totalCostMicros': 0, 'totalCostUsd': 0, 'totalCalls': 0},
      'byUser': const [],
      'byFeature': const [],
      'daily': const [],
      'recent': const [],
    };

    Map<String, dynamic> mockAnalytics() => {
      'range': 'month',
      'month': '2027-01',
      'ga4': {'configured': true, 'measurementId': 'G-LIVE1234'},
      'overview': {'dau': 4, 'wau': 12, 'mau': 25, 'stickinessPct': 16},
      'dailyActivity': [
        {'date': '2027-01-01', 'dau': 3},
        {'date': '2027-01-02', 'dau': 4},
      ],
      'featureAdoption': [
        {
          'feature': 'item_added',
          'category': 'wardrobe',
          'events': 18,
          'uniqueUsers': 9,
          'adoptionPct': 36,
          'eventsPerUser': 2.0,
        },
      ],
      'topScreens': [
        {'screen': 'wardrobe', 'views': 44, 'uniqueUsers': 11},
      ],
      'platforms': [
        {'key': 'ios', 'uniqueUsers': 8, 'events': 60},
      ],
      'locales': [
        {'key': 'tr', 'uniqueUsers': 7, 'events': 50},
      ],
      'activationFunnel': [
        {'step': 1, 'label': 'Kayıt Oldu', 'users': 25, 'pctOfTotal': 100},
        {'step': 2, 'label': '1+ Parça Ekledi', 'users': 18, 'pctOfTotal': 72},
      ],
      'cohorts': [
        {'week': '2026-12-28', 'size': 10, 'd1Pct': 60, 'd7Pct': null, 'd14Pct': null, 'd30Pct': null},
      ],
      'landingFunnel': {
        'uniqueVisitors': 40,
        'storyStarted': 30,
        'storyCompleted': 18,
        'completionRatePct': 60,
        'appStoreClicks': 7,
        'webAppClicks': 5,
      },
      'monetizationFunnel': {
        'paywallViews': 9,
        'quotaHits': 3,
        'checkoutStarts': 2,
        'purchases': 1,
      },
      'errorSummary': [
        {
          'errorType': 'StateError',
          'platform': 'ios',
          'screen': 'stats',
          'count': 2,
          'fatalCount': 0,
        },
      ],
      'recentErrors': [
        {
          'errorType': 'StateError',
          'platform': 'ios',
          'screen': 'stats',
          'message': 'sample diagnostic',
        },
      ],
    };

    testWidgets('renders Ürün, Huniler, and Hatalar sections cleanly', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: AuthProvider(),
          child: MaterialApp(
            theme: gardropLightTheme(),
            home: AdminDashboardScreen(
              usageLoader: ({range = 'month', month}) async => mockUsage(),
              analyticsLoader: ({range = 'month', month}) async =>
                  mockAnalytics(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ürün'));
      await tester.pumpAndSettle();
      expect(find.text('25 MAU'), findsOneWidget);
      expect(find.text('GA4 · G-LIVE1234'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('item_added'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('item_added'), findsOneWidget);

      await tester.tap(find.text('Huniler'));
      await tester.pumpAndSettle();
      expect(find.text('AKTİVASYON HUNİSİ'), findsOneWidget);
      expect(find.text('1. Kayıt Oldu'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('2026-12-28 (10)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('2026-12-28 (10)'), findsOneWidget);

      await tester.tap(find.text('Hatalar'));
      await tester.pumpAndSettle();
      expect(find.text('GRUPLANMIŞ HATALAR'), findsOneWidget);
      expect(find.text('sample diagnostic'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
