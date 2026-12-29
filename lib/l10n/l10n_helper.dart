import 'package:flutter/widgets.dart';

import '../services/api_service.dart';
import 'generated/app_localizations.dart';
import 'taxonomy_l10n.dart';

export 'generated/app_localizations.dart';
export 'taxonomy_l10n.dart';

enum AppLanguageMode { system, tr, en }

/// Holds the active resolved locale so pure-Dart services and bare-MaterialApp
/// tests always have a safe, non-null localization fallback.
class AppLocale {
  AppLocale._();

  static Locale _effective = const Locale('tr');

  static Locale get effectiveLocale => _effective;

  static bool get isEnglish => _effective.languageCode == 'en';

  static String get languageCode => _effective.languageCode;

  static AppLocalizations get current => lookupAppLocalizations(_effective);

  static void syncResolved(Locale locale) {
    final normalized = locale.languageCode.toLowerCase() == 'en'
        ? const Locale('en')
        : const Locale('tr');
    _effective = normalized;
    ApiService.setLanguageCode(normalized.languageCode);
  }

  /// Utility for pure-Dart service diagnostic/fallback strings that lack a BuildContext.
  static String pick(String tr, String en) => isEnglish ? en : tr;
}

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this) ?? AppLocale.current;

  bool get isEn => l10n.localeName.startsWith('en');

  String locTaxonomy(String key) => TaxonomyL10n.label(key, isEnglish: isEn);

  String locTaxonomyList(String raw, {String sep = ', '}) =>
      TaxonomyL10n.labelList(raw, isEnglish: isEn, sep: sep);

  String locColor(String key) => TaxonomyL10n.color(key, isEnglish: isEn);
}
