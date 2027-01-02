# Ruella — Auth, Infra & Launch Master Plan

> **How to use this document across sessions:** Treat this file as the single source of truth for Ruella's authentication, cloud infrastructure, domain cutover, and store launch. Update checkboxes (`[ ]` → `[x]`) and the **Progress Tracker** table as each item finishes so any future session immediately knows what is done, what is blocked, and what comes next.

> [!NOTE]
> **Domain Deferral (`ruella.app` next month):** Because `ruella.app` will be purchased **next month**, **Phases 0–4 are designed to work 100% right now with zero domain cost**, using Cloud Run's free managed HTTPS URL (`https://ruella-api-<hash>-ew.a.run.app`) and Firebase's free default domains (`ruella-prod.firebaseapp.com` / `ruella-prod.web.app`). **Phase 5** performs a clean `ruella.app` + `api.ruella.app` cutover next month with zero rework.

---

## 1. Progress Tracker

| Phase | Timing | Owner | Status | Gate / Exit Criteria |
| --- | --- | --- | --- | --- |
| **Phase 0** — Developer Accounts & Store Identifiers | Now (no domain needed) | `[Manual]` + `[CLI/Agent]` | In Progress (Local SHA ready) | Apple App ID / Services ID / `.p8` key, Play app record, debug SHA-1/256 & upload keystore ready |
| **Phase 1** — Isolated `ruella-prod` GCP & Firebase | Now (`~$0` idle) | `[CLI/Agent]` + `[Manual]` | Done (Apple `.p8` optional until iOS Mac build) | `ruella-prod` live w/ billing alert, least-privilege SA, private GCS bucket, AR cleanup policy, Firebase Auth (Google enabled) |
| **Phase 2** — Backend Auth, `users`, Media & Deletion | Now | `[CLI/Agent]` | Done | Firebase JWT middleware (pure Go 1.22 stdlib, zero new `go.mod` deps), `users` table, `LEGACY_OWNER_MAP`, user-scoped media paths across all 5 sites, `DELETE /api/account`, `go test -count=1 ./...` & `CGO_ENABLED=0 go build` pass |
| **Phase 3** — Mobile Auth, iOS Rebrand & Deletion UI | Now | `[CLI/Agent]` | Done | Google + Apple Sign-In UI, iOS `app.ruella.mobile` / target `15.0` / entitlements / Turkish permissions, `Hesabımı Sil` UI, `flutter analyze`, `55/55` tests, debug APK, web release & `arm64-v8a` release APK pass |
| **Phase 4** — Deploy `ruella-api` & Migrate Yusra's Data | Now (`$0` domain cost) | `[CLI/Agent]` + `[Manual]` | Done | `ruella-api` deployed on `ruella.app` (serving Flutter Web App, API, and `/privacy`, `/terms`, `/delete-account`), Yusuf & Yusra migrated (`auth.legacy_migration_complete`), `LEGACY_OWNER_MAP` removed, legacy `gardrop` in `tabak-d8490` decommissioned |
| **Phase 5** — `ruella.app` Domain & DNS Cutover | Completed 2026-12-30 | `[Manual]` + `[CLI/Agent]` | Mostly Done (OAuth & Store Console links remaining) | `ruella.app` serves Flutter Web App + legal pages directly on Cloud Run `ruella-api`, `www.ruella.app` & `ruella-prod.web.app` 301 → `ruella.app` (`ruella-site` deleted), `api.ruella.app` alias active, webhooks & app URLs flipped, personal email removed |
| **Phase 6** — Store Launch & Stage-2 Postgres | Public Launch | `[Manual]` + `[CLI/Agent]` | Pending | Play Store AAB + App Store TestFlight/Review submitted; when `> ~50` active users or `max-instances > 1`, cut over to isolated Postgres |

---

## 2. Locked Architectural Decisions

| Area | Decision | Rationale |
| --- | --- | --- |
| **GCP & Firebase Project** | New dedicated project **`ruella-prod`** linked to existing active Billing Account `017630-50D565-787183` (`Tabak Billing`). | Zero user, secret, storage, or DB spillover from Dyt Tabak (`tabak-d8490` / `tabak-db`). Clean project-level billing filter and independent exit/ownership. |
| **iOS Store Ownership** | Yusuf's **own Apple Developer Organization** (NOT Meditox LLC). Bundle ID: **`app.ruella.mobile`** (migrated from `com.example.gardrop`). | Ruella has no medical-company requirement. Keeps legal ownership, billing, and App Store review cleanly separated from Meditox LLC / Dyt Tabak. |
| **Android Store Ownership** | Yusuf's own Google Play account (ideally Organization Play account matching the company). Application ID: **`app.ruella.mobile`** (already set in [build.gradle.kts](file:///home/myusuf/Projects/Gardrop/android/app/build.gradle.kts)). | Clean IAP/tax separation and avoids new personal-account 12-tester closed-test delays. |
| **Authentication** | Firebase Auth in `ruella-prod` with **Google Sign-In + Sign in with Apple ONLY** (no username/password in production). Primary key is immutable Firebase `uid`. | Apple Guideline 4.8 requires Sign in with Apple whenever third-party login like Google is offered. Keying by `uid` handles Apple *Hide My Email* and email changes cleanly. |
| **Admin Access** | Passwordless: set `ADMIN_USERS=<firebase_uid>` to the immutable UID of a dedicated 2FA-protected Google account (replacing `yusufadmin` password). Both mobile `/admin` and web `/admin` (via Firebase Web Google Sign-In → `POST /api/session` HttpOnly cookie) authenticate through Firebase. | Eliminates brute-forceable admin passwords and unifies mobile/web auth under one provider. Fails closed if `ADMIN_USERS` is unset in `firebase` mode. |
| **Database Strategy** | **Stage 1 (Closed Beta, ~1–50 users):** SQLite on GCS FUSE (`gs://ruella-media-prod`, Cloud Run `max-instances=1`).<br>**Stage 2 (Public Launch, `max-instances > 1`):** Cut over to isolated Postgres (`Neon`/`Supabase` `$0→$19/mo` or Cloud SQL `db-f1-micro` in `ruella-prod` `~$10/mo`). Never share `tabak-db`. | Keeps beta infra near `$0/mo` while providing a clear, clean graduation trigger and isolated production database when concurrency grows. |
| **Media Storage & Deletion** | Store new uploads under `users/<uid>/<uuid>.jpg` (with backward compatibility for legacy flat `<uuid>.jpg`). `DELETE /api/account` (`Hesabımı Sil`) wipes `users/<uid>/` + legacy files + DB rows + Firebase Auth user, while anonymizing `ai_usage_events.owner` to `deleted:<sha256_prefix_8>`. | Meets Apple Guideline 5.1.1(v) & Google Play Data Safety deletion mandates while preserving exact COGS accounting with zero PII. |

