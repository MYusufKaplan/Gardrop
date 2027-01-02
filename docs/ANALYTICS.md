# Ruella Analytics & Observability

Ruella uses a 3-pillar, privacy-first analytics architecture covering the landing page, `/login`, legal pages, Go API, and Flutter apps (iOS, Android, Web):

1. **Google Analytics 4 + Firebase Analytics** — full standard & custom event telemetry across mobile and web, configured strictly without IDFA/ATT (`$FirebaseAnalyticsWithoutAdIdSupport = true`), without Android `AD_ID` (`tools:node="remove"`), and with `allow_google_signals: false`, `allow_ad_personalization_signals: false`, and `anonymize_ip: true`.
2. **First-Party Product Analytics Warehouse (Go + SQLite)** — ad-block-proof `product_events` & `client_errors` tables powering the upgraded **`/admin` Command Center** (Web HTML + Flutter `AdminDashboardScreen`): DAU/WAU/MAU, stickiness, activation funnel, feature adoption matrix, top screens, D1/D7/D14/D30 weekly retention cohorts, landing/UTM attribution, paywall triggers, AI unit economics, and CSV export.
3. **Firebase Crashlytics (iOS/Android) + Cross-Platform Client Error Stream** — fatal/non-fatal crashes plus API 5xx and Flutter Web errors surfaced inside `/admin → Hatalar & Sağlık`.

## Privacy & Compliance Controls

- **Zero ad tracking:** No IDFA/AAID collection, no Google Signals, no ATT prompt required.
- **In-app opt-out:** Users can toggle **Settings → Usage Analytics & Diagnostics** (`user_settings.analytics_opt_out`), immediately disabling Firebase Analytics, Crashlytics, runtime `gtag` (`ga-disable-<ID>`), and first-party ingestion.
- **Account deletion:** `DELETE /api/account` replaces `owner` with `deleted:<sha256[:8]>` in `product_events` and `client_errors` (same as `ai_usage_events`), and resets Firebase Analytics identity/data on device.
- **PII sanitization:** Both client (`AnalyticsService.sanitizeParams`) and server (`sanitizePropsJSON`) strip forbidden keys (`email`, `password`, `token`, `authorization`, `phone`, `name`, `displayname`, `notes`, `utterance`, `prompt`, `cookie`, `secret`).
- **Retention:** Lazy daily pruning deletes `product_events` and `client_errors` older than `ANALYTICS_RETENTION_DAYS` (default `365`).
- **Rate limiting:** Public ingest `POST /api/analytics/public` allows only `landing_*`, `login_*`, `signup_*`, and `legal_page_viewed` events, enforces 60 req/min (burst 20) per IP, and caps payload size at 32 KB.

## 5-Step GA4 Activation Runbook (`ruella-prod`)

1. Open **Firebase Console → Project `ruella-prod` → Project settings → Integrations → Google Analytics** and click **Enable** (create or select your GA4 property).
2. Copy the Web Data Stream **Measurement ID** (`G-XXXXXXXXXX`).
3. Set it on Cloud Run **without** wiping existing billing/secret env vars:
   ```bash
   gcloud run services update ruella-api \
     --project=ruella-prod \
     --region=europe-west1 \
     --update-env-vars=GA4_MEASUREMENT_ID=G-XXXXXXXXXX
   ```
   The Go server automatically injects the privacy-first `gtag.js` snippet into `/`, `/atelier`, `/download`, `/story`, `/login`, `/app/`, `/privacy`, `/terms`, and `/delete-account` at runtime — no landing rebuild needed to toggle it on.
