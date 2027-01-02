import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'design_system/gardrop_theme.dart';
import 'firebase_options.dart';
import 'l10n/l10n_helper.dart';
import 'providers/auth_provider.dart';
import 'providers/billing_provider.dart';
import 'providers/calendar_provider.dart';
import 'providers/custom_tags_provider.dart';
import 'providers/outfit_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/wardrobe_provider.dart';
import 'screens/add_item/add_item_screen.dart';
import 'screens/admin/admin_dashboard_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding/welcome_onboarding_screen.dart';
import 'screens/outfits/outfits_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/stats/stats_screen.dart';
import 'screens/stylist/stylist_hub_screen.dart';
import 'screens/wardrobe/evaluate_addition_screen.dart';
import 'screens/wardrobe/wardrobe_screen.dart';
import 'services/ai_consent_service.dart';
import 'services/analytics_service.dart';
import 'services/api_service.dart';
import 'services/database_service.dart';
import 'services/share_intent_service.dart';
import 'services/storage_helper.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {}
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (_) {}
  await initLocalStorage();
  await AnalyticsService.initialize();
  final previousFlutterError = FlutterError.onError;
  FlutterError.onError = (details) {
    previousFlutterError?.call(details);
    AnalyticsService.recordError(
      details.exception,
      details.stack,
      fatal: true,
      reason: details.context?.toDescription(),
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AnalyticsService.recordError(error, stack, fatal: true);
    return false;
  };
  final authProvider = AuthProvider();
  await authProvider.initialize();
  await DatabaseService.initialize();
  runApp(GardropApp(authProvider: authProvider));
}

class GardropApp extends StatefulWidget {
  final AuthProvider authProvider;

  const GardropApp({super.key, required this.authProvider});

  @override
  State<GardropApp> createState() => _GardropAppState();
}

class _GardropAppState extends State<GardropApp> with WidgetsBindingObserver {
  final _rootNavigatorKey = GlobalKey<NavigatorState>();
  final _billingProvider = BillingProvider();
  late final GoRouter _router;

