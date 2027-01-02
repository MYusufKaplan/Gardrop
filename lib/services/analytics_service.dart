import 'dart:async';
import 'dart:math';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../l10n/l10n_helper.dart';
import 'api_service.dart';
import 'storage_helper.dart';
import 'web_gtag_helper.dart';

/// Privacy-first multi-pillar analytics facade:
/// 1) GA4 / Firebase Analytics (no IDFA/ATT, no AD_ID, no ad personalization)
/// 2) Firebase Crashlytics (iOS/Android) + cross-platform `client_errors` queue
/// 3) First-party product analytics batch queue -> POST /api/analytics/events
class AnalyticsService {
  static const _optOutKey = 'ruella_analytics_opt_out';
  static const _anonIdKey = 'ruella_analytics_anon_id';
  static const _appVersion = '1.0.1+2';
  static const _maxQueueSize = 200;
  static const _maxErrorQueueSize = 50;

  static final RegExp _eventNameRe = RegExp(r'^[a-z][a-z0-9_]{0,63}$');
  static const Set<String> _forbiddenKeys = {
    'email',
    'password',
    'token',
    'authorization',
    'phone',
    'name',
    'displayname',
    'display_name',
    'notes',
    'utterance',
    'prompt',
    'cookie',
    'secret',
  };

  static bool _initialized = false;
  static bool _flushing = false;
  static Timer? _flushTimer;
  static String? _uid;
  static String _sessionId = _newId();
  static String _anonId = '';
  static String _currentScreen = '';
  static DateTime? _screenEnteredAt;
  static Map<String, String> _utm = const {};

  static final List<Map<String, dynamic>> _eventQueue = [];
  static final List<Map<String, dynamic>> _errorQueue = [];

  static final AnalyticsRouteObserver routeObserver = AnalyticsRouteObserver();

  @visibleForTesting
  static void Function(
    String name,
    String category,
    Map<String, Object> params,
  )? testEventHook;

  @visibleForTesting
  static void Function(Object error, {bool fatal, String? screen})?
      testErrorHook;

  static String _newId() {
    final rand = Random();
    final ts = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final suffix = List.generate(
      8,
      (_) => rand.nextInt(36).toRadixString(36),
    ).join();
    return '$ts-$suffix';
  }