4. Re-download updated mobile config files (`android/app/google-services.json` and `ios/Runner/GoogleService-Info.plist`) so `IS_ANALYTICS_ENABLED` and native Firebase Analytics config include the linked GA4 property, then rebuild iOS (`cd ios && pod install` on Mac) and Android releases.
5. In **GA4 Admin → Custom definitions**, register these **Custom Dimensions** and **Key Events**:
   - User-scoped dimensions: `plan`, `app_locale`, `style_gender`, `hijabi_mode`, `ai_consent`, `wardrobe_bucket`, `outfit_bucket`, `auth_provider`, `paper_tone`.
   - Event-scoped dimensions: `trigger_feature`, `product_id`, `category`, `is_wishlist`, `room`, `target`, `error_type`.
   - Mark as **Key Events** (conversions): `login`, `item_added`, `outfit_created`, `fit_check_completed`, `paywall_viewed`, `begin_checkout`, `purchase`.

## Event Taxonomy

| Category | Events |
| --- | --- |
| `acquisition` | `landing_page_view`, `landing_boutique_viewed`, `landing_story_started`, `landing_story_milestone`, `landing_story_skipped`, `landing_story_completed`, `landing_story_transcript_opened`, `landing_story_replayed`, `landing_room_opened`, `landing_gallery_interacted`, `landing_scoring_variant_selected`, `landing_language_toggled`, `landing_download_opened`, `landing_cta_clicked`, `legal_page_viewed` |
| `auth` | `login_page_viewed`, `signup_page_viewed`, `login_started`, `login_succeeded`, `login_failed`, `login`, `logout`, `account_deleted`, `server_web_login` |
| `onboarding` | `onboarding_started`, `onboarding_step_viewed`, `onboarding_completed`, `onboarding_skipped` |
| `navigation` | `app_open`, `screen_view`, `quick_create_opened`, `quick_create_selected` |
| `wardrobe` | `item_photo_picked`, `item_added`, `item_deleted`, `item_favorited`, `item_archived`, `wishlist_purchased`, `wishlist_viewed`, `wardrobe_filtered`, `custom_category_added`, `bulk_upload_started`, `bulk_upload_completed`, `fit_check_saved_wishlist`, `server_item_created` |
| `outfit` | `outfit_created`, `outfit_deleted`, `outfit_favorited`, `outfit_rated`, `outfit_folder_moved`, `piece_swapped`, `smart_suggest_more`, `smart_suggest_saved`, `smart_suggest_wishlist_rated`, `outfit_reel_shuffled`, `outfit_reel_saved`, `trip_capsule_generated`, `trip_capsule_day_saved`, `voice_stylist_outfit_saved`, `recreate_outfit_saved`, `server_outfit_created` |
| `ai` | `ai_auto_tag`, `ai_touch_up`, `ai_studio_and_tag`, `wishlist_url_imported`, `fit_check_started`, `fit_check_completed`, `fit_check_touch_up`, `fit_check_mannequin`, `ai_mannequin_generated`, `ai_outfit_critique`, `outfit_reel_mannequin`, `voice_stylist_turn`, `recreate_outfit_analyzed`, `ai_organize_folders`, `ai_wardrobe_gaps`, `ai_style_dna`, `ai_backfill_run`, `ai_tag_audit_run`, `batch_mannequins_run`, `ai_content_reported`, `server_ai_reported` |
| `engagement` | `calendar_outfit_logged`, `calendar_entry_deleted`, `item_worn_logged`, `quick_wear_logged`, `voice_stylist_logged_today`, `server_calendar_logged` |
| `social` | `share_card_shared`, `outfit_collage_exported` |
| `billing` | `billing_gate_hit`, `paywall_viewed`, `paywall_plan_toggled`, `begin_checkout`, `purchase`, `purchase_cancelled`, `purchase_failed`, `purchase_restored`, `manage_subscription_clicked`, `server_purchase_verified` |
| `settings` / `privacy` / `data` | `preference_changed`, `no_repeat_days_changed`, `reminder_toggled`, `weather_city_changed`, `ai_consent_prompted`, `ai_consent_decision`, `backup_exported`, `backup_imported`, `gap_search_clicked` |
| `error` | `app_error` (+ `client_errors` table & Crashlytics) |