### Estimated Non-AI Monthly Cost Summary

| Stage | Breakdown | Est. Monthly Total |
| --- | --- | --- |
| **Now — Stage 1 Closed Beta (before `ruella.app`)** | Cloud Run (`min-instances=0`, `cpu-throttling`): `$0` · Firebase Auth (50k MAU free): `$0` · GCS `ruella-media-prod` (~150 MB): `~$0.01` · Artifact Registry (<500 MB w/ cleanup policy): `$0` · Secret Manager (0–1 secret): `$0.00–$0.06` | **`~$0.05/mo`** |
| **Next Month — After `ruella.app` Purchase** | Above + `.app` domain (`~$14–20/yr`) + Cloudflare Pages (`$0/mo`) + Cloudflare Email Routing `support@ruella.app` (`$0/mo`) | **`~$1.55/mo`** |
| **Public Launch — Stage 2 Postgres** | Above + Neon/Supabase EU (`$0–$19/mo`) or Cloud SQL `db-f1-micro` in `ruella-prod` (`~$10/mo`) | **`~$1.55–$20.55/mo`** |

---

## 3. Phase 0 — Developer Accounts & Store Identifiers *(Can Do NOW — No Domain Required)*

### Apple Developer Portal (Yusuf's own Apple Organization — NOT Meditox LLC)
- [ ] `[Manual]` Verify active enrollment under Yusuf's own Apple Developer Organization (do **not** create Ruella under Meditox LLC).
- [ ] `[Manual]` Register **App ID** `app.ruella.mobile` with the **Sign in with Apple** capability enabled.
- [ ] `[Manual]` Create **Services ID** `app.ruella.mobile.auth`, enable **Sign in with Apple**, and configure:
  - Primary App ID: `app.ruella.mobile`
  - Domains and Subdomains: `ruella-prod.firebaseapp.com` *(works immediately without `ruella.app`; add `ruella.app` later in Phase 5 if needed for web Sign in with Apple)*
  - Return URLs: `https://ruella-prod.firebaseapp.com/__/auth/handler`
- [ ] `[Manual]` Create a **Sign in with Apple Key** (`.p8`), and store Key ID, Team ID, and the `.p8` file securely offline (**never** commit `.p8` to git).
- [ ] `[Manual]` Create App Store Connect app record named **Ruella** with Bundle ID `app.ruella.mobile`.

### Google Play Console (Yusuf's own Play account)
- [ ] `[Manual]` Create app **Ruella** (`app.ruella.mobile`) under Yusuf's own Google Play account (Organization account recommended if available).
- [ ] `[Manual]` Enroll in **Play App Signing**.
- [ ] `[Manual]` Once Play App Signing initializes, record its **SHA-1** and **SHA-256** fingerprints (needed for Firebase Android registration before Play Store release).

### Local Android Debug & Upload Keystore
- [x] `[CLI/Agent]` Print local debug keystore SHA-1 / SHA-256 for immediate Google Sign-In testing on emulator & physical phone:
  ```bash
  keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android
  ```
  - **Recorded:**
    - `SHA1`: `CA:82:5B:CF:C8:47:16:9F:AF:74:48:77:4E:F4:8C:3C:AB:40:C8:6C`
    - `SHA256`: `58:8B:3F:56:C2:78:5C:51:CE:18:BC:E7:FA:25:F5:D9:D8:1B:73:C9:87:59:7B:50:67:A6:AF:B2:1F:37:38:7C`
- [ ] `[CLI/Agent]` Generate a dedicated release upload keystore **outside** the repository and back it up securely (e.g., password manager + encrypted offline backup):
  ```bash
  keytool -genkey -v -keystore "$HOME/.config/ruella-keys/ruella-upload.jks" \
    -keyalg RSA -keysize 2048 -validity 10000 -alias upload
  ```