  static String get platformName {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.windows => 'windows',
      TargetPlatform.linux => 'linux',
      TargetPlatform.fuchsia => 'fuchsia',
    };
  }

  static bool get _isMobileNative =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  static bool get _firebaseReady => Firebase.apps.isNotEmpty;

  static bool get _useRuntimeWebGtag => kIsWeb && hasRuntimeGtag();

  static bool get isOptedOut => readLocalValue(_optOutKey) == 'true';

  static bool get isEnabled => !isOptedOut;

  static String get currentScreen => _currentScreen;

  static String get _ensureAnonId {
    if (_anonId.isNotEmpty) return _anonId;
    if (kIsWeb) {
      final landingAnon = readWebAnonId();
      if (landingAnon.isNotEmpty) {
        _anonId = landingAnon;
        return _anonId;
      }
    }
    final stored = readLocalValue(_anonIdKey)?.trim() ?? '';
    if (stored.isNotEmpty) {
      _anonId = stored;
      return _anonId;
    }
    _anonId = _newId();
    writeLocalValue(_anonIdKey, _anonId);
    return _anonId;
  }

  /// Initializes Firebase Analytics consent defaults, Crashlytics (mobile),
  /// UTM attribution (web), and starts the background batch flush timer.
  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    _sessionId = _newId();
    final enabled = isEnabled;

    if (kIsWeb) {
      _utm = readLandingUtmCookie();
      if (_utm.isEmpty) {
        final ref = readWebReferrer();
        if (ref.isNotEmpty) {
          _utm = {'referrer': ref};
        }
      }
      setRuntimeGtagDisabled(!enabled);
    }

    if (_firebaseReady) {
      try {
        await FirebaseAnalytics.instance.setConsent(
          adStorageConsentGranted: false,
          adUserDataConsentGranted: false,
          adPersonalizationSignalsConsentGranted: false,
          analyticsStorageConsentGranted: enabled,
        );
        await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(enabled);
      } catch (_) {}

      if (_isMobileNative) {
        try {
          await FirebaseCrashlytics.instance
              .setCrashlyticsCollectionEnabled(enabled);
        } catch (_) {}
      }
    }

    _flushTimer?.cancel();
    _flushTimer = Timer.periodic(
      const Duration(seconds: 12),
      (_) => flush(),
    );
  }

  @visibleForTesting
  static void disposeForTesting() {
    _flushTimer?.cancel();
    _flushTimer = null;
    _initialized = false;
    _eventQueue.clear();
    _errorQueue.clear();
    _currentScreen = '';
    _screenEnteredAt = null;
    _uid = null;
    testEventHook = null;
    testErrorHook = null;
  }

  /// Persists analytics opt-in/opt-out preference and propagates immediately.
  static Future<void> setEnabled(bool enabled) async {
    writeLocalValue(_optOutKey, enabled ? 'false' : 'true');
    if (!enabled) {
      _eventQueue.clear();
      _errorQueue.clear();
    }
    if (kIsWeb) {
      setRuntimeGtagDisabled(!enabled);
    }
    if (_firebaseReady) {
      try {
        await FirebaseAnalytics.instance.setConsent(
          adStorageConsentGranted: false,
          adUserDataConsentGranted: false,
          adPersonalizationSignalsConsentGranted: false,
          analyticsStorageConsentGranted: enabled,
        );
        await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(enabled);
      } catch (_) {}

      if (_isMobileNative) {
        try {
          await FirebaseCrashlytics.instance
              .setCrashlyticsCollectionEnabled(enabled);
        } catch (_) {}
      }
    }
  }

  static Future<void> identify(String? uid) async {
    final clean = uid?.trim() ?? '';
    _uid = clean.isEmpty ? null : clean;
    if (!isEnabled) return;

    if (_firebaseReady) {
      try {
        await FirebaseAnalytics.instance.setUserId(id: _uid);
      } catch (_) {}
      if (_isMobileNative) {
        try {
          await FirebaseCrashlytics.instance.setUserIdentifier(_uid ?? '');
        } catch (_) {}
      }
    }
    if (_useRuntimeWebGtag) {
      setRuntimeGtagUserId(_uid);
    }
  }

  static Future<void> clearIdentity() async {
    _uid = null;
    _sessionId = _newId();
    if (_firebaseReady) {
      try {
        await FirebaseAnalytics.instance.setUserId(id: null);
      } catch (_) {}
      if (_isMobileNative) {
        try {
          await FirebaseCrashlytics.instance.setUserIdentifier('');
        } catch (_) {}
      }
    }
    if (_useRuntimeWebGtag) {
      setRuntimeGtagUserId(null);
    }
  }

  static Future<void> resetOnAccountDelete() async {
    _eventQueue.clear();
    _errorQueue.clear();
    removeLocalValue(_anonIdKey);
    _anonId = '';
    await clearIdentity();
    if (_firebaseReady) {
      try {
        await FirebaseAnalytics.instance.resetAnalyticsData();
      } catch (_) {}
    }
  }

  static String _bucketCount(int count) {
    if (count <= 0) return '0';
    if (count <= 2) return '1-2';
    if (count <= 9) return '3-9';
    if (count <= 29) return '10-29';
    if (count <= 99) return '30-99';
    return '100+';
  }

  static Future<void> syncUserProperties({
    String? plan,
    String? locale,
    String? gender,
    bool? hijabiMode,
    bool? aiConsent,
    int? wardrobeCount,
    int? outfitCount,
    String? authProvider,
    String? paperTone,
  }) async {
    if (!isEnabled) return;
    final props = <String, String>{};
    if (plan != null && plan.trim().isNotEmpty) {
      props['plan'] = plan.trim().toLowerCase();
    }
    if (locale != null && locale.trim().isNotEmpty) {
      props['app_locale'] = locale.trim().toLowerCase();
    }
    if (gender != null && gender.trim().isNotEmpty) {
      props['style_gender'] = gender.trim().toLowerCase();
    }
    if (hijabiMode != null) {
      props['hijabi_mode'] = hijabiMode ? 'on' : 'off';
    }
    if (aiConsent != null) {
      props['ai_consent'] = aiConsent ? 'granted' : 'declined';
    }
    if (wardrobeCount != null) {
      props['wardrobe_bucket'] = _bucketCount(wardrobeCount);
    }
    if (outfitCount != null) {
      props['outfit_bucket'] = _bucketCount(outfitCount);
    }
    if (authProvider != null && authProvider.trim().isNotEmpty) {
      props['auth_provider'] = authProvider.trim().toLowerCase();
    }
    if (paperTone != null && paperTone.trim().isNotEmpty) {
      props['paper_tone'] = paperTone.trim().toLowerCase();
    }
    if (props.isEmpty) return;

    if (_firebaseReady) {
      for (final entry in props.entries) {
        try {
          await FirebaseAnalytics.instance.setUserProperty(
            name: entry.key,
            value: entry.value,
          );
        } catch (_) {}
      }
      if (_isMobileNative) {
        for (final entry in props.entries) {
          try {
            await FirebaseCrashlytics.instance.setCustomKey(
              entry.key,
              entry.value,
            );
          } catch (_) {}
        }
      }
    }
    if (_useRuntimeWebGtag) {
      setRuntimeGtagUserProperties(props);
    }
  }

  /// Strips PII keys, converts booleans to ints (1/0) for GA4 compatibility,
  /// and caps string lengths so Firebase & Go ingestion share clean payloads.
  @visibleForTesting
  static Map<String, Object> sanitizeParams(Map<String, Object?>? raw) {
    if (raw == null || raw.isEmpty) return <String, Object>{};
    final out = <String, Object>{};
    for (final entry in raw.entries) {
      final key = entry.key.trim().toLowerCase();
      if (key.isEmpty || key.length > 40) continue;
      if (_forbiddenKeys.contains(key)) continue;
      final val = entry.value;
      if (val == null) continue;
      if (val is bool) {
        out[key] = val ? 1 : 0;
      } else if (val is num) {
        if (val.isFinite) out[key] = val;
      } else if (val is String) {
        final trimmed = val.trim();
        out[key] = trimmed.length > 100 ? trimmed.substring(0, 100) : trimmed;
      } else {
        final str = val.toString().trim();
        out[key] = str.length > 100 ? str.substring(0, 100) : str;
      }
    }
    return out;
  }

  static void logEvent(
    String name, {
    String category = 'engagement',
    Map<String, Object?>? params,
    String? screen,
    bool forwardToGa4 = true,
  }) {
    if (!isEnabled) return;
    final cleanName = name.trim().toLowerCase();
    if (!_eventNameRe.hasMatch(cleanName)) return;
    final cleanParams = sanitizeParams(params);
    final effectiveScreen = (screen?.trim().isNotEmpty ?? false)
        ? screen!.trim()
        : _currentScreen;

    testEventHook?.call(cleanName, category, cleanParams);

    // Send to GA4 / Firebase Analytics or runtime web gtag
    if (forwardToGa4) {
      if (_useRuntimeWebGtag) {
        sendRuntimeGtagEvent(cleanName, cleanParams);
      } else if (_firebaseReady) {
        try {
          unawaited(
            FirebaseAnalytics.instance.logEvent(
              name: cleanName,
              parameters: cleanParams.isEmpty ? null : cleanParams,
            ),
          );
        } catch (_) {}
      }
    }

    // Queue for first-party Go/SQLite analytics when initialized
    if (!_initialized) return;
    if (_eventQueue.length >= _maxQueueSize) {
      _eventQueue.removeAt(0);
    }
    _eventQueue.add({
      'eventName': cleanName,
      'category': category.trim().toLowerCase(),
      'anonId': _ensureAnonId,
      'sessionId': _sessionId,
      'platform': platformName,
      'appVersion': _appVersion,
      'locale': AppLocale.isEnglish ? 'en' : 'tr',
      'screen': effectiveScreen,
      'props': cleanParams,
      'utmSource': _utm['utm_source'] ?? '',
      'utmMedium': _utm['utm_medium'] ?? '',
      'utmCampaign': _utm['utm_campaign'] ?? '',
      'referrer': _utm['referrer'] ?? '',
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });
    if (_eventQueue.length >= 20) {
      unawaited(flush());
    }
  }

  static void logScreenView(
    String screenName, {
    String? screenClass,
    int? previousDurationMs,
  }) {
    final clean = screenName.trim();
    if (clean.isEmpty) return;

    final now = DateTime.now();
    int? dwellMs = previousDurationMs;
    if (dwellMs == null && _screenEnteredAt != null && _currentScreen.isNotEmpty) {
      final diff = now.difference(_screenEnteredAt!).inMilliseconds;
      if (diff > 0 && diff < 3600000) {
        dwellMs = diff;
      }
    }
    final prevScreen = _currentScreen;
    _currentScreen = clean;
    _screenEnteredAt = now;

    if (!isEnabled) return;
    if (_firebaseReady && !_useRuntimeWebGtag) {
      try {
        unawaited(
          FirebaseAnalytics.instance.logScreenView(
            screenName: clean,
            screenClass: screenClass ?? clean,
          ),
        );
      } catch (_) {}
    } else if (_useRuntimeWebGtag) {
      sendRuntimeGtagEvent('screen_view', {
        'screen_name': clean,
        'screen_class': screenClass ?? clean,
      });
    }

    logEvent(
      'screen_view',
      category: 'navigation',
      screen: clean,
      forwardToGa4: false,
      params: {
        'screen_name': clean,
        if (prevScreen.isNotEmpty) 'previous_screen': prevScreen,
        'previous_duration_ms': ?dwellMs,
      },
    );
  }

  /// Records a GA4 purchase event alongside standard Ruella telemetry.
  static void logPurchase({
    required String productId,
    double? value,
    String? currency,
  }) {
    if (!isEnabled) return;
    final sendStructuredGa4Purchase =
        value != null && currency != null && _firebaseReady && !_useRuntimeWebGtag;
    logEvent(
      'purchase',
      category: 'billing',
      forwardToGa4: !sendStructuredGa4Purchase,
      params: {
        'product_id': productId,
        if (value != null && value.isFinite) 'value': value,
        if (currency != null && currency.isNotEmpty) 'currency': currency,
      },
    );
    if (sendStructuredGa4Purchase) {
      try {
        unawaited(
          FirebaseAnalytics.instance.logPurchase(
            currency: currency,
            value: value,
            items: [
              AnalyticsEventItem(itemId: productId, itemName: productId),
            ],
          ),
        );
      } catch (_) {}
    }
  }

  static void recordError(
    Object error,
    StackTrace? stack, {
    bool fatal = false,
    String? screen,
    String? reason,
  }) {
    if (!isEnabled) return;
    final effectiveScreen = (screen?.trim().isNotEmpty ?? false)
        ? screen!.trim()
        : _currentScreen;
    testErrorHook?.call(error, fatal: fatal, screen: effectiveScreen);

    if (_isMobileNative && _firebaseReady) {
      try {
        unawaited(
          FirebaseCrashlytics.instance.recordError(
            error,
            stack,
            fatal: fatal,
            reason: reason,
          ),
        );
      } catch (_) {}
    }

    final errorType = error.runtimeType.toString();
    final msg = (reason != null && reason.isNotEmpty ? '$reason: ' : '') +
        error.toString();
    final stackStr = stack?.toString() ?? '';

    logEvent(
      'app_error',
      category: 'error',
      screen: effectiveScreen,
      params: {'error_type': errorType, 'fatal': fatal},
    );

    if (!_initialized) return;
    if (_errorQueue.length >= _maxErrorQueueSize) {
      _errorQueue.removeAt(0);
    }
    _errorQueue.add({
      'platform': platformName,
      'appVersion': _appVersion,
      'screen': effectiveScreen,
      'errorType': errorType.length > 80 ? errorType.substring(0, 80) : errorType,
      'message': msg.length > 500 ? msg.substring(0, 500) : msg,
      'stackSnippet':
          stackStr.length > 2000 ? stackStr.substring(0, 2000) : stackStr,
      'fatal': fatal,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// Sends buffered events and client errors to the Go backend. Never throws.
  static Future<void> flush() async {
    if (!_initialized || _flushing || !isEnabled) return;
    if (_eventQueue.isEmpty && _errorQueue.isEmpty) return;

    _flushing = true;
    final eventsBatch = _eventQueue.take(50).toList(growable: false);
    final errorsBatch = _errorQueue.take(10).toList(growable: false);
    try {
      final ok = await ApiService.sendAnalyticsBatch(
        events: eventsBatch,
        errors: errorsBatch,
      );
      if (ok) {
        if (eventsBatch.isNotEmpty && _eventQueue.length >= eventsBatch.length) {
          _eventQueue.removeRange(0, eventsBatch.length);
        } else {
          _eventQueue.clear();
        }
        if (errorsBatch.isNotEmpty && _errorQueue.length >= errorsBatch.length) {
          _errorQueue.removeRange(0, errorsBatch.length);
        } else {
          _errorQueue.clear();
        }
      }
    } catch (_) {
      // Keep buffered items for next flush cycle (capped by _maxQueueSize).
    } finally {
      _flushing = false;
    }
  }
}

/// Automatically logs screen views for GoRouter and named MaterialPageRoutes.
class AnalyticsRouteObserver extends NavigatorObserver {
  static String? normalizeRouteName(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == '/') return null;
    final clean = trimmed.split('?').first.replaceAll(RegExp(r'^/+|/+$'), '');
    if (clean.isEmpty) return null;
    return switch (clean) {
      'wardrobe' => 'wardrobe',
      'outfits' => 'outfits',
      'stylist' => 'stylist_hub',
      'stats' => 'stats',
      'add' => 'add_item',
      'settings' => 'settings',
      'welcome' => 'onboarding',
      'login' => 'login',
      'admin' => 'admin_dashboard',
      _ => clean.replaceAll('/', '_').toLowerCase(),
    };
  }

  void _track(Route<dynamic>? route) {
    if (route is! PageRoute) return;
    final name = normalizeRouteName(route.settings.name);
    if (name == null) return;
    AnalyticsService.logScreenView(name, screenClass: route.runtimeType.toString());
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _track(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _track(newRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _track(previousRoute);
  }
}
