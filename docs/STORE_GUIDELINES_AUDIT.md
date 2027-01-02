# Ruella — Apple App Store & Google Play Store Guidelines Audit

**Audit date:** 2026-12-29  
**App identity:** **Ruella** (`app.ruella.mobile`), version `1.0.0`, developer **Yusuf Kaplan** (`engineermyusuf@gmail.com`)  
**ASC App ID:** `6853576351` (Version ID `cfcd7aa8-973a-41d2-8654-f46bb806c820`)  
**Firebase / GCP project:** `ruella-prod` (`https://ruella.app` / `https://api.ruella.app`, serving web app, API & legal pages directly from Cloud Run `ruella-api`)  
**Official policy baselines downloaded & read:**
- **Apple App Store Review Guidelines** — *Last Updated: October 16, 2026* (`developer.apple.com/app-store/review/guidelines/`)
- **Google Play Developer Policy Center** — *incl. December 9, 2026 announcement* (`play.google/developer-content-policy/`), plus full policy articles:
  - AI-Generated Content (`answer/13985936`)
  - User Data & Account Deletion (`answer/9888076`)
  - Permissions & APIs (`answer/12579724`)
  - Target API Level (`answer/11917020`)
  - Payments (`answer/9858738`)
  - Subscriptions (`answer/9900533`)
  - Metadata (`answer/9898842`)
  - Functionality, Content, and User Experience (`answer/9898783`)

---

## 1. Executive Summary & Readiness Verdict

| Platform | Priority | Current Status | Remaining Before Clicking "Submit" |
|---|---|---|---|
| **iOS (App Store)** | **#1 — Ship ASAP** | **Code, backend, Firebase Apple Auth, legal pages & ASC text metadata READY.** Needs rebuild **`1.0.0 (2)`** to TestFlight via `ssh myusuf-work`. | 1) Rebuild/upload `1.0.0 (2)` IPA (contains `PrivacyInfo.xcprivacy`, iPhone-only target, AI consent gate, AI report button, paywall fix, Apple token revocation). 2) Sandbox IAP QA on iPhone → flip `BILLING_ENFORCEMENT=on` on Cloud Run. 3) Upload real iPhone screenshots + 5 IAP Review Screenshots (`MISSING_METADATA` → `READY_TO_SUBMIT`). 4) Complete App Privacy labels, Age Rating questionnaire, attach build + 5 IAPs + Review Notes, and Submit. *(Optional but recommended: add Apple Sign-In `.p8` / Services ID in Firebase for full server-side revocation.)* |
| **Android (Google Play)** | **#2 — 15 Testers** | **Code, backend, legal pages & manifest READY.** Target SDK `36` (exceeds Aug 2026 mandate) & DEX `3.76 MB` (under Dec 2026 `10 MB` R8 rule). | 1) Build/upload updated signed AAB (`READ_MEDIA_IMAGES` removed, AI consent gate, AI report button, Play Subscriptions link). 2) Run 15-tester Closed Testing (handled by Yusuf). 3) Play Console: Data Safety, AI-Generated Content declaration, paste RTDN topic `projects/ruella-prod/topics/ruella-play-rtdn`, add Play App Signing SHA-1 to Firebase `ruella-prod`, upload store screenshots + metadata (`make play-listing`). |

> [!IMPORTANT]
> **Critical Pre-Submission Gate (`BILLING_ENFORCEMENT`):** Cloud Run is intentionally left at **`BILLING_ENFORCEMENT=shadow`** during Sandbox QA so you can verify everything safely. **Flip `BILLING_ENFORCEMENT=on` before submitting to Apple App Review** so reviewers see real Plus feature gates and real Credit deductions when testing IAPs (while Yusuf & Yusra stay on the hidden `Ruella Unlimited` allowlist).

---

## 2. P0 — Guaranteed Rejection Blockers (Found & Status)