  void _openSharedImage(Uint8List bytes, String filename) {
    if (!widget.authProvider.isAuthenticated) {
      ShareIntentService.stashPending(bytes, filename);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final nav = _rootNavigatorKey.currentState;
      if (nav == null) {
        ShareIntentService.stashPending(bytes, filename);
        return;
      }
      nav.push(
        MaterialPageRoute(
          settings: const RouteSettings(name: 'evaluate_addition'),
          builder: (_) => EvaluateAdditionScreen(
            initialImageBytes: bytes,
            initialFilename: filename,
            autoAnalyze: true,
          ),
        ),
      );
    });
  }

  void _onAuthChanged() {
    if (!widget.authProvider.isAuthenticated) {
      _billingProvider.reset();
      AnalyticsService.clearIdentity();
      return;
    }
    final uid = widget.authProvider.uid ?? widget.authProvider.username ?? '';
    AnalyticsService.identify(uid);
    AnalyticsService.syncUserProperties(
      authProvider: widget.authProvider.provider,
    );
    _billingProvider.syncUser(uid);
    final pending = ShareIntentService.takePending();
    if (pending != null) {
      _openSharedImage(pending.bytes, pending.filename);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      AnalyticsService.flush();
    } else if (state == AppLifecycleState.resumed) {
      AnalyticsService.logEvent('app_open', category: 'engagement');
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _router = GoRouter(
      navigatorKey: _rootNavigatorKey,
      observers: [AnalyticsService.routeObserver],
      refreshListenable: widget.authProvider,
      redirect: (context, state) {
        if (kIsWeb) return null;
        final loggedIn = widget.authProvider.isAuthenticated;
        final isAdmin = widget.authProvider.isAdmin;
        final onLogin = state.matchedLocation == '/login';
        final onAdmin = state.matchedLocation == '/admin';
        if (!loggedIn && !onLogin) return '/login';
        if (loggedIn && onAdmin && !isAdmin) return '/wardrobe';
        if (loggedIn && onLogin) {
          return WelcomeOnboardingScreen.hasSeen() ? '/wardrobe' : '/welcome';
        }
        return null;
      },
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/admin',
          builder: (context, state) => const AdminDashboardScreen(),
        ),
        GoRoute(
          path: '/welcome',
          builder: (context, state) => const WelcomeOnboardingScreen(),
        ),
        ShellRoute(
          observers: [AnalyticsRouteObserver()],
          builder: (context, state, child) => HomeShell(child: child),
          routes: [
            GoRoute(path: '/', redirect: (context, state) => '/wardrobe'),
            GoRoute(
              path: '/wardrobe',
              builder: (context, state) => const WardrobeScreen(),
            ),
            GoRoute(
              path: '/outfits',
              builder: (context, state) => const OutfitsScreen(),
            ),
            GoRoute(
              path: '/stylist',
              builder: (context, state) => const StylistHubScreen(),
            ),
            GoRoute(
              path: '/stats',
              builder: (context, state) => const StatsScreen(),
            ),
          ],
        ),
        GoRoute(
          path: '/add',
          builder: (context, state) => const AddItemScreen(),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsScreen(),
        ),
      ],
    );
    widget.authProvider.addListener(_onAuthChanged);
    ApiService.aiConsentGate = ({required bool isBackground}) =>
        AiConsentService.ensureConsent(
          navigatorKey: _rootNavigatorKey,
          isBackground: isBackground,
          onDecision: (granted) async {
            final ctx = _rootNavigatorKey.currentContext;
            if (ctx != null) {
              await ctx.read<ProfileProvider>().setAiConsent(granted);
            }
          },
        );
    ShareIntentService.initialize(_openSharedImage);
    if (widget.authProvider.isAuthenticated) {
      final uid = widget.authProvider.uid ?? widget.authProvider.username ?? '';
      AnalyticsService.identify(uid);
      AnalyticsService.logEvent('app_open', category: 'engagement');
      widget.authProvider.refreshSessionRole();
      _billingProvider.syncUser(uid);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ApiService.aiConsentGate = null;
    widget.authProvider.removeListener(_onAuthChanged);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authed = widget.authProvider.isAuthenticated;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.authProvider),
        ChangeNotifierProvider.value(value: _billingProvider),
        ChangeNotifierProvider(
          create: (_) {
            final p = WardrobeProvider();
            if (authed) p.loadItems();
            return p;
          },
        ),
        ChangeNotifierProvider(
          create: (_) {
            final p = OutfitProvider();
            if (authed) p.loadOutfits();
            return p;
          },
        ),
        ChangeNotifierProvider(
          create: (_) {
            final p = CalendarProvider();
            if (authed) p.loadEntries();
            return p;
          },
        ),
        ChangeNotifierProvider(
          create: (_) {
            final p = CustomTagsProvider();
            if (authed) p.load();
            return p;
          },
        ),
        ChangeNotifierProvider(
          create: (_) {
            final p = ProfileProvider();
            if (authed) p.load();
            return p;
          },
        ),
      ],
      child: Consumer<ProfileProvider>(
        builder: (context, profile, _) {
          final explicit = profile.explicitLocale;
          if (explicit != null) {
            AppLocale.syncResolved(explicit);
          }
          return MaterialApp.router(
            title: 'Ruella',
            debugShowCheckedModeBanner: false,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: const [Locale('en'), Locale('tr')],
            locale: explicit,
            localeResolutionCallback: (deviceLocale, supported) {
              final resolved =
                  (deviceLocale?.languageCode.toLowerCase() == 'tr')
                      ? const Locale('tr')
                      : const Locale('en');
              AppLocale.syncResolved(resolved);
              return resolved;
            },
            theme: gardropLightTheme(candlelight: profile.useCandlelight),
            darkTheme: gardropDarkTheme(),
            themeMode: ThemeMode.system,
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
