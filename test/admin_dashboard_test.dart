import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:gardrop/design_system/gardrop_theme.dart';
import 'package:gardrop/providers/auth_provider.dart';
import 'package:gardrop/screens/admin/admin_dashboard_screen.dart';

Map<String, dynamic> _mockUsage() => {
  'range': 'month',
  'month': '2026-12',
  'periodLabel': '2026-12',
  'pricingVersion': '2026-12-v1',
  'availableMonths': ['2026-12', '2026-11'],
  'summary': {
    'totalCostMicros': 1480000,
    'totalCostUsd': 1.48,
    'totalCalls': 52,
    'errorCalls': 1,
    'activeUsers': 2,
    'totalImages': 18,
  },
  'byUser': [
    {
      'owner': 'yusra',
      'costMicros': 1240000,
      'costUsd': 1.24,
      'calls': 44,
      'images': 15,
      'topFeature': 'mannequin',
      'features': [
        {'feature': 'mannequin', 'calls': 10, 'costUsd': 0.67},
        {'feature': 'touch_up', 'calls': 5, 'costUsd': 0.17},
      ],
    },
    {
      'owner': 'yusuf',
      'costMicros': 240000,
      'costUsd': 0.24,
      'calls': 8,
      'images': 3,
      'topFeature': 'wardrobe_fit_check',
      'features': [
        {'feature': 'wardrobe_fit_check', 'calls': 8, 'costUsd': 0.24},
      ],
    },
  ],
  'byFeature': [
    {
      'feature': 'mannequin',
      'model': 'gemini-3.1-flash-image',
      'calls': 10,
      'costMicros': 670000,
      'costUsd': 0.67,
      'avgCostMicros': 67000,
      'avgLatencyMs': 4100,
      'images': 10,
    },
  ],
  'daily': [
    {'date': '2026-12-27', 'calls': 20, 'costMicros': 580000, 'costUsd': 0.58},
    {'date': '2026-12-28', 'calls': 32, 'costMicros': 900000, 'costUsd': 0.90},
  ],
  'recent': [
    {
      'id': 1,
      'owner': 'yusra',
      'feature': 'mannequin',
      'model': 'gemini-3.1-flash-image',
      'status': 'ok',
      'costUsd': 0.067,
      'tokens': 2240,
      'latencyMs': 3900,
    },
  ],
};

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'AdminDashboardScreen renders metrics, expands user breakdown (dark=$dark)',
      (tester) async {
        await tester.pumpWidget(
          ChangeNotifierProvider<AuthProvider>.value(
            value: AuthProvider(),
            child: MaterialApp(
              theme: dark ? gardropDarkTheme() : gardropLightTheme(),
              home: AdminDashboardScreen(
                usageLoader: ({range = 'month', month}) async => _mockUsage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ruella · Maliyet'), findsOneWidget);
        expect(find.text('\$1.48'), findsOneWidget);

        // Expand yusra row to reveal per-feature breakdown
        await tester.scrollUntilVisible(
          find.text('yusra'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('yusra'), findsOneWidget);
        await tester.tap(find.text('yusra'));
        await tester.pumpAndSettle();
        expect(find.text('mannequin · 10 çağrı'), findsOneWidget);
        expect(find.text('touch_up · 5 çağrı'), findsOneWidget);

        // Scroll down to verify lazy ListView sections below the fold
        await tester.scrollUntilVisible(
          find.text('ÖZELLİK DAĞILIMI'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('ÖZELLİK DAĞILIMI'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('SON ÇAĞRILAR'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('SON ÇAĞRILAR'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('AdminDashboardScreen renders empty state cleanly', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: AuthProvider(),
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: AdminDashboardScreen(
            usageLoader: ({range = 'month', month}) async => {
              'range': 'month',
              'month': '2026-12',
              'periodLabel': '2026-12',
              'pricingVersion': '2026-12-v1',
              'availableMonths': ['2026-12'],
              'summary': {'totalCostMicros': 0, 'totalCostUsd': 0, 'totalCalls': 0},
              'byUser': const [],
              'byFeature': const [],
              'daily': const [],
              'recent': const [],
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('\$0.00'), findsOneWidget);
    expect(find.text('Bu dönemde henüz AI harcaması yok.'), findsOneWidget);
    expect(find.text('Henüz kullanıcı bazlı AI kaydı yok.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
