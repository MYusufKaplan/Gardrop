// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Ruella';

  @override
  String get commonAdd => 'Add';

  @override
  String get commonApply => 'Apply';

  @override
  String get commonAll => 'All';

  @override
  String get commonAllOption => 'All';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonDismiss => 'Not now';

  @override
  String get commonClose => 'Close';

  @override
  String get commonSave => 'Save';

  @override
  String get commonSaved => 'Saved';

  @override
  String get commonSaving => 'Saving...';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonClear => 'Clear';

  @override
  String get commonClearFilters => 'Clear Filters';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonStart => 'Start';

  @override
  String get commonStop => 'Stop';

  @override
  String get commonDone => 'Done';

  @override
  String get commonSkip => 'Skip';

  @override
  String get commonFilter => 'Filter';

  @override
  String get commonSearch => 'Search';

  @override
  String get commonShare => 'Share';

  @override
  String get commonPreparing => 'Preparing...';

  @override
  String commonErrorPrefix(String error) {
    return 'Error: $error';
  }

  @override
  String commonCredits(int count) {
    return '$count Credits';
  }

  @override
  String get commonPlus => 'Plus';

  @override
  String get commonAi => 'AI';

  @override
  String commonPiecesCount(int count) {
    return '$count pieces';
  }

  @override
  String commonPiecesUpper(int count) {
    return '$count PIECES';
  }

  @override
  String get commonPieceUpper => 'PIECES';

  @override
  String get commonOutfitUpper => 'OUTFITS';

  @override
  String get commonArchiveUpper => 'ARCHIVE';

  @override
  String commonWornTimes(int count) {
    return 'Worn $count times';
  }

  @override
  String commonWornTimesShort(int count) {
    return '$count×';
  }

  @override
  String commonWornTimesUpper(int count) {
    return '$count×';
  }

  @override
  String commonDaysCount(int days) {
    return '$days days';
  }

  @override
  String commonDaysLabel(int days) {
    return '$days days';
  }

  @override
  String get commonOff => 'Off';

  @override
  String get commonAuto => 'Auto';

  @override
  String get commonChange => 'Change';

  @override
  String get commonPrivacyPolicy => 'Privacy Policy';

  @override
  String get commonTermsOfService => 'Terms of Service';

  @override
  String get commonUnlimited => 'Unlimited';

  @override
  String get commonActive => 'Active';

  @override
  String get commonWomen => 'Women';

  @override
  String get commonMen => 'Men';

  @override
  String get commonHijabi => 'Modest';

  @override
  String get commonSeason => 'Season';

  @override
  String get commonOccasion => 'Occasion';

  @override
  String get commonSettings => 'Settings';

  @override
  String get commonShuffle => 'Shuffle';

  @override
  String get commonBrowserOpenFailed => 'Could not open browser';

  @override
  String get commonStoreLoadError =>
      'Store products could not be loaded right now. Please check your connection and try again.';

  @override
  String get commonStoreConnectError =>
      'Could not connect to the store right now. Please try again.';

  @override
  String get commonRestoreChecked => 'Purchases checked.';

  @override
  String get commonRestoreFailed => 'Could not restore purchases.';

  @override
  String get navWardrobe => 'Closet';

  @override
  String get navOutfits => 'Outfits';

  @override
  String get navOutfitShort => 'Outfits';

  @override
  String get navStylist => 'Stylist';

  @override
  String get navStats => 'Insights';

  @override
  String get quickAddTitle => 'What would you like to add?';

  @override
  String get quickAddItemTitle => 'Add Piece';

  @override
  String get quickAddItemSub => 'Upload a photo or import from a product link';

  @override
  String get quickAddBulkTitle => 'Bulk Photo Upload';

  @override
  String get quickAddBulkSub =>
      'Auto-tag multiple pieces in one session with AI';

  @override
  String get quickAddEvaluateTitle => 'Will This Fit My Closet?';

  @override
  String get quickAddEvaluateSub =>
      'Snap a photo before buying and let\'s check honestly';

  @override
  String get quickAddOutfitTitle => 'Create New Outfit';

  @override
  String get quickAddOutfitSub => 'Put a head-to-toe look together';

  @override
  String get quickAddWearTodayTitle => 'Log Today\'s Look';

  @override
  String get quickAddWearTodaySub =>
      'Quickly save today\'s outfit to your calendar';

  @override
  String get loginSlogan => 'Rediscover your wardrobe';

  @override
  String get loginContinueApple => 'Continue with Apple';

  @override
  String get loginContinueGoogle => 'Continue with Google';

  @override
  String get loginLegalPrefix => 'By continuing, you agree to our';

  @override
  String get loginLegalAnd => 'and';

  @override
  String get loginLegalSuffix => '.';

  @override
  String get loginDebugApiTitle => 'API URL (debug only)';

  @override
  String get onboardingHeroTitle => 'Rediscover your wardrobe';

  @override
  String get onboardingHeroBody =>
      'Organize what you own effortlessly, get weather-smart outfits every morning, and hear honest advice before you buy.';

  @override
  String get onboardingStartBtn => 'GET STARTED';

  @override
  String get onboardingPrefEyebrow => 'STYLE PREFERENCE';

  @override
  String get onboardingPrefTitle => 'Let\'s tailor Ruella to you';

  @override
  String get onboardingWomenSub => 'Everyday, work & modest friendly';

  @override
  String get onboardingMenSub => 'Classic, smart & everyday style';

  @override
  String get onboardingHijabiTitle => 'Modest Mode (Default)';

  @override
  String get onboardingHijabiSub =>
      'Automatically include headscarves in outfit suggestions';

  @override
  String get onboardingContinueBtn => 'CONTINUE';

  @override
  String get onboardingKickoffEyebrow => 'LET\'S BEGIN';

  @override
  String get onboardingKickoffTitle =>
      'Start with the 5 pieces you wear most — the rest is easy';

  @override
  String get onboardingFeat1Title => 'Daily weather-smart outfits';

  @override
  String get onboardingFeat1Sub =>
      '3 ready-to-wear looks every morning, zero effort';

  @override
  String get onboardingFeat2Title => 'Honest fitting-room checks';

  @override
  String get onboardingFeat2Sub =>
      'See if you already own something similar before buying';

  @override
  String get onboardingFeat3Title => 'Shareable 9:16 lookbooks';

  @override
  String get onboardingFeat3Sub =>
      'OOTD posters, fitting-room polls, and yearly summaries';

  @override
  String get onboardingAddFirst => 'Add First Piece';

  @override
  String get onboardingSkipToCloset => 'Go to My Closet';

  @override
  String get wardrobeMyCloset => 'My Closet';

  @override
  String get wardrobeWishlist => 'Wishlist';

  @override
  String get wardrobeCloseSearch => 'Close search';

  @override
  String get wardrobeSearchHint => 'Search your closet...';

  @override
  String get wardrobeGrid2 => '2-column view';

  @override
  String get wardrobeGrid3 => '3-column view';

  @override
  String get wardrobeWeatherCta => 'SUGGEST →';

  @override
  String wardrobeStarterEyebrow(int count) {
    return 'FIRST STEP  ·  $count/5 PIECES';
  }

  @override
  String get wardrobeStarterAdd => 'Add →';

  @override
  String wardrobeStarterMsg(int remaining) {
    return 'Add $remaining more pieces to unlock daily outfit suggestions';
  }

  @override
  String get wardrobeNoMatchTitle => 'No matching pieces';

  @override
  String get wardrobeNoMatchMsg => 'Try clearing your filters or search text';

  @override
  String get wardrobeEmptyTitle => 'Let\'s build your closet together';

  @override
  String get wardrobeEmptyMsg =>
      'Start with the 5 pieces you wear most — the rest is easy';

  @override
  String get wardrobeWishlistEmptyTitle => 'Nothing on your wishlist yet';

  @override
  String get wardrobeWishlistEmptyMsg =>
      'Save pieces you\'re eyeing or snap a photo — let\'s check if you\'ll actually wear them';

  @override
  String get wardrobeEvaluateBtn => 'Check Before Buying';

  @override
  String get wardrobeAddToWishlist => 'Add to Wishlist';

  @override
  String get wardrobeFilterSortTitle => 'Filter & Sort';

  @override
  String get wardrobeSortLabel => 'Sort';

  @override
  String get wardrobeSortNewest => 'Newest';

  @override
  String get wardrobeSortMostWorn => 'Most Worn';

  @override
  String get wardrobeSortLeastWorn => 'Least Worn';

  @override
  String get wardrobeSortName => 'A–Z';

  @override
  String get wardrobeFavoritesOnly => 'Favorites Only';

  @override
  String get wardrobeShowArchived => 'Show Archived Pieces';

  @override
  String get stylistTitle => 'Stylist';

  @override
  String get stylistGreetingMorning => 'Good morning';

  @override
  String get stylistGreetingAfternoon => 'Good afternoon';

  @override
  String get stylistGreetingEvening => 'Good evening';

  @override
  String get stylistDefaultSub => 'Let\'s decide what to wear today together';

  @override
  String get stylistWhatToWear => 'What to Wear?';

  @override
  String get stylistWoreToday => 'Wore It';

  @override
  String stylistDailyHeader(int count) {
    return '$count LOOKS FOR TODAY';
  }

  @override
  String get stylistRefresh => 'Refresh →';

  @override
  String get stylistVoiceTitle => 'Voice Stylist';

  @override
  String get stylistVoiceSub =>
      'Talk through an outfit and filter your closet live';

  @override
  String get stylistToolsEyebrow => 'STYLE TOOLS';

  @override
  String get stylistToolEvalTitle => 'Check Before Buying';

  @override
  String get stylistToolEvalSub =>
      'An honest look at whether you own something similar';

  @override
  String get stylistToolMixTitle => 'Outfit Mixer';

  @override
  String get stylistToolMixSub => 'Swipe, lock, and match pieces effortlessly';

  @override
  String get stylistToolRecreateTitle => 'Recreate a Look';

  @override
  String get stylistToolRecreateSub =>
      'Match an inspiration photo with your own closet';

  @override
  String get stylistToolDnaTitle => 'Style DNA & Gaps';

  @override
  String get stylistToolDnaSub => 'See your wardrobe balance and color rhythm';

  @override
  String get stylistToolTripTitle => 'Trip Capsule';

  @override
  String get stylistToolTripSub => 'Pack light with ready-made travel outfits';

  @override
  String get stylistUnwornEyebrow => 'WAITING FOR A TURN';

  @override
  String get stylistUnwornSub => 'Never worn yet — want to give one a chance?';

  @override
  String get stylistSurpriseTitle => 'Surprise Outfit';

  @override
  String get stylistSurpriseNeedPieces =>
      'Add at least one top and one bottom for a surprise outfit';

  @override
  String get stylistOutfitSaved => 'Outfit saved';

  @override
  String get outfitsTitle => 'Outfits';

  @override
  String get outfitsLookbook => 'Lookbook';

  @override
  String get outfitsCalendar => 'Calendar';

  @override
  String get outfitsNew => 'New';

  @override
  String get outfitsFilterTitle => 'Outfit Filters';

  @override
  String get outfitsOrganizing => 'Organizing...';

  @override
  String get outfitsAiOrganize => 'AI Folders';

  @override
  String outfitsOrganizedCount(int count) {
    return '$count outfits sorted into folders (long-press to rename)';
  }

  @override
  String get outfitsOrganizedNone => 'No new outfits to organize';

  @override
  String outfitsOrganizeError(String error) {
    return 'Folder error: $error';
  }

  @override
  String get outfitsRenameFolderTitle => 'Rename Folder';

  @override
  String get outfitsRenameFolderLabel => 'New folder name';

  @override
  String get outfitsNoFilterMatch => 'No outfits match your filters';

  @override
  String get outfitsNoFilterMatchSub => 'Try adjusting your filters';

  @override
  String get outfitsEmptyTitle => 'No saved outfits yet';

  @override
  String get outfitsEmptySub =>
      'Create your first outfit or let\'s pull together ideas for today\'s weather';

  @override
  String get outfitsCreateFirst => 'Create First Outfit';

  @override
  String get outfitsRegenConfirm =>
      'The mannequin image for this outfit will be regenerated.';

  @override
  String get outfitsToCollage => 'Switch to collage view';

  @override
  String get outfitsToMannequin => 'Switch to mannequin view';

  @override
  String get outfitsRegenMannequin => 'Regenerate Mannequin';

  @override
  String get statsTitle => 'Insights';

  @override
  String get statsShareSummary => 'Share Closet Summary';

  @override
  String get statsHidePrice => 'Hide Price';

  @override
  String get statsEmptyTitle => 'Your style snapshot grows with your closet';

  @override
  String get statsEmptyMsg =>
      'Once you add a few pieces, your color map, most-worn items, and Style DNA will appear here';

  @override
  String get statsAddPiece => 'Add Piece';

  @override
  String get statsValuationEyebrow => 'CLOSET OVERVIEW  ·  TOTAL VALUE';

  @override
  String get statsPaletteEyebrow => 'YOUR COLOR PALETTE';

  @override
  String statsTonesUpper(int count) {
    return '$count TONES';
  }

  @override
  String get statsMostWornEyebrow => 'MOST WORN';

  @override
  String get statsUnwornEyebrow => 'NEVER WORN YET';

  @override
  String statsUnwornMsg(int count) {
    return '$count pieces are waiting for a turn — want to style one?';
  }

  @override
  String get statsSuggestOutfit => 'Style It';

  @override
  String get statsCpwEyebrow => 'COST PER WEAR';

  @override
  String statsCpwAvg(String value) {
    return 'AVG. $value';
  }

  @override
  String get statsCpwSub => 'Your best-value pieces (price ÷ wears)';

  @override
  String get statsForgottenEyebrow => 'RESTING IN YOUR CLOSET';

  @override
  String get statsForgottenSub =>
      'Not worn in over 30 days — maybe rediscover one today';

  @override
  String get statsColorMapEyebrow => 'WARDROBE COLOR MAP';

  @override
  String get statsColorMapSub =>
      'Neutrals on the left, hue × lightness on the right';

  @override
  String get statsNeutralLabel => 'Neutral';

  @override
  String get statsCategoriesEyebrow => 'CATEGORY BREAKDOWN';

  @override
  String get statsColorsEyebrow => 'COLOR BREAKDOWN';

  @override
  String statsThisSeasonEyebrow(String season) {
    return 'THIS SEASON  ·  $season';
  }

  @override
  String statsSeasonCount(int count) {
    return '$count pieces suit this season';
  }

  @override
  String get statsGapsEyebrow => 'CLOSET GAPS';

  @override
  String get statsGapsAnalyzing => 'ANALYZING...';

  @override
  String get statsGapsAnalyze => 'Analyze →';

  @override
  String get statsGapsTitle => 'Missing pieces that unlock the most outfits';

  @override
  String get statsGapsEmpty =>
      'We\'ll review your color and category balance to highlight the highest-impact gaps.';

  @override
  String statsGapsOutfitDelta(int count) {
    return '+$count LOOKS';
  }

  @override
  String get statsSearchGoogle => 'Search on Google';

  @override
  String get statsDnaEyebrow => 'STYLE DNA';

  @override
  String get statsDnaLoading => 'Generating...';

  @override
  String get statsDnaGenerate => 'Generate →';

  @override
  String get statsDnaEmptyTitle => 'Let\'s map your style signature';

  @override
  String get statsDnaEmptySub =>
      'We\'ll distill your color, fit, and fabric signature from your favorite looks and most-worn pieces.';

  @override
  String statsAnalyzeError(String error) {
    return 'Analysis error: $error';
  }

  @override
  String statsDnaError(String error) {
    return 'Style DNA error: $error';
  }

  @override
  String get evalTitle => 'Will This Fit My Closet?';

  @override
  String get evalShareTitle => 'Share Fitting-Room Vote';

  @override
  String get evalAskFriend => 'Ask a Friend';

  @override
  String get evalAskFriendCard => 'Ask a Friend (9:16 Card)';

  @override
  String get evalNewPieceDefault => 'New Piece';

  @override
  String get evalCandidateDefault => 'Candidate Piece';

  @override
  String get evalSuggestedDefault => 'Suggested Outfit';

  @override
  String evalOutfitIndexed(int index) {
    return 'Outfit $index';
  }

  @override
  String evalError(String error) {
    return 'Evaluation error: $error';
  }

  @override
  String get evalStudioReady => 'Studio photo ready ✓';

  @override
  String evalStudioError(String error) {
    return 'Studio touch-up error: $error';
  }

  @override
  String evalPromoteError(String error) {
    return 'Could not move to wishlist: $error';
  }

  @override
  String get evalEmptyTitle => 'Let\'s check before you buy';

  @override
  String get evalEmptySub =>
      'Snap or pick a photo — I\'ll honestly tell you how it pairs with your closet and if you own something similar';

  @override
  String get evalCleaning => 'Cleaning up...';

  @override
  String get evalStudioClean => 'Studio Clean';

  @override
  String get evalRevertOriginal => 'Original';

  @override
  String get evalOptionalTitle => 'Add Price or Note (Optional)';

  @override
  String evalPriceLabel(String symbol) {
    return 'Price ($symbol)';
  }

  @override
  String get evalNoteLabel => 'Quick Note / Question';

  @override
  String get evalNoteHint => 'e.g. Good for work? Does it match my wool coat?';

  @override
  String get evalReanalyze => 'Re-evaluate';

  @override
  String get evalMatching => 'Matching with pieces in your closet...';

  @override
  String get evalNotClothing =>
      'This photo doesn\'t appear to show a garment or accessory. Please try another photo.';

  @override
  String get evalHeadingFallback => 'Evaluation';

  @override
  String evalUnlocksOutfits(int count) {
    return 'Unlocks ~$count+ looks with your closet';
  }

  @override
  String get evalPros => 'Why it works';

  @override
  String get evalCons => 'Worth noting';

  @override
  String evalSimilarTitle(int count) {
    return 'Similar in Your Closet ($count)';
  }

  @override
  String get evalSuggestedOutfits => 'Suggested Outfits';

  @override
  String evalAlgorithmTab(int count) {
    return 'Algorithm ($count)';
  }

  @override
  String get evalViewOnMannequin => 'Try on Mannequin';

  @override
  String get evalNewPhoto => 'New Photo';

  @override
  String get evalSaveToWishlist => 'Save to Wishlist';

  @override
  String get plusTitle => 'Ruella Plus';

  @override
  String get plusHeadlineBulk => 'Bulk Photo Upload unlocks with Ruella Plus.';

  @override
  String get plusHeadlineDna => 'Style DNA analysis unlocks with Ruella Plus.';

  @override
  String get plusHeadlineGaps =>
      'Closet Gap Analysis unlocks with Ruella Plus.';

  @override
  String get plusHeadlineAudit =>
      'Tag consistency audit unlocks with Ruella Plus.';

  @override
  String get plusHeadlineFolders =>
      'Smart auto-folders unlock with Ruella Plus.';

  @override
  String get plusHeadlineBackfill =>
      'Bulk AI auto-fill unlocks with Ruella Plus.';

  @override
  String get plusHeadlineMannequins =>
      'Batch mannequin looks unlock with Ruella Plus.';

  @override
  String get plusHeadlineDefault =>
      'Bring calm and clarity to your entire wardrobe.';

  @override
  String get plusWelcomeSnack => 'Ruella Plus is active — welcome.';

  @override
  String plusAnnualSave(int pct) {
    return 'Save $pct%';
  }

  @override
  String plusAnnualSegment(String savings) {
    return 'Annual · $savings';
  }

  @override
  String get plusMonthlySegment => 'Monthly';

  @override
  String plusPerYear(String price) {
    return '$price / year';
  }

  @override
  String plusPerMonth(String price) {
    return '$price / month';
  }

  @override
  String get plusAnnualBilled => 'Billed annually · Cancel anytime';

  @override
  String plusAnnualApprox(String price) {
    return 'About $price/month · Cancel anytime';
  }

  @override
  String get plusMonthlyNote => 'No commitment · Cancel anytime';

  @override
  String get plusPerk1Title => '30 Monthly Credits';

  @override
  String get plusPerk1Sub =>
      'Refreshes every month for studio & mannequin visuals (+10 rollover).';

  @override
  String get plusPerk2Title => 'Bulk Photo Upload';

  @override
  String get plusPerk2Sub =>
      'Upload and auto-tag multiple pieces back-to-back.';

  @override
  String get plusPerk3Title => 'Style DNA & Closet Insights';

  @override
  String get plusPerk3Sub =>
      'Gap suggestions, tag audits, and automatic folders.';

  @override
  String get plusPerk4Title => 'Unlimited AI Stylist';

  @override
  String get plusPerk4Sub =>
      'Outfit chat, voice stylist, and shopping checks (fair use).';

  @override
  String plusCtaAnnual(String price) {
    return 'Start Ruella Plus Annual ($price)';
  }

  @override
  String plusCtaMonthly(String price) {
    return 'Start Ruella Plus Monthly ($price)';
  }

  @override
  String get plusRestore => 'Restore Purchases';

  @override
  String plusLegalDisclaimer(String store) {
    return 'Subscription renews automatically unless canceled at least 24 hours before the end of the current period. Manage or cancel anytime in $store account settings.';
  }

  @override
  String get creditsTitle => 'Credit Packs';

  @override
  String get creditsAddedSnack => 'Credits added to your account.';

  @override
  String get creditsPackMini => 'Mini Pack';

  @override
  String get creditsPackMiniSub => '20 studio cleans or 10 mannequin looks';

  @override
  String get creditsPackStudio => 'Studio Pack';

  @override
  String get creditsPackStudioSub => '60 studio cleans or 30 mannequin looks';

  @override
  String get creditsPackCloset => 'Closet Pack';

  @override
  String get creditsPackClosetSub => 'Digitize your entire wardrobe';

  @override
  String creditsPackTitleRow(String name, int count) {
    return '$name · $count Credits';
  }

  @override
  String creditsSubRequired(int count) {
    return 'This action requires $count Credits. Pack credits never expire.';
  }

  @override
  String get creditsSubDefault =>
      'Top up anytime for studio and mannequin visuals. Pack credits never expire.';

  @override
  String get creditsMonthlyLabel => 'Monthly Credits';

  @override
  String get creditsPackLabel => 'Permanent Pack Credits';

  @override
  String get creditsCheckPlus => 'Explore Ruella Plus for 30 monthly credits';

  @override
  String billingConfirmTitle(int count) {
    return '$count Credits Will Be Used';
  }

  @override
  String billingConfirmBalance(int count) {
    return 'Current balance: $count Credits';
  }

  @override
  String billingConfirmAction(int count) {
    return 'Continue with $count Credits';
  }

  @override
  String get billingQuotaAutoFill =>
      'You\'ve used this month\'s free AI auto-fills · Manual adding is always unlimited.';

  @override
  String get billingQuotaFairUse =>
      'You\'ve reached the fair-use limit for this period.';

  @override
  String get billingConcurrentError =>
      'Your previous image is still generating — try again in a few seconds.';

  @override
  String get billingDailyBudgetError =>
      'The studio service is temporarily busy — please try again shortly.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionAccount => 'Account';

  @override
  String get settingsAppleAccount => 'Apple Account';

  @override
  String get settingsConnectedGoogle => 'Connected with Google';

  @override
  String get settingsConnectedApple => 'Connected with Apple';

  @override
  String get settingsActiveSession => 'Active session';

  @override
  String get settingsAdminTitle => 'Admin Dashboard (AI Cost)';

  @override
  String get settingsAdminSub => 'Per-user AI usage and cost tracking';

  @override
  String get settingsSignOut => 'Sign Out';

  @override
  String get settingsSignOutSub => 'End your session and return to sign in';

  @override
  String get settingsSectionMembership => 'Membership';

  @override
  String get settingsUnlimitedSub =>
      'All studio, mannequin, and AI stylist features unlimited';

  @override
  String get settingsSectionBilling => 'Ruella Plus & Credits';

  @override
  String get settingsFreePlan => 'Free Plan';

  @override
  String get settingsPlanFallbackSub => 'Plan and credit balance';

  @override
  String settingsPlanCreditsSub(int total, int monthly, int pack) {
    return '$total Credits total · $monthly monthly · $pack pack';
  }

  @override
  String get settingsWelcomeCreditsTitle => 'Welcome Credits';

  @override
  String settingsWelcomeCreditsSub(int count) {
    return 'Add $count more pieces to unlock +4 Welcome Credits.';
  }

  @override
  String get settingsBuyCredits => 'Buy Credit Pack';

  @override
  String get settingsBuyCreditsSub => 'Pack credits never expire';

  @override
  String get settingsPlanDetails => 'Plan Details';

  @override
  String get settingsUpgradePlus => 'Upgrade to Ruella Plus';

  @override
  String get settingsUpgradePlusSub =>
      '30 monthly credits, Bulk Upload & Style DNA';

  @override
  String get settingsManageSub => 'Manage Subscription';

  @override
  String get settingsManageSubIos => 'Open App Store subscription settings';

  @override
  String get settingsManageSubAndroid =>
      'Open Google Play subscription settings';

  @override
  String get settingsSectionPreferences => 'Style & Preferences';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSystem => 'System';

  @override
  String get settingsLanguageTr => 'Türkçe';

  @override
  String get settingsLanguageEn => 'English';

  @override
  String get settingsLanguageSub =>
      'Choose app language and AI stylist language';

  @override
  String get settingsStyleProfile => 'Style Profile';

  @override
  String get settingsProfileMen => 'Men (male mannequin, modest mode hidden)';

  @override
  String get settingsProfileWomenOn =>
      'Women (female mannequin, modest mode on)';

  @override
  String get settingsProfileWomenOff =>
      'Women (female mannequin, modest mode off)';

  @override
  String settingsProfileError(String error) {
    return 'Could not update profile: $error';
  }

  @override
  String get settingsPaperTone => 'Paper Tone';

  @override
  String get settingsPaperAuto => 'Auto (warmer tone after 8 PM)';

  @override
  String get settingsPaperDay => 'Daylight (#FAF8F4)';

  @override
  String get settingsPaperCandle => 'Candlelight (#F5EFE6)';

  @override
  String get settingsPaperDayShort => 'Day';

  @override
  String get settingsPaperCandleShort => 'Evening';

  @override
  String get settingsMorningReminder => 'Morning Outfit Reminder';

  @override
  String settingsMorningReminderOn(String time) {
    return 'Every morning at $time — 3 ready looks';
  }

  @override
  String get settingsMorningReminderOff =>
      'Get a morning nudge based on today\'s weather';

  @override
  String get settingsReminderPermDenied =>
      'Notifications are off — enable Ruella in system Settings';

  @override
  String get settingsReminderTime => 'Reminder Time';

  @override
  String get settingsWeatherCity => 'Weather City';

  @override
  String get settingsCityLabel => 'City name';

  @override
  String get settingsCityHint => 'e.g. London, New York, Istanbul';

  @override
  String settingsCityUpdated(String city) {
    return 'City updated to \"$city\" ✓';
  }

  @override
  String get settingsNoRepeatTitle => 'Repeat-Wear Warning';

  @override
  String settingsNoRepeatSub(int days) {
    return 'Main pieces worn in the last $days days';
  }

  @override
  String get settingsSectionSmartTools => 'Smart Closet Tools';

  @override
  String get settingsBackfillTitle => 'Auto-Fill Missing Details with AI';

  @override
  String get settingsBackfillDone => 'All pieces are fully tagged';

  @override
  String settingsBackfillPending(int count) {
    return '$count pieces have missing fields';
  }

  @override
  String get settingsBackfillDialogTitle => 'Fill Missing Details';

  @override
  String settingsBackfillDialogBody(int count) {
    return 'AI will review photos for $count pieces and fill only blank fields (fit, fabric, subcategory, color, pattern, season, occasion).\n\nExisting tags won\'t be overwritten.';
  }

  @override
  String get settingsBackfillRunningTitle => 'AI Fill in Progress';

  @override
  String get settingsBackfillStopping => 'Stopping after current batch...';

  @override
  String settingsBackfillProgress(int done, int total, int updated) {
    return '$done / $total processed ($updated updated)...';
  }

  @override
  String settingsBackfillPartialErr(int updated, String error) {
    return 'Error ($updated updated): $error';
  }

  @override
  String settingsBackfillStopped(int updated) {
    return 'Stopped ($updated pieces updated)';
  }

  @override
  String settingsBackfillComplete(int updated) {
    return 'Updated missing details on $updated pieces ✓';
  }

  @override
  String get settingsAuditTitle => 'Tag Consistency Audit';

  @override
  String get settingsAuditSub =>
      'Review possible wrong seasons, fabrics, or fits';

  @override
  String get settingsAuditRunning => 'Auditing wardrobe tags...';

  @override
  String settingsAuditError(String error) {
    return 'Audit error: $error';
  }

  @override
  String get settingsAuditClean =>
      'No inconsistent tags found — looking great ✓';

  @override
  String get settingsBatchMannequinTitle => 'Generate Missing Mannequin Looks';

  @override
  String get settingsBatchMannequinDone =>
      'All saved outfits already have a mannequin photo';

  @override
  String settingsBatchMannequinMissing(int count) {
    return '$count outfits are missing a mannequin photo';
  }

  @override
  String settingsBatchMannequinMissingCost(int count) {
    return '$count outfits missing a mannequin photo · 2 Credits/outfit';
  }

  @override
  String get settingsBatchMannequinUnlimitedTitle =>
      'Generate Mannequin Photos';

  @override
  String settingsBatchMannequinUnlimitedBody(int count) {
    return 'Generate mannequin photos for $count outfits?';
  }

  @override
  String get settingsBatchMannequinPreviewTitle =>
      'Batch Mannequin Credit Preview';

  @override
  String settingsBatchMannequinPreviewBody(int count, int cost) {
    return '$count outfits × 2 Credits = $cost Credits';
  }

  @override
  String settingsBatchMannequinBalance(int balance) {
    return 'Balance: $balance Credits';
  }

  @override
  String settingsBatchMannequinFirstN(int count) {
    return 'Generate First $count';
  }

  @override
  String settingsBatchMannequinStart(int cost) {
    return 'Start with $cost Credits';
  }

  @override
  String get settingsBatchMannequinProgressTitle =>
      'Generating Mannequin Photos';

  @override
  String settingsBatchMannequinProgress(int done, int total) {
    return '$done / $total processed';
  }

  @override
  String settingsBatchMannequinFailedSuffix(int failed) {
    return ' ($failed failed)';
  }

  @override
  String settingsBatchMannequinStopped(int done, int total, int failed) {
    return 'Stopped ($done/$total processed, $failed failed)';
  }

  @override
  String settingsBatchMannequinDoneSnack(int ok, int total) {
    return 'Done: $ok/$total mannequin photos generated ✓';
  }

  @override
  String get settingsSectionData => 'Data Management';

  @override
  String get settingsExportTitle => 'Export Backup';

  @override
  String get settingsExportSub => 'Save a backup file of your wardrobe';

  @override
  String settingsExportError(String error) {
    return 'Backup error: $error';
  }

  @override
  String get settingsImportTitle => 'Import Backup';

  @override
  String get settingsImportSub => 'Restore from a saved backup file';

  @override
  String get settingsImportBody =>
      'Select a saved backup file to restore your wardrobe. Existing items are kept and new items are added.';

  @override
  String get settingsImportPick => 'Choose File';

  @override
  String settingsImportSuccess(int count) {
    return '$count items imported ✓';
  }

  @override
  String get settingsImportEmpty => 'No file selected or no data found';

  @override
  String settingsImportError(String error) {
    return 'Import error: $error';
  }

  @override
  String get settingsSectionAbout => 'About';

  @override
  String get settingsVersion => 'Version 1.0.0';

  @override
  String get settingsReplayOnboarding => 'View Welcome Guide';

  @override
  String get settingsReplayOnboardingSub =>
      'Revisit setup and style preferences';

  @override
  String get settingsAiConsentTitle => 'AI Data Permission';

  @override
  String get settingsAiConsentSub =>
      'Garment photos and style prompts are processed with Google Vertex AI (Gemini)';

  @override
  String get settingsPrivacyTitle => 'Privacy';

  @override
  String get settingsPrivacySub =>
      'Your wardrobe stays private and belongs only to you.';

  @override
  String get settingsSupportTitle => 'Support & Contact';

  @override
  String get settingsDeleteAccount => 'Delete My Account';

  @override
  String get settingsDeleteTitle => 'Delete your account?';

  @override
  String get settingsDeleteBody =>
      'This cannot be undone. All your clothing items, outfits, calendar entries, and uploaded photos will be permanently deleted.';

  @override
  String get settingsDeleteIosSubNote =>
      '\n\nNote: If you have an active App Store subscription, cancel it separately in iPhone Settings → Apple Account → Subscriptions.';

  @override
  String get settingsDeleteStep2Title => 'Final confirmation';

  @override
  String get settingsDeleteStep2Prompt =>
      'Type DELETE below to confirm permanent deletion:';

  @override
  String get settingsDeleteStep2Word => 'DELETE';

  @override
  String get settingsDeleteStep2Button => 'Permanently Delete Account';

  @override
  String settingsDeleteFailed(String error) {
    return 'Could not delete account: $error';
  }

  @override
  String get aiConsentTitle => 'AI Data Permission';

  @override
  String get aiConsentIntro =>
      'This feature securely sends your uploaded garment photos, style notes, and outfit requests to our third-party AI provider, Google Cloud Vertex AI (Gemini), in Europe (europe-west1).';

  @override
  String get aiConsentBullets =>
      '• Your data is processed solely for tagging, studio touch-ups, mannequin looks, and outfit suggestions you request.\n• It is never used for advertising or general AI model training.\n• If you decline, you can continue using your closet, outfits, and calendar manually.\n• You can change this anytime under Settings → AI Data Permission.';

  @override
  String get aiConsentGrant => 'Allow & Continue';

  @override
  String get reportButton => 'Report Result';

  @override
  String get reportSheetTitle => 'Report AI Result';

  @override
  String get reportSheetSub =>
      'We\'ll review this output to improve AI quality and safety.';

  @override
  String get reportReason1 => 'Inappropriate or offensive content';

  @override
  String get reportReason2 => 'Distorted or unrealistic image';

  @override
  String get reportReason3 => 'Wrong style or category tag';

  @override
  String get reportReason4 => 'Other';

  @override
  String get reportDetailsLabel => 'Details (optional)';

  @override
  String get reportDetailsHint => 'Briefly describe the issue...';

  @override
  String get reportSubmit => 'Submit Report';

  @override
  String get reportSubmitted => 'Thanks — your feedback has been sent.';

  @override
  String get reportFailed => 'Could not send report. Please try again.';

  @override
  String get auditTitle => 'Tag Audit';

  @override
  String get auditEyebrowDone => 'SMART AUDIT · COMPLETE';

  @override
  String auditEyebrowSuggestions(int count) {
    return 'SMART AUDIT · $count SUGGESTIONS';
  }

  @override
  String auditEyebrowRemaining(int count) {
    return 'SMART AUDIT · $count LEFT';
  }

  @override
  String auditAppliedCount(int count) {
    return '$count fixes applied';
  }

  @override
  String get auditHint => 'Review each suggestion and apply with one tap.';

  @override
  String get auditApplyAll => 'Approve All';

  @override
  String get auditCurrentLabel => 'CURRENT';

  @override
  String get auditSuggestedLabel => 'SUGGESTED';

  @override
  String get auditUnspecified => 'Not set';

  @override
  String get auditIgnore => 'Ignore';

  @override
  String auditUpdateFailed(String name, String error) {
    return 'Could not update $name: $error';
  }

  @override
  String get auditFieldSubCategory => 'Subcategory';

  @override
  String get auditFieldFit => 'Fit';

  @override
  String get auditFieldFabric => 'Fabric';

  @override
  String get auditFieldSeason => 'Season';

  @override
  String get auditFieldOccasion => 'Occasion';

  @override
  String get auditFieldPattern => 'Pattern';

  @override
  String get auditFieldDefault => 'Tag';

  @override
  String get auditDoneTitle => 'Audit complete';

  @override
  String auditDoneApplied(int count) {
    return '$count tags updated';
  }

  @override
  String auditDoneDismissed(int count) {
    return '$count ignored';
  }

  @override
  String shareError(String error) {
    return 'Share error: $error';
  }

  @override
  String get shareThemeEspresso => 'Espresso';

  @override
  String get shareThemeParchment => 'Parchment';

  @override
  String get shareVoteEyebrow => 'BUY OR PASS?  ·  FITTING ROOM';

  @override
  String shareVotePlusOutfits(int count) {
    return '+$count LOOKS';
  }

  @override
  String shareVoteFallbackQuote(String name) {
    return 'How would $name pair with your closet? You decide.';
  }

  @override
  String get shareVoteMatchesEyebrow => 'MATCHES FROM MY CLOSET';

  @override
  String get shareOotdEyebrow => 'OUTFIT OF THE DAY';

  @override
  String shareOotdMeta(int count) {
    return '$count PIECES  ·  LOOKBOOK';
  }

  @override
  String shareWrappedEyebrow(int year) {
    return 'MY CLOSET WRAPPED  ·  $year';
  }

  @override
  String get shareWrappedFallbackTitle => 'My Style Snapshot';

  @override
  String get shareWrappedTopCategory => 'TOP CATEGORY';

  @override
  String get shareWrappedValue => 'VALUE';

  @override
  String get shareWrappedColorDna => 'COLOR DNA STRIP';

  @override
  String shareWrappedCategoryRow(int count, int pct) {
    return '$count pcs · $pct%';
  }

  @override
  String shareMonthlyEyebrow(int count) {
    return 'OOTD JOURNAL  ·  $count DAYS';
  }

  @override
  String get commonBack => 'Back';

  @override
  String get commonMore => 'More';

  @override
  String get commonUndo => 'Undo';

  @override
  String get commonView => 'View';

  @override
  String get commonOriginal => 'Original';

  @override
  String get commonStudio => 'Studio';

  @override
  String get commonUnselected => 'None';

  @override
  String get commonNotes => 'Notes';

  @override
  String get commonNotesOptional => 'Notes (optional)';

  @override
  String get commonNotesHint => 'Care tips, where you bought it, etc.';

  @override
  String get commonBrand => 'Brand';

  @override
  String commonPrice(String symbol) {
    return 'Price ($symbol)';
  }

  @override
  String get commonCategory => 'Category';

  @override
  String get commonCategoryReq => 'Category *';

  @override
  String get commonSubCategory => 'Subcategory';

  @override
  String get commonFit => 'Fit';

  @override
  String get commonFabric => 'Fabric / Texture';

  @override
  String get commonPattern => 'Pattern';

  @override
  String get commonColors => 'Colors';

  @override
  String get commonFavorite => 'Favorite';

  @override
  String get commonArchive => 'Archive';

  @override
  String get commonUnarchive => 'Unarchive';

  @override
  String get commonTodayUpper => 'TODAY';

  @override
  String get commonNext => 'Next';

  @override
  String get commonPrev => 'Previous';

  @override
  String get commonCreate => 'Create';

  @override
  String get commonSaveChanges => 'Save Changes';

  @override
  String get commonNameReq => 'Please enter a name';

  @override
  String commonDeletedItem(String name) {
    return '\"$name\" deleted';
  }

  @override
  String commonSavedNamed(String name) {
    return '\"$name\" saved ✓';
  }

  @override
  String commonSavedToOutfits(String name) {
    return '\"$name\" saved to outfits';
  }

  @override
  String commonSaveError(String error) {
    return 'Save error: $error';
  }

  @override
  String get commonGoBack => 'Go Back';

  @override
  String get commonUse => 'Use';

  @override
  String get commonRetryShort => 'Retry';

  @override
  String commonRetryCredits(int count) {
    return 'Retry · $count Credits';
  }

  @override
  String get commonSelect => 'Select';

  @override
  String get commonSkipShort => 'Pass';

  @override
  String get commonPickFile => 'Choose File';

  @override
  String get commonLock => 'Lock';

  @override
  String get commonLocked => 'Locked';

  @override
  String get commonUnlock => 'Unlock';

  @override
  String get commonMannequin => 'Mannequin';

  @override
  String get commonMannequinView => 'Try on Mannequin';

  @override
  String get commonMannequinViewCredits => 'Mannequin · 2 Credits';

  @override
  String get commonHeadToToe => 'Head to Toe';

  @override
  String get commonGrid => 'Grid';

  @override
  String get commonAiStylist => 'AI Stylist';

  @override
  String get commonReviewing => 'Reviewing';

  @override
  String get commonLogWornToday => 'Wore It Today';

  @override
  String get commonAddCategory => 'Add New Category';

  @override
  String get commonCategoryName => 'Category Name';

  @override
  String get commonCategoryHint => 'e.g. Swimwear';

  @override
  String get commonPhotoChange => 'Change Photo';

  @override
  String get commonStudioReady => 'Studio photo ready';

  @override
  String commonStudioError(String error) {
    return 'Studio photo error: $error';
  }

  @override
  String get commonPickCameraTitle => 'Take Photo';

  @override
  String get commonPickCameraSub => 'Take a new garment photo';

  @override
  String get commonPickGalleryTitle => 'Choose from Gallery';

  @override
  String get commonPickGallerySub => 'Upload an existing photo';

  @override
  String get addItemTitle => 'Add Piece';

  @override
  String get addItemToCloset => 'Add to Closet';

  @override
  String get addItemLinkTitle => 'Import from Product Link';

  @override
  String get addItemLinkHint => 'Paste https://... product link';

  @override
  String get addItemFetching => 'Fetching...';

  @override
  String get addItemFetch => 'Fetch';

  @override
  String get addItemStudioPreparing => 'Preparing studio photo...';

  @override
  String get addItemFilling => 'Filling details...';

  @override
  String get addItemStudioAndAi => 'Studio + AI Fill';

  @override
  String get addItemFillOnly => 'AI Fill Only';

  @override
  String get addItemStudioOnly => 'Studio Only';

  @override
  String addItemAutoFillLeft(int count) {
    return '$count free AI auto-fills left this month · Manual adding is unlimited';
  }

  @override
  String get addItemAutoFillNone =>
      'Free AI auto-fills used up · Manual adding is always unlimited';

  @override
  String get addItemEssentials => 'Essential Details';

  @override
  String get addItemNameLabel => 'Piece Name *';

  @override
  String get addItemNameHint => 'e.g. Ecru Linen Shirt';

  @override
  String get addItemMoreDetails => 'More Details';

  @override
  String addItemDetailsFilled(int count) {
    return '$count filled';
  }

  @override
  String get addItemMoreDetailsSub =>
      'Pattern, fit, fabric, season, brand, and price';

  @override
  String get addItemPriceHelperWishlist =>
      'Adding a price helps calculate value score';

  @override
  String get addItemPurchaseDate => 'Purchase Date';

  @override
  String get addItemTapToChange => 'Tap to change';

  @override
  String get addItemOptional => 'Optional';

  @override
  String get addItemSaveToCloset => 'Add to Closet';

  @override
  String get addItemPickPhotoTitle => 'Take or Choose a Photo';

  @override
  String get addItemPickPhotoSub =>
      'Then clean up the background and auto-tag with one tap';

  @override
  String get addItemNeedPhoto => 'Please add a photo';

  @override
  String get addItemBonusUnlocked =>
      'You added your 3rd piece — +4 Welcome Credits unlocked!';

  @override
  String get addItemAddedWishlist => 'Added to wishlist';

  @override
  String get addItemAddedCloset => 'Added to your closet';

  @override
  String get addItemAiFilled => 'AI filled the details';

  @override
  String addItemAiError(String error) {
    return 'AI analysis error: $error';
  }

  @override
  String get addItemNeedLink => 'Please enter a product link';

  @override
  String get addItemFetchedNoPhoto =>
      'Details imported — you can add the photo manually';

  @override
  String get addItemFetched => 'Product details imported';

  @override
  String addItemFetchError(String error) {
    return 'Import error: $error';
  }

  @override
  String get editItemTitle => 'Edit Piece';

  @override
  String get editItemInCloset => 'In My Closet';

  @override
  String get editItemGenerating => 'Generating...';

  @override
  String get editItemMakeStudio => 'Make Studio Photo';

  @override
  String get editItemDetails => 'Details';

  @override
  String get editItemUpdated => 'Piece updated';

  @override
  String get bulkTitle => 'Bulk Photo Upload';

  @override
  String get bulkLockedTitle => 'Unlocks with Ruella Plus';

  @override
  String get bulkLockedMsg =>
      'Ruella Plus is required to upload and auto-tag multiple photos in a batch.';

  @override
  String get bulkStudioPreviewTitle => 'Studio Credit Preview';

  @override
  String bulkStudioPreviewBody(int count, int balance) {
    return '$count photos × 1 Credit = $count Credits\nBalance: $balance Credits';
  }

  @override
  String bulkStudioStart(int count) {
    return 'Start with $count Credits';
  }

  @override
  String bulkStudioFirstN(int count) {
    return 'Apply Studio to First $count';
  }

  @override
  String get bulkContinueNoStudio => 'Continue without Studio (0 Credits)';

  @override
  String get bulkStudioToggle => 'Apply AI Studio Photo';

  @override
  String get bulkStudioSubUnlimited =>
      'Converts each photo to a clean studio background';

  @override
  String bulkStudioSubBalance(int balance) {
    return '1 Credit / photo · Balance: $balance Credits';
  }

  @override
  String get bulkStudioSubDefault =>
      '1 Credit / photo · Clean studio background';

  @override
  String get bulkPickMulti => 'Select Multiple Photos';

  @override
  String get bulkPickMore => 'Add More Photos';

  @override
  String get bulkEmptyTitle => 'Fill your closet quickly';

  @override
  String get bulkEmptyMsg =>
      'Pick multiple photos — I\'ll upload and tag each one so you just review and save';

  @override
  String get bulkNameLabel => 'Name';

  @override
  String bulkSaveAll(int count) {
    return 'Save All ($count)';
  }

  @override
  String bulkSavedSnack(int count) {
    return '$count pieces added to your closet';
  }

  @override
  String get bulkStatusPending => 'Queued...';

  @override
  String get bulkStatusUploading => 'Uploading...';

  @override
  String get bulkStatusTouchUp => 'Preparing studio...';

  @override
  String get bulkStatusTagging => 'AI tagging...';

  @override
  String get bulkStatusReady => 'Ready to save';

  @override
  String get bulkStatusSaved => 'Added to closet';

  @override
  String detailRailLabel(String current, String total) {
    return 'RACK $current / $total';
  }

  @override
  String get detailHeader => 'PIECE DETAIL';

  @override
  String get detailPrevPiece => 'Previous piece';

  @override
  String get detailNextPiece => 'Next piece';

  @override
  String get detailPurchased => 'Mark Purchased';

  @override
  String get detailTryOutfits => 'Try Outfits';

  @override
  String get detailArchived => 'Moved to archive';

  @override
  String get detailUnarchived => 'Removed from archive';

  @override
  String get detailMoveToClosetTitle => 'Move to Closet';

  @override
  String detailPurchasePriceLabel(String symbol) {
    return 'Purchase Price ($symbol)';
  }

  @override
  String get detailMoveBtn => 'Move';

  @override
  String get detailMovedSnack =>
      'Added to your closet — rated looks now appear in Outfits';

  @override
  String get detailZoom => 'ZOOM';

  @override
  String get detailWearsUpper => 'WEARS';

  @override
  String get detailPriceUpper => 'PRICE';

  @override
  String get detailPerWearUpper => 'PER WEAR';

  @override
  String get detailAmortiUpper => 'VALUE PROGRESS';

  @override
  String get detailAmortiZero => 'Calculated after first wear';

  @override
  String get detailAmortiDone => 'Paid Off';

  @override
  String detailAmortiPct(int pct) {
    return '$pct% Paid Off';
  }

  @override
  String get detailBestMatchesUpper => 'BEST MATCHES';

  @override
  String get detailDetailsUpper => 'DETAILS';

  @override
  String get detailBrandUpper => 'BRAND';

  @override
  String get detailFitUpper => 'FIT';

  @override
  String get detailFabricUpper => 'FABRIC';

  @override
  String get detailPatternUpper => 'PATTERN';

  @override
  String get detailSeasonUpper => 'SEASON';

  @override
  String get detailOccasionUpper => 'OCCASION';

  @override
  String get detailNotesUpper => 'NOTES';

  @override
  String detailOutfitsWithPiece(int count) {
    return 'OUTFITS FEATURING THIS ($count)';
  }

  @override
  String detailWishlistUnlocks(int count) {
    return 'Unlocks $count+ high-scoring looks';
  }

  @override
  String get detailWishlistUnlocksSub =>
      'Ready to rate compatible pairings from your closet';

  @override
  String get detailWorthBuyingUpper => 'WORTH BUYING?';

  @override
  String get detailWearableOutfits => 'Wearable Looks';

  @override
  String get detailAvgRating => 'Avg. Rating';

  @override
  String get detailCostPerOutfit => 'Per Look';

  @override
  String get detailVarietyScore => 'Outfit Variety & Quality (60%)';

  @override
  String get detailPriceScore => 'Price Efficiency (40%)';

  @override
  String get detailAddPriceHint =>
      'Add a price to also calculate cost per outfit.';

  @override
  String get detailManualTryBtn => 'Build Manual Try-On Outfit';

  @override
  String detailRatedTryOutfits(int count) {
    return 'RATED TRY-ON OUTFITS ($count)';
  }

  @override
  String detailWornStamp(int day, String month) {
    return 'WORN · $day $month';
  }

  @override
  String detailPerWearShort(String price) {
    return '$price/wear';
  }

  @override
  String get peekBuildOutfit => 'Style This Piece';

  @override
  String get peekTryOutfit => 'Build Try-On Look';

  @override
  String get peekStamp => 'Stamp';

  @override
  String get peekUnfav => 'Remove Favorite';

  @override
  String get peekFav => 'Favorite';

  @override
  String get calWeekly => 'Weekly';

  @override
  String get calMonthly => 'Monthly';

  @override
  String get calEmptyDayTitle => 'No outfit planned yet';

  @override
  String get calEmptyDaySub =>
      'Pick a saved outfit or get a weather-smart idea';

  @override
  String get calPlan => 'Plan';

  @override
  String get calGetSuggestion => 'Suggest';

  @override
  String calRecentWarn(String name) {
    return 'Recently worn: $name';
  }

  @override
  String get calRemovePlan => 'Remove plan';

  @override
  String get calPlanAnother => 'Plan Another Outfit';

  @override
  String get calShareMonthly => 'Share Monthly OOTD Poster';

  @override
  String get calNoMonthOutfits => 'No logged outfits to share this month';

  @override
  String get calPlanOutfit => 'Plan Outfit';

  @override
  String get calNoPlannedDay => 'No outfit planned for this day';

  @override
  String get calDeletedOutfit => 'Deleted outfit';

  @override
  String get calNeedOutfitFirst => 'Create an outfit first';

  @override
  String calPickForDate(String date) {
    return 'Pick an outfit for $date';
  }

  @override
  String calWornInDays(int days, String name) {
    return 'Worn in last $days days: $name';
  }

  @override
  String get calAddedToCalendar => 'Added to calendar';

  @override
  String get createOutfitTitle => 'Create Outfit';

  @override
  String get editOutfitTitle => 'Edit Outfit';

  @override
  String get outfitPickAtLeast2 => 'Select at least 2 pieces below';

  @override
  String get outfitPickMin2 => 'Select at least 2 pieces';

  @override
  String get outfitLivePreviewSub => 'Preview your look head to toe right here';

  @override
  String get outfitEmptySlot => 'No pieces in this slot';

  @override
  String get outfitEmptyCat => 'No pieces in this category';

  @override
  String get outfitNeedUnlocked => 'Leave at least 1 unlocked piece to shuffle';

  @override
  String get outfitSaveTitle => 'Save Outfit';

  @override
  String get outfitNameAiLabel => 'Outfit Name (blank for AI naming)';

  @override
  String get outfitNameLabel => 'Outfit Name';

  @override
  String get outfitNameHint => 'e.g. Cream Monochrome Office';

  @override
  String get outfitRatingLabel => 'Rating';

  @override
  String get outfitUpdated => 'Outfit updated';

  @override
  String outfitDefaultPrefix(int day, int month) {
    return 'Outfit $day/$month';
  }

  @override
  String get outfitScheduleCalendar => 'Plan on Calendar';

  @override
  String get outfitContainsWishlist => 'Includes Wishlist';

  @override
  String get outfitPickFolder => 'Choose Folder';

  @override
  String outfitRepeatAlert(int days, String names) {
    return 'Worn in last $days days: $names';
  }

  @override
  String outfitPiecesHeader(int count) {
    return 'Pieces ($count)';
  }

  @override
  String get outfitShuffleUnlocked => 'Shuffle Unlocked';

  @override
  String get outfitLockPiece => 'Lock piece';

  @override
  String get outfitSwapPiece => 'Swap piece';

  @override
  String get outfitWearLogged => 'Wear count and calendar updated';

  @override
  String get outfitCritiqueTitle => 'AI Stylist Note';

  @override
  String outfitCritiqueError(String error) {
    return 'Could not get AI note: $error';
  }

  @override
  String outfitSwappedWith(String name) {
    return 'Swapped with $name';
  }

  @override
  String outfitSwappedPair(String oldName, String newName) {
    return 'Swapped $oldName → $newName';
  }

  @override
  String outfitScheduledDate(String date) {
    return 'Planned for $date';
  }

  @override
  String get outfitMoveFolderTitle => 'Move to Folder';

  @override
  String get outfitFolderHint => 'New folder name...';

  @override
  String get outfitRemoveFolder => 'Remove from Folder';

  @override
  String get outfitSharePoster => 'Share Outfit Poster';

  @override
  String get outfitShowCollageToggle => 'Show Collage';

  @override
  String get reelTitle => 'Outfit Mixer';

  @override
  String get reelEmptyTitle => 'Need a few more pieces to mix';

  @override
  String get reelEmptyMsg =>
      'Add at least one top and bottom, or a dress, to swipe and match looks here';

  @override
  String get reelDefaultName => 'Studio Look';

  @override
  String get reelNameHint => 'e.g. Everyday Relaxed';

  @override
  String get reelLiveHarmony => 'Live Harmony';

  @override
  String get reelSwipeHint => 'Swipe pieces left and right to see live harmony';

  @override
  String get reelSeparates => 'Top + Bottom';

  @override
  String get reelNeedUnlockedSlot =>
      'Leave at least one unlocked layer to shuffle';

  @override
  String get suggestTitleWishlist => 'Wishlist Try-On';

  @override
  String get suggestTitleWeather => 'What to Wear?';

  @override
  String get suggestTitlePinned => 'Style with Piece';

  @override
  String get suggestTitleDefault => 'Smart Suggest';

  @override
  String get suggestListView => 'List View';

  @override
  String get suggestSwipeView => 'Card Swipe View';

  @override
  String get suggestExcludedTitle => 'Excluded Pieces';

  @override
  String get suggestExcludeTooltip => 'Exclude Piece';

  @override
  String get suggestRainSafe => ' • Rain-safe shoes selected';

  @override
  String get suggestWishlistHint => 'Rate only the looks you\'d actually wear';

  @override
  String suggestPinnedLabel(String category) {
    return 'Pinned piece: $category';
  }

  @override
  String get suggestNoAccessories => 'No accessories';

  @override
  String get suggestModeBrute => 'Full Search';

  @override
  String get suggestModeAnchor => 'Anchor';

  @override
  String get suggestModeColor => 'Color First';

  @override
  String get suggestFiltersBtn => 'Filters';

  @override
  String get suggestFiltersTitle => 'Suggestion Filters';

  @override
  String get suggestPiecesLabel => 'Layers';

  @override
  String get suggestModeLabel => 'Suggestion Mode';

  @override
  String get suggestRefreshBtn => 'Refresh Suggestions';

  @override
  String get suggestAllShown => 'All possible combinations shown';

  @override
  String get suggestGenerateBtn => 'Generate Suggestions';

  @override
  String get suggestLoadMoreBtn => 'More Suggestions';

  @override
  String get suggestEmptyMsg =>
      'Choose your filters and we\'ll pull together ideas from your closet';

  @override
  String get suggestRoundDone => 'You\'ve seen this round';

  @override
  String get suggestAllReviewed => 'All combinations reviewed';

  @override
  String get suggestFetchMore => 'Load More';

  @override
  String get suggestGoPrev => 'Go Back One';

  @override
  String suggestCardCounter(int index, int total) {
    return 'Card $index / $total';
  }

  @override
  String get suggestRate4 => '4★ Would Wear';

  @override
  String get suggestUnwearable => 'Skip';

  @override
  String get suggestRemoveAll => 'Remove All';

  @override
  String get suggestNoExcluded => 'No excluded pieces';

  @override
  String get suggestPickExclude => 'Choose Piece to Exclude';

  @override
  String suggestExcludedSnack(String name) {
    return '$name excluded';
  }

  @override
  String get suggestRecentlyWorn => 'Worn recently';

  @override
  String get suggestDefaultOutfit => 'Smart Suggestion';

  @override
  String suggestWishlistOutfit(String name) {
    return '$name Outfit';
  }

  @override
  String get detailScoreBreakdown => 'Score Breakdown';

  @override
  String get detailColorPalette => 'Color Palette';

  @override
  String get detailCandidatePill => 'Candidate';

  @override
  String get detailPickAlternative => 'Choose alternative';

  @override
  String get detailAiEvalTitle => 'AI Stylist Review';

  @override
  String get detailAiReviewing => 'Stylist reviewing...';

  @override
  String get detailAiComment => 'AI Stylist Note';

  @override
  String get scoreColorHarmony => 'Color Harmony (OKLCH)';

  @override
  String get scoreProportion => '60-30-10 Proportion';

  @override
  String get scorePattern => 'Pattern Balance';

  @override
  String get scoreFormality => 'Formality & Setting';

  @override
  String get scoreSilhouette => 'Silhouette / Fit';

  @override
  String get scoreFabric => 'Fabric & Texture';

  @override
  String get scoreElongation => 'Vertical Line Harmony';

  @override
  String get scoreSeason => 'Season Affinity';

  @override
  String scoreTaste(int pct) {
    return 'Your Taste Match ($pct% weight)';
  }

  @override
  String get voiceTitle => 'Voice Stylist';

  @override
  String get voiceEnd => 'End';

  @override
  String get voiceDefaultSummary =>
      'Let\'s think through what to wear — tap the mic and tell me what\'s on your mind';

  @override
  String get voiceHint1 =>
      'Build a relaxed yet polished look for today\'s weather';

  @override
  String get voiceHint2 => 'Show my blue tops';

  @override
  String get voiceHint3 => 'Suggest outfits for my black trousers';

  @override
  String get voiceHint4 => 'Build a confident look for a work meeting';

  @override
  String get voiceHint5 => 'Style something I haven\'t worn lately';

  @override
  String get voiceListening => 'Listening...';

  @override
  String get voiceTextHint =>
      'Or type: \"swap shoes to black in the first one\"...';

  @override
  String get voiceEmptyTitle => 'Shape Your Catalog by Voice';

  @override
  String get voiceEmptySub =>
      'Each phrase updates the looks live; say \"thanks\" or \"done\" to end the session.';

  @override
  String get voiceBuildOutfit => 'Style It';

  @override
  String get voicePlanToday => 'Plan Today';

  @override
  String get voiceWebUnsupported =>
      'Your browser doesn\'t support voice input — feel free to type below.';

  @override
  String get voiceDefaultOutfitTitle => 'Voice Suggestion';

  @override
  String get voiceSessionEnded => 'Session ended — have a great day!';

  @override
  String voiceError(String error) {
    return 'Voice stylist error: $error';
  }

  @override
  String get voiceLoggedToday => 'Added to today\'s calendar ✓';

  @override
  String get tripTitle => 'Trip Capsule';

  @override
  String get tripDaysUpper => 'DAYS';

  @override
  String get tripMixed => 'Mixed';

  @override
  String get tripEmptyTitle => 'Need a few more pieces for a capsule';

  @override
  String get tripEmptyMsg =>
      'Add a few tops and bottoms or a dress to generate your packing plan automatically';

  @override
  String tripSummaryUpper(int count, int days) {
    return '$count PIECES  ·  $days DAYS';
  }

  @override
  String tripReadyUpper(int pct) {
    return '$pct% PACKED';
  }

  @override
  String get tripTabPacking => 'Packing List';

  @override
  String get tripTabDaily => 'Daily Plan';

  @override
  String tripDayUpper(String day) {
    return 'DAY $day';
  }

  @override
  String tripOutfitName(int day) {
    return 'Trip Day $day';
  }

  @override
  String get recreateTitle => 'Recreate a Look';

  @override
  String get recreateDefaultTitle => 'Matched Outfit';

  @override
  String recreateError(String error) {
    return 'Matching error: $error';
  }

  @override
  String get recreateInspoTitle => 'Inspiration Photo';

  @override
  String get recreateEmptyTitle => 'Share a look you love';

  @override
  String get recreateEmptySub =>
      'Pick from Pinterest, Instagram, or your gallery — we\'ll recreate the closest match from your closet';

  @override
  String get recreateMatching =>
      'Finding the closest matches in your closet...';

  @override
  String recreateMatchPct(int pct) {
    return '$pct% match';
  }

  @override
  String get colorAiExtract => 'AI Extract Colors';

  @override
  String get colorAiDone => 'AI extracted color ratios ✓';

  @override
  String colorAiError(String error) {
    return 'Color extraction error: $error';
  }

  @override
  String get colorAnalyzing => 'Analyzing...';

  @override
  String get colorPickFromImage => 'Pick from Photo';

  @override
  String get colorHideList => 'Hide List';

  @override
  String get colorManualPick => 'Pick Manually';

  @override
  String get colorCustom => 'Custom Color';

  @override
  String get colorNameDialog => 'Name This Color';

  @override
  String get colorNameLabel => 'Color Name';

  @override
  String get colorNameHint => 'e.g. Light Blue';

  @override
  String get colorAddNewDialog => 'Add New Color';

  @override
  String get colorNameCoralHint => 'e.g. Coral';

  @override
  String get colorPickHeading => 'Choose Color';

  @override
  String get colorPickerTitle => 'Pick Color from Photo';

  @override
  String get colorPickerHint => 'Tap the photo to pick a color';

  @override
  String get patternAddNewDialog => 'Add New Pattern';

  @override
  String get patternNameLabel => 'Pattern Name';

  @override
  String get patternNameHint => 'e.g. Paisley';

  @override
  String get mannequinTitle => 'Mannequin Preview';

  @override
  String get mannequinDressing => 'Dressing the mannequin...';

  @override
  String get mannequinWaitSub => 'This may take a few seconds';

  @override
  String get mannequinFailed => 'Could not generate';

  @override
  String get mannequinSaveHint =>
      'If you approve, this image is saved as your outfit photo.';

  @override
  String get mannequinEphemeralHint =>
      'This preview is temporary and is not saved to your closet.';

  @override
  String get mannequinMissingBytes => 'Candidate photo data is missing';

  @override
  String get wearLogTitle => 'What Did I Wear Today?';

  @override
  String get wearLogSavedTab => 'Saved Outfits';

  @override
  String get wearLogQuickTab => 'Quick Pick';

  @override
  String get wearLogNoSaved => 'No saved outfits yet';

  @override
  String get wearLogPickPrompt => 'Select pieces';

  @override
  String wearLogSavePieces(int count) {
    return 'Log $count pieces for today';
  }

  @override
  String get wearLogDailySaved => 'Daily outfit logged ✓';

  @override
  String wearLogOutfitName(int day, int month) {
    return '$day/$month Outfit';
  }

  @override
  String swapTitle(String name) {
    return 'Alternatives for $name';
  }

  @override
  String swapSub(String category) {
    return 'Best matches in $category';
  }

  @override
  String get swapEmpty => 'No other matching pieces in this category';

  @override
  String dnaAllColors(int count) {
    return 'ALL COLORS  ·  $count COLORS';
  }

  @override
  String get dnaClear => 'CLEAR';

  @override
  String get dnaHint => 'TAP / DRAG';

  @override
  String get settingsAnalyticsTitle => 'Usage Analytics & Diagnostics';

  @override
  String get settingsAnalyticsSub =>
      'Anonymous feature usage and crash reports to improve Ruella (no ad tracking)';
}
