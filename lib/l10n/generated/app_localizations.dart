import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Ruella'**
  String get appName;

  /// No description provided for @commonAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get commonAdd;

  /// No description provided for @commonApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get commonApply;

  /// No description provided for @commonAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get commonAll;

  /// No description provided for @commonAllOption.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get commonAllOption;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonDismiss.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get commonDismiss;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get commonSaved;

  /// No description provided for @commonSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get commonSaving;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get commonClear;

  /// No description provided for @commonClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear Filters'**
  String get commonClearFilters;

  /// No description provided for @commonContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get commonContinue;

  /// No description provided for @commonStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get commonStart;

  /// No description provided for @commonStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get commonStop;

  /// No description provided for @commonDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get commonDone;

  /// No description provided for @commonSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get commonSkip;

  /// No description provided for @commonFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get commonFilter;

  /// No description provided for @commonSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get commonSearch;

  /// No description provided for @commonShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get commonShare;

  /// No description provided for @commonPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing...'**
  String get commonPreparing;

  /// No description provided for @commonErrorPrefix.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String commonErrorPrefix(String error);

  /// No description provided for @commonCredits.
  ///
  /// In en, this message translates to:
  /// **'{count} Credits'**
  String commonCredits(int count);

  /// No description provided for @commonPlus.
  ///
  /// In en, this message translates to:
  /// **'Plus'**
  String get commonPlus;

  /// No description provided for @commonAi.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get commonAi;

  /// No description provided for @commonPiecesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} pieces'**
  String commonPiecesCount(int count);

  /// No description provided for @commonPiecesUpper.
  ///
  /// In en, this message translates to:
  /// **'{count} PIECES'**
  String commonPiecesUpper(int count);

  /// No description provided for @commonPieceUpper.
  ///
  /// In en, this message translates to:
  /// **'PIECES'**
  String get commonPieceUpper;

  /// No description provided for @commonOutfitUpper.
  ///
  /// In en, this message translates to:
  /// **'OUTFITS'**
  String get commonOutfitUpper;

  /// No description provided for @commonArchiveUpper.
  ///
  /// In en, this message translates to:
  /// **'ARCHIVE'**
  String get commonArchiveUpper;

  /// No description provided for @commonWornTimes.
  ///
  /// In en, this message translates to:
  /// **'Worn {count} times'**
  String commonWornTimes(int count);

  /// No description provided for @commonWornTimesShort.
  ///
  /// In en, this message translates to:
  /// **'{count}×'**
  String commonWornTimesShort(int count);

  /// No description provided for @commonWornTimesUpper.
  ///
  /// In en, this message translates to:
  /// **'{count}×'**
  String commonWornTimesUpper(int count);

  /// No description provided for @commonDaysCount.
  ///
  /// In en, this message translates to:
  /// **'{days} days'**
  String commonDaysCount(int days);

  /// No description provided for @commonDaysLabel.
  ///
  /// In en, this message translates to:
  /// **'{days} days'**
  String commonDaysLabel(int days);

  /// No description provided for @commonOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get commonOff;

  /// No description provided for @commonAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get commonAuto;

  /// No description provided for @commonChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get commonChange;

  /// No description provided for @commonPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get commonPrivacyPolicy;

  /// No description provided for @commonTermsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get commonTermsOfService;

  /// No description provided for @commonUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get commonUnlimited;

  /// No description provided for @commonActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get commonActive;

  /// No description provided for @commonWomen.
  ///
  /// In en, this message translates to:
  /// **'Women'**
  String get commonWomen;

  /// No description provided for @commonMen.
  ///
  /// In en, this message translates to:
  /// **'Men'**
  String get commonMen;

  /// No description provided for @commonHijabi.
  ///
  /// In en, this message translates to:
  /// **'Modest'**
  String get commonHijabi;

  /// No description provided for @commonSeason.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get commonSeason;

  /// No description provided for @commonOccasion.
  ///
  /// In en, this message translates to:
  /// **'Occasion'**
  String get commonOccasion;

  /// No description provided for @commonSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get commonSettings;

  /// No description provided for @commonShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get commonShuffle;

  /// No description provided for @commonBrowserOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open browser'**
  String get commonBrowserOpenFailed;

  /// No description provided for @commonStoreLoadError.
  ///
  /// In en, this message translates to:
  /// **'Store products could not be loaded right now. Please check your connection and try again.'**
  String get commonStoreLoadError;

  /// No description provided for @commonStoreConnectError.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to the store right now. Please try again.'**
  String get commonStoreConnectError;

  /// No description provided for @commonRestoreChecked.
  ///
  /// In en, this message translates to:
  /// **'Purchases checked.'**
  String get commonRestoreChecked;

  /// No description provided for @commonRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore purchases.'**
  String get commonRestoreFailed;

  /// No description provided for @navWardrobe.
  ///
  /// In en, this message translates to:
  /// **'Closet'**
  String get navWardrobe;

  /// No description provided for @navOutfits.
  ///
  /// In en, this message translates to:
  /// **'Outfits'**
  String get navOutfits;

  /// No description provided for @navOutfitShort.
  ///
  /// In en, this message translates to:
  /// **'Outfits'**
  String get navOutfitShort;

  /// No description provided for @navStylist.
  ///
  /// In en, this message translates to:
  /// **'Stylist'**
  String get navStylist;

  /// No description provided for @navStats.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get navStats;

  /// No description provided for @quickAddTitle.
  ///
  /// In en, this message translates to:
  /// **'What would you like to add?'**
  String get quickAddTitle;

  /// No description provided for @quickAddItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Piece'**
  String get quickAddItemTitle;

  /// No description provided for @quickAddItemSub.
  ///
  /// In en, this message translates to:
  /// **'Upload a photo or import from a product link'**
  String get quickAddItemSub;

  /// No description provided for @quickAddBulkTitle.
  ///
  /// In en, this message translates to:
  /// **'Bulk Photo Upload'**
  String get quickAddBulkTitle;

  /// No description provided for @quickAddBulkSub.
  ///
  /// In en, this message translates to:
  /// **'Auto-tag multiple pieces in one session with AI'**
  String get quickAddBulkSub;

  /// No description provided for @quickAddEvaluateTitle.
  ///
  /// In en, this message translates to:
  /// **'Will This Fit My Closet?'**
  String get quickAddEvaluateTitle;

  /// No description provided for @quickAddEvaluateSub.
  ///
  /// In en, this message translates to:
  /// **'Snap a photo before buying and let\'s check honestly'**
  String get quickAddEvaluateSub;

  /// No description provided for @quickAddOutfitTitle.
  ///
  /// In en, this message translates to:
  /// **'Create New Outfit'**
  String get quickAddOutfitTitle;

  /// No description provided for @quickAddOutfitSub.
  ///
  /// In en, this message translates to:
  /// **'Put a head-to-toe look together'**
  String get quickAddOutfitSub;

  /// No description provided for @quickAddWearTodayTitle.
  ///
  /// In en, this message translates to:
  /// **'Log Today\'s Look'**
  String get quickAddWearTodayTitle;

  /// No description provided for @quickAddWearTodaySub.
  ///
  /// In en, this message translates to:
  /// **'Quickly save today\'s outfit to your calendar'**
  String get quickAddWearTodaySub;

  /// No description provided for @loginSlogan.
  ///
  /// In en, this message translates to:
  /// **'Rediscover your wardrobe'**
  String get loginSlogan;

  /// No description provided for @loginContinueApple.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get loginContinueApple;

  /// No description provided for @loginContinueGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get loginContinueGoogle;

  /// No description provided for @loginLegalPrefix.
  ///
  /// In en, this message translates to:
  /// **'By continuing, you agree to our'**
  String get loginLegalPrefix;

  /// No description provided for @loginLegalAnd.
  ///
  /// In en, this message translates to:
  /// **'and'**
  String get loginLegalAnd;

  /// No description provided for @loginLegalSuffix.
  ///
  /// In en, this message translates to:
  /// **'.'**
  String get loginLegalSuffix;

  /// No description provided for @loginDebugApiTitle.
  ///
  /// In en, this message translates to:
  /// **'API URL (debug only)'**
  String get loginDebugApiTitle;

  /// No description provided for @onboardingHeroTitle.
  ///
  /// In en, this message translates to:
  /// **'Rediscover your wardrobe'**
  String get onboardingHeroTitle;

  /// No description provided for @onboardingHeroBody.
  ///
  /// In en, this message translates to:
  /// **'Organize what you own effortlessly, get weather-smart outfits every morning, and hear honest advice before you buy.'**
  String get onboardingHeroBody;

  /// No description provided for @onboardingStartBtn.
  ///
  /// In en, this message translates to:
  /// **'GET STARTED'**
  String get onboardingStartBtn;

  /// No description provided for @onboardingPrefEyebrow.
  ///
  /// In en, this message translates to:
  /// **'STYLE PREFERENCE'**
  String get onboardingPrefEyebrow;

  /// No description provided for @onboardingPrefTitle.
  ///
  /// In en, this message translates to:
  /// **'Let\'s tailor Ruella to you'**
  String get onboardingPrefTitle;

  /// No description provided for @onboardingWomenSub.
  ///
  /// In en, this message translates to:
  /// **'Everyday, work & modest friendly'**
  String get onboardingWomenSub;

  /// No description provided for @onboardingMenSub.
  ///
  /// In en, this message translates to:
  /// **'Classic, smart & everyday style'**
  String get onboardingMenSub;

  /// No description provided for @onboardingHijabiTitle.
  ///
  /// In en, this message translates to:
  /// **'Modest Mode (Default)'**
  String get onboardingHijabiTitle;

  /// No description provided for @onboardingHijabiSub.
  ///
  /// In en, this message translates to:
  /// **'Automatically include headscarves in outfit suggestions'**
  String get onboardingHijabiSub;

  /// No description provided for @onboardingContinueBtn.
  ///
  /// In en, this message translates to:
  /// **'CONTINUE'**
  String get onboardingContinueBtn;

  /// No description provided for @onboardingKickoffEyebrow.
  ///
  /// In en, this message translates to:
  /// **'LET\'S BEGIN'**
  String get onboardingKickoffEyebrow;

  /// No description provided for @onboardingKickoffTitle.
  ///
  /// In en, this message translates to:
  /// **'Start with the 5 pieces you wear most — the rest is easy'**
  String get onboardingKickoffTitle;

  /// No description provided for @onboardingFeat1Title.
  ///
  /// In en, this message translates to:
  /// **'Daily weather-smart outfits'**
  String get onboardingFeat1Title;

  /// No description provided for @onboardingFeat1Sub.
  ///
  /// In en, this message translates to:
  /// **'3 ready-to-wear looks every morning, zero effort'**
  String get onboardingFeat1Sub;

  /// No description provided for @onboardingFeat2Title.
  ///
  /// In en, this message translates to:
  /// **'Honest fitting-room checks'**
  String get onboardingFeat2Title;

  /// No description provided for @onboardingFeat2Sub.
  ///
  /// In en, this message translates to:
  /// **'See if you already own something similar before buying'**
  String get onboardingFeat2Sub;

  /// No description provided for @onboardingFeat3Title.
  ///
  /// In en, this message translates to:
  /// **'Shareable 9:16 lookbooks'**
  String get onboardingFeat3Title;

  /// No description provided for @onboardingFeat3Sub.
  ///
  /// In en, this message translates to:
  /// **'OOTD posters, fitting-room polls, and yearly summaries'**
  String get onboardingFeat3Sub;

  /// No description provided for @onboardingAddFirst.
  ///
  /// In en, this message translates to:
  /// **'Add First Piece'**
  String get onboardingAddFirst;

  /// No description provided for @onboardingSkipToCloset.
  ///
  /// In en, this message translates to:
  /// **'Go to My Closet'**
  String get onboardingSkipToCloset;

  /// No description provided for @wardrobeMyCloset.
  ///
  /// In en, this message translates to:
  /// **'My Closet'**
  String get wardrobeMyCloset;

  /// No description provided for @wardrobeWishlist.
  ///
  /// In en, this message translates to:
  /// **'Wishlist'**
  String get wardrobeWishlist;

  /// No description provided for @wardrobeCloseSearch.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get wardrobeCloseSearch;

  /// No description provided for @wardrobeSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search your closet...'**
  String get wardrobeSearchHint;

  /// No description provided for @wardrobeGrid2.
  ///
  /// In en, this message translates to:
  /// **'2-column view'**
  String get wardrobeGrid2;

  /// No description provided for @wardrobeGrid3.
  ///
  /// In en, this message translates to:
  /// **'3-column view'**
  String get wardrobeGrid3;

  /// No description provided for @wardrobeWeatherCta.
  ///
  /// In en, this message translates to:
  /// **'SUGGEST →'**
  String get wardrobeWeatherCta;

  /// No description provided for @wardrobeStarterEyebrow.
  ///
  /// In en, this message translates to:
  /// **'FIRST STEP  ·  {count}/5 PIECES'**
  String wardrobeStarterEyebrow(int count);

  /// No description provided for @wardrobeStarterAdd.
  ///
  /// In en, this message translates to:
  /// **'Add →'**
  String get wardrobeStarterAdd;

  /// No description provided for @wardrobeStarterMsg.
  ///
  /// In en, this message translates to:
  /// **'Add {remaining} more pieces to unlock daily outfit suggestions'**
  String wardrobeStarterMsg(int remaining);

  /// No description provided for @wardrobeNoMatchTitle.
  ///
  /// In en, this message translates to:
  /// **'No matching pieces'**
  String get wardrobeNoMatchTitle;

  /// No description provided for @wardrobeNoMatchMsg.
  ///
  /// In en, this message translates to:
  /// **'Try clearing your filters or search text'**
  String get wardrobeNoMatchMsg;

  /// No description provided for @wardrobeEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Let\'s build your closet together'**
  String get wardrobeEmptyTitle;

  /// No description provided for @wardrobeEmptyMsg.
  ///
  /// In en, this message translates to:
  /// **'Start with the 5 pieces you wear most — the rest is easy'**
  String get wardrobeEmptyMsg;

  /// No description provided for @wardrobeWishlistEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing on your wishlist yet'**
  String get wardrobeWishlistEmptyTitle;

  /// No description provided for @wardrobeWishlistEmptyMsg.
  ///
  /// In en, this message translates to:
  /// **'Save pieces you\'re eyeing or snap a photo — let\'s check if you\'ll actually wear them'**
  String get wardrobeWishlistEmptyMsg;

  /// No description provided for @wardrobeEvaluateBtn.
  ///
  /// In en, this message translates to:
  /// **'Check Before Buying'**
  String get wardrobeEvaluateBtn;

  /// No description provided for @wardrobeAddToWishlist.
  ///
  /// In en, this message translates to:
  /// **'Add to Wishlist'**
  String get wardrobeAddToWishlist;

  /// No description provided for @wardrobeFilterSortTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter & Sort'**
  String get wardrobeFilterSortTitle;

  /// No description provided for @wardrobeSortLabel.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get wardrobeSortLabel;

  /// No description provided for @wardrobeSortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get wardrobeSortNewest;

  /// No description provided for @wardrobeSortMostWorn.
  ///
  /// In en, this message translates to:
  /// **'Most Worn'**
  String get wardrobeSortMostWorn;

  /// No description provided for @wardrobeSortLeastWorn.
  ///
  /// In en, this message translates to:
  /// **'Least Worn'**
  String get wardrobeSortLeastWorn;

  /// No description provided for @wardrobeSortName.
  ///
  /// In en, this message translates to:
  /// **'A–Z'**
  String get wardrobeSortName;

  /// No description provided for @wardrobeFavoritesOnly.
  ///
  /// In en, this message translates to:
  /// **'Favorites Only'**
  String get wardrobeFavoritesOnly;

  /// No description provided for @wardrobeShowArchived.
  ///
  /// In en, this message translates to:
  /// **'Show Archived Pieces'**
  String get wardrobeShowArchived;

  /// No description provided for @stylistTitle.
  ///
  /// In en, this message translates to:
  /// **'Stylist'**
  String get stylistTitle;

  /// No description provided for @stylistGreetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get stylistGreetingMorning;

  /// No description provided for @stylistGreetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get stylistGreetingAfternoon;

  /// No description provided for @stylistGreetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get stylistGreetingEvening;

  /// No description provided for @stylistDefaultSub.
  ///
  /// In en, this message translates to:
  /// **'Let\'s decide what to wear today together'**
  String get stylistDefaultSub;

  /// No description provided for @stylistWhatToWear.
  ///
  /// In en, this message translates to:
  /// **'What to Wear?'**
  String get stylistWhatToWear;

  /// No description provided for @stylistWoreToday.
  ///
  /// In en, this message translates to:
  /// **'Wore It'**
  String get stylistWoreToday;

  /// No description provided for @stylistDailyHeader.
  ///
  /// In en, this message translates to:
  /// **'{count} LOOKS FOR TODAY'**
  String stylistDailyHeader(int count);

  /// No description provided for @stylistRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh →'**
  String get stylistRefresh;

  /// No description provided for @stylistVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice Stylist'**
  String get stylistVoiceTitle;

  /// No description provided for @stylistVoiceSub.
  ///
  /// In en, this message translates to:
  /// **'Talk through an outfit and filter your closet live'**
  String get stylistVoiceSub;

  /// No description provided for @stylistToolsEyebrow.
  ///
  /// In en, this message translates to:
  /// **'STYLE TOOLS'**
  String get stylistToolsEyebrow;

  /// No description provided for @stylistToolEvalTitle.
  ///
  /// In en, this message translates to:
  /// **'Check Before Buying'**
  String get stylistToolEvalTitle;

  /// No description provided for @stylistToolEvalSub.
  ///
  /// In en, this message translates to:
  /// **'An honest look at whether you own something similar'**
  String get stylistToolEvalSub;

  /// No description provided for @stylistToolMixTitle.
  ///
  /// In en, this message translates to:
  /// **'Outfit Mixer'**
  String get stylistToolMixTitle;

  /// No description provided for @stylistToolMixSub.
  ///
  /// In en, this message translates to:
  /// **'Swipe, lock, and match pieces effortlessly'**
  String get stylistToolMixSub;

  /// No description provided for @stylistToolRecreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Recreate a Look'**
  String get stylistToolRecreateTitle;

  /// No description provided for @stylistToolRecreateSub.
  ///
  /// In en, this message translates to:
  /// **'Match an inspiration photo with your own closet'**
  String get stylistToolRecreateSub;

  /// No description provided for @stylistToolDnaTitle.
  ///
  /// In en, this message translates to:
  /// **'Style DNA & Gaps'**
  String get stylistToolDnaTitle;

  /// No description provided for @stylistToolDnaSub.
  ///
  /// In en, this message translates to:
  /// **'See your wardrobe balance and color rhythm'**
  String get stylistToolDnaSub;

  /// No description provided for @stylistToolTripTitle.
  ///
  /// In en, this message translates to:
  /// **'Trip Capsule'**
  String get stylistToolTripTitle;

  /// No description provided for @stylistToolTripSub.
  ///
  /// In en, this message translates to:
  /// **'Pack light with ready-made travel outfits'**
  String get stylistToolTripSub;

  /// No description provided for @stylistUnwornEyebrow.
  ///
  /// In en, this message translates to:
  /// **'WAITING FOR A TURN'**
  String get stylistUnwornEyebrow;

  /// No description provided for @stylistUnwornSub.
  ///
  /// In en, this message translates to:
  /// **'Never worn yet — want to give one a chance?'**
  String get stylistUnwornSub;

  /// No description provided for @stylistSurpriseTitle.
  ///
  /// In en, this message translates to:
  /// **'Surprise Outfit'**
  String get stylistSurpriseTitle;

  /// No description provided for @stylistSurpriseNeedPieces.
  ///
  /// In en, this message translates to:
  /// **'Add at least one top and one bottom for a surprise outfit'**
  String get stylistSurpriseNeedPieces;

  /// No description provided for @stylistOutfitSaved.
  ///
  /// In en, this message translates to:
  /// **'Outfit saved'**
  String get stylistOutfitSaved;

  /// No description provided for @outfitsTitle.
  ///
  /// In en, this message translates to:
  /// **'Outfits'**
  String get outfitsTitle;

  /// No description provided for @outfitsLookbook.
  ///
  /// In en, this message translates to:
  /// **'Lookbook'**
  String get outfitsLookbook;

  /// No description provided for @outfitsCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get outfitsCalendar;

  /// No description provided for @outfitsNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get outfitsNew;

  /// No description provided for @outfitsFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Outfit Filters'**
  String get outfitsFilterTitle;

  /// No description provided for @outfitsOrganizing.
  ///
  /// In en, this message translates to:
  /// **'Organizing...'**
  String get outfitsOrganizing;

  /// No description provided for @outfitsAiOrganize.
  ///
  /// In en, this message translates to:
  /// **'AI Folders'**
  String get outfitsAiOrganize;

  /// No description provided for @outfitsOrganizedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} outfits sorted into folders (long-press to rename)'**
  String outfitsOrganizedCount(int count);

  /// No description provided for @outfitsOrganizedNone.
  ///
  /// In en, this message translates to:
  /// **'No new outfits to organize'**
  String get outfitsOrganizedNone;

  /// No description provided for @outfitsOrganizeError.
  ///
  /// In en, this message translates to:
  /// **'Folder error: {error}'**
  String outfitsOrganizeError(String error);

  /// No description provided for @outfitsRenameFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename Folder'**
  String get outfitsRenameFolderTitle;

  /// No description provided for @outfitsRenameFolderLabel.
  ///
  /// In en, this message translates to:
  /// **'New folder name'**
  String get outfitsRenameFolderLabel;

  /// No description provided for @outfitsNoFilterMatch.
  ///
  /// In en, this message translates to:
  /// **'No outfits match your filters'**
  String get outfitsNoFilterMatch;

  /// No description provided for @outfitsNoFilterMatchSub.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting your filters'**
  String get outfitsNoFilterMatchSub;

  /// No description provided for @outfitsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No saved outfits yet'**
  String get outfitsEmptyTitle;

  /// No description provided for @outfitsEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Create your first outfit or let\'s pull together ideas for today\'s weather'**
  String get outfitsEmptySub;

  /// No description provided for @outfitsCreateFirst.
  ///
  /// In en, this message translates to:
  /// **'Create First Outfit'**
  String get outfitsCreateFirst;

  /// No description provided for @outfitsRegenConfirm.
  ///
  /// In en, this message translates to:
  /// **'The mannequin image for this outfit will be regenerated.'**
  String get outfitsRegenConfirm;

  /// No description provided for @outfitsToCollage.
  ///
  /// In en, this message translates to:
  /// **'Switch to collage view'**
  String get outfitsToCollage;

  /// No description provided for @outfitsToMannequin.
  ///
  /// In en, this message translates to:
  /// **'Switch to mannequin view'**
  String get outfitsToMannequin;

  /// No description provided for @outfitsRegenMannequin.
  ///
  /// In en, this message translates to:
  /// **'Regenerate Mannequin'**
  String get outfitsRegenMannequin;

  /// No description provided for @statsTitle.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get statsTitle;

  /// No description provided for @statsShareSummary.
  ///
  /// In en, this message translates to:
  /// **'Share Closet Summary'**
  String get statsShareSummary;

  /// No description provided for @statsHidePrice.
  ///
  /// In en, this message translates to:
  /// **'Hide Price'**
  String get statsHidePrice;

  /// No description provided for @statsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your style snapshot grows with your closet'**
  String get statsEmptyTitle;

  /// No description provided for @statsEmptyMsg.
  ///
  /// In en, this message translates to:
  /// **'Once you add a few pieces, your color map, most-worn items, and Style DNA will appear here'**
  String get statsEmptyMsg;

  /// No description provided for @statsAddPiece.
  ///
  /// In en, this message translates to:
  /// **'Add Piece'**
  String get statsAddPiece;

  /// No description provided for @statsValuationEyebrow.
  ///
  /// In en, this message translates to:
  /// **'CLOSET OVERVIEW  ·  TOTAL VALUE'**
  String get statsValuationEyebrow;

  /// No description provided for @statsPaletteEyebrow.
  ///
  /// In en, this message translates to:
  /// **'YOUR COLOR PALETTE'**
  String get statsPaletteEyebrow;

  /// No description provided for @statsTonesUpper.
  ///
  /// In en, this message translates to:
  /// **'{count} TONES'**
  String statsTonesUpper(int count);

  /// No description provided for @statsMostWornEyebrow.
  ///
  /// In en, this message translates to:
  /// **'MOST WORN'**
  String get statsMostWornEyebrow;

  /// No description provided for @statsUnwornEyebrow.
  ///
  /// In en, this message translates to:
  /// **'NEVER WORN YET'**
  String get statsUnwornEyebrow;

  /// No description provided for @statsUnwornMsg.
  ///
  /// In en, this message translates to:
  /// **'{count} pieces are waiting for a turn — want to style one?'**
  String statsUnwornMsg(int count);

  /// No description provided for @statsSuggestOutfit.
  ///
  /// In en, this message translates to:
  /// **'Style It'**
  String get statsSuggestOutfit;

  /// No description provided for @statsCpwEyebrow.
  ///
  /// In en, this message translates to:
  /// **'COST PER WEAR'**
  String get statsCpwEyebrow;

  /// No description provided for @statsCpwAvg.
  ///
  /// In en, this message translates to:
  /// **'AVG. {value}'**
  String statsCpwAvg(String value);

  /// No description provided for @statsCpwSub.
  ///
  /// In en, this message translates to:
  /// **'Your best-value pieces (price ÷ wears)'**
  String get statsCpwSub;

  /// No description provided for @statsForgottenEyebrow.
  ///
  /// In en, this message translates to:
  /// **'RESTING IN YOUR CLOSET'**
  String get statsForgottenEyebrow;

  /// No description provided for @statsForgottenSub.
  ///
  /// In en, this message translates to:
  /// **'Not worn in over 30 days — maybe rediscover one today'**
  String get statsForgottenSub;

  /// No description provided for @statsColorMapEyebrow.
  ///
  /// In en, this message translates to:
  /// **'WARDROBE COLOR MAP'**
  String get statsColorMapEyebrow;

  /// No description provided for @statsColorMapSub.
  ///
  /// In en, this message translates to:
  /// **'Neutrals on the left, hue × lightness on the right'**
  String get statsColorMapSub;

  /// No description provided for @statsNeutralLabel.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get statsNeutralLabel;

  /// No description provided for @statsCategoriesEyebrow.
  ///
  /// In en, this message translates to:
  /// **'CATEGORY BREAKDOWN'**
  String get statsCategoriesEyebrow;

  /// No description provided for @statsColorsEyebrow.
  ///
  /// In en, this message translates to:
  /// **'COLOR BREAKDOWN'**
  String get statsColorsEyebrow;

  /// No description provided for @statsThisSeasonEyebrow.
  ///
  /// In en, this message translates to:
  /// **'THIS SEASON  ·  {season}'**
  String statsThisSeasonEyebrow(String season);

  /// No description provided for @statsSeasonCount.
  ///
  /// In en, this message translates to:
  /// **'{count} pieces suit this season'**
  String statsSeasonCount(int count);

  /// No description provided for @statsGapsEyebrow.
  ///
  /// In en, this message translates to:
  /// **'CLOSET GAPS'**
  String get statsGapsEyebrow;

  /// No description provided for @statsGapsAnalyzing.
  ///
  /// In en, this message translates to:
  /// **'ANALYZING...'**
  String get statsGapsAnalyzing;

  /// No description provided for @statsGapsAnalyze.
  ///
  /// In en, this message translates to:
  /// **'Analyze →'**
  String get statsGapsAnalyze;

  /// No description provided for @statsGapsTitle.
  ///
  /// In en, this message translates to:
  /// **'Missing pieces that unlock the most outfits'**
  String get statsGapsTitle;

  /// No description provided for @statsGapsEmpty.
  ///
  /// In en, this message translates to:
  /// **'We\'ll review your color and category balance to highlight the highest-impact gaps.'**
  String get statsGapsEmpty;

  /// No description provided for @statsGapsOutfitDelta.
  ///
  /// In en, this message translates to:
  /// **'+{count} LOOKS'**
  String statsGapsOutfitDelta(int count);

  /// No description provided for @statsSearchGoogle.
  ///
  /// In en, this message translates to:
  /// **'Search on Google'**
  String get statsSearchGoogle;

  /// No description provided for @statsDnaEyebrow.
  ///
  /// In en, this message translates to:
  /// **'STYLE DNA'**
  String get statsDnaEyebrow;

  /// No description provided for @statsDnaLoading.
  ///
  /// In en, this message translates to:
  /// **'Generating...'**
  String get statsDnaLoading;

  /// No description provided for @statsDnaGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate →'**
  String get statsDnaGenerate;

  /// No description provided for @statsDnaEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Let\'s map your style signature'**
  String get statsDnaEmptyTitle;

  /// No description provided for @statsDnaEmptySub.
  ///
  /// In en, this message translates to:
  /// **'We\'ll distill your color, fit, and fabric signature from your favorite looks and most-worn pieces.'**
  String get statsDnaEmptySub;

  /// No description provided for @statsAnalyzeError.
  ///
  /// In en, this message translates to:
  /// **'Analysis error: {error}'**
  String statsAnalyzeError(String error);

  /// No description provided for @statsDnaError.
  ///
  /// In en, this message translates to:
  /// **'Style DNA error: {error}'**
  String statsDnaError(String error);

  /// No description provided for @evalTitle.
  ///
  /// In en, this message translates to:
  /// **'Will This Fit My Closet?'**
  String get evalTitle;

  /// No description provided for @evalShareTitle.
  ///
  /// In en, this message translates to:
  /// **'Share Fitting-Room Vote'**
  String get evalShareTitle;

  /// No description provided for @evalAskFriend.
  ///
  /// In en, this message translates to:
  /// **'Ask a Friend'**
  String get evalAskFriend;

  /// No description provided for @evalAskFriendCard.
  ///
  /// In en, this message translates to:
  /// **'Ask a Friend (9:16 Card)'**
  String get evalAskFriendCard;

  /// No description provided for @evalNewPieceDefault.
  ///
  /// In en, this message translates to:
  /// **'New Piece'**
  String get evalNewPieceDefault;

  /// No description provided for @evalCandidateDefault.
  ///
  /// In en, this message translates to:
  /// **'Candidate Piece'**
  String get evalCandidateDefault;

  /// No description provided for @evalSuggestedDefault.
  ///
  /// In en, this message translates to:
  /// **'Suggested Outfit'**
  String get evalSuggestedDefault;

  /// No description provided for @evalOutfitIndexed.
  ///
  /// In en, this message translates to:
  /// **'Outfit {index}'**
  String evalOutfitIndexed(int index);

  /// No description provided for @evalError.
  ///
  /// In en, this message translates to:
  /// **'Evaluation error: {error}'**
  String evalError(String error);

  /// No description provided for @evalStudioReady.
  ///
  /// In en, this message translates to:
  /// **'Studio photo ready ✓'**
  String get evalStudioReady;

  /// No description provided for @evalStudioError.
  ///
  /// In en, this message translates to:
  /// **'Studio touch-up error: {error}'**
  String evalStudioError(String error);

  /// No description provided for @evalPromoteError.
  ///
  /// In en, this message translates to:
  /// **'Could not move to wishlist: {error}'**
  String evalPromoteError(String error);

  /// No description provided for @evalEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Let\'s check before you buy'**
  String get evalEmptyTitle;

  /// No description provided for @evalEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Snap or pick a photo — I\'ll honestly tell you how it pairs with your closet and if you own something similar'**
  String get evalEmptySub;

  /// No description provided for @evalCleaning.
  ///
  /// In en, this message translates to:
  /// **'Cleaning up...'**
  String get evalCleaning;

  /// No description provided for @evalStudioClean.
  ///
  /// In en, this message translates to:
  /// **'Studio Clean'**
  String get evalStudioClean;

  /// No description provided for @evalRevertOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get evalRevertOriginal;

  /// No description provided for @evalOptionalTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Price or Note (Optional)'**
  String get evalOptionalTitle;

  /// No description provided for @evalPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Price ({symbol})'**
  String evalPriceLabel(String symbol);

  /// No description provided for @evalNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Quick Note / Question'**
  String get evalNoteLabel;

  /// No description provided for @evalNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Good for work? Does it match my wool coat?'**
  String get evalNoteHint;

  /// No description provided for @evalReanalyze.
  ///
  /// In en, this message translates to:
  /// **'Re-evaluate'**
  String get evalReanalyze;

  /// No description provided for @evalMatching.
  ///
  /// In en, this message translates to:
  /// **'Matching with pieces in your closet...'**
  String get evalMatching;

  /// No description provided for @evalNotClothing.
  ///
  /// In en, this message translates to:
  /// **'This photo doesn\'t appear to show a garment or accessory. Please try another photo.'**
  String get evalNotClothing;

  /// No description provided for @evalHeadingFallback.
  ///
  /// In en, this message translates to:
  /// **'Evaluation'**
  String get evalHeadingFallback;

  /// No description provided for @evalUnlocksOutfits.
  ///
  /// In en, this message translates to:
  /// **'Unlocks ~{count}+ looks with your closet'**
  String evalUnlocksOutfits(int count);

  /// No description provided for @evalPros.
  ///
  /// In en, this message translates to:
  /// **'Why it works'**
  String get evalPros;

  /// No description provided for @evalCons.
  ///
  /// In en, this message translates to:
  /// **'Worth noting'**
  String get evalCons;

  /// No description provided for @evalSimilarTitle.
  ///
  /// In en, this message translates to:
  /// **'Similar in Your Closet ({count})'**
  String evalSimilarTitle(int count);

  /// No description provided for @evalSuggestedOutfits.
  ///
  /// In en, this message translates to:
  /// **'Suggested Outfits'**
  String get evalSuggestedOutfits;

  /// No description provided for @evalAlgorithmTab.
  ///
  /// In en, this message translates to:
  /// **'Algorithm ({count})'**
  String evalAlgorithmTab(int count);

  /// No description provided for @evalViewOnMannequin.
  ///
  /// In en, this message translates to:
  /// **'Try on Mannequin'**
  String get evalViewOnMannequin;

  /// No description provided for @evalNewPhoto.
  ///
  /// In en, this message translates to:
  /// **'New Photo'**
  String get evalNewPhoto;

  /// No description provided for @evalSaveToWishlist.
  ///
  /// In en, this message translates to:
  /// **'Save to Wishlist'**
  String get evalSaveToWishlist;

  /// No description provided for @plusTitle.
  ///
  /// In en, this message translates to:
  /// **'Ruella Plus'**
  String get plusTitle;

  /// No description provided for @plusHeadlineBulk.
  ///
  /// In en, this message translates to:
  /// **'Bulk Photo Upload unlocks with Ruella Plus.'**
  String get plusHeadlineBulk;

  /// No description provided for @plusHeadlineDna.
  ///
  /// In en, this message translates to:
  /// **'Style DNA analysis unlocks with Ruella Plus.'**
  String get plusHeadlineDna;

  /// No description provided for @plusHeadlineGaps.
  ///
  /// In en, this message translates to:
  /// **'Closet Gap Analysis unlocks with Ruella Plus.'**
  String get plusHeadlineGaps;

  /// No description provided for @plusHeadlineAudit.
  ///
  /// In en, this message translates to:
  /// **'Tag consistency audit unlocks with Ruella Plus.'**
  String get plusHeadlineAudit;

  /// No description provided for @plusHeadlineFolders.
  ///
  /// In en, this message translates to:
  /// **'Smart auto-folders unlock with Ruella Plus.'**
  String get plusHeadlineFolders;

  /// No description provided for @plusHeadlineBackfill.
  ///
  /// In en, this message translates to:
  /// **'Bulk AI auto-fill unlocks with Ruella Plus.'**
  String get plusHeadlineBackfill;

  /// No description provided for @plusHeadlineMannequins.
  ///
  /// In en, this message translates to:
  /// **'Batch mannequin looks unlock with Ruella Plus.'**
  String get plusHeadlineMannequins;

  /// No description provided for @plusHeadlineDefault.
  ///
  /// In en, this message translates to:
  /// **'Bring calm and clarity to your entire wardrobe.'**
  String get plusHeadlineDefault;

  /// No description provided for @plusWelcomeSnack.
  ///
  /// In en, this message translates to:
  /// **'Ruella Plus is active — welcome.'**
  String get plusWelcomeSnack;

  /// No description provided for @plusAnnualSave.
  ///
  /// In en, this message translates to:
  /// **'Save {pct}%'**
  String plusAnnualSave(int pct);

  /// No description provided for @plusAnnualSegment.
  ///
  /// In en, this message translates to:
  /// **'Annual · {savings}'**
  String plusAnnualSegment(String savings);

  /// No description provided for @plusMonthlySegment.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get plusMonthlySegment;

  /// No description provided for @plusPerYear.
  ///
  /// In en, this message translates to:
  /// **'{price} / year'**
  String plusPerYear(String price);

  /// No description provided for @plusPerMonth.
  ///
  /// In en, this message translates to:
  /// **'{price} / month'**
  String plusPerMonth(String price);

  /// No description provided for @plusAnnualBilled.
  ///
  /// In en, this message translates to:
  /// **'Billed annually · Cancel anytime'**
  String get plusAnnualBilled;

  /// No description provided for @plusAnnualApprox.
  ///
  /// In en, this message translates to:
  /// **'About {price}/month · Cancel anytime'**
  String plusAnnualApprox(String price);

  /// No description provided for @plusMonthlyNote.
  ///
  /// In en, this message translates to:
  /// **'No commitment · Cancel anytime'**
  String get plusMonthlyNote;

  /// No description provided for @plusPerk1Title.
  ///
  /// In en, this message translates to:
  /// **'30 Monthly Credits'**
  String get plusPerk1Title;

  /// No description provided for @plusPerk1Sub.
  ///
  /// In en, this message translates to:
  /// **'Refreshes every month for studio & mannequin visuals (+10 rollover).'**
  String get plusPerk1Sub;

  /// No description provided for @plusPerk2Title.
  ///
  /// In en, this message translates to:
  /// **'Bulk Photo Upload'**
  String get plusPerk2Title;

  /// No description provided for @plusPerk2Sub.
  ///
  /// In en, this message translates to:
  /// **'Upload and auto-tag multiple pieces back-to-back.'**
  String get plusPerk2Sub;

  /// No description provided for @plusPerk3Title.
  ///
  /// In en, this message translates to:
  /// **'Style DNA & Closet Insights'**
  String get plusPerk3Title;

  /// No description provided for @plusPerk3Sub.
  ///
  /// In en, this message translates to:
  /// **'Gap suggestions, tag audits, and automatic folders.'**
  String get plusPerk3Sub;

  /// No description provided for @plusPerk4Title.
  ///
  /// In en, this message translates to:
  /// **'Unlimited AI Stylist'**
  String get plusPerk4Title;

  /// No description provided for @plusPerk4Sub.
  ///
  /// In en, this message translates to:
  /// **'Outfit chat, voice stylist, and shopping checks (fair use).'**
  String get plusPerk4Sub;

  /// No description provided for @plusCtaAnnual.
  ///
  /// In en, this message translates to:
  /// **'Start Ruella Plus Annual ({price})'**
  String plusCtaAnnual(String price);

  /// No description provided for @plusCtaMonthly.
  ///
  /// In en, this message translates to:
  /// **'Start Ruella Plus Monthly ({price})'**
  String plusCtaMonthly(String price);

  /// No description provided for @plusRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore Purchases'**
  String get plusRestore;

  /// No description provided for @plusLegalDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Subscription renews automatically unless canceled at least 24 hours before the end of the current period. Manage or cancel anytime in {store} account settings.'**
  String plusLegalDisclaimer(String store);

  /// No description provided for @creditsTitle.
  ///
  /// In en, this message translates to:
  /// **'Credit Packs'**
  String get creditsTitle;

  /// No description provided for @creditsAddedSnack.
  ///
  /// In en, this message translates to:
  /// **'Credits added to your account.'**
  String get creditsAddedSnack;

  /// No description provided for @creditsPackMini.
  ///
  /// In en, this message translates to:
  /// **'Mini Pack'**
  String get creditsPackMini;

  /// No description provided for @creditsPackMiniSub.
  ///
  /// In en, this message translates to:
  /// **'20 studio cleans or 10 mannequin looks'**
  String get creditsPackMiniSub;

  /// No description provided for @creditsPackStudio.
  ///
  /// In en, this message translates to:
  /// **'Studio Pack'**
  String get creditsPackStudio;

  /// No description provided for @creditsPackStudioSub.
  ///
  /// In en, this message translates to:
  /// **'60 studio cleans or 30 mannequin looks'**
  String get creditsPackStudioSub;

  /// No description provided for @creditsPackCloset.
  ///
  /// In en, this message translates to:
  /// **'Closet Pack'**
  String get creditsPackCloset;

  /// No description provided for @creditsPackClosetSub.
  ///
  /// In en, this message translates to:
  /// **'Digitize your entire wardrobe'**
  String get creditsPackClosetSub;

  /// No description provided for @creditsPackTitleRow.
  ///
  /// In en, this message translates to:
  /// **'{name} · {count} Credits'**
  String creditsPackTitleRow(String name, int count);

  /// No description provided for @creditsSubRequired.
  ///
  /// In en, this message translates to:
  /// **'This action requires {count} Credits. Pack credits never expire.'**
  String creditsSubRequired(int count);

  /// No description provided for @creditsSubDefault.
  ///
  /// In en, this message translates to:
  /// **'Top up anytime for studio and mannequin visuals. Pack credits never expire.'**
  String get creditsSubDefault;

  /// No description provided for @creditsMonthlyLabel.
  ///
  /// In en, this message translates to:
  /// **'Monthly Credits'**
  String get creditsMonthlyLabel;

  /// No description provided for @creditsPackLabel.
  ///
  /// In en, this message translates to:
  /// **'Permanent Pack Credits'**
  String get creditsPackLabel;

  /// No description provided for @creditsCheckPlus.
  ///
  /// In en, this message translates to:
  /// **'Explore Ruella Plus for 30 monthly credits'**
  String get creditsCheckPlus;

  /// No description provided for @billingConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'{count} Credits Will Be Used'**
  String billingConfirmTitle(int count);

  /// No description provided for @billingConfirmBalance.
  ///
  /// In en, this message translates to:
  /// **'Current balance: {count} Credits'**
  String billingConfirmBalance(int count);

  /// No description provided for @billingConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Continue with {count} Credits'**
  String billingConfirmAction(int count);

  /// No description provided for @billingQuotaAutoFill.
  ///
  /// In en, this message translates to:
  /// **'You\'ve used this month\'s free AI auto-fills · Manual adding is always unlimited.'**
  String get billingQuotaAutoFill;

  /// No description provided for @billingQuotaFairUse.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reached the fair-use limit for this period.'**
  String get billingQuotaFairUse;

  /// No description provided for @billingConcurrentError.
  ///
  /// In en, this message translates to:
  /// **'Your previous image is still generating — try again in a few seconds.'**
  String get billingConcurrentError;

  /// No description provided for @billingDailyBudgetError.
  ///
  /// In en, this message translates to:
  /// **'The studio service is temporarily busy — please try again shortly.'**
  String get billingDailyBudgetError;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsSectionAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsSectionAccount;

  /// No description provided for @settingsAppleAccount.
  ///
  /// In en, this message translates to:
  /// **'Apple Account'**
  String get settingsAppleAccount;

  /// No description provided for @settingsConnectedGoogle.
  ///
  /// In en, this message translates to:
  /// **'Connected with Google'**
  String get settingsConnectedGoogle;

  /// No description provided for @settingsConnectedApple.
  ///
  /// In en, this message translates to:
  /// **'Connected with Apple'**
  String get settingsConnectedApple;

  /// No description provided for @settingsActiveSession.
  ///
  /// In en, this message translates to:
  /// **'Active session'**
  String get settingsActiveSession;

  /// No description provided for @settingsAdminTitle.
  ///
  /// In en, this message translates to:
  /// **'Admin Dashboard (AI Cost)'**
  String get settingsAdminTitle;

  /// No description provided for @settingsAdminSub.
  ///
  /// In en, this message translates to:
  /// **'Per-user AI usage and cost tracking'**
  String get settingsAdminSub;

  /// No description provided for @settingsSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get settingsSignOut;

  /// No description provided for @settingsSignOutSub.
  ///
  /// In en, this message translates to:
  /// **'End your session and return to sign in'**
  String get settingsSignOutSub;

  /// No description provided for @settingsSectionMembership.
  ///
  /// In en, this message translates to:
  /// **'Membership'**
  String get settingsSectionMembership;

  /// No description provided for @settingsUnlimitedSub.
  ///
  /// In en, this message translates to:
  /// **'All studio, mannequin, and AI stylist features unlimited'**
  String get settingsUnlimitedSub;

  /// No description provided for @settingsSectionBilling.
  ///
  /// In en, this message translates to:
  /// **'Ruella Plus & Credits'**
  String get settingsSectionBilling;

  /// No description provided for @settingsFreePlan.
  ///
  /// In en, this message translates to:
  /// **'Free Plan'**
  String get settingsFreePlan;

  /// No description provided for @settingsPlanFallbackSub.
  ///
  /// In en, this message translates to:
  /// **'Plan and credit balance'**
  String get settingsPlanFallbackSub;

  /// No description provided for @settingsPlanCreditsSub.
  ///
  /// In en, this message translates to:
  /// **'{total} Credits total · {monthly} monthly · {pack} pack'**
  String settingsPlanCreditsSub(int total, int monthly, int pack);

  /// No description provided for @settingsWelcomeCreditsTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome Credits'**
  String get settingsWelcomeCreditsTitle;

  /// No description provided for @settingsWelcomeCreditsSub.
  ///
  /// In en, this message translates to:
  /// **'Add {count} more pieces to unlock +4 Welcome Credits.'**
  String settingsWelcomeCreditsSub(int count);

  /// No description provided for @settingsBuyCredits.
  ///
  /// In en, this message translates to:
  /// **'Buy Credit Pack'**
  String get settingsBuyCredits;

  /// No description provided for @settingsBuyCreditsSub.
  ///
  /// In en, this message translates to:
  /// **'Pack credits never expire'**
  String get settingsBuyCreditsSub;

  /// No description provided for @settingsPlanDetails.
  ///
  /// In en, this message translates to:
  /// **'Plan Details'**
  String get settingsPlanDetails;

  /// No description provided for @settingsUpgradePlus.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to Ruella Plus'**
  String get settingsUpgradePlus;

  /// No description provided for @settingsUpgradePlusSub.
  ///
  /// In en, this message translates to:
  /// **'30 monthly credits, Bulk Upload & Style DNA'**
  String get settingsUpgradePlusSub;

  /// No description provided for @settingsManageSub.
  ///
  /// In en, this message translates to:
  /// **'Manage Subscription'**
  String get settingsManageSub;

  /// No description provided for @settingsManageSubIos.
  ///
  /// In en, this message translates to:
  /// **'Open App Store subscription settings'**
  String get settingsManageSubIos;

  /// No description provided for @settingsManageSubAndroid.
  ///
  /// In en, this message translates to:
  /// **'Open Google Play subscription settings'**
  String get settingsManageSubAndroid;

  /// No description provided for @settingsSectionPreferences.
  ///
  /// In en, this message translates to:
  /// **'Style & Preferences'**
  String get settingsSectionPreferences;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsLanguageTr.
  ///
  /// In en, this message translates to:
  /// **'Türkçe'**
  String get settingsLanguageTr;

  /// No description provided for @settingsLanguageEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLanguageEn;

  /// No description provided for @settingsLanguageSub.
  ///
  /// In en, this message translates to:
  /// **'Choose app language and AI stylist language'**
  String get settingsLanguageSub;

  /// No description provided for @settingsStyleProfile.
  ///
  /// In en, this message translates to:
  /// **'Style Profile'**
  String get settingsStyleProfile;

  /// No description provided for @settingsProfileMen.
  ///
  /// In en, this message translates to:
  /// **'Men (male mannequin, modest mode hidden)'**
  String get settingsProfileMen;

  /// No description provided for @settingsProfileWomenOn.
  ///
  /// In en, this message translates to:
  /// **'Women (female mannequin, modest mode on)'**
  String get settingsProfileWomenOn;

  /// No description provided for @settingsProfileWomenOff.
  ///
  /// In en, this message translates to:
  /// **'Women (female mannequin, modest mode off)'**
  String get settingsProfileWomenOff;

  /// No description provided for @settingsProfileError.
  ///
  /// In en, this message translates to:
  /// **'Could not update profile: {error}'**
  String settingsProfileError(String error);

  /// No description provided for @settingsPaperTone.
  ///
  /// In en, this message translates to:
  /// **'Paper Tone'**
  String get settingsPaperTone;

  /// No description provided for @settingsPaperAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto (warmer tone after 8 PM)'**
  String get settingsPaperAuto;

  /// No description provided for @settingsPaperDay.
  ///
  /// In en, this message translates to:
  /// **'Daylight (#FAF8F4)'**
  String get settingsPaperDay;

  /// No description provided for @settingsPaperCandle.
  ///
  /// In en, this message translates to:
  /// **'Candlelight (#F5EFE6)'**
  String get settingsPaperCandle;

  /// No description provided for @settingsPaperDayShort.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get settingsPaperDayShort;

  /// No description provided for @settingsPaperCandleShort.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get settingsPaperCandleShort;

  /// No description provided for @settingsMorningReminder.
  ///
  /// In en, this message translates to:
  /// **'Morning Outfit Reminder'**
  String get settingsMorningReminder;

  /// No description provided for @settingsMorningReminderOn.
  ///
  /// In en, this message translates to:
  /// **'Every morning at {time} — 3 ready looks'**
  String settingsMorningReminderOn(String time);

  /// No description provided for @settingsMorningReminderOff.
  ///
  /// In en, this message translates to:
  /// **'Get a morning nudge based on today\'s weather'**
  String get settingsMorningReminderOff;

  /// No description provided for @settingsReminderPermDenied.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off — enable Ruella in system Settings'**
  String get settingsReminderPermDenied;

  /// No description provided for @settingsReminderTime.
  ///
  /// In en, this message translates to:
  /// **'Reminder Time'**
  String get settingsReminderTime;

  /// No description provided for @settingsWeatherCity.
  ///
  /// In en, this message translates to:
  /// **'Weather City'**
  String get settingsWeatherCity;

  /// No description provided for @settingsCityLabel.
  ///
  /// In en, this message translates to:
  /// **'City name'**
  String get settingsCityLabel;

  /// No description provided for @settingsCityHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. London, New York, Istanbul'**
  String get settingsCityHint;

  /// No description provided for @settingsCityUpdated.
  ///
  /// In en, this message translates to:
  /// **'City updated to \"{city}\" ✓'**
  String settingsCityUpdated(String city);

  /// No description provided for @settingsNoRepeatTitle.
  ///
  /// In en, this message translates to:
  /// **'Repeat-Wear Warning'**
  String get settingsNoRepeatTitle;

  /// No description provided for @settingsNoRepeatSub.
  ///
  /// In en, this message translates to:
  /// **'Main pieces worn in the last {days} days'**
  String settingsNoRepeatSub(int days);

  /// No description provided for @settingsSectionSmartTools.
  ///
  /// In en, this message translates to:
  /// **'Smart Closet Tools'**
  String get settingsSectionSmartTools;

  /// No description provided for @settingsBackfillTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-Fill Missing Details with AI'**
  String get settingsBackfillTitle;

  /// No description provided for @settingsBackfillDone.
  ///
  /// In en, this message translates to:
  /// **'All pieces are fully tagged'**
  String get settingsBackfillDone;

  /// No description provided for @settingsBackfillPending.
  ///
  /// In en, this message translates to:
  /// **'{count} pieces have missing fields'**
  String settingsBackfillPending(int count);

  /// No description provided for @settingsBackfillDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Fill Missing Details'**
  String get settingsBackfillDialogTitle;

  /// No description provided for @settingsBackfillDialogBody.
  ///
  /// In en, this message translates to:
  /// **'AI will review photos for {count} pieces and fill only blank fields (fit, fabric, subcategory, color, pattern, season, occasion).\n\nExisting tags won\'t be overwritten.'**
  String settingsBackfillDialogBody(int count);

  /// No description provided for @settingsBackfillRunningTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Fill in Progress'**
  String get settingsBackfillRunningTitle;

  /// No description provided for @settingsBackfillStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping after current batch...'**
  String get settingsBackfillStopping;

  /// No description provided for @settingsBackfillProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} / {total} processed ({updated} updated)...'**
  String settingsBackfillProgress(int done, int total, int updated);

  /// No description provided for @settingsBackfillPartialErr.
  ///
  /// In en, this message translates to:
  /// **'Error ({updated} updated): {error}'**
  String settingsBackfillPartialErr(int updated, String error);

  /// No description provided for @settingsBackfillStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped ({updated} pieces updated)'**
  String settingsBackfillStopped(int updated);

  /// No description provided for @settingsBackfillComplete.
  ///
  /// In en, this message translates to:
  /// **'Updated missing details on {updated} pieces ✓'**
  String settingsBackfillComplete(int updated);

  /// No description provided for @settingsAuditTitle.
  ///
  /// In en, this message translates to:
  /// **'Tag Consistency Audit'**
  String get settingsAuditTitle;

  /// No description provided for @settingsAuditSub.
  ///
  /// In en, this message translates to:
  /// **'Review possible wrong seasons, fabrics, or fits'**
  String get settingsAuditSub;

  /// No description provided for @settingsAuditRunning.
  ///
  /// In en, this message translates to:
  /// **'Auditing wardrobe tags...'**
  String get settingsAuditRunning;

  /// No description provided for @settingsAuditError.
  ///
  /// In en, this message translates to:
  /// **'Audit error: {error}'**
  String settingsAuditError(String error);

  /// No description provided for @settingsAuditClean.
  ///
  /// In en, this message translates to:
  /// **'No inconsistent tags found — looking great ✓'**
  String get settingsAuditClean;

  /// No description provided for @settingsBatchMannequinTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate Missing Mannequin Looks'**
  String get settingsBatchMannequinTitle;

  /// No description provided for @settingsBatchMannequinDone.
  ///
  /// In en, this message translates to:
  /// **'All saved outfits already have a mannequin photo'**
  String get settingsBatchMannequinDone;

  /// No description provided for @settingsBatchMannequinMissing.
  ///
  /// In en, this message translates to:
  /// **'{count} outfits are missing a mannequin photo'**
  String settingsBatchMannequinMissing(int count);

  /// No description provided for @settingsBatchMannequinMissingCost.
  ///
  /// In en, this message translates to:
  /// **'{count} outfits missing a mannequin photo · 2 Credits/outfit'**
  String settingsBatchMannequinMissingCost(int count);

  /// No description provided for @settingsBatchMannequinUnlimitedTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate Mannequin Photos'**
  String get settingsBatchMannequinUnlimitedTitle;

  /// No description provided for @settingsBatchMannequinUnlimitedBody.
  ///
  /// In en, this message translates to:
  /// **'Generate mannequin photos for {count} outfits?'**
  String settingsBatchMannequinUnlimitedBody(int count);

  /// No description provided for @settingsBatchMannequinPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Batch Mannequin Credit Preview'**
  String get settingsBatchMannequinPreviewTitle;

  /// No description provided for @settingsBatchMannequinPreviewBody.
  ///
  /// In en, this message translates to:
  /// **'{count} outfits × 2 Credits = {cost} Credits'**
  String settingsBatchMannequinPreviewBody(int count, int cost);

  /// No description provided for @settingsBatchMannequinBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance: {balance} Credits'**
  String settingsBatchMannequinBalance(int balance);

  /// No description provided for @settingsBatchMannequinFirstN.
  ///
  /// In en, this message translates to:
  /// **'Generate First {count}'**
  String settingsBatchMannequinFirstN(int count);

  /// No description provided for @settingsBatchMannequinStart.
  ///
  /// In en, this message translates to:
  /// **'Start with {cost} Credits'**
  String settingsBatchMannequinStart(int cost);

  /// No description provided for @settingsBatchMannequinProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Generating Mannequin Photos'**
  String get settingsBatchMannequinProgressTitle;

  /// No description provided for @settingsBatchMannequinProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} / {total} processed'**
  String settingsBatchMannequinProgress(int done, int total);

  /// No description provided for @settingsBatchMannequinFailedSuffix.
  ///
  /// In en, this message translates to:
  /// **' ({failed} failed)'**
  String settingsBatchMannequinFailedSuffix(int failed);

  /// No description provided for @settingsBatchMannequinStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped ({done}/{total} processed, {failed} failed)'**
  String settingsBatchMannequinStopped(int done, int total, int failed);

  /// No description provided for @settingsBatchMannequinDoneSnack.
  ///
  /// In en, this message translates to:
  /// **'Done: {ok}/{total} mannequin photos generated ✓'**
  String settingsBatchMannequinDoneSnack(int ok, int total);

  /// No description provided for @settingsSectionData.
  ///
  /// In en, this message translates to:
  /// **'Data Management'**
  String get settingsSectionData;

  /// No description provided for @settingsExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Backup'**
  String get settingsExportTitle;

  /// No description provided for @settingsExportSub.
  ///
  /// In en, this message translates to:
  /// **'Save a backup file of your wardrobe'**
  String get settingsExportSub;

  /// No description provided for @settingsExportError.
  ///
  /// In en, this message translates to:
  /// **'Backup error: {error}'**
  String settingsExportError(String error);

  /// No description provided for @settingsImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Backup'**
  String get settingsImportTitle;

  /// No description provided for @settingsImportSub.
  ///
  /// In en, this message translates to:
  /// **'Restore from a saved backup file'**
  String get settingsImportSub;

  /// No description provided for @settingsImportBody.
  ///
  /// In en, this message translates to:
  /// **'Select a saved backup file to restore your wardrobe. Existing items are kept and new items are added.'**
  String get settingsImportBody;

  /// No description provided for @settingsImportPick.
  ///
  /// In en, this message translates to:
  /// **'Choose File'**
  String get settingsImportPick;

  /// No description provided for @settingsImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'{count} items imported ✓'**
  String settingsImportSuccess(int count);

  /// No description provided for @settingsImportEmpty.
  ///
  /// In en, this message translates to:
  /// **'No file selected or no data found'**
  String get settingsImportEmpty;

  /// No description provided for @settingsImportError.
  ///
  /// In en, this message translates to:
  /// **'Import error: {error}'**
  String settingsImportError(String error);

  /// No description provided for @settingsSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsSectionAbout;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version 1.0.0'**
  String get settingsVersion;

  /// No description provided for @settingsReplayOnboarding.
  ///
  /// In en, this message translates to:
  /// **'View Welcome Guide'**
  String get settingsReplayOnboarding;

  /// No description provided for @settingsReplayOnboardingSub.
  ///
  /// In en, this message translates to:
  /// **'Revisit setup and style preferences'**
  String get settingsReplayOnboardingSub;

  /// No description provided for @settingsAiConsentTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Data Permission'**
  String get settingsAiConsentTitle;

  /// No description provided for @settingsAiConsentSub.
  ///
  /// In en, this message translates to:
  /// **'Garment photos and style prompts are processed with Google Vertex AI (Gemini)'**
  String get settingsAiConsentSub;

  /// No description provided for @settingsPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get settingsPrivacyTitle;

  /// No description provided for @settingsPrivacySub.
  ///
  /// In en, this message translates to:
  /// **'Your wardrobe stays private and belongs only to you.'**
  String get settingsPrivacySub;

  /// No description provided for @settingsSupportTitle.
  ///
  /// In en, this message translates to:
  /// **'Support & Contact'**
  String get settingsSupportTitle;

  /// No description provided for @settingsDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete My Account'**
  String get settingsDeleteAccount;

  /// No description provided for @settingsDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get settingsDeleteTitle;

  /// No description provided for @settingsDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone. All your clothing items, outfits, calendar entries, and uploaded photos will be permanently deleted.'**
  String get settingsDeleteBody;

  /// No description provided for @settingsDeleteIosSubNote.
  ///
  /// In en, this message translates to:
  /// **'\n\nNote: If you have an active App Store subscription, cancel it separately in iPhone Settings → Apple Account → Subscriptions.'**
  String get settingsDeleteIosSubNote;

  /// No description provided for @settingsDeleteStep2Title.
  ///
  /// In en, this message translates to:
  /// **'Final confirmation'**
  String get settingsDeleteStep2Title;

  /// No description provided for @settingsDeleteStep2Prompt.
  ///
  /// In en, this message translates to:
  /// **'Type DELETE below to confirm permanent deletion:'**
  String get settingsDeleteStep2Prompt;

  /// No description provided for @settingsDeleteStep2Word.
  ///
  /// In en, this message translates to:
  /// **'DELETE'**
  String get settingsDeleteStep2Word;

  /// No description provided for @settingsDeleteStep2Button.
  ///
  /// In en, this message translates to:
  /// **'Permanently Delete Account'**
  String get settingsDeleteStep2Button;

  /// No description provided for @settingsDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete account: {error}'**
  String settingsDeleteFailed(String error);

  /// No description provided for @aiConsentTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Data Permission'**
  String get aiConsentTitle;

  /// No description provided for @aiConsentIntro.
  ///
  /// In en, this message translates to:
  /// **'This feature securely sends your uploaded garment photos, style notes, and outfit requests to our third-party AI provider, Google Cloud Vertex AI (Gemini), in Europe (europe-west1).'**
  String get aiConsentIntro;

  /// No description provided for @aiConsentBullets.
  ///
  /// In en, this message translates to:
  /// **'• Your data is processed solely for tagging, studio touch-ups, mannequin looks, and outfit suggestions you request.\n• It is never used for advertising or general AI model training.\n• If you decline, you can continue using your closet, outfits, and calendar manually.\n• You can change this anytime under Settings → AI Data Permission.'**
  String get aiConsentBullets;

  /// No description provided for @aiConsentGrant.
  ///
  /// In en, this message translates to:
  /// **'Allow & Continue'**
  String get aiConsentGrant;

  /// No description provided for @reportButton.
  ///
  /// In en, this message translates to:
  /// **'Report Result'**
  String get reportButton;

  /// No description provided for @reportSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Report AI Result'**
  String get reportSheetTitle;

  /// No description provided for @reportSheetSub.
  ///
  /// In en, this message translates to:
  /// **'We\'ll review this output to improve AI quality and safety.'**
  String get reportSheetSub;

  /// No description provided for @reportReason1.
  ///
  /// In en, this message translates to:
  /// **'Inappropriate or offensive content'**
  String get reportReason1;

  /// No description provided for @reportReason2.
  ///
  /// In en, this message translates to:
  /// **'Distorted or unrealistic image'**
  String get reportReason2;

  /// No description provided for @reportReason3.
  ///
  /// In en, this message translates to:
  /// **'Wrong style or category tag'**
  String get reportReason3;

  /// No description provided for @reportReason4.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get reportReason4;

  /// No description provided for @reportDetailsLabel.
  ///
  /// In en, this message translates to:
  /// **'Details (optional)'**
  String get reportDetailsLabel;

  /// No description provided for @reportDetailsHint.
  ///
  /// In en, this message translates to:
  /// **'Briefly describe the issue...'**
  String get reportDetailsHint;

  /// No description provided for @reportSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit Report'**
  String get reportSubmit;

  /// No description provided for @reportSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Thanks — your feedback has been sent.'**
  String get reportSubmitted;

  /// No description provided for @reportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send report. Please try again.'**
  String get reportFailed;

  /// No description provided for @auditTitle.
  ///
  /// In en, this message translates to:
  /// **'Tag Audit'**
  String get auditTitle;

  /// No description provided for @auditEyebrowDone.
  ///
  /// In en, this message translates to:
  /// **'SMART AUDIT · COMPLETE'**
  String get auditEyebrowDone;

  /// No description provided for @auditEyebrowSuggestions.
  ///
  /// In en, this message translates to:
  /// **'SMART AUDIT · {count} SUGGESTIONS'**
  String auditEyebrowSuggestions(int count);

  /// No description provided for @auditEyebrowRemaining.
  ///
  /// In en, this message translates to:
  /// **'SMART AUDIT · {count} LEFT'**
  String auditEyebrowRemaining(int count);

  /// No description provided for @auditAppliedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} fixes applied'**
  String auditAppliedCount(int count);

  /// No description provided for @auditHint.
  ///
  /// In en, this message translates to:
  /// **'Review each suggestion and apply with one tap.'**
  String get auditHint;

  /// No description provided for @auditApplyAll.
  ///
  /// In en, this message translates to:
  /// **'Approve All'**
  String get auditApplyAll;

  /// No description provided for @auditCurrentLabel.
  ///
  /// In en, this message translates to:
  /// **'CURRENT'**
  String get auditCurrentLabel;

  /// No description provided for @auditSuggestedLabel.
  ///
  /// In en, this message translates to:
  /// **'SUGGESTED'**
  String get auditSuggestedLabel;

  /// No description provided for @auditUnspecified.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get auditUnspecified;

  /// No description provided for @auditIgnore.
  ///
  /// In en, this message translates to:
  /// **'Ignore'**
  String get auditIgnore;

  /// No description provided for @auditUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update {name}: {error}'**
  String auditUpdateFailed(String name, String error);

  /// No description provided for @auditFieldSubCategory.
  ///
  /// In en, this message translates to:
  /// **'Subcategory'**
  String get auditFieldSubCategory;

  /// No description provided for @auditFieldFit.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get auditFieldFit;

  /// No description provided for @auditFieldFabric.
  ///
  /// In en, this message translates to:
  /// **'Fabric'**
  String get auditFieldFabric;

  /// No description provided for @auditFieldSeason.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get auditFieldSeason;

  /// No description provided for @auditFieldOccasion.
  ///
  /// In en, this message translates to:
  /// **'Occasion'**
  String get auditFieldOccasion;

  /// No description provided for @auditFieldPattern.
  ///
  /// In en, this message translates to:
  /// **'Pattern'**
  String get auditFieldPattern;

  /// No description provided for @auditFieldDefault.
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get auditFieldDefault;

  /// No description provided for @auditDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Audit complete'**
  String get auditDoneTitle;

  /// No description provided for @auditDoneApplied.
  ///
  /// In en, this message translates to:
  /// **'{count} tags updated'**
  String auditDoneApplied(int count);

  /// No description provided for @auditDoneDismissed.
  ///
  /// In en, this message translates to:
  /// **'{count} ignored'**
  String auditDoneDismissed(int count);

  /// No description provided for @shareError.
  ///
  /// In en, this message translates to:
  /// **'Share error: {error}'**
  String shareError(String error);

  /// No description provided for @shareThemeEspresso.
  ///
  /// In en, this message translates to:
  /// **'Espresso'**
  String get shareThemeEspresso;

  /// No description provided for @shareThemeParchment.
  ///
  /// In en, this message translates to:
  /// **'Parchment'**
  String get shareThemeParchment;

  /// No description provided for @shareVoteEyebrow.
  ///
  /// In en, this message translates to:
  /// **'BUY OR PASS?  ·  FITTING ROOM'**
  String get shareVoteEyebrow;

  /// No description provided for @shareVotePlusOutfits.
  ///
  /// In en, this message translates to:
  /// **'+{count} LOOKS'**
  String shareVotePlusOutfits(int count);

  /// No description provided for @shareVoteFallbackQuote.
  ///
  /// In en, this message translates to:
  /// **'How would {name} pair with your closet? You decide.'**
  String shareVoteFallbackQuote(String name);

  /// No description provided for @shareVoteMatchesEyebrow.
  ///
  /// In en, this message translates to:
  /// **'MATCHES FROM MY CLOSET'**
  String get shareVoteMatchesEyebrow;

  /// No description provided for @shareOotdEyebrow.
  ///
  /// In en, this message translates to:
  /// **'OUTFIT OF THE DAY'**
  String get shareOotdEyebrow;

  /// No description provided for @shareOotdMeta.
  ///
  /// In en, this message translates to:
  /// **'{count} PIECES  ·  LOOKBOOK'**
  String shareOotdMeta(int count);

  /// No description provided for @shareWrappedEyebrow.
  ///
  /// In en, this message translates to:
  /// **'MY CLOSET WRAPPED  ·  {year}'**
  String shareWrappedEyebrow(int year);

  /// No description provided for @shareWrappedFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'My Style Snapshot'**
  String get shareWrappedFallbackTitle;

  /// No description provided for @shareWrappedTopCategory.
  ///
  /// In en, this message translates to:
  /// **'TOP CATEGORY'**
  String get shareWrappedTopCategory;

  /// No description provided for @shareWrappedValue.
  ///
  /// In en, this message translates to:
  /// **'VALUE'**
  String get shareWrappedValue;

  /// No description provided for @shareWrappedColorDna.
  ///
  /// In en, this message translates to:
  /// **'COLOR DNA STRIP'**
  String get shareWrappedColorDna;

  /// No description provided for @shareWrappedCategoryRow.
  ///
  /// In en, this message translates to:
  /// **'{count} pcs · {pct}%'**
  String shareWrappedCategoryRow(int count, int pct);

  /// No description provided for @shareMonthlyEyebrow.
  ///
  /// In en, this message translates to:
  /// **'OOTD JOURNAL  ·  {count} DAYS'**
  String shareMonthlyEyebrow(int count);

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get commonMore;

  /// No description provided for @commonUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get commonUndo;

  /// No description provided for @commonView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get commonView;

  /// No description provided for @commonOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get commonOriginal;

  /// No description provided for @commonStudio.
  ///
  /// In en, this message translates to:
  /// **'Studio'**
  String get commonStudio;

  /// No description provided for @commonUnselected.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get commonUnselected;

  /// No description provided for @commonNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get commonNotes;

  /// No description provided for @commonNotesOptional.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get commonNotesOptional;

  /// No description provided for @commonNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Care tips, where you bought it, etc.'**
  String get commonNotesHint;

  /// No description provided for @commonBrand.
  ///
  /// In en, this message translates to:
  /// **'Brand'**
  String get commonBrand;

  /// No description provided for @commonPrice.
  ///
  /// In en, this message translates to:
  /// **'Price ({symbol})'**
  String commonPrice(String symbol);

  /// No description provided for @commonCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get commonCategory;

  /// No description provided for @commonCategoryReq.
  ///
  /// In en, this message translates to:
  /// **'Category *'**
  String get commonCategoryReq;

  /// No description provided for @commonSubCategory.
  ///
  /// In en, this message translates to:
  /// **'Subcategory'**
  String get commonSubCategory;

  /// No description provided for @commonFit.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get commonFit;

  /// No description provided for @commonFabric.
  ///
  /// In en, this message translates to:
  /// **'Fabric / Texture'**
  String get commonFabric;

  /// No description provided for @commonPattern.
  ///
  /// In en, this message translates to:
  /// **'Pattern'**
  String get commonPattern;

  /// No description provided for @commonColors.
  ///
  /// In en, this message translates to:
  /// **'Colors'**
  String get commonColors;

  /// No description provided for @commonFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get commonFavorite;

  /// No description provided for @commonArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get commonArchive;

  /// No description provided for @commonUnarchive.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get commonUnarchive;

  /// No description provided for @commonTodayUpper.
  ///
  /// In en, this message translates to:
  /// **'TODAY'**
  String get commonTodayUpper;

  /// No description provided for @commonNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get commonNext;

  /// No description provided for @commonPrev.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get commonPrev;

  /// No description provided for @commonCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get commonCreate;

  /// No description provided for @commonSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get commonSaveChanges;

  /// No description provided for @commonNameReq.
  ///
  /// In en, this message translates to:
  /// **'Please enter a name'**
  String get commonNameReq;

  /// No description provided for @commonDeletedItem.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" deleted'**
  String commonDeletedItem(String name);

  /// No description provided for @commonSavedNamed.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" saved ✓'**
  String commonSavedNamed(String name);

  /// No description provided for @commonSavedToOutfits.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" saved to outfits'**
  String commonSavedToOutfits(String name);

  /// No description provided for @commonSaveError.
  ///
  /// In en, this message translates to:
  /// **'Save error: {error}'**
  String commonSaveError(String error);

  /// No description provided for @commonGoBack.
  ///
  /// In en, this message translates to:
  /// **'Go Back'**
  String get commonGoBack;

  /// No description provided for @commonUse.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get commonUse;

  /// No description provided for @commonRetryShort.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetryShort;

  /// No description provided for @commonRetryCredits.
  ///
  /// In en, this message translates to:
  /// **'Retry · {count} Credits'**
  String commonRetryCredits(int count);

  /// No description provided for @commonSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get commonSelect;

  /// No description provided for @commonSkipShort.
  ///
  /// In en, this message translates to:
  /// **'Pass'**
  String get commonSkipShort;

  /// No description provided for @commonPickFile.
  ///
  /// In en, this message translates to:
  /// **'Choose File'**
  String get commonPickFile;

  /// No description provided for @commonLock.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get commonLock;

  /// No description provided for @commonLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get commonLocked;

  /// No description provided for @commonUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get commonUnlock;

  /// No description provided for @commonMannequin.
  ///
  /// In en, this message translates to:
  /// **'Mannequin'**
  String get commonMannequin;

  /// No description provided for @commonMannequinView.
  ///
  /// In en, this message translates to:
  /// **'Try on Mannequin'**
  String get commonMannequinView;

  /// No description provided for @commonMannequinViewCredits.
  ///
  /// In en, this message translates to:
  /// **'Mannequin · 2 Credits'**
  String get commonMannequinViewCredits;

  /// No description provided for @commonHeadToToe.
  ///
  /// In en, this message translates to:
  /// **'Head to Toe'**
  String get commonHeadToToe;

  /// No description provided for @commonGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get commonGrid;

  /// No description provided for @commonAiStylist.
  ///
  /// In en, this message translates to:
  /// **'AI Stylist'**
  String get commonAiStylist;

  /// No description provided for @commonReviewing.
  ///
  /// In en, this message translates to:
  /// **'Reviewing'**
  String get commonReviewing;

  /// No description provided for @commonLogWornToday.
  ///
  /// In en, this message translates to:
  /// **'Wore It Today'**
  String get commonLogWornToday;

  /// No description provided for @commonAddCategory.
  ///
  /// In en, this message translates to:
  /// **'Add New Category'**
  String get commonAddCategory;

  /// No description provided for @commonCategoryName.
  ///
  /// In en, this message translates to:
  /// **'Category Name'**
  String get commonCategoryName;

  /// No description provided for @commonCategoryHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Swimwear'**
  String get commonCategoryHint;

  /// No description provided for @commonPhotoChange.
  ///
  /// In en, this message translates to:
  /// **'Change Photo'**
  String get commonPhotoChange;

  /// No description provided for @commonStudioReady.
  ///
  /// In en, this message translates to:
  /// **'Studio photo ready'**
  String get commonStudioReady;

  /// No description provided for @commonStudioError.
  ///
  /// In en, this message translates to:
  /// **'Studio photo error: {error}'**
  String commonStudioError(String error);

  /// No description provided for @commonPickCameraTitle.
  ///
  /// In en, this message translates to:
  /// **'Take Photo'**
  String get commonPickCameraTitle;

  /// No description provided for @commonPickCameraSub.
  ///
  /// In en, this message translates to:
  /// **'Take a new garment photo'**
  String get commonPickCameraSub;

  /// No description provided for @commonPickGalleryTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose from Gallery'**
  String get commonPickGalleryTitle;

  /// No description provided for @commonPickGallerySub.
  ///
  /// In en, this message translates to:
  /// **'Upload an existing photo'**
  String get commonPickGallerySub;

  /// No description provided for @addItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Piece'**
  String get addItemTitle;

  /// No description provided for @addItemToCloset.
  ///
  /// In en, this message translates to:
  /// **'Add to Closet'**
  String get addItemToCloset;

  /// No description provided for @addItemLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Import from Product Link'**
  String get addItemLinkTitle;

  /// No description provided for @addItemLinkHint.
  ///
  /// In en, this message translates to:
  /// **'Paste https://... product link'**
  String get addItemLinkHint;

  /// No description provided for @addItemFetching.
  ///
  /// In en, this message translates to:
  /// **'Fetching...'**
  String get addItemFetching;

  /// No description provided for @addItemFetch.
  ///
  /// In en, this message translates to:
  /// **'Fetch'**
  String get addItemFetch;

  /// No description provided for @addItemStudioPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing studio photo...'**
  String get addItemStudioPreparing;

  /// No description provided for @addItemFilling.
  ///
  /// In en, this message translates to:
  /// **'Filling details...'**
  String get addItemFilling;

  /// No description provided for @addItemStudioAndAi.
  ///
  /// In en, this message translates to:
  /// **'Studio + AI Fill'**
  String get addItemStudioAndAi;

  /// No description provided for @addItemFillOnly.
  ///
  /// In en, this message translates to:
  /// **'AI Fill Only'**
  String get addItemFillOnly;

  /// No description provided for @addItemStudioOnly.
  ///
  /// In en, this message translates to:
  /// **'Studio Only'**
  String get addItemStudioOnly;

  /// No description provided for @addItemAutoFillLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} free AI auto-fills left this month · Manual adding is unlimited'**
  String addItemAutoFillLeft(int count);

  /// No description provided for @addItemAutoFillNone.
  ///
  /// In en, this message translates to:
  /// **'Free AI auto-fills used up · Manual adding is always unlimited'**
  String get addItemAutoFillNone;

  /// No description provided for @addItemEssentials.
  ///
  /// In en, this message translates to:
  /// **'Essential Details'**
  String get addItemEssentials;

  /// No description provided for @addItemNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Piece Name *'**
  String get addItemNameLabel;

  /// No description provided for @addItemNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Ecru Linen Shirt'**
  String get addItemNameHint;

  /// No description provided for @addItemMoreDetails.
  ///
  /// In en, this message translates to:
  /// **'More Details'**
  String get addItemMoreDetails;

  /// No description provided for @addItemDetailsFilled.
  ///
  /// In en, this message translates to:
  /// **'{count} filled'**
  String addItemDetailsFilled(int count);

  /// No description provided for @addItemMoreDetailsSub.
  ///
  /// In en, this message translates to:
  /// **'Pattern, fit, fabric, season, brand, and price'**
  String get addItemMoreDetailsSub;

  /// No description provided for @addItemPriceHelperWishlist.
  ///
  /// In en, this message translates to:
  /// **'Adding a price helps calculate value score'**
  String get addItemPriceHelperWishlist;

  /// No description provided for @addItemPurchaseDate.
  ///
  /// In en, this message translates to:
  /// **'Purchase Date'**
  String get addItemPurchaseDate;

  /// No description provided for @addItemTapToChange.
  ///
  /// In en, this message translates to:
  /// **'Tap to change'**
  String get addItemTapToChange;

  /// No description provided for @addItemOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get addItemOptional;

  /// No description provided for @addItemSaveToCloset.
  ///
  /// In en, this message translates to:
  /// **'Add to Closet'**
  String get addItemSaveToCloset;

  /// No description provided for @addItemPickPhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Take or Choose a Photo'**
  String get addItemPickPhotoTitle;

  /// No description provided for @addItemPickPhotoSub.
  ///
  /// In en, this message translates to:
  /// **'Then clean up the background and auto-tag with one tap'**
  String get addItemPickPhotoSub;

  /// No description provided for @addItemNeedPhoto.
  ///
  /// In en, this message translates to:
  /// **'Please add a photo'**
  String get addItemNeedPhoto;

  /// No description provided for @addItemBonusUnlocked.
  ///
  /// In en, this message translates to:
  /// **'You added your 3rd piece — +4 Welcome Credits unlocked!'**
  String get addItemBonusUnlocked;

  /// No description provided for @addItemAddedWishlist.
  ///
  /// In en, this message translates to:
  /// **'Added to wishlist'**
  String get addItemAddedWishlist;

  /// No description provided for @addItemAddedCloset.
  ///
  /// In en, this message translates to:
  /// **'Added to your closet'**
  String get addItemAddedCloset;

  /// No description provided for @addItemAiFilled.
  ///
  /// In en, this message translates to:
  /// **'AI filled the details'**
  String get addItemAiFilled;

  /// No description provided for @addItemAiError.
  ///
  /// In en, this message translates to:
  /// **'AI analysis error: {error}'**
  String addItemAiError(String error);

  /// No description provided for @addItemNeedLink.
  ///
  /// In en, this message translates to:
  /// **'Please enter a product link'**
  String get addItemNeedLink;

  /// No description provided for @addItemFetchedNoPhoto.
  ///
  /// In en, this message translates to:
  /// **'Details imported — you can add the photo manually'**
  String get addItemFetchedNoPhoto;

  /// No description provided for @addItemFetched.
  ///
  /// In en, this message translates to:
  /// **'Product details imported'**
  String get addItemFetched;

  /// No description provided for @addItemFetchError.
  ///
  /// In en, this message translates to:
  /// **'Import error: {error}'**
  String addItemFetchError(String error);

  /// No description provided for @editItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Piece'**
  String get editItemTitle;

  /// No description provided for @editItemInCloset.
  ///
  /// In en, this message translates to:
  /// **'In My Closet'**
  String get editItemInCloset;

  /// No description provided for @editItemGenerating.
  ///
  /// In en, this message translates to:
  /// **'Generating...'**
  String get editItemGenerating;

  /// No description provided for @editItemMakeStudio.
  ///
  /// In en, this message translates to:
  /// **'Make Studio Photo'**
  String get editItemMakeStudio;

  /// No description provided for @editItemDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get editItemDetails;

  /// No description provided for @editItemUpdated.
  ///
  /// In en, this message translates to:
  /// **'Piece updated'**
  String get editItemUpdated;

  /// No description provided for @bulkTitle.
  ///
  /// In en, this message translates to:
  /// **'Bulk Photo Upload'**
  String get bulkTitle;

  /// No description provided for @bulkLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlocks with Ruella Plus'**
  String get bulkLockedTitle;

  /// No description provided for @bulkLockedMsg.
  ///
  /// In en, this message translates to:
  /// **'Ruella Plus is required to upload and auto-tag multiple photos in a batch.'**
  String get bulkLockedMsg;

  /// No description provided for @bulkStudioPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Studio Credit Preview'**
  String get bulkStudioPreviewTitle;

  /// No description provided for @bulkStudioPreviewBody.
  ///
  /// In en, this message translates to:
  /// **'{count} photos × 1 Credit = {count} Credits\nBalance: {balance} Credits'**
  String bulkStudioPreviewBody(int count, int balance);

  /// No description provided for @bulkStudioStart.
  ///
  /// In en, this message translates to:
  /// **'Start with {count} Credits'**
  String bulkStudioStart(int count);

  /// No description provided for @bulkStudioFirstN.
  ///
  /// In en, this message translates to:
  /// **'Apply Studio to First {count}'**
  String bulkStudioFirstN(int count);

  /// No description provided for @bulkContinueNoStudio.
  ///
  /// In en, this message translates to:
  /// **'Continue without Studio (0 Credits)'**
  String get bulkContinueNoStudio;

  /// No description provided for @bulkStudioToggle.
  ///
  /// In en, this message translates to:
  /// **'Apply AI Studio Photo'**
  String get bulkStudioToggle;

  /// No description provided for @bulkStudioSubUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Converts each photo to a clean studio background'**
  String get bulkStudioSubUnlimited;

  /// No description provided for @bulkStudioSubBalance.
  ///
  /// In en, this message translates to:
  /// **'1 Credit / photo · Balance: {balance} Credits'**
  String bulkStudioSubBalance(int balance);

  /// No description provided for @bulkStudioSubDefault.
  ///
  /// In en, this message translates to:
  /// **'1 Credit / photo · Clean studio background'**
  String get bulkStudioSubDefault;

  /// No description provided for @bulkPickMulti.
  ///
  /// In en, this message translates to:
  /// **'Select Multiple Photos'**
  String get bulkPickMulti;

  /// No description provided for @bulkPickMore.
  ///
  /// In en, this message translates to:
  /// **'Add More Photos'**
  String get bulkPickMore;

  /// No description provided for @bulkEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Fill your closet quickly'**
  String get bulkEmptyTitle;

  /// No description provided for @bulkEmptyMsg.
  ///
  /// In en, this message translates to:
  /// **'Pick multiple photos — I\'ll upload and tag each one so you just review and save'**
  String get bulkEmptyMsg;

  /// No description provided for @bulkNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get bulkNameLabel;

  /// No description provided for @bulkSaveAll.
  ///
  /// In en, this message translates to:
  /// **'Save All ({count})'**
  String bulkSaveAll(int count);

  /// No description provided for @bulkSavedSnack.
  ///
  /// In en, this message translates to:
  /// **'{count} pieces added to your closet'**
  String bulkSavedSnack(int count);

  /// No description provided for @bulkStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Queued...'**
  String get bulkStatusPending;

  /// No description provided for @bulkStatusUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading...'**
  String get bulkStatusUploading;

  /// No description provided for @bulkStatusTouchUp.
  ///
  /// In en, this message translates to:
  /// **'Preparing studio...'**
  String get bulkStatusTouchUp;

  /// No description provided for @bulkStatusTagging.
  ///
  /// In en, this message translates to:
  /// **'AI tagging...'**
  String get bulkStatusTagging;

  /// No description provided for @bulkStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready to save'**
  String get bulkStatusReady;

  /// No description provided for @bulkStatusSaved.
  ///
  /// In en, this message translates to:
  /// **'Added to closet'**
  String get bulkStatusSaved;

  /// No description provided for @detailRailLabel.
  ///
  /// In en, this message translates to:
  /// **'RACK {current} / {total}'**
  String detailRailLabel(String current, String total);

  /// No description provided for @detailHeader.
  ///
  /// In en, this message translates to:
  /// **'PIECE DETAIL'**
  String get detailHeader;

  /// No description provided for @detailPrevPiece.
  ///
  /// In en, this message translates to:
  /// **'Previous piece'**
  String get detailPrevPiece;

  /// No description provided for @detailNextPiece.
  ///
  /// In en, this message translates to:
  /// **'Next piece'**
  String get detailNextPiece;

  /// No description provided for @detailPurchased.
  ///
  /// In en, this message translates to:
  /// **'Mark Purchased'**
  String get detailPurchased;

  /// No description provided for @detailTryOutfits.
  ///
  /// In en, this message translates to:
  /// **'Try Outfits'**
  String get detailTryOutfits;

  /// No description provided for @detailArchived.
  ///
  /// In en, this message translates to:
  /// **'Moved to archive'**
  String get detailArchived;

  /// No description provided for @detailUnarchived.
  ///
  /// In en, this message translates to:
  /// **'Removed from archive'**
  String get detailUnarchived;

  /// No description provided for @detailMoveToClosetTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to Closet'**
  String get detailMoveToClosetTitle;

  /// No description provided for @detailPurchasePriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Purchase Price ({symbol})'**
  String detailPurchasePriceLabel(String symbol);

  /// No description provided for @detailMoveBtn.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get detailMoveBtn;

  /// No description provided for @detailMovedSnack.
  ///
  /// In en, this message translates to:
  /// **'Added to your closet — rated looks now appear in Outfits'**
  String get detailMovedSnack;

  /// No description provided for @detailZoom.
  ///
  /// In en, this message translates to:
  /// **'ZOOM'**
  String get detailZoom;

  /// No description provided for @detailWearsUpper.
  ///
  /// In en, this message translates to:
  /// **'WEARS'**
  String get detailWearsUpper;

  /// No description provided for @detailPriceUpper.
  ///
  /// In en, this message translates to:
  /// **'PRICE'**
  String get detailPriceUpper;

  /// No description provided for @detailPerWearUpper.
  ///
  /// In en, this message translates to:
  /// **'PER WEAR'**
  String get detailPerWearUpper;

  /// No description provided for @detailAmortiUpper.
  ///
  /// In en, this message translates to:
  /// **'VALUE PROGRESS'**
  String get detailAmortiUpper;

  /// No description provided for @detailAmortiZero.
  ///
  /// In en, this message translates to:
  /// **'Calculated after first wear'**
  String get detailAmortiZero;

  /// No description provided for @detailAmortiDone.
  ///
  /// In en, this message translates to:
  /// **'Paid Off'**
  String get detailAmortiDone;

  /// No description provided for @detailAmortiPct.
  ///
  /// In en, this message translates to:
  /// **'{pct}% Paid Off'**
  String detailAmortiPct(int pct);

  /// No description provided for @detailBestMatchesUpper.
  ///
  /// In en, this message translates to:
  /// **'BEST MATCHES'**
  String get detailBestMatchesUpper;

  /// No description provided for @detailDetailsUpper.
  ///
  /// In en, this message translates to:
  /// **'DETAILS'**
  String get detailDetailsUpper;

  /// No description provided for @detailBrandUpper.
  ///
  /// In en, this message translates to:
  /// **'BRAND'**
  String get detailBrandUpper;

  /// No description provided for @detailFitUpper.
  ///
  /// In en, this message translates to:
  /// **'FIT'**
  String get detailFitUpper;

  /// No description provided for @detailFabricUpper.
  ///
  /// In en, this message translates to:
  /// **'FABRIC'**
  String get detailFabricUpper;

  /// No description provided for @detailPatternUpper.
  ///
  /// In en, this message translates to:
  /// **'PATTERN'**
  String get detailPatternUpper;

  /// No description provided for @detailSeasonUpper.
  ///
  /// In en, this message translates to:
  /// **'SEASON'**
  String get detailSeasonUpper;

  /// No description provided for @detailOccasionUpper.
  ///
  /// In en, this message translates to:
  /// **'OCCASION'**
  String get detailOccasionUpper;

  /// No description provided for @detailNotesUpper.
  ///
  /// In en, this message translates to:
  /// **'NOTES'**
  String get detailNotesUpper;

  /// No description provided for @detailOutfitsWithPiece.
  ///
  /// In en, this message translates to:
  /// **'OUTFITS FEATURING THIS ({count})'**
  String detailOutfitsWithPiece(int count);

  /// No description provided for @detailWishlistUnlocks.
  ///
  /// In en, this message translates to:
  /// **'Unlocks {count}+ high-scoring looks'**
  String detailWishlistUnlocks(int count);

  /// No description provided for @detailWishlistUnlocksSub.
  ///
  /// In en, this message translates to:
  /// **'Ready to rate compatible pairings from your closet'**
  String get detailWishlistUnlocksSub;

  /// No description provided for @detailWorthBuyingUpper.
  ///
  /// In en, this message translates to:
  /// **'WORTH BUYING?'**
  String get detailWorthBuyingUpper;

  /// No description provided for @detailWearableOutfits.
  ///
  /// In en, this message translates to:
  /// **'Wearable Looks'**
  String get detailWearableOutfits;

  /// No description provided for @detailAvgRating.
  ///
  /// In en, this message translates to:
  /// **'Avg. Rating'**
  String get detailAvgRating;

  /// No description provided for @detailCostPerOutfit.
  ///
  /// In en, this message translates to:
  /// **'Per Look'**
  String get detailCostPerOutfit;

  /// No description provided for @detailVarietyScore.
  ///
  /// In en, this message translates to:
  /// **'Outfit Variety & Quality (60%)'**
  String get detailVarietyScore;

  /// No description provided for @detailPriceScore.
  ///
  /// In en, this message translates to:
  /// **'Price Efficiency (40%)'**
  String get detailPriceScore;

  /// No description provided for @detailAddPriceHint.
  ///
  /// In en, this message translates to:
  /// **'Add a price to also calculate cost per outfit.'**
  String get detailAddPriceHint;

  /// No description provided for @detailManualTryBtn.
  ///
  /// In en, this message translates to:
  /// **'Build Manual Try-On Outfit'**
  String get detailManualTryBtn;

  /// No description provided for @detailRatedTryOutfits.
  ///
  /// In en, this message translates to:
  /// **'RATED TRY-ON OUTFITS ({count})'**
  String detailRatedTryOutfits(int count);

  /// No description provided for @detailWornStamp.
  ///
  /// In en, this message translates to:
  /// **'WORN · {day} {month}'**
  String detailWornStamp(int day, String month);

  /// No description provided for @detailPerWearShort.
  ///
  /// In en, this message translates to:
  /// **'{price}/wear'**
  String detailPerWearShort(String price);

  /// No description provided for @peekBuildOutfit.
  ///
  /// In en, this message translates to:
  /// **'Style This Piece'**
  String get peekBuildOutfit;

  /// No description provided for @peekTryOutfit.
  ///
  /// In en, this message translates to:
  /// **'Build Try-On Look'**
  String get peekTryOutfit;

  /// No description provided for @peekStamp.
  ///
  /// In en, this message translates to:
  /// **'Stamp'**
  String get peekStamp;

  /// No description provided for @peekUnfav.
  ///
  /// In en, this message translates to:
  /// **'Remove Favorite'**
  String get peekUnfav;

  /// No description provided for @peekFav.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get peekFav;

  /// No description provided for @calWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get calWeekly;

  /// No description provided for @calMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get calMonthly;

  /// No description provided for @calEmptyDayTitle.
  ///
  /// In en, this message translates to:
  /// **'No outfit planned yet'**
  String get calEmptyDayTitle;

  /// No description provided for @calEmptyDaySub.
  ///
  /// In en, this message translates to:
  /// **'Pick a saved outfit or get a weather-smart idea'**
  String get calEmptyDaySub;

  /// No description provided for @calPlan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get calPlan;

  /// No description provided for @calGetSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Suggest'**
  String get calGetSuggestion;

  /// No description provided for @calRecentWarn.
  ///
  /// In en, this message translates to:
  /// **'Recently worn: {name}'**
  String calRecentWarn(String name);

  /// No description provided for @calRemovePlan.
  ///
  /// In en, this message translates to:
  /// **'Remove plan'**
  String get calRemovePlan;

  /// No description provided for @calPlanAnother.
  ///
  /// In en, this message translates to:
  /// **'Plan Another Outfit'**
  String get calPlanAnother;

  /// No description provided for @calShareMonthly.
  ///
  /// In en, this message translates to:
  /// **'Share Monthly OOTD Poster'**
  String get calShareMonthly;

  /// No description provided for @calNoMonthOutfits.
  ///
  /// In en, this message translates to:
  /// **'No logged outfits to share this month'**
  String get calNoMonthOutfits;

  /// No description provided for @calPlanOutfit.
  ///
  /// In en, this message translates to:
  /// **'Plan Outfit'**
  String get calPlanOutfit;

  /// No description provided for @calNoPlannedDay.
  ///
  /// In en, this message translates to:
  /// **'No outfit planned for this day'**
  String get calNoPlannedDay;

  /// No description provided for @calDeletedOutfit.
  ///
  /// In en, this message translates to:
  /// **'Deleted outfit'**
  String get calDeletedOutfit;

  /// No description provided for @calNeedOutfitFirst.
  ///
  /// In en, this message translates to:
  /// **'Create an outfit first'**
  String get calNeedOutfitFirst;

  /// No description provided for @calPickForDate.
  ///
  /// In en, this message translates to:
  /// **'Pick an outfit for {date}'**
  String calPickForDate(String date);

  /// No description provided for @calWornInDays.
  ///
  /// In en, this message translates to:
  /// **'Worn in last {days} days: {name}'**
  String calWornInDays(int days, String name);

  /// No description provided for @calAddedToCalendar.
  ///
  /// In en, this message translates to:
  /// **'Added to calendar'**
  String get calAddedToCalendar;

  /// No description provided for @createOutfitTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Outfit'**
  String get createOutfitTitle;

  /// No description provided for @editOutfitTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Outfit'**
  String get editOutfitTitle;

  /// No description provided for @outfitPickAtLeast2.
  ///
  /// In en, this message translates to:
  /// **'Select at least 2 pieces below'**
  String get outfitPickAtLeast2;

  /// No description provided for @outfitPickMin2.
  ///
  /// In en, this message translates to:
  /// **'Select at least 2 pieces'**
  String get outfitPickMin2;

  /// No description provided for @outfitLivePreviewSub.
  ///
  /// In en, this message translates to:
  /// **'Preview your look head to toe right here'**
  String get outfitLivePreviewSub;

  /// No description provided for @outfitEmptySlot.
  ///
  /// In en, this message translates to:
  /// **'No pieces in this slot'**
  String get outfitEmptySlot;

  /// No description provided for @outfitEmptyCat.
  ///
  /// In en, this message translates to:
  /// **'No pieces in this category'**
  String get outfitEmptyCat;

  /// No description provided for @outfitNeedUnlocked.
  ///
  /// In en, this message translates to:
  /// **'Leave at least 1 unlocked piece to shuffle'**
  String get outfitNeedUnlocked;

  /// No description provided for @outfitSaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Save Outfit'**
  String get outfitSaveTitle;

  /// No description provided for @outfitNameAiLabel.
  ///
  /// In en, this message translates to:
  /// **'Outfit Name (blank for AI naming)'**
  String get outfitNameAiLabel;

  /// No description provided for @outfitNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Outfit Name'**
  String get outfitNameLabel;

  /// No description provided for @outfitNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Cream Monochrome Office'**
  String get outfitNameHint;

  /// No description provided for @outfitRatingLabel.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get outfitRatingLabel;

  /// No description provided for @outfitUpdated.
  ///
  /// In en, this message translates to:
  /// **'Outfit updated'**
  String get outfitUpdated;

  /// No description provided for @outfitDefaultPrefix.
  ///
  /// In en, this message translates to:
  /// **'Outfit {day}/{month}'**
  String outfitDefaultPrefix(int day, int month);

  /// No description provided for @outfitScheduleCalendar.
  ///
  /// In en, this message translates to:
  /// **'Plan on Calendar'**
  String get outfitScheduleCalendar;

  /// No description provided for @outfitContainsWishlist.
  ///
  /// In en, this message translates to:
  /// **'Includes Wishlist'**
  String get outfitContainsWishlist;

  /// No description provided for @outfitPickFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose Folder'**
  String get outfitPickFolder;

  /// No description provided for @outfitRepeatAlert.
  ///
  /// In en, this message translates to:
  /// **'Worn in last {days} days: {names}'**
  String outfitRepeatAlert(int days, String names);

  /// No description provided for @outfitPiecesHeader.
  ///
  /// In en, this message translates to:
  /// **'Pieces ({count})'**
  String outfitPiecesHeader(int count);

  /// No description provided for @outfitShuffleUnlocked.
  ///
  /// In en, this message translates to:
  /// **'Shuffle Unlocked'**
  String get outfitShuffleUnlocked;

  /// No description provided for @outfitLockPiece.
  ///
  /// In en, this message translates to:
  /// **'Lock piece'**
  String get outfitLockPiece;

  /// No description provided for @outfitSwapPiece.
  ///
  /// In en, this message translates to:
  /// **'Swap piece'**
  String get outfitSwapPiece;

  /// No description provided for @outfitWearLogged.
  ///
  /// In en, this message translates to:
  /// **'Wear count and calendar updated'**
  String get outfitWearLogged;

  /// No description provided for @outfitCritiqueTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Stylist Note'**
  String get outfitCritiqueTitle;

  /// No description provided for @outfitCritiqueError.
  ///
  /// In en, this message translates to:
  /// **'Could not get AI note: {error}'**
  String outfitCritiqueError(String error);

  /// No description provided for @outfitSwappedWith.
  ///
  /// In en, this message translates to:
  /// **'Swapped with {name}'**
  String outfitSwappedWith(String name);

  /// No description provided for @outfitSwappedPair.
  ///
  /// In en, this message translates to:
  /// **'Swapped {oldName} → {newName}'**
  String outfitSwappedPair(String oldName, String newName);

  /// No description provided for @outfitScheduledDate.
  ///
  /// In en, this message translates to:
  /// **'Planned for {date}'**
  String outfitScheduledDate(String date);

  /// No description provided for @outfitMoveFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to Folder'**
  String get outfitMoveFolderTitle;

  /// No description provided for @outfitFolderHint.
  ///
  /// In en, this message translates to:
  /// **'New folder name...'**
  String get outfitFolderHint;

  /// No description provided for @outfitRemoveFolder.
  ///
  /// In en, this message translates to:
  /// **'Remove from Folder'**
  String get outfitRemoveFolder;

  /// No description provided for @outfitSharePoster.
  ///
  /// In en, this message translates to:
  /// **'Share Outfit Poster'**
  String get outfitSharePoster;

  /// No description provided for @outfitShowCollageToggle.
  ///
  /// In en, this message translates to:
  /// **'Show Collage'**
  String get outfitShowCollageToggle;

  /// No description provided for @reelTitle.
  ///
  /// In en, this message translates to:
  /// **'Outfit Mixer'**
  String get reelTitle;

  /// No description provided for @reelEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Need a few more pieces to mix'**
  String get reelEmptyTitle;

  /// No description provided for @reelEmptyMsg.
  ///
  /// In en, this message translates to:
  /// **'Add at least one top and bottom, or a dress, to swipe and match looks here'**
  String get reelEmptyMsg;

  /// No description provided for @reelDefaultName.
  ///
  /// In en, this message translates to:
  /// **'Studio Look'**
  String get reelDefaultName;

  /// No description provided for @reelNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Everyday Relaxed'**
  String get reelNameHint;

  /// No description provided for @reelLiveHarmony.
  ///
  /// In en, this message translates to:
  /// **'Live Harmony'**
  String get reelLiveHarmony;

  /// No description provided for @reelSwipeHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe pieces left and right to see live harmony'**
  String get reelSwipeHint;

  /// No description provided for @reelSeparates.
  ///
  /// In en, this message translates to:
  /// **'Top + Bottom'**
  String get reelSeparates;

  /// No description provided for @reelNeedUnlockedSlot.
  ///
  /// In en, this message translates to:
  /// **'Leave at least one unlocked layer to shuffle'**
  String get reelNeedUnlockedSlot;

  /// No description provided for @suggestTitleWishlist.
  ///
  /// In en, this message translates to:
  /// **'Wishlist Try-On'**
  String get suggestTitleWishlist;

  /// No description provided for @suggestTitleWeather.
  ///
  /// In en, this message translates to:
  /// **'What to Wear?'**
  String get suggestTitleWeather;

  /// No description provided for @suggestTitlePinned.
  ///
  /// In en, this message translates to:
  /// **'Style with Piece'**
  String get suggestTitlePinned;

  /// No description provided for @suggestTitleDefault.
  ///
  /// In en, this message translates to:
  /// **'Smart Suggest'**
  String get suggestTitleDefault;

  /// No description provided for @suggestListView.
  ///
  /// In en, this message translates to:
  /// **'List View'**
  String get suggestListView;

  /// No description provided for @suggestSwipeView.
  ///
  /// In en, this message translates to:
  /// **'Card Swipe View'**
  String get suggestSwipeView;

  /// No description provided for @suggestExcludedTitle.
  ///
  /// In en, this message translates to:
  /// **'Excluded Pieces'**
  String get suggestExcludedTitle;

  /// No description provided for @suggestExcludeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Exclude Piece'**
  String get suggestExcludeTooltip;

  /// No description provided for @suggestRainSafe.
  ///
  /// In en, this message translates to:
  /// **' • Rain-safe shoes selected'**
  String get suggestRainSafe;

  /// No description provided for @suggestWishlistHint.
  ///
  /// In en, this message translates to:
  /// **'Rate only the looks you\'d actually wear'**
  String get suggestWishlistHint;

  /// No description provided for @suggestPinnedLabel.
  ///
  /// In en, this message translates to:
  /// **'Pinned piece: {category}'**
  String suggestPinnedLabel(String category);

  /// No description provided for @suggestNoAccessories.
  ///
  /// In en, this message translates to:
  /// **'No accessories'**
  String get suggestNoAccessories;

  /// No description provided for @suggestModeBrute.
  ///
  /// In en, this message translates to:
  /// **'Full Search'**
  String get suggestModeBrute;

  /// No description provided for @suggestModeAnchor.
  ///
  /// In en, this message translates to:
  /// **'Anchor'**
  String get suggestModeAnchor;

  /// No description provided for @suggestModeColor.
  ///
  /// In en, this message translates to:
  /// **'Color First'**
  String get suggestModeColor;

  /// No description provided for @suggestFiltersBtn.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get suggestFiltersBtn;

  /// No description provided for @suggestFiltersTitle.
  ///
  /// In en, this message translates to:
  /// **'Suggestion Filters'**
  String get suggestFiltersTitle;

  /// No description provided for @suggestPiecesLabel.
  ///
  /// In en, this message translates to:
  /// **'Layers'**
  String get suggestPiecesLabel;

  /// No description provided for @suggestModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Suggestion Mode'**
  String get suggestModeLabel;

  /// No description provided for @suggestRefreshBtn.
  ///
  /// In en, this message translates to:
  /// **'Refresh Suggestions'**
  String get suggestRefreshBtn;

  /// No description provided for @suggestAllShown.
  ///
  /// In en, this message translates to:
  /// **'All possible combinations shown'**
  String get suggestAllShown;

  /// No description provided for @suggestGenerateBtn.
  ///
  /// In en, this message translates to:
  /// **'Generate Suggestions'**
  String get suggestGenerateBtn;

  /// No description provided for @suggestLoadMoreBtn.
  ///
  /// In en, this message translates to:
  /// **'More Suggestions'**
  String get suggestLoadMoreBtn;

  /// No description provided for @suggestEmptyMsg.
  ///
  /// In en, this message translates to:
  /// **'Choose your filters and we\'ll pull together ideas from your closet'**
  String get suggestEmptyMsg;

  /// No description provided for @suggestRoundDone.
  ///
  /// In en, this message translates to:
  /// **'You\'ve seen this round'**
  String get suggestRoundDone;

  /// No description provided for @suggestAllReviewed.
  ///
  /// In en, this message translates to:
  /// **'All combinations reviewed'**
  String get suggestAllReviewed;

  /// No description provided for @suggestFetchMore.
  ///
  /// In en, this message translates to:
  /// **'Load More'**
  String get suggestFetchMore;

  /// No description provided for @suggestGoPrev.
  ///
  /// In en, this message translates to:
  /// **'Go Back One'**
  String get suggestGoPrev;

  /// No description provided for @suggestCardCounter.
  ///
  /// In en, this message translates to:
  /// **'Card {index} / {total}'**
  String suggestCardCounter(int index, int total);

  /// No description provided for @suggestRate4.
  ///
  /// In en, this message translates to:
  /// **'4★ Would Wear'**
  String get suggestRate4;

  /// No description provided for @suggestUnwearable.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get suggestUnwearable;

  /// No description provided for @suggestRemoveAll.
  ///
  /// In en, this message translates to:
  /// **'Remove All'**
  String get suggestRemoveAll;

  /// No description provided for @suggestNoExcluded.
  ///
  /// In en, this message translates to:
  /// **'No excluded pieces'**
  String get suggestNoExcluded;

  /// No description provided for @suggestPickExclude.
  ///
  /// In en, this message translates to:
  /// **'Choose Piece to Exclude'**
  String get suggestPickExclude;

  /// No description provided for @suggestExcludedSnack.
  ///
  /// In en, this message translates to:
  /// **'{name} excluded'**
  String suggestExcludedSnack(String name);

  /// No description provided for @suggestRecentlyWorn.
  ///
  /// In en, this message translates to:
  /// **'Worn recently'**
  String get suggestRecentlyWorn;

  /// No description provided for @suggestDefaultOutfit.
  ///
  /// In en, this message translates to:
  /// **'Smart Suggestion'**
  String get suggestDefaultOutfit;

  /// No description provided for @suggestWishlistOutfit.
  ///
  /// In en, this message translates to:
  /// **'{name} Outfit'**
  String suggestWishlistOutfit(String name);

  /// No description provided for @detailScoreBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Score Breakdown'**
  String get detailScoreBreakdown;

  /// No description provided for @detailColorPalette.
  ///
  /// In en, this message translates to:
  /// **'Color Palette'**
  String get detailColorPalette;

  /// No description provided for @detailCandidatePill.
  ///
  /// In en, this message translates to:
  /// **'Candidate'**
  String get detailCandidatePill;

  /// No description provided for @detailPickAlternative.
  ///
  /// In en, this message translates to:
  /// **'Choose alternative'**
  String get detailPickAlternative;

  /// No description provided for @detailAiEvalTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Stylist Review'**
  String get detailAiEvalTitle;

  /// No description provided for @detailAiReviewing.
  ///
  /// In en, this message translates to:
  /// **'Stylist reviewing...'**
  String get detailAiReviewing;

  /// No description provided for @detailAiComment.
  ///
  /// In en, this message translates to:
  /// **'AI Stylist Note'**
  String get detailAiComment;

  /// No description provided for @scoreColorHarmony.
  ///
  /// In en, this message translates to:
  /// **'Color Harmony (OKLCH)'**
  String get scoreColorHarmony;

  /// No description provided for @scoreProportion.
  ///
  /// In en, this message translates to:
  /// **'60-30-10 Proportion'**
  String get scoreProportion;

  /// No description provided for @scorePattern.
  ///
  /// In en, this message translates to:
  /// **'Pattern Balance'**
  String get scorePattern;

  /// No description provided for @scoreFormality.
  ///
  /// In en, this message translates to:
  /// **'Formality & Setting'**
  String get scoreFormality;

  /// No description provided for @scoreSilhouette.
  ///
  /// In en, this message translates to:
  /// **'Silhouette / Fit'**
  String get scoreSilhouette;

  /// No description provided for @scoreFabric.
  ///
  /// In en, this message translates to:
  /// **'Fabric & Texture'**
  String get scoreFabric;

  /// No description provided for @scoreElongation.
  ///
  /// In en, this message translates to:
  /// **'Vertical Line Harmony'**
  String get scoreElongation;

  /// No description provided for @scoreSeason.
  ///
  /// In en, this message translates to:
  /// **'Season Affinity'**
  String get scoreSeason;

  /// No description provided for @scoreTaste.
  ///
  /// In en, this message translates to:
  /// **'Your Taste Match ({pct}% weight)'**
  String scoreTaste(int pct);

  /// No description provided for @voiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice Stylist'**
  String get voiceTitle;

  /// No description provided for @voiceEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get voiceEnd;

  /// No description provided for @voiceDefaultSummary.
  ///
  /// In en, this message translates to:
  /// **'Let\'s think through what to wear — tap the mic and tell me what\'s on your mind'**
  String get voiceDefaultSummary;

  /// No description provided for @voiceHint1.
  ///
  /// In en, this message translates to:
  /// **'Build a relaxed yet polished look for today\'s weather'**
  String get voiceHint1;

  /// No description provided for @voiceHint2.
  ///
  /// In en, this message translates to:
  /// **'Show my blue tops'**
  String get voiceHint2;

  /// No description provided for @voiceHint3.
  ///
  /// In en, this message translates to:
  /// **'Suggest outfits for my black trousers'**
  String get voiceHint3;

  /// No description provided for @voiceHint4.
  ///
  /// In en, this message translates to:
  /// **'Build a confident look for a work meeting'**
  String get voiceHint4;

  /// No description provided for @voiceHint5.
  ///
  /// In en, this message translates to:
  /// **'Style something I haven\'t worn lately'**
  String get voiceHint5;

  /// No description provided for @voiceListening.
  ///
  /// In en, this message translates to:
  /// **'Listening...'**
  String get voiceListening;

  /// No description provided for @voiceTextHint.
  ///
  /// In en, this message translates to:
  /// **'Or type: \"swap shoes to black in the first one\"...'**
  String get voiceTextHint;

  /// No description provided for @voiceEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Shape Your Catalog by Voice'**
  String get voiceEmptyTitle;

  /// No description provided for @voiceEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Each phrase updates the looks live; say \"thanks\" or \"done\" to end the session.'**
  String get voiceEmptySub;

  /// No description provided for @voiceBuildOutfit.
  ///
  /// In en, this message translates to:
  /// **'Style It'**
  String get voiceBuildOutfit;

  /// No description provided for @voicePlanToday.
  ///
  /// In en, this message translates to:
  /// **'Plan Today'**
  String get voicePlanToday;

  /// No description provided for @voiceWebUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Your browser doesn\'t support voice input — feel free to type below.'**
  String get voiceWebUnsupported;

  /// No description provided for @voiceDefaultOutfitTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice Suggestion'**
  String get voiceDefaultOutfitTitle;

  /// No description provided for @voiceSessionEnded.
  ///
  /// In en, this message translates to:
  /// **'Session ended — have a great day!'**
  String get voiceSessionEnded;

  /// No description provided for @voiceError.
  ///
  /// In en, this message translates to:
  /// **'Voice stylist error: {error}'**
  String voiceError(String error);

  /// No description provided for @voiceLoggedToday.
  ///
  /// In en, this message translates to:
  /// **'Added to today\'s calendar ✓'**
  String get voiceLoggedToday;

  /// No description provided for @tripTitle.
  ///
  /// In en, this message translates to:
  /// **'Trip Capsule'**
  String get tripTitle;

  /// No description provided for @tripDaysUpper.
  ///
  /// In en, this message translates to:
  /// **'DAYS'**
  String get tripDaysUpper;

  /// No description provided for @tripMixed.
  ///
  /// In en, this message translates to:
  /// **'Mixed'**
  String get tripMixed;

  /// No description provided for @tripEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Need a few more pieces for a capsule'**
  String get tripEmptyTitle;

  /// No description provided for @tripEmptyMsg.
  ///
  /// In en, this message translates to:
  /// **'Add a few tops and bottoms or a dress to generate your packing plan automatically'**
  String get tripEmptyMsg;

  /// No description provided for @tripSummaryUpper.
  ///
  /// In en, this message translates to:
  /// **'{count} PIECES  ·  {days} DAYS'**
  String tripSummaryUpper(int count, int days);

  /// No description provided for @tripReadyUpper.
  ///
  /// In en, this message translates to:
  /// **'{pct}% PACKED'**
  String tripReadyUpper(int pct);

  /// No description provided for @tripTabPacking.
  ///
  /// In en, this message translates to:
  /// **'Packing List'**
  String get tripTabPacking;

  /// No description provided for @tripTabDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily Plan'**
  String get tripTabDaily;

  /// No description provided for @tripDayUpper.
  ///
  /// In en, this message translates to:
  /// **'DAY {day}'**
  String tripDayUpper(String day);

  /// No description provided for @tripOutfitName.
  ///
  /// In en, this message translates to:
  /// **'Trip Day {day}'**
  String tripOutfitName(int day);

  /// No description provided for @recreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Recreate a Look'**
  String get recreateTitle;

  /// No description provided for @recreateDefaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Matched Outfit'**
  String get recreateDefaultTitle;

  /// No description provided for @recreateError.
  ///
  /// In en, this message translates to:
  /// **'Matching error: {error}'**
  String recreateError(String error);

  /// No description provided for @recreateInspoTitle.
  ///
  /// In en, this message translates to:
  /// **'Inspiration Photo'**
  String get recreateInspoTitle;

  /// No description provided for @recreateEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Share a look you love'**
  String get recreateEmptyTitle;

  /// No description provided for @recreateEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Pick from Pinterest, Instagram, or your gallery — we\'ll recreate the closest match from your closet'**
  String get recreateEmptySub;

  /// No description provided for @recreateMatching.
  ///
  /// In en, this message translates to:
  /// **'Finding the closest matches in your closet...'**
  String get recreateMatching;

  /// No description provided for @recreateMatchPct.
  ///
  /// In en, this message translates to:
  /// **'{pct}% match'**
  String recreateMatchPct(int pct);

  /// No description provided for @colorAiExtract.
  ///
  /// In en, this message translates to:
  /// **'AI Extract Colors'**
  String get colorAiExtract;

  /// No description provided for @colorAiDone.
  ///
  /// In en, this message translates to:
  /// **'AI extracted color ratios ✓'**
  String get colorAiDone;

  /// No description provided for @colorAiError.
  ///
  /// In en, this message translates to:
  /// **'Color extraction error: {error}'**
  String colorAiError(String error);

  /// No description provided for @colorAnalyzing.
  ///
  /// In en, this message translates to:
  /// **'Analyzing...'**
  String get colorAnalyzing;

  /// No description provided for @colorPickFromImage.
  ///
  /// In en, this message translates to:
  /// **'Pick from Photo'**
  String get colorPickFromImage;

  /// No description provided for @colorHideList.
  ///
  /// In en, this message translates to:
  /// **'Hide List'**
  String get colorHideList;

  /// No description provided for @colorManualPick.
  ///
  /// In en, this message translates to:
  /// **'Pick Manually'**
  String get colorManualPick;

  /// No description provided for @colorCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom Color'**
  String get colorCustom;

  /// No description provided for @colorNameDialog.
  ///
  /// In en, this message translates to:
  /// **'Name This Color'**
  String get colorNameDialog;

  /// No description provided for @colorNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Color Name'**
  String get colorNameLabel;

  /// No description provided for @colorNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Light Blue'**
  String get colorNameHint;

  /// No description provided for @colorAddNewDialog.
  ///
  /// In en, this message translates to:
  /// **'Add New Color'**
  String get colorAddNewDialog;

  /// No description provided for @colorNameCoralHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Coral'**
  String get colorNameCoralHint;

  /// No description provided for @colorPickHeading.
  ///
  /// In en, this message translates to:
  /// **'Choose Color'**
  String get colorPickHeading;

  /// No description provided for @colorPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick Color from Photo'**
  String get colorPickerTitle;

  /// No description provided for @colorPickerHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the photo to pick a color'**
  String get colorPickerHint;

  /// No description provided for @patternAddNewDialog.
  ///
  /// In en, this message translates to:
  /// **'Add New Pattern'**
  String get patternAddNewDialog;

  /// No description provided for @patternNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Pattern Name'**
  String get patternNameLabel;

  /// No description provided for @patternNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Paisley'**
  String get patternNameHint;

  /// No description provided for @mannequinTitle.
  ///
  /// In en, this message translates to:
  /// **'Mannequin Preview'**
  String get mannequinTitle;

  /// No description provided for @mannequinDressing.
  ///
  /// In en, this message translates to:
  /// **'Dressing the mannequin...'**
  String get mannequinDressing;

  /// No description provided for @mannequinWaitSub.
  ///
  /// In en, this message translates to:
  /// **'This may take a few seconds'**
  String get mannequinWaitSub;

  /// No description provided for @mannequinFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not generate'**
  String get mannequinFailed;

  /// No description provided for @mannequinSaveHint.
  ///
  /// In en, this message translates to:
  /// **'If you approve, this image is saved as your outfit photo.'**
  String get mannequinSaveHint;

  /// No description provided for @mannequinEphemeralHint.
  ///
  /// In en, this message translates to:
  /// **'This preview is temporary and is not saved to your closet.'**
  String get mannequinEphemeralHint;

  /// No description provided for @mannequinMissingBytes.
  ///
  /// In en, this message translates to:
  /// **'Candidate photo data is missing'**
  String get mannequinMissingBytes;

  /// No description provided for @wearLogTitle.
  ///
  /// In en, this message translates to:
  /// **'What Did I Wear Today?'**
  String get wearLogTitle;

  /// No description provided for @wearLogSavedTab.
  ///
  /// In en, this message translates to:
  /// **'Saved Outfits'**
  String get wearLogSavedTab;

  /// No description provided for @wearLogQuickTab.
  ///
  /// In en, this message translates to:
  /// **'Quick Pick'**
  String get wearLogQuickTab;

  /// No description provided for @wearLogNoSaved.
  ///
  /// In en, this message translates to:
  /// **'No saved outfits yet'**
  String get wearLogNoSaved;

  /// No description provided for @wearLogPickPrompt.
  ///
  /// In en, this message translates to:
  /// **'Select pieces'**
  String get wearLogPickPrompt;

  /// No description provided for @wearLogSavePieces.
  ///
  /// In en, this message translates to:
  /// **'Log {count} pieces for today'**
  String wearLogSavePieces(int count);

  /// No description provided for @wearLogDailySaved.
  ///
  /// In en, this message translates to:
  /// **'Daily outfit logged ✓'**
  String get wearLogDailySaved;

  /// No description provided for @wearLogOutfitName.
  ///
  /// In en, this message translates to:
  /// **'{day}/{month} Outfit'**
  String wearLogOutfitName(int day, int month);

  /// No description provided for @swapTitle.
  ///
  /// In en, this message translates to:
  /// **'Alternatives for {name}'**
  String swapTitle(String name);

  /// No description provided for @swapSub.
  ///
  /// In en, this message translates to:
  /// **'Best matches in {category}'**
  String swapSub(String category);

  /// No description provided for @swapEmpty.
  ///
  /// In en, this message translates to:
  /// **'No other matching pieces in this category'**
  String get swapEmpty;

  /// No description provided for @dnaAllColors.
  ///
  /// In en, this message translates to:
  /// **'ALL COLORS  ·  {count} COLORS'**
  String dnaAllColors(int count);

  /// No description provided for @dnaClear.
  ///
  /// In en, this message translates to:
  /// **'CLEAR'**
  String get dnaClear;

  /// No description provided for @dnaHint.
  ///
  /// In en, this message translates to:
  /// **'TAP / DRAG'**
  String get dnaHint;

  /// No description provided for @settingsAnalyticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Usage Analytics & Diagnostics'**
  String get settingsAnalyticsTitle;

  /// No description provided for @settingsAnalyticsSub.
  ///
  /// In en, this message translates to:
  /// **'Anonymous feature usage and crash reports to improve Ruella (no ad tracking)'**
  String get settingsAnalyticsSub;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
