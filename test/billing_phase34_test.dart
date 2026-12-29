import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:gardrop/design_system/gardrop_theme.dart';
import 'package:gardrop/providers/auth_provider.dart';
import 'package:gardrop/providers/billing_provider.dart';
import 'package:gardrop/providers/profile_provider.dart';
import 'package:gardrop/screens/add_item/bulk_upload_screen.dart';
import 'package:gardrop/screens/admin/admin_dashboard_screen.dart';
import 'package:gardrop/services/api_service.dart';
import 'package:gardrop/widgets/billing/credit_packs_sheet.dart';
import 'package:gardrop/widgets/billing/ruella_plus_sheet.dart';

void main() {
  test('BillingProvider parses status JSON accurately', () {
    final bp = BillingProvider();
    bp.applyStatusMap({
      'plan': 'free',
      'enforcementMode': 'on',
      'monthlyCredits': 0,
      'packCredits': 6,
      'totalCredits': 6,
      'welcomeStage': 2,
      'itemsNeededForBonus': 0,
      'bulkUploadAllowed': false,
      'quotas': {
        'autoFill': {
          'used': 3,
          'limit': 10,
          'remaining': 7,
          'resetsAt': '2027-01-01T00:00:00Z',
        },
      },
    });

    expect(bp.isPlus, isFalse);
    expect(bp.isEnforced, isTrue);
    expect(bp.packCredits, 6);
    expect(bp.totalCredits, 6);
    expect(bp.welcomeStage, 2);
    expect(bp.autoFillRemaining, 7);
    expect(bp.autoFillLimit, 10);
    expect(bp.bulkUploadAllowed, isFalse);
  });

  test('ApiService.parseBillingException maps 402/403/429', () {
    final ins = ApiService.parseBillingException(
      402,
      '{"code":"insufficient_credits","required":2,"balance":1}',
    );
    expect(ins?.kind, BillingErrorKind.insufficientCredits);
    expect(ins?.requiredCredits, 2);
    expect(ins?.balance, 1);

    final plus = ApiService.parseBillingException(
      403,
      '{"code":"plus_required","feature":"bulk_upload"}',
    );
    expect(plus?.kind, BillingErrorKind.plusRequired);
    expect(plus?.feature, 'bulk_upload');

    final quota = ApiService.parseBillingException(
      429,
      '{"code":"quota_exceeded","bucket":"auto_fill","limit":10,"resetsAt":"2027-01-01T00:00:00Z"}',
    );
    expect(quota?.kind, BillingErrorKind.quotaExceeded);
    expect(quota?.bucket, 'auto_fill');
    expect(quota?.limit, 10);
  });

  testWidgets('RuellaPlusSheet renders toggle, restore and legal links', (
    tester,
  ) async {
    final bp = BillingProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: bp,
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: const Scaffold(body: RuellaPlusSheet(highlightFeature: 'bulk_upload')),
        ),
      ),
    );
    expect(find.text('Ruella Plus'), findsWidgets);
    expect(find.text('Satın Alımları Geri Yükle'), findsOneWidget);
    expect(find.text('Kullanım Koşulları'), findsOneWidget);
    expect(find.text('Gizlilik Politikası'), findsOneWidget);

    await tester.tap(find.text('Aylık'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ruella Plus Aylık Başlat'), findsOneWidget);
  });

  testWidgets('CreditPacksSheet renders 20/60/150 Kredi packs', (tester) async {
    final bp = BillingProvider()
      ..applyStatusMap({
        'plan': 'free',
        'enforcementMode': 'on',
        'monthlyCredits': 4,
        'packCredits': 12,
        'totalCredits': 16,
      });

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: bp,
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: const Scaffold(body: CreditPacksSheet(requiredCredits: 2)),
        ),
      ),
    );
    expect(find.textContaining('20 Kredi'), findsOneWidget);
    expect(find.textContaining('60 Kredi'), findsOneWidget);
    expect(find.textContaining('150 Kredi'), findsOneWidget);
    expect(find.textContaining('süresi dolmaz'), findsOneWidget);
  });

  testWidgets('BulkUploadScreen shows 1 Kredi per photo label', (tester) async {
    final bp = BillingProvider()
      ..applyStatusMap({
        'plan': 'plus',
        'enforcementMode': 'on',
        'monthlyCredits': 30,
        'packCredits': 0,
        'totalCredits': 30,
        'bulkUploadAllowed': true,
      });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: bp),
          ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ],
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: const BulkUploadScreen(),
        ),
      ),
    );
    expect(find.textContaining('1 Kredi / fotoğraf'), findsOneWidget);
    expect(find.textContaining('Bakiyen: 30 Kredi'), findsOneWidget);
  });

  testWidgets('AdminDashboardScreen renders billing liability card', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(
          initialAuthenticated: true,
          initialIsAdmin: true,
          initialUid: 'admin-1',
        ),
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: AdminDashboardScreen(
            usageLoader: ({String range = 'month', String? month}) async => {
              'range': 'month',
              'month': '2026-12',
              'periodLabel': '2026-12',
              'pricingVersion': '2026-12-v1',
              'availableMonths': ['2026-12'],
              'summary': {
                'totalCostMicros': 150000,
                'totalCostUsd': 0.15,
                'totalCalls': 10,
                'errorCalls': 0,
                'activeUsers': 2,
                'totalImages': 2,
              },
              'billing': {
                'enforcementMode': 'shadow',
                'activePlusUsers': 3,
                'complimentaryPlusUsers': 2,
                'totalCreditLiabilityCount': 120,
                'creditLiabilityUsd': 4.56,
                'dailyBudgetUsd': 25.0,
                'todaySpendUsd': 0.15,
              },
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
    expect(find.text('ABONELİK & KREDİ YÜKÜMLÜLÜĞÜ'), findsOneWidget);
    expect(find.text('3 Plus (+2 hediye)'), findsOneWidget);
    expect(find.textContaining('120 Kredi'), findsOneWidget);
  });

  test('BillingProvider recognizes hidden unlimited tier', () {
    final bp = BillingProvider()
      ..applyStatusMap({
        'plan': 'unlimited',
        'enforcementMode': 'on',
        'isUnlimited': true,
        'bulkUploadAllowed': true,
        'totalCredits': 0,
      });
    expect(bp.isUnlimited, isTrue);
    expect(bp.isPlus, isTrue);
    expect(bp.bulkUploadAllowed, isTrue);
  });

  testWidgets('Public sheets never mention Unlimited', (tester) async {
    final bp = BillingProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: bp,
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  RuellaPlusSheet(),
                  CreditPacksSheet(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('Unlimited'), findsNothing);
    expect(find.textContaining('Sınırsız AI Stilist'), findsOneWidget);
  });

  testWidgets('BulkUploadScreen hides credit subtitle for Unlimited', (
    tester,
  ) async {
    final bp = BillingProvider()
      ..applyStatusMap({
        'plan': 'unlimited',
        'enforcementMode': 'on',
        'isUnlimited': true,
        'bulkUploadAllowed': true,
      });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: bp),
          ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ],
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: const BulkUploadScreen(),
        ),
      ),
    );
    expect(find.textContaining('1 Kredi / fotoğraf'), findsNothing);
    expect(
      find.text('Her fotoğrafı temiz stüdyo arka planına dönüştürür'),
      findsOneWidget,
    );
  });

  testWidgets('AdminDashboardScreen displays Unlimited count when present', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(
          initialAuthenticated: true,
          initialIsAdmin: true,
          initialUid: 'admin-1',
        ),
        child: MaterialApp(
          theme: gardropLightTheme(),
          home: AdminDashboardScreen(
            usageLoader: ({String range = 'month', String? month}) async => {
              'range': 'month',
              'month': '2026-12',
              'periodLabel': '2026-12',
              'pricingVersion': '2026-12-v1',
              'availableMonths': ['2026-12'],
              'summary': {
                'totalCostMicros': 0,
                'totalCostUsd': 0,
                'totalCalls': 0,
                'errorCalls': 0,
                'activeUsers': 2,
                'totalImages': 0,
              },
              'billing': {
                'enforcementMode': 'shadow',
                'activePlusUsers': 0,
                'complimentaryPlusUsers': 0,
                'unlimitedUsers': 2,
                'totalCreditLiabilityCount': 0,
                'creditLiabilityUsd': 0,
                'dailyBudgetUsd': 25.0,
                'todaySpendUsd': 0,
              },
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
    expect(find.textContaining('2 Unlimited'), findsOneWidget);
  });
}
