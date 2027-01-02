import 'package:flutter/widgets.dart';

import '../l10n/l10n_helper.dart';
import '../services/ai_consent_service.dart';
import '../services/analytics_service.dart';
import '../services/api_service.dart';
import '../services/storage_helper.dart';

enum PaperToneMode { auto, daylight, candlelight }

/// Kullanıcının stil profilini (`women` / `men`), varsayılan tesettür tercihini,
/// AI veri paylaşım iznini, analitik iznini, uygulama dilini ve açık tema kağıt tonunu yönetir.
class ProfileProvider extends ChangeNotifier {
  static const _hijabiKey = 'ruella_hijabi_mode';
  static const _paperToneKey = 'ruella_paper_tone';
  static const _languageKey = 'ruella_app_language';

  String _username = '';
  String _gender = 'women';
  bool _hijabiMode = false;
  bool _aiConsentGranted = false;
  bool _analyticsOptOut = false;
  PaperToneMode _paperToneMode = PaperToneMode.auto;
  AppLanguageMode _languageMode = AppLanguageMode.system;
  bool _loaded = false;

  ProfileProvider() {
    _hijabiMode = readLocalValue(_hijabiKey) == 'true';
    _aiConsentGranted = AiConsentService.isGranted;
    _analyticsOptOut = AnalyticsService.isOptedOut;
    final savedTone = readLocalValue(_paperToneKey);
    _paperToneMode = switch (savedTone) {
      'daylight' => PaperToneMode.daylight,
      'candlelight' => PaperToneMode.candlelight,
      _ => PaperToneMode.auto,
    };
    final savedLang = readLocalValue(_languageKey);
    _languageMode = switch (savedLang) {
      'tr' => AppLanguageMode.tr,
      'en' => AppLanguageMode.en,
      _ => AppLanguageMode.system,
    };
    if (explicitLocale != null) {
      AppLocale.syncResolved(explicitLocale!);
    }
  }

  String get username => _username;
  String get gender => _gender;
  bool get isMen => _gender == 'men';
  bool get hijabiMode => !isMen && _hijabiMode;
  bool get aiConsentGranted => _aiConsentGranted;
  bool get analyticsOptOut => _analyticsOptOut;
  PaperToneMode get paperToneMode => _paperToneMode;
  AppLanguageMode get languageMode => _languageMode;
  Locale? get explicitLocale => switch (_languageMode) {
    AppLanguageMode.tr => const Locale('tr'),
    AppLanguageMode.en => const Locale('en'),
    AppLanguageMode.system => null,
  };
  bool get loaded => _loaded;

  void setLanguageMode(AppLanguageMode mode) {
    if (_languageMode == mode) return;
    _languageMode = mode;
    writeLocalValue(_languageKey, mode.name);
    if (explicitLocale != null) {
      AppLocale.syncResolved(explicitLocale!);
    }
    AnalyticsService.logEvent(
      'preference_changed',
      category: 'settings',
      params: {'key': 'language', 'value': mode.name},
    );
    AnalyticsService.syncUserProperties(locale: mode.name);
    notifyListeners();
  }

  @visibleForTesting
  bool isCandlelightAt(DateTime now) {
    return switch (_paperToneMode) {
      PaperToneMode.daylight => false,
      PaperToneMode.candlelight => true,
      PaperToneMode.auto => now.hour >= 20 || now.hour < 6,
    };
  }

  bool get useCandlelight => isCandlelightAt(DateTime.now());

  void setPaperToneMode(PaperToneMode mode) {
    if (_paperToneMode == mode) return;
    _paperToneMode = mode;
    writeLocalValue(_paperToneKey, mode.name);
    AnalyticsService.logEvent(
      'preference_changed',
      category: 'settings',
      params: {'key': 'paper_tone', 'value': mode.name},
    );
    AnalyticsService.syncUserProperties(paperTone: mode.name);
    notifyListeners();
  }

  void setHijabiMode(bool value) {
    if (_hijabiMode == value) return;
    _hijabiMode = value;
    writeLocalValue(_hijabiKey, value ? 'true' : 'false');
    AnalyticsService.logEvent(
      'preference_changed',
      category: 'settings',
      params: {'key': 'hijabi_mode', 'value': value},
    );
    AnalyticsService.syncUserProperties(hijabiMode: value);
    notifyListeners();
  }

  Future<void> load() async {
    try {
      final data = await ApiService.getProfile();
      _username = (data['user'] as String? ?? '').trim();
      final g = (data['gender'] as String? ?? '').trim().toLowerCase();
      if (g == 'men' || g == 'women') {
        _gender = g;
      }
      final consent = (data['aiConsent'] as String? ?? '').trim().toLowerCase();
      if (consent == 'granted' || consent == 'declined') {
        AiConsentService.syncFromServer(consent);
        _aiConsentGranted = consent == 'granted';
      }
      final optOut = data['analyticsOptOut'];
      if (optOut is bool) {
        _analyticsOptOut = optOut;
        await AnalyticsService.setEnabled(!optOut);
      }
      await AnalyticsService.syncUserProperties(
        gender: _gender,
        hijabiMode: _hijabiMode,
        aiConsent: _aiConsentGranted,
        locale: _languageMode.name,
        paperTone: _paperToneMode.name,
      );
      _loaded = true;
      notifyListeners();
    } catch (_) {
      // Varsayılan olarak devam et
    }
  }

  Future<void> setGender(String newGender) async {
    if (newGender != 'men' && newGender != 'women') return;
    if (_gender == newGender) return;
    final prev = _gender;
    _gender = newGender;
    notifyListeners();
    try {
      final data = await ApiService.updateProfile(gender: newGender);
      final g = (data['gender'] as String? ?? newGender).trim().toLowerCase();
      _gender = (g == 'men' || g == 'women') ? g : newGender;
      AnalyticsService.logEvent(
        'preference_changed',
        category: 'settings',
        params: {'key': 'gender', 'value': _gender},
      );
      AnalyticsService.syncUserProperties(gender: _gender);
      notifyListeners();
    } catch (_) {
      _gender = prev;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> setAiConsent(bool granted) async {
    final value = granted ? 'granted' : 'declined';
    AiConsentService.setLocalStatus(value);
    if (_aiConsentGranted != granted) {
      _aiConsentGranted = granted;
      notifyListeners();
    }
    AnalyticsService.logEvent(
      'preference_changed',
      category: 'settings',
      params: {'key': 'ai_consent', 'value': value},
    );
    AnalyticsService.syncUserProperties(aiConsent: granted);
    try {
      await ApiService.updateProfile(aiConsent: value);
    } catch (_) {
      // Keep local decision active; server will sync on next update.
    }
  }

  Future<void> setAnalyticsOptOut(bool optOut) async {
    if (!optOut) {
      await AnalyticsService.setEnabled(true);
    } else {
      await AnalyticsService.setEnabled(false);
    }
    if (_analyticsOptOut != optOut) {
      _analyticsOptOut = optOut;
      notifyListeners();
    }
    try {
      await ApiService.updateProfile(analyticsOptOut: optOut);
    } catch (_) {
      // Keep local preference active; server syncs on next update.
    }
  }

  void reset() {
    _username = '';
    _gender = 'women';
    _aiConsentGranted = false;
    _loaded = false;
    AiConsentService.clearLocal();
    notifyListeners();
  }
}