- [ ] `[CLI/Agent]` Document local `android/key.properties` format (confirm `*.jks`, `*.keystore`, and `key.properties` are already ignored in [.gitignore](file:///home/myusuf/Projects/Gardrop/.gitignore#L16-L19)):
  ```properties
  storePassword=<STRONG_STORE_PASSWORD>
  keyPassword=<STRONG_KEY_PASSWORD>
  keyAlias=upload
  storeFile=/absolute/path/to/ruella-upload.jks
  ```

---

## 4. Phase 1 — Provision Isolated `ruella-prod` GCP & Firebase Project *(Can Do NOW — `$0` Idle)*

> **CLI Note:** `firebase` CLI is not currently installed locally (`firebase: command not found`). Use either `npx firebase-tools` or the Firebase Console where noted below.

> **Provisioned Identifiers (Verified 2026-12-29):**
> - **GCP Project ID:** `ruella-prod` (Project Number: `48930937076`, Status: `ACTIVE`, Billing: `017630-50D565-787183`)
> - **Runtime Service Account:** `ruella-sa@ruella-prod.iam.gserviceaccount.com`
> - **Private GCS Bucket:** `gs://ruella-media-prod` (`EUROPE-WEST1`, `uniform_bucket_level_access: true`, `public_access_prevention: enforced`)
> - **Artifact Registry:** `europe-west1-docker.pkg.dev/ruella-prod/ruella` (`delete-untagged` + `keep-latest`, dry-run disabled)
> - **Firebase Hosting Site:** `ruella-prod` (`https://ruella-prod.web.app` / `https://ruella-prod.firebaseapp.com`)
> - **Firebase Android App ID:** `1:48930937076:android:e2b9bdc2182a0aaf2766a1` (debug SHA-1 & SHA-256 registered)
> - **Firebase iOS App ID:** `1:48930937076:ios:1f96943a4ce1c4812766a1`
> - **Firebase Web App ID:** `1:48930937076:web:eaaa0d9054c6007b2766a1` (`Ruella Admin Web`, `authDomain: ruella-prod.firebaseapp.com`)

### GCP Project, Billing & APIs
- [x] `[CLI/Agent]` Create isolated GCP project and link existing active billing account:
  ```bash
  gcloud projects create ruella-prod --name="Ruella Production"
  gcloud billing projects link ruella-prod --billing-account=017630-50D565-787183
  ```
- [x] `[CLI/Agent]` Enable strictly minimal required APIs:
  ```bash
  gcloud services enable \
    run.googleapis.com \
    artifactregistry.googleapis.com \
    secretmanager.googleapis.com \
    aiplatform.googleapis.com \
    storage.googleapis.com \
    firebase.googleapis.com \
    identitytoolkit.googleapis.com \
    --project=ruella-prod
  ```
- [x] `[Manual]` Set a **Cloud Billing Budget Alert** scoped strictly to project `ruella-prod` (e.g., `$10` / `$25` / `$50` email alerts).

### Least-Privilege Service Account (`ruella-sa`)
- [x] `[CLI/Agent]` Create runtime service account:
  ```bash
  gcloud iam service-accounts create ruella-sa \
    --project=ruella-prod \
    --display-name="Ruella Cloud Run Runtime"
  ```
- [x] `[CLI/Agent]` Grant minimal project-level IAM roles (do **not** grant broad `storage.objectAdmin` project-wide):
  ```bash
  SA="serviceAccount:ruella-sa@ruella-prod.iam.gserviceaccount.com"
  gcloud projects add-iam-policy-binding ruella-prod --member="$SA" --role="roles/aiplatform.user"
  gcloud projects add-iam-policy-binding ruella-prod --member="$SA" --role="roles/firebaseauth.admin"
  gcloud projects add-iam-policy-binding ruella-prod --member="$SA" --role="roles/secretmanager.secretAccessor"
  ```
  - `roles/aiplatform.user` — Vertex AI Gemini calls.
  - `roles/firebaseauth.admin` — `DELETE /api/account` user deletion and Firebase session cookies.
  - `roles/secretmanager.secretAccessor` — mounted secrets only if/when needed (e.g., Stage-2 `DATABASE_URL`).

### Private GCS Bucket & Artifact Registry (Zero-Leak Cleanup from Day 1)
- [x] `[CLI/Agent]` Create private GCS bucket with uniform bucket-level access and enforced **public access prevention** (Cloud Run mounts via GCS FUSE; bucket is never directly public):
  ```bash
  gcloud storage buckets create gs://ruella-media-prod \
    --project=ruella-prod \
    --location=europe-west1 \
    --uniform-bucket-level-access \
    --public-access-prevention
  ```
- [x] `[CLI/Agent]` Grant `roles/storage.objectAdmin` scoped strictly to `gs://ruella-media-prod`:
  ```bash
  gcloud storage buckets add-iam-policy-binding gs://ruella-media-prod \
    --member="serviceAccount:ruella-sa@ruella-prod.iam.gserviceaccount.com" \
    --role="roles/storage.objectAdmin"
  ```
- [x] `[CLI/Agent]` Create Artifact Registry repository and apply live `--no-dry-run` cleanup policy (`delete-untagged` + `keep-latest` with `keepCount: 1`) immediately so storage stays within the 500 MB free tier:
  ```bash
  gcloud artifacts repositories create ruella \
    --project=ruella-prod \
    --repository-format=docker \
    --location=europe-west1

  cat > /tmp/ruella-ar-policy.json <<'EOF'
  [
    {
      "name": "delete-untagged",
      "action": {"type": "Delete"},
      "condition": {"tagState": "UNTAGGED"}
    },
    {
      "name": "keep-latest",
      "action": {"type": "Keep"},
      "mostRecentVersions": {"keepCount": 1}
    }
  ]
  EOF

  gcloud artifacts repositories set-cleanup-policies ruella \
    --project=ruella-prod \
    --location=europe-west1 \
    --policy=/tmp/ruella-ar-policy.json \
    --no-dry-run
  ```

### Firebase Attachment, OAuth Consent Screen & App Registration
- [x] `[CLI/Agent]` / `[Manual]` Attach Firebase to `ruella-prod`:
  - Attached via Firebase Management REST API (`projects/ruella-prod:addFirebase`) and Identity Platform Auth initialized (`initializeAuth`).
- [x] `[Manual]` Configure **OAuth Consent Screen** (Google Cloud Console in `ruella-prod` → *APIs & Services → OAuth consent screen*):
  - User type: **External**
  - Publishing status: **Testing** *(no custom domain or Google review needed yet; allows up to 100 test users — added `engineermyusuf@gmail.com` and `yusrakaplannn@gmail.com`)*
  - App name: `Ruella`
  - Support email: `engineermyusuf@gmail.com` *(swap to `support@ruella.app` in Phase 5)*
  - Temporary Privacy / Terms URLs: `https://ruella-prod.web.app/privacy` and `https://ruella-prod.web.app/terms` *(live HTTP 200 on Firebase Hosting; swapped to `ruella.app` in Phase 5)*
- [x] `[Manual]` Enable **Firebase Auth Providers** (*Authentication → Sign-in method*):
  - **Google** enabled — Web Client ID: `48930937076-elll1fp3hpq9p4ibbpvshgr1tqokuc06.apps.googleusercontent.com`.
  - **Apple** *(enable once Apple Organization Services ID `app.ruella.mobile.auth` + `.p8` key are ready for iOS TestFlight)*.
  - **Email/Password** kept **DISABLED**.
- [x] `[CLI/Agent]` Register & download client configs for Firebase (`ruella-prod`):
  - **Android app:** `1:48930937076:android:e2b9bdc2182a0aaf2766a1` (`app.ruella.mobile` + debug SHA-1/SHA-256) → [google-services.json](file:///home/myusuf/Projects/Gardrop/android/app/google-services.json) (`client_type: 3` present).
  - **iOS app:** `1:48930937076:ios:1f96943a4ce1c4812766a1` (`app.ruella.mobile`) → [GoogleService-Info.plist](file:///home/myusuf/Projects/Gardrop/ios/Runner/GoogleService-Info.plist) (`REVERSED_CLIENT_ID` present).
  - **Web app (`Ruella Admin Web`):** `1:48930937076:web:eaaa0d9054c6007b2766a1` → embedded in [firebase_options.dart](file:///home/myusuf/Projects/Gardrop/lib/firebase_options.dart) & Cloud Run `FIREBASE_WEB_CONFIG`.
- [x] `[CLI/Agent]` Generated [firebase_options.dart](file:///home/myusuf/Projects/Gardrop/lib/firebase_options.dart) with exact verified `ruella-prod` configs (Android, iOS, Web).
- [ ] `[CLI/Agent]` **Client config git policy:** Commit public Firebase client configs (`android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`, `lib/firebase_options.dart`) for clean CI and Mac Xcode builds — they contain public project identifiers, **not** admin credentials. Keep `.p8`, `.jks`, `key.properties`, `.env`, and any service-account JSON keys strictly gitignored.

### Phase 1 Verification Gate
- [x] `gcloud projects describe ruella-prod` succeeds and shows linked billing `017630-50D565-787183`.
- [x] `gcloud storage buckets describe gs://ruella-media-prod` confirms `uniform_bucket_level_access` and `public_access_prevention: enforced`.
- [x] `gcloud artifacts repositories describe` confirms `delete-untagged` + `keep-latest` active (dry-run disabled).
- [ ] Firebase Auth Console shows **Google** and **Apple** enabled and **Email/Password** disabled.

---

## 5. Phase 2 — Backend Auth Refactor, `users` Table, User-Scoped Media & Account Deletion *(Can Do NOW)*

### Dependencies (`server/go.mod`)
- [x] `[CLI/Agent]` Implemented Firebase ID Token / Session Cookie RS256 verification and Identity Toolkit REST calls (`createSessionCookie`, `accounts:delete`) using **pure Go 1.22 standard library** — keeping [go.mod](file:///home/myusuf/Projects/Gardrop/server/go.mod) at **zero new external dependencies** for fast, clean `CGO_ENABLED=0` builds on `golang:1.22-alpine`.
- [x] `[CLI/Agent]` Wrapped Firebase Auth calls behind `TokenVerifier` / `IdentityClient` interfaces so all Go unit tests run offline with zero network calls.

### Database Schema (`server/internal/database/database.go`)
- [x] `[CLI/Agent]` Add `users` table in [database.go](file:///home/myusuf/Projects/Gardrop/server/internal/database/database.go):
  ```sql
  CREATE TABLE IF NOT EXISTS users (
    uid TEXT PRIMARY KEY,
    email TEXT NOT NULL DEFAULT '',
    display_name TEXT NOT NULL DEFAULT '',
    provider TEXT NOT NULL DEFAULT '',
    role TEXT NOT NULL DEFAULT 'user',
    plan TEXT NOT NULL DEFAULT 'free',
    created_at TEXT NOT NULL,
    last_seen_at TEXT NOT NULL
  );
  ```
- [x] `[CLI/Agent]` Add `legacy_owner_migrations` table and an idempotent helper `MigrateLegacyOwner(db, legacyOwner, newUID)` triggered via `LEGACY_OWNER_MAP` (e.g., `yusra@example.com=yusra,yusuf@example.com=yusuf`) on first matching verified sign-in:
  ```sql
  CREATE TABLE IF NOT EXISTS legacy_owner_migrations (
    legacy_owner TEXT PRIMARY KEY,
    new_uid TEXT NOT NULL,
    migrated_at TEXT NOT NULL
  );
  ```
  - Runs in a **single SQL transaction** updating `owner` across all 8 tables: `clothing_items`, `outfits`, `calendar_entries`, `custom_colors`, `custom_patterns`, `custom_categories`, `user_settings`, and `ai_usage_events`.
  - Records completion in `legacy_owner_migrations` so it only ever executes once per legacy account.
- [x] `[CLI/Agent]` Guard or remove the old unowned seed migration (`UPDATE ... SET owner = 'yusuf' WHERE owner = ''` in [database.go](file:///home/myusuf/Projects/Gardrop/server/internal/database/database.go)) so it never hijacks rows unexpectedly in production.

### Firebase Auth Middleware (`server/internal/middleware/firebase_auth.go` & `auth.go`)
- [x] `[CLI/Agent]` Create [firebase_auth.go](file:///home/myusuf/Projects/Gardrop/server/internal/middleware/firebase_auth.go) and refactor [auth.go](file:///home/myusuf/Projects/Gardrop/server/internal/middleware/auth.go) to support `AUTH_MODE`:
  - **`AUTH_MODE=firebase`** *(production default in `ruella-prod`)*:
    1. Read `Authorization: Bearer <firebase_id_token>` → verify via `authClient.VerifyIDToken(ctx, token)` (RS256 signature, Google cert rotation, `aud == ruella-prod`, `iss == https://securetoken.google.com/ruella-prod`, `exp`).
    2. Fallback for browser `/admin` dashboard: read `ruella_session` cookie → verify via `authClient.VerifySessionCookie(ctx, cookie)`.
    3. Upsert user profile (`uid`, `email`, `name`, `firebase.sign_in_provider`, `last_seen_at`) into `users` (lightweight/throttled so every GET doesn't churn SQLite writes).
    4. If email matches an unclaimed entry in `LEGACY_OWNER_MAP`, execute `MigrateLegacyOwner` atomically before continuing.
    5. Inject `uid` into request context (`userContextKey`) and `ai.WithOwner(ctx, uid)` — existing handlers (`clothing.go`, `outfits.go`, `calendar.go`, `custom_tags.go`, `profile.go`, `ai*.go`) remain transparently scoped by `UserFromContext(r)`.
  - **`AUTH_MODE=legacy`** *(local dev / offline tests only when `FIREBASE_PROJECT_ID` is unset and `ALLOW_LEGACY_AUTH=true`; **never** enabled in `ruella-prod`)*.
- [x] `[CLI/Agent]` Update `IsAdmin(uid)` in [auth.go](file:///home/myusuf/Projects/Gardrop/server/internal/middleware/auth.go):
  - Compare against comma-separated immutable Firebase UIDs in `ADMIN_USERS`.
  - Keep the default `"yusufadmin"` fallback **only** when `AUTH_MODE=legacy` so `firebase` mode **fails closed** if `ADMIN_USERS` is empty.

### Web Admin Session & Endpoints (`server/internal/handlers/login.go`, `admin_usage.go`, `cmd/server/main.go`)
- [x] `[CLI/Agent]` Add `POST /api/session` in [login.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/login.go) and register route in [main.go](file:///home/myusuf/Projects/Gardrop/server/cmd/server/main.go):
  - Accepts `{ "idToken": "..." }`, verifies ID token, creates a 5-day Firebase Session Cookie (`authClient.SessionCookie`), sets `HttpOnly; Secure; SameSite=Lax` cookie `ruella_session`, returns `{ "ok": true, "uid": ..., "isAdmin": ... }`.
- [x] `[CLI/Agent]` Update `/login` HTML in `firebase` mode to render an Atelier-styled **"Google ile Giriş Yap"** button using Firebase Web JS SDK configured from `FIREBASE_WEB_CONFIG`, posting the ID token to `POST /api/session` and redirecting admins straight to `/admin`.
- [x] `[CLI/Agent]` Update `MeAPI` (`GET /api/me`) to return `{ "uid", "user", "displayName", "email", "provider", "isAdmin", "plan" }` (keeping `"user"` for backward compatibility).
- [x] `[CLI/Agent]` Update [admin_usage.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/admin_usage.go) (`GET /api/admin/ai-usage` & `GET /admin`) to `LEFT JOIN users u ON u.uid = e.owner` so the Admin Dashboard displays `displayName` / `email` alongside `owner` UID while keeping legacy owners and anonymized `deleted:*` rows readable.

### User-Scoped Media Paths (All 5 Call Sites)
- [x] `[CLI/Agent]` Add shared path helpers in [images.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/images.go):
  - `SafeRelUploadPath(raw string) (string, bool)` — accepts legacy flat `<filename>` OR `users/<uid>/<filename>`; rejects `..`, absolute paths, backslashes, or deeper nesting.
  - `ResolveUploadPath(uploadsDir, raw string) (string, string, bool)` — verifies resolved path stays strictly inside `uploadsDir`.
  - `ThumbRelPath(relPath string) string` — places `thumb_<name>` inside the same directory (e.g., `users/<uid>/thumb_<uuid>.jpg`).
  - Update `saveCompressedAndThumbForOwner(uploadsDir, owner, rawExt, raw)` to create `users/<owner>/` and return relative path `users/<owner>/<uuid>.jpg`.
- [x] `[CLI/Agent]` Update **all 5 call sites** found in repo audit:
  1. [main.go](file:///home/myusuf/Projects/Gardrop/server/cmd/server/main.go) — `/uploads/*` route: replace `filepath.Base(chi.URLParam(r, "*"))` with `ResolveUploadPath`.
  2. [images.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/images.go) — `saveCompressedAndThumbForOwner`, `saveRawUploadForOwner`, `EnsureThumbnail`, and `UploadImage`.
  3. [ai.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/ai.go) — image read and wishlist scrape save (`users/<owner>/`).
  4. [ai_extra.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/ai_extra.go) — touch-up and mannequin image saves (`users/<owner>/`).
  5. [clothing.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/clothing.go) — image path resolution and file/thumbnail cleanup on delete.

### Mandatory Account Deletion (`DELETE /api/account` — New `server/internal/handlers/account.go`)
- [x] `[CLI/Agent]` Implement `DELETE /api/account` in [account.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/account.go) (required by Apple Guideline 5.1.1(v) and Google Play Data Safety):
  1. Require authenticated `uid := authmw.UserFromContext(r)` and confirmation header `X-Confirm-Delete: DELETE`. (Optionally block accidental deletion of an `ADMIN_USERS` UID unless explicitly allowed.)
  2. Before deleting DB rows, collect all legacy flat `imagePath` / `mannequinImagePath` values owned by `uid` from `clothing_items` & `outfits`.
  3. Inside a single SQL transaction:
     - Delete rows owned by `uid` from `clothing_items`, `outfits`, `calendar_entries`, `custom_colors`, `custom_patterns`, `custom_categories`, `user_settings`, and `users`.
     - Anonymize COGS history: `UPDATE ai_usage_events SET owner = ? WHERE owner = ?` using `deleted:<first-8-hex-of-sha256(uid)>` (zero PII, preserves exact billing totals).
  4. Remove `filepath.Join(h.uploadsDir, "users", uid)` recursively, plus any collected legacy flat files and their `thumb_*` siblings.
  5. Delete the Firebase Auth user via `authClient.DeleteUser(ctx, uid)` and clear `ruella_session` cookie.
  6. Return `200 {"ok": true, "deleted": true}`.

### Phase 2 Verification Gate
- [x] Add [firebase_auth_test.go](file:///home/myusuf/Projects/Gardrop/server/internal/middleware/firebase_auth_test.go): valid token, expired token, wrong `aud`, admin UID match, fail-closed empty `ADMIN_USERS` in `firebase` mode, `LEGACY_OWNER_MAP` idempotency, unverified email guard.
- [x] Add [account_test.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/account_test.go): full DB wipe, `users/<uid>/` + legacy file wipe, `ai_usage_events` anonymization, isolation from other users' rows & files.
- [x] Expand [images_test.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/images_test.go): user-scoped paths, thumbnail placement, path traversal rejection (`../`, nested paths, absolute paths).
- [x] `cd server && go test -count=1 ./...` & `CGO_ENABLED=0 go build` pass 100%.

---

## 6. Phase 3 — Mobile Auth (Google + Apple Sign-In), iOS Rebrand & Account Deletion UI *(Can Do NOW)*

### Dependencies (`pubspec.yaml`)
- [x] `[CLI/Agent]` Added to [pubspec.yaml](file:///home/myusuf/Projects/Gardrop/pubspec.yaml):
  - `firebase_core: ^3.12.1`
  - `firebase_auth: ^5.5.1`
  - `google_sign_in: ^6.2.2` *(resolved `6.3.0`, strictly `<7.0.0`)*
  - `sign_in_with_apple: ^6.1.4`
  - `crypto: ^3.0.6`

### Android Native Config
- [x] `[CLI/Agent]` In [settings.gradle.kts](file:///home/myusuf/Projects/Gardrop/android/settings.gradle.kts), added `id("com.google.gms.google-services") version "4.4.2" apply false`.
- [x] `[CLI/Agent]` In [build.gradle.kts](file:///home/myusuf/Projects/Gardrop/android/app/build.gradle.kts), applied `id("com.google.gms.google-services")` and set `minSdk = maxOf(23, flutter.minSdkVersion)`.
- [x] `[CLI/Agent]` Downloaded `android/app/google-services.json` from `ruella-prod`.

### iOS Native Config & Full Rebrand (Fixes Gaps Found in Repo Audit)
- [x] `[CLI/Agent]` In `ios/Runner.xcodeproj/project.pbxproj`:
  - Renamed `PRODUCT_BUNDLE_IDENTIFIER` from `com.example.gardrop` → **`app.ruella.mobile`** (Debug / Release / Profile).
  - Renamed `PRODUCT_BUNDLE_IDENTIFIER` from `com.example.gardrop.RunnerTests` → **`app.ruella.mobile.RunnerTests`**.
  - Bumped `IPHONEOS_DEPLOYMENT_TARGET` from `13.0` → **`15.0`** (and set `platform :ios, '15.0'` in `ios/Podfile`).
  - Created `ios/Runner/Runner.entitlements` with `com.apple.developer.applesignin` (`Default`) and linked `CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements`.
- [x] `[CLI/Agent]` In [Info.plist](file:///home/myusuf/Projects/Gardrop/ios/Runner/Info.plist):
  - Renamed `CFBundleDisplayName` → **`Ruella`**, `CFBundleName` → **`ruella`**.
  - Added `CFBundleURLTypes` with `com.googleusercontent.apps.48930937076-u40gpjrusr3o2u08l2dkkphsknmpqtve`.
  - Added Turkish usage descriptions (`NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription`).
- [x] `[CLI/Agent]` Downloaded `ios/Runner/GoogleService-Info.plist` and registered it in Xcode `Runner` target resources.

### App Init, Token Lifecycle & Auth State
- [x] `[CLI/Agent]` In `lib/main.dart`, initialized `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` (guarded cleanly for widget tests).
- [x] `[CLI/Agent]` In [api_service.dart](file:///home/myusuf/Projects/Gardrop/lib/services/api_service.dart):
  - Added `tokenProvider` + `_runWithAuthRetry` across `_get`, `_post`, `_put`, `_delete`, and all 4 multipart endpoints (single `401` retry with `forceRefresh: true`).
  - Added `ApiService.deleteAccount()` (`DELETE /api/account` with `X-Confirm-Delete: DELETE`).
  - Enriched `fetchSessionInfo()` for `uid`, `displayName`, `email`, `provider`, `isAdmin`.
- [x] `[CLI/Agent]` In [auth_provider.dart](file:///home/myusuf/Projects/Gardrop/lib/providers/auth_provider.dart):
  - Implemented `signInWithGoogle()`, `signInWithApple()`, `deleteAccount()`, updated `logout()`, zero `dart:io` imports (100% web-safe).
  - Added `reset()` to `WardrobeProvider`, `OutfitProvider`, `CalendarProvider`, and `CustomTagsProvider`.

### Login Screen & Account Deletion UI
- [x] `[CLI/Agent]` In [login_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/auth/login_screen.dart), replaced `_buildTemporaryCredentialsForm` with Atelier social auth (**Apple ile Devam Et** on iOS/macOS, **Google ile Devam Et**, legal footer links via [legal_urls.dart](file:///home/myusuf/Projects/Gardrop/lib/services/legal_urls.dart), `kDebugMode`-gated server URL switcher).
- [x] `[CLI/Agent]` In [settings_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/settings/settings_screen.dart), updated `Hesap` section with display name/email/provider, reset-on-logout, 2-step **`Hesabımı Sil`** confirmation (`SİL` / `SIL`), and Privacy/Terms links.
- [x] `[CLI/Agent]` In [admin_dashboard_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/admin/admin_dashboard_screen.dart), displayed `displayName` / `email` / `ownerLabel` when returned by `/api/admin/ai-usage`.

### Phase 3 Verification Gate
- [x] `flutter analyze` passes with zero issues.
- [x] `flutter test` passes **55/55** (including new [auth_phase3_test.dart](file:///home/myusuf/Projects/Gardrop/test/auth_phase3_test.dart)).
- [x] `flutter build apk --debug` & `flutter build web --release` succeed on Linux.

---

## 7. Phase 4 — Deploy `ruella-api` to `ruella-prod`, Migrate Yusra's Live Data & Beta Test *(Can Do NOW — `$0` Domain Cost)*

### Temporary Free Legal Pages (`ruella-prod.web.app`)
- [x] `[CLI/Agent]` Created static `site/` directory (**separate from `web/`**) + [firebase.json](file:///home/myusuf/Projects/Gardrop/firebase.json) with bilingual TR/EN pages:
  - `https://ruella-prod.web.app` (HTTP 200)
  - `https://ruella-prod.web.app/privacy` (HTTP 200)
  - `https://ruella-prod.web.app/terms` (HTTP 200)
  - `https://ruella-prod.web.app/delete-account` (HTTP 200)
- [x] `[CLI/Agent]` Published live via Firebase Hosting REST API (`sites/ruella-prod/versions/433343cbdc48fed5`).

### Update `Makefile` & Deploy `ruella-api`
- [x] `[CLI/Agent]` Updated [Makefile](file:///home/myusuf/Projects/Gardrop/Makefile) for `ruella-prod` (`SERVICE=ruella-api`, `BUCKET=ruella-media-prod`, `LEGACY_OWNER_MAP=yusrakaplannn@gmail.com=yusra,engineermyusuf@gmail.com=yusuf`, `ADMIN_USERS=` fail-closed until admin UID is chosen, zero Secret Manager secrets).

### Zero-Downtime Data Migration (`gs://gardrop-data-prod` → `gs://ruella-media-prod`)
- [x] `[CLI/Agent]` Kept `https://gardrop.dyttabak.com` live and untouched (read-only copy).
- [x] `[CLI/Agent]` WAL-checkpointed `gardrop.db` (`PRAGMA wal_checkpoint(TRUNCATE); PRAGMA journal_mode=DELETE; PRAGMA integrity_check; -> ok`), uploaded `312 KiB` DB, and synced **460 files (124.0 MiB)** to `gs://ruella-media-prod/uploads/`:
  - `clothing_items`: `yusra = 159`
  - `outfits`: `yusra = 38`
  - `calendar_entries`: `yusra = 1`
  - `custom_colors`: `yusra = 5`
  - `custom_patterns`: `yusra = 5`
  - `custom_categories`: `yusra = 1`
- [x] `[CLI/Agent]` Built, pushed, and deployed `ruella-api` (`ruella-api-00001-j7n`) to `ruella-prod` (`europe-west1`):
  - **Live URL:** `https://ruella-api-lcja37oraa-ew.a.run.app` (also `https://ruella-api-48930937076.europe-west1.run.app`)
  - Smoke tests passed: `/api/health` 200, `/api/me` 401, `/api/admin/ai-usage` 401, `/login` contains `Google ile Giriş Yap`.
- [ ] `[Manual]` *(For web `/admin` popup login)* Add `ruella-api-lcja37oraa-ew.a.run.app` and `ruella-api-48930937076.europe-west1.run.app` to Firebase Auth → **Authorized domains** (until `api.ruella.app` is added in Phase 5).

### First-Sign-In & Migration Verification
- [x] `[CLI/Agent]` Pointed `ApiService.defaultMobileBaseUrl` to `https://ruella-api-lcja37oraa-ew.a.run.app` (flip to `https://api.ruella.app` in Phase 5).
- [x] `[CLI/Agent]` Built `arm64-v8a` release APK (`24.4 MB`) at [app-arm64-v8a-release.apk](file:///home/myusuf/Projects/Gardrop/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk) (debug-key signed for instant Google Sign-In on Yusuf's & Yusra's phones; install pending).
- [x] `[Manual]` + `[CLI/Agent]` Signed in with `engineermyusuf@gmail.com` (`UID: IiwHRHmA4hZzKnlxrbSCzBOXimF2`) and `yusrakaplannn@gmail.com` (`UID: TDlVEhOrIMMxrsXvU7Nh0IIxC1b2`), updated `ADMIN_USERS=IiwHRHmA4hZzKnlxrbSCzBOXimF2` and fixed `^@^` → `^|^` delimiter bug on `LEGACY_OWNER_MAP` in `ruella-api` and [Makefile](file:///home/myusuf/Projects/Gardrop/Makefile).
- [x] `[Manual]` Reopen app on Yusuf's & Yusra's phones — confirmed `/admin` (Settings shortcut + web `https://ruella-api-lcja37oraa-ew.a.run.app/login`) and Yusra's 159 items / 38 outfits / mannequins load cleanly (`auth.legacy_migration_complete` logged for both `yusuf` and `yusra`).
- [x] `[Manual]` Sign in with Yusra's Google account — verified `LEGACY_OWNER_MAP` migrated all 159 items, 38 outfits, mannequins, and calendar entries cleanly.
- [ ] `[Manual]` Sign in with a throwaway test Google account → upload 1 garment → execute **`Hesabımı Sil`** → verify:
  - DB rows removed for the test user
  - `users/<test_uid>/` deleted in `gs://ruella-media-prod`
  - `ai_usage_events` row anonymized to `deleted:<sha256_prefix_8>`
  - Firebase Auth user removed
  - Yusra's wardrobe completely untouched
- [x] `[CLI/Agent]` Remove `LEGACY_OWNER_MAP` env var from `ruella-api` and [Makefile](file:///home/myusuf/Projects/Gardrop/Makefile) after Yusra & Yusuf migrated.

### Decommission Legacy `gardrop` in `tabak-d8490` *(Completed 2026-12-30)*
- [x] `[CLI/Agent]` Saved local backup of `gs://gardrop-data-prod` at `~/.local/share/ruella-backup/gardrop-data-prod/` (473 files, 128.3 MiB).
- [x] `[CLI/Agent]` Deleted from `tabak-d8490` & Cloudflare `dyttabak.com`: `CNAME gardrop.dyttabak.com`, domain mapping `gardrop.dyttabak.com`, Cloud Run service `gardrop`, secret `gardrop-auth-creds`, Artifact Registry repo `gardrop`, bucket `gs://gardrop-data-prod`, and service account `gardrop-sa` (`tabak-server` & `api.dyttabak.com` untouched).

---

## 8. Phase 5 — `ruella.app` Domain Purchase, Branded Site & DNS Cutover *(Cutover Completed 2026-12-30)*

- [x] `[Manual]` Purchased **`ruella.app`** on Cloudflare Registrar.
- [~] `[Manual]` No public contact email configured yet; personal `engineermyusuf@gmail.com` removed from `site/*.html` and mobile Settings (`ruella.app`).
- [x] `[CLI/Agent]` Moved `ruella.app` directly onto Cloud Run **`ruella-api`** (serving Flutter Web App at `/`, Atelier `/login`, `/admin`, API, and public `/privacy`, `/terms`, `/delete-account` from `site/`); deleted temporary `ruella-site` and kept `ruella-prod` Firebase Hosting strictly as a zero-file 301 redirect for `www.ruella.app`, `ruella-prod.web.app`, and `ruella-prod.firebaseapp.com` → `https://ruella.app/:path` (preserving `/__/auth/*`).
- [x] `[CLI/Agent]` Verified `ruella.app` in Google Site Verification, mapped `api.ruella.app` to Cloud Run `ruella-api`, and added `CNAME api.ruella.app -> ghs.googlehosted.com` (**DNS-only / grey cloud**).
- [x] `[CLI/Agent]` Updated **Firebase Auth → Authorized Domains**: added `ruella.app`, `www.ruella.app`, and `api.ruella.app`.
- [x] `[CLI/Agent]` Updated Cloud Scheduler (`ruella-billing-sync`), App Store Connect Server Notifications V2 (prod & sandbox), and Pub/Sub push (`ruella-play-rtdn-push`) to `https://api.ruella.app/...`.
- [ ] `[Manual]` Update **Google Cloud OAuth Consent Screen** (`ruella-prod`):
  - Add `ruella.app` to Authorized domains
  - Homepage: `https://ruella.app`
  - Privacy Policy: `https://ruella.app/privacy`
  - Terms of Service: `https://ruella.app/terms`
  - Support email: `support@ruella.app` (once confirmed)
  - Click **Publish App (In Production)**.
- [x] `[CLI/Agent]` Flipped default URLs in mobile app & Fastlane metadata:
  - `ApiService.defaultMobileBaseUrl` → `'https://api.ruella.app'`
  - `LegalUrls` → `'https://ruella.app/privacy'`, `'https://ruella.app/terms'`, `'https://ruella.app/delete-account'`
  - `fastlane/metadata/{android,ios}/...` → `'https://ruella.app/...'`

### Phase 5 Verification Gate
- [x] `curl https://api.ruella.app/api/health` returns `200 {"status":"ok"}`.
- [x] `https://ruella.app`, `/privacy`, `/terms`, and `/delete-account` load cleanly over strict HTTPS (and `www.ruella.app` + `ruella-prod.web.app` 301 → `https://ruella.app/`).
- [ ] Google Sign-In prompt displays *"Continue to Ruella"* with `ruella.app` links (after OAuth Consent Screen update).

---

## 9. Phase 6 — Store Submissions & Stage-2 Postgres Cutover *(Public Launch)*

### Android Release & Google Play Store
- [ ] `[CLI/Agent]` Wire `signingConfigs.release` in [build.gradle.kts](file:///home/myusuf/Projects/Gardrop/android/app/build.gradle.kts) reading from gitignored `android/key.properties`.
- [ ] `[Manual]` Add **Play App Signing SHA-1 & SHA-256** fingerprints to Firebase Android app (`ruella-prod`).
- [ ] `[CLI/Agent]` Build signed release bundle:
  ```bash
  flutter build appbundle --release
  ```
- [ ] `[Manual]` Complete Play Console **Data Safety** form (Google/Apple account info, user-uploaded garment photos, deletion URL `https://ruella.app/delete-account` + in-app deletion), upload to Internal → Closed → Production track.

### iOS Archive & Apple App Store (Mac / Xcode under Yusuf's own Apple Organization)
- [ ] `[Manual]` Run `pod install` in `ios/`; verify `Runner.entitlements` (Sign in with Apple), `GoogleService-Info.plist`, Team = Yusuf's Apple Organization, Bundle ID = `app.ruella.mobile`.
- [ ] `[Manual]` Archive & upload to **TestFlight**; test **both** Google Sign-In and Sign in with Apple (including *Hide My Email*) + **`Hesabımı Sil`** on a real iPhone.
- [ ] `[Manual]` Submit App Store metadata: Privacy Policy `https://ruella.app/privacy`, Terms `https://ruella.app/terms`, Sign in with Apple enabled, TR/EN screenshots, and clear App Review notes.

### Stage-2 Postgres Cutover *(Trigger: `> ~50` Active Users, Write Contention, or `max-instances > 1`)*
- [ ] `[Manual]` / `[CLI/Agent]` Provision isolated Postgres (Neon/Supabase EU `$0→$19/mo` **or** Cloud SQL `db-f1-micro` in `ruella-prod` `~$10/mo`; **never** share `tabak-db`).
- [ ] `[CLI/Agent]` Refactor `server/internal/database/` to support Postgres (`github.com/jackc/pgx/v5/stdlib`) with parameterized `$1` dialect helpers while keeping SQLite for local unit tests.
- [ ] `[CLI/Agent]` Run idempotent SQLite → Postgres migration script and verify exact row counts across all 9 tables: `users`, `clothing_items`, `outfits`, `calendar_entries`, `custom_colors`, `custom_patterns`, `custom_categories`, `user_settings`, `ai_usage_events` (plus `legacy_owner_migrations` if kept).
- [ ] `[CLI/Agent]` Update Cloud Run `ruella-api`: mount `DATABASE_URL` secret, raise `--max-instances=5`, keep GCS bucket strictly for media (`UPLOADS_DIR=/app/gcs/uploads`).

---

## 10. Pitfalls & Rollback Reference

1. **Play App Signing SHA-1 (`ApiException: 10`):** Release builds signed by Google Play have a **different** SHA-1 than the local upload key. Register **both** debug SHA-1 and Play App Signing SHA-1 in Firebase Console or Google Sign-In will silently fail in production.
2. **Apple Sign-In first-login-only name & Hide My Email:** Apple returns the user's name only on the very first authorization and may relay an `@privaterelay.appleid.com` address. Always key ownership strictly on immutable Firebase `uid`, never email.
3. **iOS `IPHONEOS_DEPLOYMENT_TARGET` & `Info.plist`:** Currently `13.0`, named `Gardrop`, and using `com.example.gardrop`. Must bump to `15.0`, rename to `Ruella` / `app.ruella.mobile`, and add Turkish `NS*UsageDescription` keys before Xcode archiving.
4. **All 5 server upload path sites:** `/uploads/*` in [main.go](file:///home/myusuf/Projects/Gardrop/server/cmd/server/main.go), [images.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/images.go), [ai.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/ai.go), [ai_extra.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/ai_extra.go), and [clothing.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/clothing.go) currently assume flat `filepath.Base` filenames — update all 5 together to use the shared safe relative path resolver when introducing `users/<uid>/`.
5. **Cloudflare proxy vs. Cloud Run managed TLS:** Keep `api.ruella.app` **DNS-only (grey cloud)** while Google issues/renews the Cloud Run TLS certificate.
6. **GCS bucket privacy:** Always create `gs://ruella-media-prod` with `--public-access-prevention` enforced so raw bucket URLs cannot bypass Cloud Run.
7. **Rollback safety:** Keep the legacy `gardrop` Cloud Run service in `tabak-d8490` completely untouched until Phase 4 passes verification on both Yusra's and Yusuf's devices for **48 hours**.