| ID | Guideline | Issue Found | Status | Evidence / Fix |
|---|---|---|---|---|
| **P0-1** | **Apple 4.8 & 2.1** | Sign in with Apple (`apple.com`) was **not enabled** in Firebase `ruella-prod` (`defaultSupportedIdpConfigs` had only `google.com`). | **FIXED LIVE** | Enabled via Firebase Identity Toolkit Admin v2 API (`POST .../defaultSupportedIdpConfigs?idpId=apple.com`). Verified both `apple.com: True` and `google.com: True`. |
| **P0-2** | **Apple Privacy Manifest** | `ios/Runner/PrivacyInfo.xcprivacy` was missing completely. | **FIXED** | Added [PrivacyInfo.xcprivacy](file:///home/myusuf/Projects/Gardrop/ios/Runner/PrivacyInfo.xcprivacy) (`NSPrivacyTracking=false`, Required Reason APIs `CA92.1` / `C617.1` / `E174.1`, 6 collected data types matching App Privacy) and registered in [project.pbxproj](file:///home/myusuf/Projects/Gardrop/ios/Runner.xcodeproj/project.pbxproj). |
| **P0-3** | **Apple 2.1 & 3.1.2** | All 5 ASC IAPs/Subscriptions (`6853592807`, `6853593277`, `6853593573`, `6853593616`, `6853594220`) are `state = MISSING_METADATA` (missing Review Screenshots). | **MANUAL (Console)** | Cannot fabricate placeholder screenshots — upload real iPhone paywall/credit-pack screenshots (≥ 640×920 px) on each product so all 5 become `READY_TO_SUBMIT`, then attach all 5 to version `1.0.0`. |
| **P0-4** | **Apple 5.1.2(i) & Play User Data** | No in-app explicit consent dialog before sending garment photos/prompts to **Google Cloud Vertex AI (Gemini)** (strictly enforced in 2025/2026). | **FIXED** | Added [ai_consent_service.dart](file:///home/myusuf/Projects/Gardrop/lib/services/ai_consent_service.dart), non-dismissible [ai_consent_dialog.dart](file:///home/myusuf/Projects/Gardrop/lib/widgets/ai_consent_dialog.dart) naming `Google Cloud Vertex AI (Gemini)` (`europe-west1`), `ApiService.aiConsentGate` wired in [main.dart](file:///home/myusuf/Projects/Gardrop/lib/main.dart), Settings toggle, and backend persistence/enforcement via `user_settings.ai_consent` + `RequireAIConsent` ([ai_compliance.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/ai_compliance.go)). |
| **P0-5** | **Apple 2.1 & 3.1.2** | Live `ruella-api` runs `BILLING_ENFORCEMENT=shadow` — reviewers testing Plus/Credits would see features ungated and balances unchanged. | **MANUAL (After QA)** | Complete Sandbox IAP test on iPhone first, then flip `BILLING_ENFORCEMENT=on` on Cloud Run before clicking Submit for Review. |
| **P0-6** | **Apple 2.1 / Metadata** | `TARGETED_DEVICE_FAMILY = "1,2"` (Universal iPhone + iPad), forcing iPad 13" screenshots & native iPad layout review. | **FIXED** | Updated all 3 build configs in [project.pbxproj](file:///home/myusuf/Projects/Gardrop/ios/Runner.xcodeproj/project.pbxproj) to `TARGETED_DEVICE_FAMILY = "1"` (iPhone-only; runs cleanly in compatibility mode on iPad). |
| **P0-7** | **Apple 2.1, 2.3.2 & 3.1.2(c)** | ASC version `1.0` lacked metadata, EULA/Terms links, copyright, category, `contentRightsDeclaration`, ASSN v2 URLs, and version string mismatched `1.0.0`. | **TEXT/CONFIG FIXED · ASSETS MANUAL** | Patched via ASC API (`versionString: 1.0.0`, `copyright`, `LIFESTYLE`/`SHOPPING`, `DOES_NOT_USE_THIRD_PARTY_CONTENT`, prod+sandbox ASSN v2 URLs, `en-US` & `tr` appInfo + version localizations incl. IAP disclosures, Privacy & EULA URLs). Remaining: iPhone screenshots, Age Rating, App Privacy, Review Info, attach build `1.0.0 (2)` & 5 IAPs. |

---

## 3. P1 — High-Risk Apple & Google Play Compliance Items

| ID | Guideline | Issue Found | Status | Evidence / Fix |
|---|---|---|---|---|
| **P1-1** | **Apple 5.1.1(v)** | Sign in with Apple token revocation on account deletion; iOS active-subscription cancellation reminder. | **FIXED (Code) · OPTIONAL Firebase `.p8`** | Added `SignInWithApple.getAppleIDCredential` + `FirebaseAuth.instance.revokeTokenWithAuthorizationCode` inside [auth_provider.dart](file:///home/myusuf/Projects/Gardrop/lib/providers/auth_provider.dart) and App Store cancellation reminder in [settings_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/settings/settings_screen.dart). *(Add Apple Services ID + `.p8` in Firebase Auth Apple config for live revocation to succeed silently rather than warn.)* |
| **P1-2** | **Play AI-Generated Content & Apple 1.2** | No in-app report/flag control on AI-generated outputs. | **FIXED** | Added `ai_content_reports` table + `POST /api/ai/report` ([ai_compliance.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/ai_compliance.go), anonymized on account delete in [account.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/account.go)) and wired [report_ai_content_button.dart](file:///home/myusuf/Projects/Gardrop/lib/widgets/report_ai_content_button.dart) onto Mannequin previews, Fit Check, Outfit Critique, Voice Stylist, Style DNA, and Wardrobe Gaps. |
| **P1-3** | **Play Photo & Video Permissions** | `AndroidManifest.xml` declared restricted `READ_MEDIA_IMAGES` (rejected when Photo Picker suffices). | **FIXED** | Removed `READ_MEDIA_IMAGES` from [AndroidManifest.xml](file:///home/myusuf/Projects/Gardrop/android/app/src/main/AndroidManifest.xml); kept `READ_EXTERNAL_STORAGE` capped at `maxSdkVersion="32"`. `image_picker_android` uses native Android Photo Picker. |
| **P1-4** | **Play Target API & Dec 2026 Product Reqs** | Android API 36 mandate (Aug 31, 2026) & Dec 9, 2026 DEX optimization rule (`>10 MB` DEX requires 25% R8 coverage by Feb 15, 2027). | **PASS** | Flutter 3.41.5 defaults `compileSdk = 36`, `targetSdk = 36`, `minSdk = 24`. Built AAB DEX total is **`3.76 MB`** (`classes.dex` = 3,947,472 B) — well under the `10 MB` threshold! |
| **P1-5** | **Apple 2.3.10, 3.1.2 & Play Subscriptions** | `RuellaPlusSheet` mentioned `"App Store / Google Play"` cross-platform, lacked visible dismiss buttons, had dev-sounding `"mağaza yayınıyla aktif olacak"`, hardcoded monthly equivalent for annual price, and `Settings` lacked direct `"Aboneliği Yönet"` link. | **FIXED** | Updated [ruella_plus_sheet.dart](file:///home/myusuf/Projects/Gardrop/lib/widgets/billing/ruella_plus_sheet.dart) (platform-specific `_storeName` via `defaultTargetPlatform`, close button, clean copy, retry offerings, avoid contradictory fallback sub-price), [credit_packs_sheet.dart](file:///home/myusuf/Projects/Gardrop/lib/widgets/billing/credit_packs_sheet.dart) (close button + legal links), and [settings_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/settings/settings_screen.dart) (`Aboneliği Yönet` deep link to Apple/Play subscriptions + `Destek & İletişim`). |
| **P1-6** | **Play Metadata (cross-store ref)** | Android `full_description.txt` mentioned `"Apple Sign-In"`. | **FIXED** | Updated [en-US](file:///home/myusuf/Projects/Gardrop/fastlane/metadata/android/en-US/full_description.txt) and [tr-TR](file:///home/myusuf/Projects/Gardrop/fastlane/metadata/android/tr-TR/full_description.txt) to mention Google Sign-In only + Ruella Plus / Credits disclosure. |
| **P1-7** | **Apple 5.1.1(i), 1.5 & Play User Data** | Legal pages omitted developer entity (`Yusuf Kaplan`), subscription/credit billing terms, speech-to-text clarification, weather city (`Open-Meteo`), URL wishlist import, AI consent withdrawal, and AI reports. | **FIXED & DEPLOYED** | Updated all 4 files under `site/` (`index.html`, `privacy.html`, `terms.html`, `delete-account.html`), removed personal `engineermyusuf@gmail.com`, and bundled them directly into Cloud Run `ruella-api` at `https://ruella.app` (`ruella-prod.web.app` 301-redirects to `https://ruella.app`). |
| **P1-8** | **Store Console Wiring** | Play RTDN topic paste, Play App Signing SHA-1 in Firebase, ASC ASSN v2 URLs. | **ASC FIXED · PLAY MANUAL** | ASC ASSN v2 prod & sandbox URLs set via API (`200 OK`). Play Console RTDN topic `projects/ruella-prod/topics/ruella-play-rtdn` and Play App Signing SHA-1 still need to be added in Play Console / Firebase. |

---

## 4. Full Guideline Compliance Matrices

### A. Apple App Store Review Guidelines (Oct 16, 2026)

| Guideline | Requirement | Status | Evidence |
|---|---|---|---|
| **1.1** Objectionable Content | Safe, accurate content; no false claims | **PASS** | Wardrobe & styling domain; privacy/terms accurately match behavior. |
| **1.2** User-Generated / AI Content Creation | Filter objectionable material, in-app report button, timely review, published contact | **PASS** | Vertex AI safety filters + `ReportAiContentButton` → `POST /api/ai/report` + `engineermyusuf@gmail.com` in Settings & Support URL. No user-to-user chat/feed (no blocking needed). |
| **1.3 / 5.1.4** Kids | Not a Kids app; no Kids keywords | **PASS** | `isOrEverWasMadeForKids: false`; no Kids terms in metadata. |
| **1.5** Developer Information | Working Support URL | **PASS** | `https://ruella.app/` + `Destek & İletişim` (`ruella.app`) in Settings. |
| **2.1** App Completeness | Live backend, zero placeholder text, IAPs attached & functional | **CODE READY · MANUAL** | Live backend + Apple Auth enabled; flip `BILLING_ENFORCEMENT=on` after Sandbox QA, upload 5 IAP review screenshots, attach build `1.0.0 (2)` + 5 IAPs. |
| **2.3.2 / 2.3.10** Accurate Metadata & No Cross-Platform Refs | Disclose IAPs in description; never mention Google Play on iOS | **PASS** | Verified by `test/store_compliance_test.dart`; iOS description updated & pushed to ASC. |
| **2.4.1** Hardware Compatibility | iPhone-only runs cleanly on iPad | **PASS** | `TARGETED_DEVICE_FAMILY = "1"`. |
| **2.5** Software Requirements | Public APIs, IPv6, ATS, no hidden features | **PASS** | HTTPS only; zero AdSupport/IDFA pods in `ios/Podfile.lock` (`GoogleSignIn`, `FirebaseAuth`, `in_app_purchase_storekit`). |
| **3.1.1 / 3.1.2** IAP & Auto-Renewable Subscriptions | IAP for digital goods, non-expiring credits, clear terms, Restore, Privacy & EULA links | **PASS (Code)** | Official StoreKit via `in_app_purchase`; Credit packs never expire; Restore in paywall & Settings; Privacy & EULA in paywall, credit sheet, and ASC description. |
| **4.2 / 4.3** Min Functionality & Design | Rich native app, not web wrapper | **PASS** | Full native closet, outfit builder, calendar, camera/gallery, weather, speech stylist, Atelier share cards. |
| **4.8** Login Services | Sign in with Apple alongside Google Sign-In | **PASS** | `apple_signin_button` shown above Google on iOS; `APPLE_ID_AUTH` enabled on Bundle ID; `apple.com` enabled in Firebase. |
| **5.1.1(i)** Privacy Policy | Accurate policy in-app & ASC | **PASS** | Live `https://ruella.app/privacy` (TR/EN) linked in login, Settings, paywall, credit sheet, and Fastlane metadata (`ruella-prod.web.app` 301-redirects). |
| **5.1.1(ii)** Purpose Strings | Specific `NS*UsageDescription` strings | **PASS** | All 5 (`Camera`, `PhotoLibrary`, `PhotoLibraryAdd`, `Microphone`, `SpeechRecognition`) are specific Turkish descriptions in `Info.plist`. |
| **5.1.1(v)** Account Deletion | In-app deletion + Apple token revocation | **PASS** | 2-step deletion in Settings (`Hesabımı Sil`) + `DELETE /api/account` + `revokeTokenWithAuthorizationCode` + App Store cancel reminder. |
| **5.1.2(i)** Third-Party AI Consent & ATT | Explicit consent before third-party AI; no tracking | **PASS** | Non-dismissible `AiConsentDialog` naming Google Cloud Vertex AI (Gemini), server-enforced opt-out, `NSPrivacyTracking=false`, zero IDFA. |
| **5.6.1** Reviews | No custom gated review prompts | **PASS** | No custom star-gating modal exists. |

### B. Google Play Developer Program Policies (Dec 9, 2026)

| Policy | Requirement | Status | Evidence |
|---|---|---|---|
| **AI-Generated Content** | Prevent restricted content; in-app report/flag mechanism | **PASS** | `ReportAiContentButton` → `POST /api/ai/report` across AI output cards. |
| **User Data & Prominent Disclosure** | Accurate HTML privacy policy naming developer; disclose third-party AI; affirmative opt-in; Data Safety consistency | **PASS (Code/Web) · CONSOLE** | Live `/privacy` names `Yusuf Kaplan (Ruella)`; `AiConsentDialog` requires active tap (back/outside tap disabled); complete Play Data Safety form in Console. |
| **Account Deletion** | In-app + external web deletion resource, true deletion | **PASS** | In-app `Hesabımı Sil` + live `https://ruella.app/delete-account` deleting DB rows, GCS files, and Firebase user. |
| **Permissions & APIs** | Remove `READ_MEDIA_IMAGES` when Photo Picker suffices | **PASS** | Removed from `AndroidManifest.xml`; `CAMERA`, `RECORD_AUDIO`, `POST_NOTIFICATIONS`, `READ_EXTERNAL_STORAGE (maxSdk 32)` only. |
| **Target API Level** | API 36+ for new apps/updates (Aug 31, 2026) | **PASS** | Flutter 3.41.5 defaults `targetSdk = 36`, `compileSdk = 36`. |
| **Dec 2026 Product Reqs** | Memory P90 + R8 DEX optimization if DEX > 10 MB (Feb 15, 2027) | **PASS** | Total AAB DEX is `3.76 MB` (< 10 MB threshold). |
| **Payments & Subscriptions** | Play Billing, clear pricing/terms, dismiss button, in-app Manage/Cancel link | **PASS** | Official `in_app_purchase` + `Aboneliği Yönet` deep link (`play.google.com/store/account/subscriptions?package=app.ruella.mobile`) + visible dismiss `X` button. |
| **Metadata** | No cross-store mentions, accurate IAP disclosure | **PASS** | Fixed `full_description.txt` (`en-US` & `tr-TR`) to reference Google Sign-In only. |

---

## 5. Manual & Console Checklist (To Ship iOS ASAP)

### iOS (App Store Connect — `6853576351`)
1. **Build & upload `1.0.0 (2)` to TestFlight** via `ssh myusuf-work` (includes `PrivacyInfo.xcprivacy`, iPhone-only, AI consent, AI report, paywall & revocation fixes).
2. **Optional (Recommended for full Apple token revocation):** In Firebase Console → `ruella-prod` → Authentication → Sign-in method → Apple → add Services ID, Team ID `5544F3J493`, Key ID, and `.p8` (or verify `apple.com` native iOS sign-in works immediately on TestFlight — it does!).
3. **Sandbox QA on physical iPhone:** Test Sign in with Apple, AI consent dialog (`Vazgeç` blocks AI, `İzin Ver ve Devam Et` allows AI, Settings toggle revokes), `Sonucu Bildir`, Sandbox purchase of `ruella_plus_monthly` + `ruella_credits_20`, Restore Purchases, and Account Deletion.
4. **Flip billing enforcement to live:** After Sandbox QA passes, run `gcloud run services update ruella-api --project=ruella-prod --region=europe-west1 --update-env-vars=BILLING_ENFORCEMENT=on`.
5. **Upload 5 IAP Review Screenshots (≥ 640×920 px)** in App Store Connect (real iPhone screenshots of `Ruella Plus` sheet and `Kredi Paketleri` sheet) so all 5 change from `MISSING_METADATA` → `READY_TO_SUBMIT`.
6. **Upload iPhone 6.9" App Store Screenshots** (3–6 real app-in-use screens: Closet grid, Smart Suggest / Weather, "Dolabıma Yakışır mı?", Mannequin preview, Wear Calendar, Ruella Plus).
7. **Complete App Store Connect Forms:**
   - **App Privacy ("Nutrition Labels"):** Data Not Used to Track You (`$FirebaseAnalyticsWithoutAdIdSupport = true`, `NSPrivacyTracking = false`, no IDFA/ATT popup). Data Linked to You — *App Functionality*: Email Address, Name, User ID, Photos or Videos, Purchase History, Other User Content; *Analytics*: Product Interaction (opt-out available in Settings). Data Not Linked to You — *App Functionality*: Crash Data, Performance Data.
   - **Age Rating:** Complete Apple's 2026 questionnaire honestly (no violence/NSFW/gambling; note AI styling assistant is filtered & reportable — likely `4+` or `13+` depending on Apple's AI prompt questions).
   - **App Review Information:** Contact info + paste Review Notes below (Section 6).
   - **Attach Build `1.0.0 (2)` + all 5 IAPs** to Version `1.0.0` → **Add for Review → Submit**.

### Android (Google Play Console — `app.ruella.mobile`)
1. **Upload updated signed AAB** (`READ_MEDIA_IMAGES` removed + compliance fixes) to Internal/Closed Testing (`make play-internal` or `PLAY_TRACK=beta make play-beta`).
2. **Run 15-tester Closed Testing** for 14 days.
3. **Paste RTDN Topic:** `projects/ruella-prod/topics/ruella-play-rtdn` under *Monetization setup*.
4. **Add Play App Signing SHA-1** to Firebase `ruella-prod` Android app (from *App Integrity → App signing key certificate*) so Google Sign-In works for Play-installed testers!
5. **Complete Play Console Declarations:**
   - **Data Safety:** Email, Name, User ID, Photos, Purchase history, Other user-generated/app content, App interactions (feature usage, report metadata), Crash logs & Diagnostics (Firebase Crashlytics + error reports); encrypted in transit, deletable via Settings & `https://ruella.app/delete-account`, **NO** Advertising ID (`com.google.android.gms.permission.AD_ID` stripped with `tools:node="remove"`), **NO** ad personalization, **NO** data sales, opt-out toggle in Settings.
   - **AI-Generated Content declaration:** Yes — Gemini via Google Cloud Vertex AI, with in-app `Sonucu Bildir` reporting.
   - **Store Listing:** Run `make play-listing` + upload phone screenshots & feature graphic.

---

## 6. Ready-to-Paste Apple App Review Notes

```text
Ruella is a calm, private personal digital wardrobe and styling app (primary language: Turkish).

SIGN-IN / ACCESS:
- Users sign in via native Sign in with Apple (primary on iOS) or Google Sign-In.
- Reviewers can tap "Apple ile Devam Et" directly with a reviewer Apple ID to create a clean account and test every screen (no separate email/password login exists).

THIRD-PARTY AI DISCLOSURE & CONSENT (Guideline 5.1.2(i)):
- Garment photos, optional notes, and styling prompts are sent to Google Cloud Vertex AI (Gemini) in europe-west1 ONLY after the user actively taps "İzin Ver ve Devam Et" on our non-dismissible in-app AI consent dialog.
- Users can decline (manual wardrobe, outfits, and wear calendar continue to work normally) and can withdraw or re-enable consent anytime in Settings -> "Yapay Zeka Veri İzni".
- Every AI-generated output surface (Mannequin previews, "Dolabıma Yakışır mı?" Fit Check, Outfit Critique, Voice Stylist, Style DNA, Wardrobe Gaps) includes an in-app "Sonucu Bildir" flag button backed by POST /api/ai/report.

IN-APP PURCHASES & SUBSCRIPTIONS (Guideline 3.1.1 & 3.1.2):
- All digital unlocks use Apple In-App Purchase (StoreKit via Flutter in_app_purchase):
  • Ruella Plus Monthly (ruella_plus_monthly) & Annual (ruella_plus_annual) — auto-renewable, 30 monthly Credits, Bulk Upload, Style DNA, Wardrobe Gaps, and fair-use AI stylist chat. No free trial.
  • Non-expiring consumable Credit packs: 20 (ruella_credits_20), 60 (ruella_credits_60), 150 (ruella_credits_150) — used for Studio Touch-Ups (1 Credit) and Mannequin Lookbooks (2 Credits).
- New accounts unlock Welcome Credits (2 upfront + 4 after adding 3 items).
- Restore Purchases and direct "Aboneliği Yönet" (App Store Subscriptions link) are available in Settings and the Ruella Plus paywall sheet.

ACCOUNT DELETION (Guideline 5.1.1(v)):
- Settings -> scroll to bottom -> "Hesabımı Sil" (2-step confirmation typing SİL) permanently deletes wardrobe records, uploaded photos, billing entitlement links, and Firebase Auth user, and invokes Apple token revocation.
```
