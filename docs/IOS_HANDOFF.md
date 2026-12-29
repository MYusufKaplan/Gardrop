# Ruella — iOS Agent Handoff Guide (`feat/mobile-ios`)

Welcome! Android + backend + Firebase Auth + isolated GCP production infrastructure are complete, verified on real devices, and merged into `main` (`e28a998`). Your job on macOS/Xcode is to bring **Ruella iOS** to the same commercial polish and get it ready for **TestFlight / App Store** submission on branch **`feat/mobile-ios`**.

Read these two reference docs first:
- [BRAND.md](file:///home/myusuf/Projects/Gardrop/docs/BRAND.md) — **"Quiet Luxury on the eyes, Warm Honest Best Friend in the voice"** (Atelier Archive design system: `#FAF8F4` warm parchment, `#F5EFE6` candlelight paper, `#141312` dark charcoal, `#1A1918` matte espresso folios, `#B5654D` terracotta accents, `Playfair Display` + `DM Mono` + `Plus Jakarta Sans`).
- [AUTH_INFRA_PLAN.md](file:///home/myusuf/Projects/Gardrop/docs/AUTH_INFRA_PLAN.md) — full architecture, GCP/Firebase IDs, store ownership decisions, Phase 5 (`ruella.app` next month), and Phase 6 submission plan.

---

## 1. Non-Negotiable Constraints

1. **Apple Store Ownership:** Publish strictly under **Yusuf's own Apple Developer Organization** — **NEVER** under Meditox LLC (that entity is strictly for the Dyt Tabak nutrition app).
2. **Do Not Touch:** `web/`, `Dockerfile.cloudrun`, `.env`, `.kiro/`, or anything in GCP project `tabak-d8490` / `gs://gardrop-data-prod`.
3. **Keep `lib/` 100% Web-Safe:** Never add unconditional `dart:io` imports anywhere under `lib/`. Use `kIsWeb` and `defaultTargetPlatform` from `package:flutter/foundation.dart`, because `Dockerfile.cloudrun` compiles `flutter build web --release`.
4. **Secrets Hygiene:** Never commit `.p8` keys, provisioning profiles, certificates, `.jks`, `key.properties`, or `.env`. Public Firebase client configs (`GoogleService-Info.plist`, `google-services.json`, `lib/firebase_options.dart`) are intentionally committed.
5. **Domain Deferral:** `ruella.app` will be purchased **next month** (Phase 5). Do **NOT** flip `ApiService.defaultMobileBaseUrl` or `LegalUrls` to `ruella.app` yet.

---

## 2. Already Done & Live (Do Not Re-Do)

### Cloud, Firebase & Live Endpoints
- **Isolated GCP / Firebase Project:** `ruella-prod` (`48930937076`, region `europe-west1`)
- **iOS Firebase App ID:** `1:48930937076:ios:1f96943a4ce1c4812766a1`
- **Android Firebase App ID:** `1:48930937076:android:e2b9bdc2182a0aaf2766a1`
- **Live Backend (`ruella-api`, revision `ruella-api-00003-f9r`):**
  - `https://ruella-api-lcja37oraa-ew.a.run.app` (already configured as `ApiService.defaultMobileBaseUrl` in [api_service.dart](file:///home/myusuf/Projects/Gardrop/lib/services/api_service.dart))
  - Auth mode: `firebase` (`AUTH_MODE=firebase`, `FIREBASE_PROJECT_ID=ruella-prod`)
  - Mandatory deletion endpoint live: `DELETE /api/account` (`X-Confirm-Delete: DELETE`)
  - Legacy accounts already migrated & verified (`LEGACY_OWNER_MAP` removed):
    - `yusrakaplannn@gmail.com` → UID `TDlVEhOrIMMxrsXvU7Nh0IIxC1b2` (159 items, 38 outfits, mannequins, tags)
    - `engineermyusuf@gmail.com` → UID `IiwHRHmA4hZzKnlxrbSCzBOXimF2` (admin + mobile wardrobe)
- **Live Legal Pages (Firebase Hosting, HTTP 200):**
  - `https://ruella-prod.web.app`
  - `https://ruella-prod.web.app/privacy`
  - `https://ruella-prod.web.app/terms`
  - `https://ruella-prod.web.app/delete-account`
  - Centralized in [legal_urls.dart](file:///home/myusuf/Projects/Gardrop/lib/services/legal_urls.dart).

### iOS Repo Plumbing Already Prepared (Unverified on macOS/Xcode!)
Because Android was built on Linux, these iOS changes were prepared carefully and still need their first real Mac/Xcode compile + `pod install`:
- [project.pbxproj](file:///home/myusuf/Projects/Gardrop/ios/Runner.xcodeproj/project.pbxproj):
  - `PRODUCT_BUNDLE_IDENTIFIER = app.ruella.mobile` (Debug / Release / Profile)
  - `PRODUCT_BUNDLE_IDENTIFIER = app.ruella.mobile.RunnerTests`
  - `IPHONEOS_DEPLOYMENT_TARGET = 15.0`
  - `CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements`
  - `GoogleService-Info.plist` registered in `PBXFileReference`, `PBXGroup` (`Runner`), `PBXBuildFile`, and `PBXResourcesBuildPhase`
- [Podfile](file:///home/myusuf/Projects/Gardrop/ios/Podfile): `platform :ios, '15.0'`
- [Runner.entitlements](file:///home/myusuf/Projects/Gardrop/ios/Runner/Runner.entitlements): `com.apple.developer.applesignin` (`Default`)
- [GoogleService-Info.plist](file:///home/myusuf/Projects/Gardrop/ios/Runner/GoogleService-Info.plist): downloaded from `ruella-prod` (`REVERSED_CLIENT_ID = com.googleusercontent.apps.48930937076-u40gpjrusr3o2u08l2dkkphsknmpqtve`)
- [Info.plist](file:///home/myusuf/Projects/Gardrop/ios/Runner/Info.plist):
  - `CFBundleDisplayName = Ruella`, `CFBundleName = ruella`
  - `CFBundleURLTypes` with `com.googleusercontent.apps.48930937076-u40gpjrusr3o2u08l2dkkphsknmpqtve`
  - Turkish usage descriptions: `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription`
- [firebase_options.dart](file:///home/myusuf/Projects/Gardrop/lib/firebase_options.dart): `DefaultFirebaseOptions.ios` wired with exact `ruella-prod` identifiers
- [auth_provider.dart](file:///home/myusuf/Projects/Gardrop/lib/providers/auth_provider.dart): `signInWithGoogle()`, `signInWithApple()` (cryptographic random nonce + SHA-256 + first-login-only full name persisted via `updateDisplayName`), `deleteAccount()`, `logout()`
- [login_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/auth/login_screen.dart): Apple HIG **"Apple ile Devam Et"** button (shown on iOS/macOS) + **"Google ile Devam Et"** button + Privacy/Terms footer links
- [settings_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/settings/settings_screen.dart): Account card + **Yönetim Paneli (AI Maliyet)** admin shortcut (for `isAdmin`) + 2-step **`Hesabımı Sil`** confirmation (`SİL` / `SIL`)

> **Pinned Packages Note:** `google_sign_in` is intentionally on `^6.2.2` (`6.3.0`, strictly `<7.0.0`), `firebase_core: ^3.12.1`, `firebase_auth: ^5.5.1`, `sign_in_with_apple: ^6.1.4`, `crypto: ^3.0.6`. Do not major-bump blindly without checking all call sites.

---

## 3. Prioritized iOS Backlog

### P0 — Mac Build, CocoaPods & Xcode Signing
- [ ] Run `flutter pub get && cd ios && pod install` (resolve any `FirebaseAuth` / `GoogleSignIn` / `sign_in_with_apple` pod issues and commit updated `ios/Podfile.lock` if changed).
- [ ] Open `ios/Runner.xcworkspace` in Xcode:
  - Select **Yusuf's own Apple Developer Organization** as Signing Team.
  - Confirm `Runner` target includes `GoogleService-Info.plist` under **Build Phases → Copy Bundle Resources**.
  - Confirm **Signing & Capabilities** shows **Sign in with Apple** active.
  - Verify `project.pbxproj` opens cleanly in Xcode with zero corrupted reference warnings.
- [ ] Run on both iOS Simulator and a physical iPhone; fix any Xcode 16 / Swift / CocoaPods build warnings or errors.

### P0 — iOS App Icon & Launch Screen *(Currently Default Flutter Blue Icons!)*
- [ ] Every PNG inside `ios/Runner/Assets.xcassets/AppIcon.appiconset/` is still the default Flutter placeholder. Regenerate **all** required sizes from [ruella_monogram.png](file:///home/myusuf/Projects/Gardrop/assets/branding/ruella_monogram.png) (matte espresso `#1A1918` background + ivory `"R"` hanger monogram).
  - **CRITICAL:** App Store Connect rejects app icons containing an alpha channel/transparency — flatten all icon PNGs to RGB (no alpha!).
- [ ] Update `ios/Runner/Base.lproj/LaunchScreen.storyboard` (and `LaunchImage.imageset`) to match Ruella's Matte Espresso (`#1A1918`) or Warm Parchment (`#FAF8F4`) cold start with the centered monogram instead of a plain white Flutter screen.

### P0 — Sign in with Apple & Auth End-to-End Verification (Real iPhone!)
- [ ] Confirm with Yusuf that under his own Apple Organization:
  - App ID `app.ruella.mobile` has **Sign in with Apple** enabled.
  - Services ID `app.ruella.mobile.auth` is configured with domain `ruella-prod.firebaseapp.com` and Return URL `https://ruella-prod.firebaseapp.com/__/auth/handler`.
  - Apple `.p8` key, Key ID, Team ID, and Services ID are entered in **Firebase Console (`ruella-prod` → Authentication → Sign-in method → Apple)**.
- [ ] Verify on a **physical iPhone** (Simulator Sign in with Apple is unreliable):
  1. **Google Sign-In:**
     - `engineermyusuf@gmail.com` signs in → loads normal wardrobe + shows **Yönetim Paneli (AI Maliyet)** in `Ayarlar → Hesap`.
     - `yusrakaplannn@gmail.com` signs in → loads all **159 garments, 38 outfits, mannequins, and tags** cleanly.
  2. **Sign in with Apple:**
     - Test both *Share My Email* and **Hide My Email** (`@privaterelay.appleid.com`).
     - Confirm first-login display name persists cleanly on `GET /api/me` and in `SettingsScreen`.
  3. **Account Deletion (`Hesabımı Sil`):**
     - Using a **throwaway** test Apple/Google account, upload 1 garment, run `Ayarlar → Hesabımı Sil` (2-step dialog), and confirm clean wipe + redirect to `/login` + zero impact on Yusra's wardrobe.

### P1 — Native iOS Parity for Android Channels
1. **Morning Reminder** — `MethodChannel('app.ruella.mobile/reminders')` in [reminder_service.dart](file:///home/myusuf/Projects/Gardrop/lib/services/reminder_service.dart)
   - Implement in [AppDelegate.swift](file:///home/myusuf/Projects/Gardrop/ios/Runner/AppDelegate.swift) using `UNUserNotificationCenter`:
     - `scheduleMorning` (arguments: `{"hour": Int, "minute": Int}`): request `[.alert, .sound, .badge]` authorization, remove existing `ruella_morning_looks` request, schedule repeating daily `UNCalendarNotificationTrigger`.
     - `cancelMorning`: remove pending notification request `ruella_morning_looks`.
     - Match Android copy verbatim from [MorningReminderReceiver.kt](file:///home/myusuf/Projects/Gardrop/android/app/src/main/kotlin/app/ruella/mobile/MorningReminderReceiver.kt):
       - Title: `"Günaydın — Ruella"`
       - Body: `"Bugünün havasına göre 3 hazır kombinin atölyede bekliyor"`
   - Set `UNUserNotificationCenter.current().delegate` if foreground presentation is desired.
2. **iOS Share Extension** — `MethodChannel('app.ruella.mobile/share_intent')` in [share_intent_service.dart](file:///home/myusuf/Projects/Gardrop/lib/services/share_intent_service.dart)
   - *(Optional for first TestFlight build, great polish for public launch.)*
   - Add an App Group (`group.app.ruella.mobile`) + iOS Share Extension target (`Dolabıma Yakışır mı?`) accepting images, writing the shared image to the App Group container, and bridging to Flutter via `consumeInitialSharedImage` and `onSharedImage`.

### P1 — iOS UI/UX, Safe-Area & Plugin Audit
- [ ] Audit notch / Dynamic Island & Home Indicator safe areas across:
  - Floating frosted dock (`HomeShell` in `lib/screens/home_screen.dart`)
  - `LoginScreen` (Espresso cover + bottom legal footer)
  - `OutfitReelScreen`
  - `ClothingDetailScreen` Hanger Rail & Hangtag passport
  - `HangerPeekSheet` (long-press blurred sheet)
  - `AtelierShareSheet` (9:16 share cards)
  - `TripCapsuleScreen`
- [ ] Audit **`share_plus`** call sites: pass `sharePositionOrigin` so `UIActivityViewController` never crashes on iPad (**App Store reviewers test iPhone apps on iPad!**).
- [ ] Test **`image_picker`** (camera + gallery, including **HEIC** photos from real iPhone camera — confirm Go backend/server accepts or Flutter converts cleanly), **`speech_to_text`** (Turkish `tr_TR` + mic/speech permission prompts), **`url_launcher`** (legal links), and `CachedNetworkImage` / `ServerImage` across Daylight, Candlelight, and Dark modes.
- [ ] Double-check `AppDelegate.swift` uses `FlutterImplicitEngineDelegate` (already present) — register `MethodChannel` inside `didInitializeImplicitFlutterEngine` so the binary messenger is guaranteed ready!

### P2 — TestFlight Archive & App Store Connect Prep
- [ ] Bump build number in [pubspec.yaml](file:///home/myusuf/Projects/Gardrop/pubspec.yaml) (`1.0.0+2`, etc.) as needed.
- [ ] Archive in Xcode (`Product → Archive`) and upload to **TestFlight** under Yusuf's Apple Organization.
- [ ] Prepare App Store Connect metadata:
  - Privacy Policy: `https://ruella-prod.web.app/privacy` *(swap to `https://ruella.app/privacy` in Phase 5)*
  - Support URL: `https://ruella-prod.web.app` *(swap in Phase 5)*
  - App Review notes explaining Sign in with Apple / Google Sign-In flow (include test guidance if needed).
  - Real iPhone screenshots matching Ruella's Atelier Archive aesthetic.

---

## 4. Verification Commands

```bash
flutter analyze
flutter test
flutter build ios --no-codesign
cd server && go test -count=1 ./...
```

---

## 5. Key Files Quick Reference
- [lib/main.dart](file:///home/myusuf/Projects/Gardrop/lib/main.dart) — Firebase init, GoRouter routes, admin access with mobile wardrobe
- [lib/firebase_options.dart](file:///home/myusuf/Projects/Gardrop/lib/firebase_options.dart) — `ruella-prod` Android / iOS / Web options
- [lib/providers/auth_provider.dart](file:///home/myusuf/Projects/Gardrop/lib/providers/auth_provider.dart) — Google + Apple Sign-In, `deleteAccount()`, `logout()`
- [lib/services/api_service.dart](file:///home/myusuf/Projects/Gardrop/lib/services/api_service.dart) — `defaultMobileBaseUrl`, token refresh + 401 retry
- [lib/services/legal_urls.dart](file:///home/myusuf/Projects/Gardrop/lib/services/legal_urls.dart) — centralized Privacy / Terms / Deletion URLs
- [lib/services/reminder_service.dart](file:///home/myusuf/Projects/Gardrop/lib/services/reminder_service.dart) — `app.ruella.mobile/reminders` channel
- [lib/services/share_intent_service.dart](file:///home/myusuf/Projects/Gardrop/lib/services/share_intent_service.dart) — `app.ruella.mobile/share_intent` channel
- [ios/Runner/AppDelegate.swift](file:///home/myusuf/Projects/Gardrop/ios/Runner/AppDelegate.swift) — native channel registration entry point (`FlutterImplicitEngineDelegate`)
- [ios/Runner/Info.plist](file:///home/myusuf/Projects/Gardrop/ios/Runner/Info.plist) — display name, Google URL scheme, Turkish permissions
- [ios/Runner/Runner.entitlements](file:///home/myusuf/Projects/Gardrop/ios/Runner/Runner.entitlements) — Sign in with Apple entitlement
- [ios/Runner/GoogleService-Info.plist](file:///home/myusuf/Projects/Gardrop/ios/Runner/GoogleService-Info.plist) — `ruella-prod` iOS Firebase config
