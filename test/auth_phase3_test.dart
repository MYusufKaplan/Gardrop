import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'package:gardrop/design_system/gardrop_theme.dart';
import 'package:gardrop/providers/auth_provider.dart';
import 'package:gardrop/providers/calendar_provider.dart';
import 'package:gardrop/providers/custom_tags_provider.dart';
import 'package:gardrop/providers/outfit_provider.dart';
import 'package:gardrop/providers/profile_provider.dart';
import 'package:gardrop/providers/wardrobe_provider.dart';
import 'package:gardrop/screens/auth/login_screen.dart';
import 'package:gardrop/screens/settings/settings_screen.dart';
import 'package:gardrop/services/api_service.dart';

void main() {
  group('ApiService Firebase token refresh & deleteAccount', () {
    tearDown(() {
      ApiService.httpClient = null;
      ApiService.tokenProvider = null;
      ApiService.onUnauthorized = null;
      ApiService.setAuthToken(null);
      ApiService.setCustomBaseUrl(null);
    });

    test('retries once with forceRefresh on 401 before succeeding', () async {
      ApiService.setCustomBaseUrl('https://api.test.local');
      final refreshFlags = <bool>[];
      ApiService.tokenProvider = ({bool forceRefresh = false}) async {
        refreshFlags.add(forceRefresh);
        return forceRefresh ? 'fresh-token-2' : 'stale-token-1';
      };

      final seenAuth = <String?>[];
      ApiService.httpClient = MockClient((req) async {
        seenAuth.add(req.headers['Authorization']);
        if (seenAuth.length == 1) {
          return http.Response('{"error":"expired"}', 401);
        }
        return http.Response(
          json.encode({
            'uid': 'uid-123',
            'user': 'uid-123',
            'displayName': 'Yüsra',
            'email': 'yusra@example.com',
            'provider': 'google.com',
            'isAdmin': false,
          }),
          200,
        );
      });

      final info = await ApiService.fetchSessionInfo();
      expect(info, isNotNull);
      expect(info!.uid, 'uid-123');
      expect(info.displayName, 'Yüsra');
      expect(refreshFlags, [false, true]);
      expect(seenAuth, ['Bearer stale-token-1', 'Bearer fresh-token-2']);
    });

    test('deleteAccount sends DELETE /api/account with X-Confirm-Delete', () async {
      ApiService.setCustomBaseUrl('https://api.test.local');
      ApiService.setAuthToken('valid-token');
      String? method;
      String? path;
      String? confirm;

      ApiService.httpClient = MockClient((req) async {
        method = req.method;
        path = req.url.path;
        confirm = req.headers['X-Confirm-Delete'];
        return http.Response('{"ok":true,"deleted":true}', 200);
      });

      await ApiService.deleteAccount();
      expect(method, 'DELETE');
      expect(path, '/api/account');
      expect(confirm, 'DELETE');
    });
  });

  group('LoginScreen social auth', () {
    testWidgets('renders Google Sign-In and legal links with no password form', (
      tester,
    ) async {
      var googleCalled = false;
      final auth = AuthProvider(
        initialAuthenticated: false,
        onGoogleSignIn: () async {
          googleCalled = true;
          return false;
        },
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider(create: (_) => WardrobeProvider()),
            ChangeNotifierProvider(create: (_) => OutfitProvider()),
            ChangeNotifierProvider(create: (_) => CalendarProvider()),
            ChangeNotifierProvider(create: (_) => CustomTagsProvider()),
            ChangeNotifierProvider(create: (_) => ProfileProvider()),
          ],
          child: MaterialApp(
            theme: gardropLightTheme(),
            home: const LoginScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('google_signin_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('apple_signin_button')), findsNothing);
      expect(find.text('Gizlilik Politikası'), findsOneWidget);
      expect(find.text('Kullanım Koşulları'), findsOneWidget);
      expect(find.text('ŞİFRE'), findsNothing);
      expect(find.text('KULLANICI ADI'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('google_signin_button')));
      await tester.pump();
      expect(googleCalled, isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('renders Apple Sign-In button on iOS', (tester) async {
      final auth = AuthProvider(initialAuthenticated: false);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider(create: (_) => WardrobeProvider()),
            ChangeNotifierProvider(create: (_) => OutfitProvider()),
            ChangeNotifierProvider(create: (_) => CalendarProvider()),
            ChangeNotifierProvider(create: (_) => CustomTagsProvider()),
            ChangeNotifierProvider(create: (_) => ProfileProvider()),
          ],
          child: MaterialApp(
            theme: gardropLightTheme(),
            home: const LoginScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('apple_signin_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('google_signin_button')), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('SettingsScreen account deletion UI', () {
    testWidgets('runs 2-step confirmation before calling deleteAccount', (
      tester,
    ) async {
      var deleted = false;
      final auth = AuthProvider(
        initialAuthenticated: true,
        initialUid: 'uid-99',
        initialDisplayName: 'Yüsra',
        initialEmail: 'yusra@example.com',
        initialProvider: 'google.com',
        onDeleteAccount: () async {
          deleted = true;
        },
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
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

      expect(find.text('Yüsra'), findsOneWidget);
      expect(find.text('Hesabımı Sil'), findsOneWidget);

      await tester.tap(find.text('Hesabımı Sil'));
      await tester.pumpAndSettle();
      expect(find.text('Hesabını silmek istiyor musun?'), findsOneWidget);
      expect(deleted, isFalse);

      await tester.tap(find.text('Devam Et'));
      await tester.pumpAndSettle();
      expect(find.text('Son onay'), findsOneWidget);

      final confirmBtn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Hesabımı Kalıcı Olarak Sil'),
      );
      expect(confirmBtn.onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'SİL');
      await tester.pump();
      expect(deleted, isFalse);

      await tester.tap(find.text('Hesabımı Kalıcı Olarak Sil'));
      await tester.pumpAndSettle();
      expect(deleted, isTrue);
      expect(auth.isAuthenticated, isFalse);
    });

    testWidgets('shows admin dashboard shortcut only for admin users', (
      tester,
    ) async {
      Widget wrap(AuthProvider auth) => MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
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
      );

      await tester.pumpWidget(
        wrap(
          AuthProvider(
            initialAuthenticated: true,
            initialUid: 'uid-regular',
            initialIsAdmin: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Yönetim Paneli (AI Maliyet)'), findsNothing);

      await tester.pumpWidget(
        wrap(
          AuthProvider(
            initialAuthenticated: true,
            initialUid: 'uid-admin',
            initialIsAdmin: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Yönetim Paneli (AI Maliyet)'), findsOneWidget);
    });
  });
}
