# Ruella — Monetization, Credits & Billing Implementation Plan

> **How to use this document across sessions:** Treat this file as the single source of truth for Ruella's pricing, Türkiye PPP localization, credit economics, anti-abuse guards, RevenueCat integration, and Flutter/Go billing implementation. Update checkboxes (`[ ]` → `[x]`) and the **Progress Tracker** table as each phase finishes so any future session immediately knows what is done, what is blocked, and what comes next.

> [!NOTE]
> **Store & Brand Alignment:** Ruella uses a **Hybrid** model — **Free** (generous manual closet + 10 monthly AI fills + 6 drip-unlocked Welcome Credits), **Ruella Plus** subscription (monthly credit allowance + Bulk Upload & Wardrobe AI tools), and **non-expiring Credit Packs**. Every paid SKU stays cash-flow positive after **20% VAT/KDV** and **15% Apple/Google Small Business Program fees**, even at **100% credit burn** and under a **USD/TRY → 60** FX stress test.

---

## 1. Progress Tracker

| Phase | Timing | Owner | Status | Gate / Exit Criteria |
| --- | --- | --- | --- | --- |
| **Phase 0** — Store Enrollment (15% Tiers), SKUs, Türkiye Pricing & RevenueCat Setup | Before Phase 5 QA | `[Manual]` + `[CLI/Agent]` | Mostly Done (awaiting RC credential uploads & RTDN paste) | Apple SBP 15% + Play 15% confirmed; ASC 5/5 SKUs + Play 5/5 SKUs **ACTIVE** + signed AAB `1.0.0 (1)` on Play Internal (`draft`) + RevenueCat V2 (apps, 10 products, `ruella_plus`, 5 packages, webhook) live; remaining: RC store credential uploads, RTDN paste, Apple Consumption API ON |
| **Phase 1** — Backend SQLite Schema & Atomic Credit/Quota Engine | Next engineering sprint | `[CLI/Agent]` | Done | `PRAGMA busy_timeout=5000`; 6 billing tables migrated; pure Go 1.22 stdlib `server/internal/billing/` package; `go test -count=1 ./internal/billing/...` & `CGO_ENABLED=0 go build` pass |
| **Phase 2** — Backend API Endpoints, All 19 AI Handler Gates, Webhooks & Anti-Farming | Follows Phase 1 | `[CLI/Agent]` | Done | `/api/billing/status`, `/api/webhooks/revenuecat`, `/api/admin/credits/grant`; all 19 `/api/ai/*` endpoints gated; `welcome_grant_claims` written on `DELETE /api/account`; `/api/admin/ai-usage` revenue & liability fields; full Go test suite passes |
| **Phase 3** — Flutter Billing Service, `BillingProvider` & Web-Safe RevenueCat SDK | Follows Phase 2 | `[CLI/Agent]` | Done | `purchases_flutter` wrapped via conditional imports (`billing_sdk*.dart`); `flutter build web --release` clean; `BillingProvider` + typed `BillingException` (`402`/`403`/`429`/`503`) wired into auth reset/logout |
| **Phase 4** — Flutter Quiet-Luxury UI (Inline Labels, Bulk Upload Gate + Preview, Sheets, Admin) | Follows Phase 3 | `[CLI/Agent]` | Done | Inline `1 Kredi` / `2 Kredi` pills (no loud navbar counter); Bulk Upload Plus-gated w/ upfront Credit preview; Batch Mannequins Plus-gated w/ preview; `RuellaPlusSheet` & `CreditPacksSheet`; Admin billing/liability card; `flutter analyze` & `64/64` tests pass |
| **Phase 5** — Shadow Mode Soak, Sandbox Store Testing & App Review Compliance | Pre-launch | `[Manual]` + `[CLI/Agent]` | In Progress (Shadow live + Yusuf/Yusra Unlimited active; awaiting Phase 0 & Sandbox QA) | Deployed w/ `BILLING_ENFORCEMENT=shadow`; Yusuf & Yusra auto-synced as hidden `Ruella Unlimited`; Play License Testing + StoreKit sandbox purchase/renewal/refund/clawback verified; Apple Guidelines 3.1.1 & 3.1.2 checked |
| **Phase 6** — Go-Live (`BILLING_ENFORCEMENT=on`), FX Monitoring & Postgres Graduation | Public Launch | `[Manual]` + `[CLI/Agent]` | Pending | `BILLING_ENFORCEMENT=on` live; daily AI budget circuit breaker set; quarterly TRY FX review calendarized; Stage-2 Postgres cutover tracked in [AUTH_INFRA_PLAN.md](file:///home/myusuf/Projects/Gardrop/docs/AUTH_INFRA_PLAN.md) |

---

## 2. Locked Monetization Model, Unit Economics & Türkiye Pricing

### 2.1 Currency & Brand Voice

- **Name:** **`Kredi`** (English: **`Credits`**). Clear, refined, zero game/gacha connotation (never use *Coin*, *Jeton*, *Altın*, *Elmas*, or *Token*).
- **Quiet-Luxury UI Rule:** Do **not** place a loud coin counter or `+` button in the main navigation bar or app header. Show cost calmly inline **only** on credit-consuming actions (e.g., `Stüdyo + AI Doldur · 1 Kredi`, `Sadece Stüdyo · 1 Kredi`, `Mankende Gör · 2 Kredi`) and keep the full balance breakdown and packs inside **Ayarlar → Ruella Plus & Krediler**.
- **Warm Honest Voice:** When a user hits a limit or runs low on credits, frame it warmly with zero guilt (e.g., *"Bu ayki 10 ücretsiz AI doldurma hakkını kullandın — manuel ekleme her zaman sınırsız"*).

### 2.2 Store Fee & Tax Multipliers

> [!IMPORTANT]
> Enroll in **both** the **Apple App Store Small Business Program (15%)** and **Google Play's 15% Reduced Service Fee Tier** **before** launching paid SKUs. Without enrollment, Credit Packs (consumables) lose **30%** commission instead of **15%** on both stores.

| Market | Tax Included in Sticker? | Platform Commission | Net Payout Multiplier | USD Conversion Notes |
| :--- | :--- | :--- | :--- | :--- |
| **US** | No (sales tax added at checkout) | 15% | **85.00%** (`$P × 0.85`) | Highest net payout per sticker dollar |
| **EU / UK** | Yes (~20% VAT inclusive) | 15% of ex-VAT | **70.83%** (`P / 1.20 × 0.85`) | Store strips VAT first |
| **Türkiye** | Yes (**20% KDV** inclusive) | 15% of ex-KDV | **70.83%** (`₺P / 1.20 × 0.85`) | At **~51.6 TRY/$** (Dec 2026 baseline): `Net USD ≈ ₺P ÷ 72.85` · FX stress test (**60 TRY/$**): `₺P ÷ 84.71` |

> [!WARNING]
> **Turkish Tax Caution (20/B Stopaj vs. Company):** Your Google Cloud Vertex AI bill is denominated in **USD**. Under Turkey's individual **20/B mobile exemption**, banks withhold **15% stopaj on gross incoming store payouts** without allowing GCP expense deductions (reducing take-home to ~**60.2%** of sticker). As subscription volume grows, routing payouts through a company where Vertex AI, infra, and RevenueCat bills are deductible expenses protects real cash margins significantly better. Confirm structure with a Turkish CPA (*Mali Müşavir*).

### 2.3 Exact AI Unit Costs & Credit Weights

Grounded in live list pricing in [pricing.go](file:///home/myusuf/Projects/Gardrop/server/internal/ai/pricing.go) (`PricingVersion = "2026-12-v1"`) and model defaults in [gemini.go](file:///home/myusuf/Projects/Gardrop/server/internal/ai/gemini.go):

| Action Type | Feature Labels | Model | Nominal Unit Cost | Credit Cost | Planning COGS / Unit |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Studio Touch-Up** | `touch_up`, `wardrobe_fit_touch_up` | `gemini-3.1-flash-lite-image` | ~$0.034 / image | **1 Kredi** | **$0.038** *(+~12% retry & `check_studio` buffer)* |
| **Mannequin Lookbook** | `mannequin`, `wardrobe_fit_mannequin` | `gemini-3.1-flash-image` | ~$0.067 / image | **2 Kredi** | **$0.076** (`$0.038 / Kredi`, exact 2:1 ratio) |
| **All Text & Vision AI** | `auto_tag`, `scrape_wishlist`, `extract_colors`, `check_studio`, `outfit_chat`, `voice_session`, `critique_outfit`, `name_outfit`, `wardrobe_fit_check`, `recreate_outfit`, `style_dna`, `wardrobe_gaps`, `audit_wardrobe`, `organize_folders`, `backfill_missing` | `gemini-3.5-flash-lite` (`$0.30/1M in`, `$2.50/1M out`) | ~$0.0005 – $0.003 / call | **0 Kredi** *(fair-use quota)* | ~$0.02–$0.06/mo (Free) · ~$0.10–$0.45/mo (Plus cap) |

### 2.4 Tier Matrix

#### A. Plans Overview

| Tier | Credits | Image Auto-Tag & URL-to-Item (`auto_tag` + `scrape_wishlist`) | Other Text / Vision AI (Fair-Use) | Bulk & Wardrobe-Wide AI | Global Price | Türkiye Price | TR Discount |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Free** | **6 one-time drip-unlocked** Welcome Credits: **2** on signup + **4** bonus upon saving 3rd item *(max `$0.23` trial COGS)* | **10 free fills / month** (`0 Kredi`, `~$0.02` COGS/mo) · Manual adding unlimited · **Complimentary paired `auto_tag`** when paying 1 Kredi for `Stüdyo + AI Doldur` | `extract_colors`: **10/mo** · `stylist_chat`: **15/mo** (5/day) · `fit_check` + `recreate_outfit`: **5/mo** *(total max `< $0.06/mo`)* | **Locked to Ruella Plus** (`Toplu Fotoğraf Ekle`, Batch Mannequins, `backfill_missing`, `style_dna`, `wardrobe_gaps`, `audit_wardrobe`, `organize_folders`) | **$0** | **₺0** | — |
| **Ruella Plus (Monthly)** | **30 Credits / month** *(resets monthly; optional rollover capped at **+10 Credits**)* | **300 / month** *(50/day soft fair-use cap)* | `extract_colors`: **300/mo** · `stylist_chat` + `fit_check`: **300/mo** (30/day) *(invisible to humans)* | **Unlocked:** `Toplu Fotoğraf Ekle` (upfront Credit preview w/ Studio toggle ON), Batch Mannequins (preview), `backfill_missing` (100 items/mo), analysis tools (10/mo each) | **$5.99 / mo** | **₺179,99 / mo** *(~$3.49)* | **~42% off** |
| **Ruella Plus (Annual)** | **30 Credits / month** *(360 / yr; same +10 rollover cap)* | Same as Plus Monthly | Same as Plus Monthly | Same as Plus Monthly | **$49.99 / yr** *($4.17/mo, 30% off)* | **₺1.599,99 / yr** *(₺133,33/mo, 26% off TR mo)* | **~38% off** |

> **Why NO 7-Day Free Trial on Plus?** Attaching a 7-day trial to Plus lets users burn all 30 Credits (`$1.14` COGS) in ten minutes and cancel on Day 1. The **Free tier + 6 drip-unlocked Welcome Credits** (`$0.23` max CAC, requiring 3 saved items to unlock the remaining 4) *is* the trial — users experience the magic without opening a burn-and-cancel loophole.

#### B. Non-Expiring Credit Packs *(Available to BOTH Free & Plus Users)*

| Pack | Product ID | What It Covers | Global Price | Türkiye Price | TR Unit Price | TR Discount |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Mini Pack (20 Credits)** | `ruella_credits_20` | 20 Studio or 10 Mannequins | **$2.99** | **₺99,99** *(~$1.94)* | ₺5,00 / Kredi | **35% off** |
| **Atelier Pack (60 Credits)** | `ruella_credits_60` | 60 Studio or 30 Mannequins | **$6.99** | **₺269,99** *(~$5.23)* | ₺4,50 / Kredi | **25% off** |
| **Closet Pack (150 Credits)** | `ruella_credits_150` | Full closet digitization | **$14.99** | **₺599,99** *(~$11.63)* | ₺4,00 / Kredi | **22% off** |

> **Why Türkiye gets ~42% off Plus but ~22–35% off Credit Packs:** Typical subscribers burn ~45–55% of monthly credits, leaving generous headroom for hometown pricing on Plus (~one coffee/month in Turkey). Bulk Credit Packs never expire and are typically burned to ~100% against a USD Vertex AI bill — discounting the 150-Credit pack by 45% would erase profit after 20% KDV + 15% store commission.

#### C. Locked User-Facing Rules for Item Entry & Bulk Upload

1. **Free Image Auto-Tag / URL-to-Item (`auto_tag` + `scrape_wishlist`):** **10 free fills / month** (`0 Kredi`, `~$0.02` COGS). Manual item entry stays **unlimited** forever.
2. **Paired `auto_tag` Fairness Rule:** When a user chooses **`Stüdyo + AI Doldur · 1 Kredi`**, the server returns a short-lived signed `touchUpToken` scoped to that owner and image path (10-minute TTL). Passing it to `/api/ai/auto-tag` includes that paired `auto_tag` **complimentary** (does **not** decrement the 10/mo Free quota), so Credit-Pack buyers never get blocked after paying 1 Credit for Studio.
3. **Studio Touch-Up (`touch_up`):** Always billed at **1 Kredi** — clearly labeled on **`Stüdyo + AI Doldur · 1 Kredi`** and **`Sadece Stüdyo · 1 Kredi`** in [add_item_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/add_item/add_item_screen.dart). Free users spend their **6 drip-unlocked Welcome Credits** (2 on signup + 4 on 3rd saved item) or any purchased Credit Pack.
4. **Bulk Upload (`Toplu Fotoğraf Ekle`):** **Gated to Ruella Plus**. When the `AI Stüdyo Fotoğrafı Uygula` toggle is **ON**, picking `N` photos opens an **upfront Credit preview sheet** *before* uploading or charging anything (`N × 1 Kredi = N Kredi`, offering full run, partial run up to available balance `B`, Studio-off `0 Kredi` fallback, or Credit Pack top-up).

#### D. Hidden `Ruella Unlimited` Tier *(Server-Only, Invisible to Regular Users)*

- Controlled strictly by `UNLIMITED_USERS` (comma-separated Firebase UIDs on Cloud Run; currently Yusuf `IiwHRHmA4hZzKnlxrbSCzBOXimF2` and Yusra `TDlVEhOrIMMxrsXvU7Nh0IIxC1b2`).
- Regular Free/Plus users **never** see any mention of `Unlimited` in `RuellaPlusSheet`, `CreditPacksSheet`, or `SettingsScreen`.
- Bypasses all credit deductions, fair-use quotas, Plus gates, concurrency locks, and the daily budget circuit breaker while **still logging exact Vertex AI costs** in `ai_usage_events`. Excluded from `totalCreditLiabilityCount` / `creditLiabilityUsd`.
- On mobile, Unlimited accounts hide `1 Kredi` / `2 Kredi` pills, skip Bulk Upload & Batch Mannequin credit math previews, and show a calm **`Ruella Unlimited · Sınırsız`** row in Settings.

### 2.5 Worst-Case Margin Proof Table

Conservative planning COGS at **100% burn**:
- Plus Monthly: `30 × $0.038 = $1.14` + heavy human chat `$0.15` = **`$1.29 / mo`** (typical 50% burn + normal chat: **`$0.62 / mo`**).
- Plus Annual: worst-case **`$15.48 / yr`** (`$1.29 / mo`); typical **`$7.44 / yr`** (`$0.62 / mo`).
- Credit Packs (100% burn): 20 cr = **`$0.76`**, 60 cr = **`$2.28`**, 150 cr = **`$5.70`**.

| Product & Market | Sticker | Net USD *(after VAT/KDV + 15%)* | Worst-Case Profit *(100% burn)* | Typical Profit *(~50% Plus burn)* | FX Stress Test *(USD/TRY = 60)* |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Plus Monthly — US** | `$5.99` | `$5.09` | **+$3.80 (75%)** | **+$4.47 (88%)** | — |
| **Plus Monthly — EU/UK** | `$5.99` eq. | `$4.24` | **+$2.95 (70%)** | **+$3.62 (85%)** | — |
| **Plus Monthly — TR** | `₺179,99` | `$2.47` | **+$1.18 (48%)** | **+$1.85 (75%)** | Net `$2.12` → **+$0.83 (39%)** |
| **Plus Annual — US** | `$49.99/yr` | `$42.49/yr` (`$3.54/mo`) | **+$2.25/mo (64%)** | **+$2.92/mo (82%)** | — |
| **Plus Annual — EU/UK** | `$49.99/yr` eq. | `$35.41/yr` (`$2.95/mo`) | **+$1.66/mo (56%)** | **+$2.33/mo (79%)** | — |
| **Plus Annual — TR** | `₺1.599,99/yr` | `$21.96/yr` (`$1.83/mo`) | **+$6.48/yr (30%)** | **+$14.52/yr (66%)** | Net `$18.89/yr` → **+$3.41/yr (18%)** *(upfront USD)* |
| **20 Credits — US** | `$2.99` | `$2.54` | **+$1.78 (70%)** | Same (100% burn) | — |
| **20 Credits — TR** | `₺99,99` | `$1.37` | **+$0.61 (45%)** | Same (100% burn) | Net `$1.18` → **+$0.42 (36%)** |
| **60 Credits — US** | `$6.99` | `$5.94` | **+$3.66 (62%)** | Same (100% burn) | — |
| **60 Credits — TR** | `₺269,99` | `$3.71` | **+$1.43 (39%)** | Same (100% burn) | Net `$3.19` → **+$0.91 (29%)** |
| **150 Credits — US** | `$14.99` | `$12.74` | **+$7.04 (55%)** | Same (100% burn) | — |
| **150 Credits — TR** | `₺599,99` | `$8.24` | **+$2.54 (31%)** | Same (100% burn) | Net `$7.08` → **+$1.38 (19%)** |

Every single cell remains cash-flow positive even at 100% burn, after 20% KDV + 15% store fees, and even if USD/TRY depreciates ~16% from `51.6` to `60.0`.

### 2.6 Complete 19-Endpoint `/api/ai/*` Gating Matrix

Covers **every** AI route currently registered in [server/cmd/server/main.go](file:///home/myusuf/Projects/Gardrop/server/cmd/server/main.go):

| # | Route | Feature Label | Model | Credits | Quota Bucket | Free Limit | Plus Limit | Error Code |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `POST /api/ai/auto-tag` | `auto_tag` | `3.5-flash-lite` | **0** *(free w/ `touchUpToken`)* | `auto_fill` | 10 / mo *(shared w/ #2)* | 300 / mo (50/day) | `429 quota_exceeded` |
| 2 | `POST /api/ai/scrape-wishlist` | `scrape_wishlist` | `3.5-flash-lite` | **0** | `auto_fill` | 10 / mo *(shared w/ #1)* | 300 / mo (50/day) | `429 quota_exceeded` |
| 3 | `POST /api/ai/extract-colors` | `extract_colors` | `3.5-flash-lite` | **0** | `extract_colors` | 10 / mo | 300 / mo (50/day) | `429 quota_exceeded` |
| 4 | `POST /api/ai/check-studio` | `check_studio` | `3.5-flash-lite` | **0** | *(rate limit only)* | 20 / day | 100 / day | `429 quota_exceeded` |
| 5 | `POST /api/ai/outfit-chat` | `outfit_chat` | `3.5-flash-lite` | **0** | `stylist_chat` | 15 / mo (5/day, shared #5–#8) | 300 / mo (30/day, shared #5–#10) | `429 quota_exceeded` |
| 6 | `POST /api/ai/voice-session` | `voice_session` | `3.5-flash-lite` | **0** | `stylist_chat` | *(shared)* | *(shared)* | `429 quota_exceeded` |
| 7 | `POST /api/ai/critique-outfit` | `critique_outfit` | `3.5-flash-lite` | **0** | `stylist_chat` | *(shared)* | *(shared)* | `429 quota_exceeded` |
| 8 | `POST /api/ai/name-outfit` | `name_outfit` | `3.5-flash-lite` | **0** | `stylist_chat` | *(shared)* | *(shared)* | `429 quota_exceeded` |
| 9 | `POST /api/ai/recreate-outfit` | `recreate_outfit` | `3.5-flash-lite` | **0** | `fit_check` | 5 / mo (shared #9–#10) | *(shared in 300/mo stylist)* | `429 quota_exceeded` |
| 10 | `POST /api/ai/evaluate-addition` | `wardrobe_fit_check` | `3.5-flash-lite` (LOW thinking) | **0** | `fit_check` | 5 / mo (shared #9–#10) | *(shared in 300/mo stylist)* | `429 quota_exceeded` |
| 11 | `POST /api/ai/touch-up` | `touch_up` | `3.1-flash-lite-image` | **1 Kredi** | — | Balance only | Balance only | `402 insufficient_credits` |
| 12 | `POST /api/ai/evaluate-addition/touch-up` | `wardrobe_fit_touch_up` | `3.1-flash-lite-image` | **1 Kredi** | — | Balance only | Balance only | `402 insufficient_credits` |
| 13 | `POST /api/ai/mannequin` | `mannequin` | `3.1-flash-image` | **2 Kredi** | — | Balance only | Balance only | `402 insufficient_credits` |
| 14 | `POST /api/ai/evaluate-addition/mannequin` | `wardrobe_fit_mannequin` | `3.1-flash-image` | **2 Kredi** | — | Balance only | Balance only | `402 insufficient_credits` |
| 15 | `POST /api/ai/backfill-missing` | `backfill_missing` | `3.5-flash-lite` | **0** | `backfill_items` | **Locked (Plus)** | 100 items / mo *(batch clamped)* | `403 plus_required` / `429` |
| 16 | `POST /api/ai/style-dna` | `style_dna` | `3.5-flash-lite` | **0** | `wardrobe_analysis` | **Locked (Plus)** | 10 / mo *(per tool)* | `403 plus_required` / `429` |
| 17 | `POST /api/ai/wardrobe-gaps` | `wardrobe_gaps` | `3.5-flash-lite` | **0** | `wardrobe_analysis` | **Locked (Plus)** | 10 / mo *(per tool)* | `403 plus_required` / `429` |
| 18 | `POST /api/ai/audit-wardrobe` | `audit_wardrobe` | `3.5-flash-lite` | **0** | `wardrobe_analysis` | **Locked (Plus)** | 10 / mo *(per tool)* | `403 plus_required` / `429` |
| 19 | `POST /api/ai/organize-folders` | `organize_folders` | `3.5-flash-lite` | **0** | `wardrobe_analysis` | **Locked (Plus)** | 10 / mo *(per tool)* | `403 plus_required` / `429` |

*(Plus-only UI gates without a dedicated backend route: **Bulk Upload (`Toplu Fotoğraf Ekle`)** and **Settings Batch Mannequins (`_runBatchMannequins`)** — both enforce `isPlus` in Flutter and rely on `402` per-item billing on the backend.)*

### 2.7 Seven Anti-Abuse & Loss-Prevention Guards

1. **No Day-1 Full-Credit Free Trial:** Welcome Credits (`2` + `4` drip) cap trial CAC at `$0.23` and require real wardrobe activation (saving 3 items) before unlocking the remaining 4.
2. **Stop the `DELETE /api/account` Infinite-Credit Loop:** Before deleting user rows in [account.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/account.go), persist salted SHA-256 hashes of the user's verified `email` and Firebase `uid`/provider subject inside `welcome_grant_claims`. Re-registering with the same Google or Apple account grants **0** new Welcome Credits.
3. **Atomic Reserve → Call Gemini → Commit / Refund:** Reserve inside a `BEGIN IMMEDIATE` transaction (draining `monthly_credits` **first**, preserving non-expiring `pack_credits`). Guard image endpoints with a per-user concurrency mutex (`1` active generation at a time) to kill double-tap race exploits. Refund automatically if Gemini errors or safety-blocks, with an hourly failed-attempt cap (e.g., max 10 refunded image failures/hr/user) to prevent abusive prompt spamming.
4. **Quiet Fair-Use Ceilings on All Unmetered AI:** Especially protects `backfill_missing` (which runs up to 20 vision calls per HTTP request in [ai.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/ai.go)) and `wardrobe_fit_check` (LOW thinking in [ai_evaluate.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/ai_evaluate.go)).
5. **Store Refund & Chargeback Clawback:** RevenueCat `REFUND` / `EXPIRATION` webhooks revoke unspent credits immediately (`store_refund_clawback`, floored at 0 + flag repeat refunders). Enable **Apple's Consumption API** via RevenueCat so Apple receives `FULLY_CONSUMED` data before granting fraudulent refunds on already-spent Credits.
6. **Cross-Region Arbitrage Immunity:** Even users purchasing on the Türkiye storefront yield **31–48% gross margin at 100% burn**. Review TRY store prices quarterly if USD/TRY shifts **>12–15%** (e.g., crosses `58–60 TRY/$`).
7. **Global Daily Budget Circuit Breaker:** Query today's total spend from `ai_usage_events`. If spend crosses `DAILY_AI_BUDGET_USD` (default e.g. `$25/day` in beta, configurable via Cloud Run env), automatically pause Free-tier image generation and log a high-severity alert for `/admin`.

---

## 3. Phase 0 — Store Enrollment, SKUs & RevenueCat Setup (`[Manual]`)

- [x] `[Manual]` Enroll in **Apple App Store Small Business Program (15%)** under Yusuf's own Apple Developer Organization (NOT Meditox LLC). *(Confirmed enrolled by Yusuf.)*
- [x] `[Manual]` Confirm **Google Play 15% Reduced Service Fee Tier** under Yusuf's own Play Console account (applies to Account Group). *(Confirmed active by Yusuf.)*
- [x] `[CLI/Agent]` **App Store Connect (`app_id: 6853576351`, `app.ruella.mobile`)** — provisioned via [provision_stores.py](file:///home/myusuf/Projects/Gardrop/tools/provision_stores.py) across 175 territories with `en-US` + `tr` localizations, **no free trial**, and exact `.99` TRY overrides:
  - Subscription Group: **`Ruella Plus`** (`22776489`)
  - Auto-renewable subscription: `ruella_plus_monthly` (`6853592807`, **`$5.99`** US / **`₺179,99`** TR)
  - Auto-renewable subscription: `ruella_plus_annual` (`6853593277`, **`$49.99`** US / **`₺1.599,99`** TR)
  - Consumable IAP: `ruella_credits_20` (`6853593573`, **`$2.99`** US / **`₺99,99`** TR)
  - Consumable IAP: `ruella_credits_60` (`6853593616`, **`$6.99`** US / **`₺269,99`** TR)
  - Consumable IAP: `ruella_credits_150` (`6853594220`, **`$14.99`** US / **`₺599,99`** TR)
- [x] `[CLI/Agent]` **Google Play Console (`app.ruella.mobile`, region version `2026/01`)** — **5/5 SKUs live & `ACTIVE` across 174 regions** after uploading signed AAB **`1.0.0 (1)`** to Internal Testing (`draft`) via Fastlane:
  - [x] `ruella_plus_monthly` (base plan `monthly` → `ruella_plus_monthly:monthly`, **`ACTIVE`**, **`$5.99`** US / **`₺179,99`** TR)
  - [x] `ruella_plus_annual` (base plan `annual` → `ruella_plus_annual:annual`, **`ACTIVE`**, **`$49.99`** US / **`₺1.599,99`** TR)
  - [x] `ruella_credits_20` (purchase option `default`, **`ACTIVE`**, **`$2.99`** US / **`₺99,99`** TR)
  - [x] `ruella_credits_60` (purchase option `default`, **`ACTIVE`**, **`$6.99`** US / **`₺269,99`** TR)
  - [x] `ruella_credits_150` (purchase option `default`, **`ACTIVE`**, **`$14.99`** US / **`₺599,99`** TR)
- [ ] `[Manual]` In **both** stores, disable automatic FX price tier updates for Türkiye only if you want crisp `.99` psychological pricing (`₺179,99`, `₺1.599,99`, `₺99,99`, `₺269,99`, `₺599,99`), and add a quarterly FX reminder.
- [x] `[CLI/Agent]` **RevenueCat Project `Ruella` (`proj34088218`)** *(free up to `$2,500` MTR)*:
  - Apps created: Play Store **`app7c0f60a6dc`** (`goog_FUOJypIgDdTpDsNPFdLnMFvKYeD`) · App Store **`app21ddbd847f`** (`appl_xrxYQVpJBIkgXpxAppodOMRsXKK`).
  - All 10 products created (Play colon-suffix IDs `ruella_plus_monthly:monthly`, `ruella_plus_annual:annual`, plus 3 Play consumables & 5 App Store SKUs).
  - Entitlement **`ruella_plus`** (`entl2291dd5cbb`) linked **only** to the 4 store subscriptions (plus 2 pre-existing Test Store subs) — zero credit packs attached.
  - Default Offering (`ofrngc71977bf99`, `is_current: true`) populated with all 5 packages: `$rc_monthly` (`pkge1112070ad3`), `$rc_annual` (`pkge66f312df52`), `credits_20` (`pkge0307281e47`), `credits_60` (`pkge5f302ca8ef`), `credits_150` (`pkge5a9eec5987`).
  - Webhook integration **`whintgrb6342cfe0f8242a28796ce40ebb6bf50`** (`active`) → `https://ruella-api-lcja37oraa-ew.a.run.app/api/webhooks/revenuecat` *(update to `https://api.ruella.app/api/webhooks/revenuecat` during domain cutover)*; `REVENUECAT_WEBHOOK_SECRET` deployed to Cloud Run `ruella-api` revision **`ruella-api-00008-jn7`** (built from `Dockerfile.cloudrun`, local copy `chmod 600` at `~/.config/ruella/revenuecat-webhook.secret`).
- [ ] `[Manual]` RevenueCat Dashboard & Store UI-only clicks:
  - Upload Play Service Account JSON (`~/.config/ruella/play-publisher-key.json`) in **Ruella Android** settings & paste RTDN topic `projects/ruella-prod/topics/ruella-play-rtdn` in Play Console (`Monetize with Play → Monetization setup` — now unlocked after uploading AAB `1.0.0 (1)`).
  - Upload Apple In-App Purchase Key (`9GA6HJJS27`, issuer `7b7cefed-56e0-4e63-b069-c89ea49b2407`, `~/.appstoreconnect/SubscriptionKey_9GA6HJJS27.p8`) + ASC API Key (`66Z864RBJ7`, `~/.appstoreconnect/AuthKey_66Z864RBJ7.p8`) in **Ruella iOS** settings, copy RevenueCat's App Store Server Notifications V2 URL into App Store Connect, and toggle **Apple Consumption API → ON** (prevents refund fraud on spent Credits).

---

## 4. Phase 1 — Backend SQLite Schema & Atomic Credit/Quota Engine (`[CLI/Agent]`)

### 4.1 Database Hardening & New Tables (`server/internal/database/database.go`)

- [x] `[CLI/Agent]` Add `PRAGMA busy_timeout=5000;` right after `PRAGMA journal_mode=WAL;` in [database.go](file:///home/myusuf/Projects/Gardrop/server/internal/database/database.go) to eliminate brief `SQLITE_BUSY` retries on concurrent login/billing bursts.
- [x] `[CLI/Agent]` Add 6 new idempotent `CREATE TABLE IF NOT EXISTS` statements inside `createTables(db)`:

```sql
CREATE TABLE IF NOT EXISTS credit_balances (
    owner TEXT PRIMARY KEY,
    monthly_credits INTEGER NOT NULL DEFAULT 0,
    monthly_cycle_end TEXT NOT NULL DEFAULT '',
    pack_credits INTEGER NOT NULL DEFAULT 0,
    welcome_stage INTEGER NOT NULL DEFAULT 0, -- 0=none, 1=signup(+2), 2=3items(+4)
    is_complimentary_plus INTEGER NOT NULL DEFAULT 0,
    updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS credit_ledger (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    owner TEXT NOT NULL,
    delta INTEGER NOT NULL,
    bucket TEXT NOT NULL, -- 'monthly' | 'pack' | 'welcome'
    reason TEXT NOT NULL, -- 'welcome_signup'|'welcome_3_items'|'plus_cycle_grant'|'pack_purchase'|'touch_up'|'wardrobe_fit_touch_up'|'mannequin'|'wardrobe_fit_mannequin'|'refund_error'|'store_refund_clawback'|'admin_grant'
    status TEXT NOT NULL DEFAULT 'committed', -- 'pending' | 'committed' | 'refunded'
    idempotency_key TEXT NOT NULL UNIQUE,
    ref_id TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_credit_ledger_owner_time ON credit_ledger(owner, created_at);

CREATE TABLE IF NOT EXISTS welcome_grant_claims (
    claim_hash TEXT PRIMARY KEY, -- HMAC/SHA-256(CLAIM_HASH_SALT + normalized_email_or_uid)
    claim_type TEXT NOT NULL,    -- 'email' | 'provider_sub'
    claimed_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS feature_usage_counters (
    owner TEXT NOT NULL,
    bucket TEXT NOT NULL,     -- 'auto_fill'|'extract_colors'|'check_studio'|'stylist_chat'|'fit_check'|'wardrobe_analysis:<feature>'|'backfill_items'
    period_key TEXT NOT NULL, -- 'YYYY-MM' or 'YYYY-MM-DD'
    count INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (owner, bucket, period_key)
);

CREATE TABLE IF NOT EXISTS subscription_entitlements (
    owner TEXT PRIMARY KEY,
    plan TEXT NOT NULL DEFAULT 'free',       -- 'free' | 'plus'
    store TEXT NOT NULL DEFAULT '',          -- 'app_store' | 'play_store' | 'admin_comp'
    product_id TEXT NOT NULL DEFAULT '',
    status TEXT NOT NULL DEFAULT 'expired',  -- 'active' | 'grace' | 'expired' | 'refunded'
    current_period_start TEXT NOT NULL DEFAULT '',
    current_period_end TEXT NOT NULL DEFAULT '',
    rc_original_app_user_id TEXT NOT NULL DEFAULT '',
    updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS billing_webhook_events (
    event_id TEXT PRIMARY KEY,
    event_type TEXT NOT NULL,
    owner TEXT NOT NULL DEFAULT '',
    processed_at TEXT NOT NULL,
    payload_json TEXT NOT NULL
);
```

### 4.2 Pure Go Billing Engine (`server/internal/billing/engine.go`)

Zero new `server/go.mod` dependencies (pure Go 1.22 stdlib, keeps `CGO_ENABLED=0` static Alpine build intact).

- [x] `[CLI/Agent]` Create `server/internal/billing/engine.go` with config env vars:
  - `BILLING_ENFORCEMENT`: `off` | `shadow` | `on` (default `shadow` during Phase 5 soak, then `on` in Phase 6).
  - `DAILY_AI_BUDGET_USD`: float circuit-breaker limit (default `25.0`).
  - `CLAIM_HASH_SALT`: secret salt for `welcome_grant_claims` (falls back to warning log if unset in dev; required in prod `on` mode).
  - `PLUS_ROLLOVER_CAP`: integer (default `10`).
- [x] `[CLI/Agent]` Implement engine methods:
  - `EnsureAccount(ctx, owner, email, providerSub)`: lazily creates `credit_balances` row; if `welcome_stage == 0` and neither `email` nor `providerSub` hash exists in `welcome_grant_claims`, grants **+2 Welcome Credits** into `pack_credits` (non-expiring starter balance) and sets `welcome_stage = 1`.
  - `MaybeUnlockWelcomeBonus(ctx, owner)`: counts non-archived `clothing_items` for `owner`; if `>= 3` and `welcome_stage == 1`, atomically grants **+4 Bonus Credits** and sets `welcome_stage = 2` (returns `unlocked bool`).
  - `GetStatus(ctx, owner)`: returns active plan (`is_complimentary_plus == 1` OR `subscription_entitlements.status IN ('active','grace')` and unexpired), credit splits, `welcomeStage`, `itemsNeededForBonus`, remaining monthly/daily quotas, and `bulkUploadAllowed`.
  - `ReserveCredits(ctx, owner, cost, reason, idempotencyKey)`: acquires per-user `sync.Mutex` / active-set slot (max 1 concurrent image gen per user), checks `CheckDailyBudget`, runs `BEGIN IMMEDIATE` transaction deducting **`monthly_credits` first** and **`pack_credits` second**, writes `pending` row(s) in `credit_ledger`. In `shadow` mode, logs `billing.shadow_would_charge` / `billing.shadow_would_block` and allows the call.
  - `CommitReservation(ctx, res)`: marks `credit_ledger` rows `committed`.
  - `RefundReservation(ctx, res)`: atomically returns exact deducted amounts to `monthly_credits` / `pack_credits`, marks ledger `refunded`, enforces hourly refund-spam guard (`<= 10/hr/user`).
  - `ConsumeQuota(ctx, owner, bucket, costCount, requiresPlus)`: verifies Plus flag (if required) and increments both monthly (`YYYY-MM`) and daily (`YYYY-MM-DD`) `feature_usage_counters` rows atomically. Returns `(allowed, remaining, limit, resetsAt, errCode)`.
  - `IssueTouchUpToken(owner, imagePath)` / `VerifyTouchUpToken(token, owner, imagePath)`: HMAC-SHA256 stateless token (10-minute TTL) letting `Stüdyo + AI Doldur` include its paired `auto_tag` free of quota charge.
  - `ApplyWebhookEvent(ctx, ev)`: idempotent via `billing_webhook_events` PK; handles `INITIAL_PURCHASE`, `RENEWAL` (resets `monthly_credits = min(monthly_credits, PLUS_ROLLOVER_CAP) + 30`), `NON_RENEWING_PURCHASE` (`+20`/`+60`/`+150` to `pack_credits`), `PRODUCT_CHANGE`, `CANCELLATION`, `EXPIRATION`, `BILLING_ISSUE`, and `REFUND` (claws back unspent credits, marks `refunded`, floored at `0`).
  - `AdminGrantCredits(ctx, owner, monthlyDelta, packDelta, setCompPlus, note)`: admin-only helper (keeps Yusuf & Yusra on complimentary Plus without fake receipts).
  - `RecordDeletionClaims(tx, uid, email)`: hashes verified `email` & `uid` with `CLAIM_HASH_SALT` and inserts into `welcome_grant_claims` (`OR IGNORE`) inside the `DeleteAccount` transaction.
- [x] `[CLI/Agent]` Write `server/internal/billing/engine_test.go` covering:
  - Drip welcome credits (`+2` signup, `+4` on 3rd item, idempotent on 4th item)
  - Delete-and-resignup yields **0** welcome credits
  - Monthly-before-pack deduction order
  - Rollover cap (`25` unused + `30` renewal → `min(25,10)+30 = 40`, not `55`)
  - Concurrent double-tap reserve returns 1 success + 1 busy/insufficient
  - Refund restores exact originating bucket (`monthly` vs `pack`)
  - `shadow` mode logs without blocking vs `on` mode returns `402`/`403`/`429`
  - Duplicate RevenueCat webhook `event_id` is a safe no-op
  - `REFUND` clawback floors balances at `0`
  - `DAILY_AI_BUDGET_USD` circuit breaker blocks Free image gen when exceeded
  - Run `cd /home/myusuf/Projects/Gardrop/server && go test -count=1 ./...`

---

## 5. Phase 2 — Backend Routes, AI Handler Gating & Webhooks (`[CLI/Agent]`)

### 5.1 New Routes (`server/cmd/server/main.go`)

- [x] `[CLI/Agent]` Wire `billing.NewEngine(db)` into `handlers.Handler` and register:
  - `GET /api/billing/status` *(authenticated)* — returns:
    ```json
    {
      "plan": "free",
      "enforcementMode": "shadow",
      "monthlyCredits": 0,
      "packCredits": 2,
      "totalCredits": 2,
      "monthlyCycleEnd": "",
      "welcomeStage": 1,
      "itemsNeededForBonus": 2,
      "bulkUploadAllowed": false,
      "quotas": {
        "autoFill": { "used": 3, "limit": 10, "remaining": 7, "resetsAt": "2027-01-01T00:00:00Z" },
        "extractColors": { "used": 0, "limit": 10, "remaining": 10, "resetsAt": "2027-01-01T00:00:00Z" },
        "stylistChat": { "used": 2, "limit": 15, "remaining": 13, "resetsAt": "2027-01-01T00:00:00Z" },
        "fitCheck": { "used": 1, "limit": 5, "remaining": 4, "resetsAt": "2027-01-01T00:00:00Z" }
      }
    }
    ```
  - `POST /api/webhooks/revenuecat` *(public route in auth middleware skip list, verified via `crypto/subtle.ConstantTimeCompare` against `Authorization: Bearer <REVENUECAT_WEBHOOK_SECRET>`)*.
  - `POST /api/admin/credits/grant` *(protected by `authmw.RequireAdmin`)*.

### 5.2 Standardized Error Payloads

- **`402 Payment Required`** (missing Credits):
  `{"error":"insufficient_credits","code":"insufficient_credits","required":1,"balance":0}`
- **`403 Forbidden`** (Plus-only feature):
  `{"error":"plus_required","code":"plus_required","feature":"bulk_upload"}`
- **`429 Too Many Requests`** (fair-use quota or concurrency lock):
  `{"error":"quota_exceeded","code":"quota_exceeded","bucket":"auto_fill","limit":10,"resetsAt":"2027-01-01T00:00:00Z"}`

### 5.3 Exact Handler Touchpoints

- [x] `[CLI/Agent]` [server/internal/handlers/ai.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/ai.go):
  - `AIAutoTag`: verify optional `touchUpToken` (bypass `auto_fill` if valid); otherwise `ConsumeQuota("auto_fill", 1, false)`.
  - `AIScrapeWishlist`: `ConsumeQuota("auto_fill", 1, false)`.
  - `AICritiqueOutfit`, `AIOutfitChat`: `ConsumeQuota("stylist_chat", 1, false)`.
  - `AIWardrobeGaps`: `ConsumeQuota("wardrobe_analysis:wardrobe_gaps", 1, true)`.
  - `AIBackfillMissing`: check Plus + clamp `batchSize` to remaining `backfill_items` quota (max 100/mo); decrement only for items actually sent to Gemini.
- [x] `[CLI/Agent]` [server/internal/handlers/ai_extra.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/ai_extra.go):
  - `AINameOutfit`, `AIVoiceSession`: `ConsumeQuota("stylist_chat", 1, false)`.
  - `AIStyleDNA`, `AIAuditWardrobe`, `AIOrganizeFolders`: Plus + `wardrobe_analysis:<feature>`.
  - `AITouchUpImage`: `ReserveCredits(1, "touch_up")` → call Gemini → `CommitReservation` (or `RefundReservation` on error). Return `touchUpToken` in JSON alongside `imagePath` so paired `auto-tag` is free.
  - `AICheckStudioPhoto`: `ConsumeQuota("check_studio", 1, false)` (daily anti-spam guard only).
  - `AIGenerateMannequin`: `ReserveCredits(2, "mannequin")` → commit/refund.
  - `AIExtractColors`: `ConsumeQuota("extract_colors", 1, false)`.
  - `AIRecreateOutfit`: `ConsumeQuota("fit_check", 1, false)`.
- [x] `[CLI/Agent]` [server/internal/handlers/ai_evaluate.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/ai_evaluate.go):
  - `AIEvaluateAddition`: `ConsumeQuota("fit_check", 1, false)`.
  - `AIEvaluateAdditionTouchUp`: `ReserveCredits(1, "wardrobe_fit_touch_up")` → commit/refund.
  - `AIEvaluateAdditionMannequin`: `ReserveCredits(2, "wardrobe_fit_mannequin")` → commit/refund.
- [x] `[CLI/Agent]` `server/internal/handlers/clothing.go`: inside `CreateClothing`, call `MaybeUnlockWelcomeBonus(owner)`; include `"welcomeBonusUnlocked": true` in response JSON when transitioning `1 → 2`.
- [x] `[CLI/Agent]` [server/internal/handlers/account.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/account.go): inside the `DeleteAccount` transaction, call `RecordDeletionClaims(tx, uid, userEmail)` **before** deleting `users`, delete `credit_balances`, `feature_usage_counters`, `subscription_entitlements`, and anonymize `credit_ledger.owner` using `anonymizeDeletedOwner(uid)`.
- [x] `[CLI/Agent]` [server/internal/handlers/login.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/login.go): enrich `/api/me` with `plan` (live entitlement status) and `totalCredits`.
- [x] `[CLI/Agent]` [server/internal/handlers/admin_usage.go](file:///home/myusuf/Projects/Gardrop/server/internal/handlers/admin_usage.go): extend `/api/admin/ai-usage` response with `activePlusUsers`, `totalCreditLiabilityCount`, `creditLiabilityUsd` (`SUM(monthly_credits + pack_credits) × 0.038`), and `complimentaryPlusUsers`.
- [x] `[CLI/Agent]` Verify `CGO_ENABLED=0 go build ./...` and `go test -count=1 ./...` pass cleanly.

---

## 6. Phase 3 — Flutter Billing Service, `BillingProvider` & Web-Safe RevenueCat SDK (`[CLI/Agent]`)

- [x] `[CLI/Agent]` Add `purchases_flutter` to [pubspec.yaml](file:///home/myusuf/Projects/Gardrop/pubspec.yaml) and run `flutter pub get`.
- [x] `[CLI/Agent]` Create `lib/services/billing_sdk*.dart` (**100% web-safe** conditional imports via `if (dart.library.io)` and `--dart-define=REVENUECAT_ANDROID_KEY=...` / `REVENUECAT_IOS_KEY=...` so `Dockerfile.cloudrun`'s `flutter build web --release` compiles without errors):
  - `configureForUser(String firebaseUid)` → `Purchases.logIn(firebaseUid)`
  - `logOut()` → `Purchases.logOut()`
  - `fetchOfferings()` → localized `Package` prices (`TRY`, `USD`, `EUR`) directly from Play Store / App Store
  - `purchaseProduct(String productId)` & `restorePurchases()` → triggers `BillingProvider.load()`
- [x] `[CLI/Agent]` Create `lib/providers/billing_provider.dart`:
  - State: `plan`, `isPlus`, `enforcementMode`, `monthlyCredits`, `packCredits`, `totalCredits`, `monthlyCycleEnd`, `welcomeStage`, `itemsNeededForBonus`, `bulkUploadAllowed`, `quotas` (`autoFillRemaining`, `stylistRemaining`, `fitCheckRemaining`, etc.), `loading`.
  - Methods: `load()`, `syncUser()`, `applyStatusMap()`, `reset()`, `maybeOf()`.
  - Register in `main.dart` and call `context.read<BillingProvider>().reset()` in [settings_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/settings/settings_screen.dart) (`_resetAllDataProviders()`), logout, and account deletion.
- [x] `[CLI/Agent]` Update [api_service.dart](file:///home/myusuf/Projects/Gardrop/lib/services/api_service.dart):
  - Add typed `BillingException` (`insufficientCredits`, `plusRequired`, `quotaExceeded`, `concurrentGeneration`, `dailyBudgetExceeded`).
  - Parse `402` / `403` / `429` / `503` JSON payloads across all AI endpoints (`touchUpImageDetailed` returns `{imagePath, touchUpToken}`, passed into `autoTagImage(path, touchUpToken: ...)`).
  - Add `getBillingStatus()`.

---

## 7. Phase 4 — Flutter Quiet-Luxury UI & User Flows (`[CLI/Agent]`)

### 7.1 Shared Billing Sheets (`lib/widgets/billing/`)

- [x] `[CLI/Agent]` `ruella_plus_sheet.dart`:
  - Editorial serif title **`Ruella Plus`**, calm ivory/charcoal card matching the Warm Atelier theme.
  - Monthly vs. Annual toggle displaying live localized prices from RevenueCat (highlights annual savings automatically).
  - Crisp feature list: **Aylık 30 Kredi**, **Toplu Fotoğraf Ekle**, **Stil DNA & Gardırop Analizi**, **Sınırsız AI Stilist** *(adil kullanım)*.
  - Required Apple Guideline 3.1.1 & 3.1.2 elements: **`Satın Alımları Geri Yükle`**, clickable `Kullanım Koşulları` & `Gizlilik Politikası` (`LegalUrls`), and concise auto-renewal disclosure text.
- [x] `[CLI/Agent]` `credit_packs_sheet.dart`:
  - Calm balance header splitting **`Aylık Kredi`** and **`Kalıcı Paket Kredisi`**.
  - 3 clean cards (**`20`**, **`60`**, **`150 Kredi`**) with live store prices and per-credit hint; note *"Paket kredilerinin süresi dolmaz."*
- [x] `[CLI/Agent]` `billing_prompt_helper.dart`:
  - Single entry point `handleBillingException(BuildContext context, Object error)`:
    - `insufficientCredits` → opens `CreditPacksSheet` (with subtle link to `RuellaPlusSheet` if Free).
    - `plusRequired` → opens `RuellaPlusSheet` with context headline for the locked feature (e.g., *"Toplu Fotoğraf Ekle"*).
    - `quotaExceeded` → calm Warm Honest SnackBar/sheet showing reset date and gentle Plus prompt.

### 7.2 Add Item Screen (`lib/screens/add_item/add_item_screen.dart`)

- [x] `[CLI/Agent]` Update inline AI bar labels:
  - Terracotta primary button: **`Stüdyo + AI Doldur`** + `CreditCostPill(1 Kredi)`
  - Chip: **`Sadece Stüdyo`** + `CreditCostPill(1 Kredi)`
  - Chip: **`Sadece Doldur`** *(0 Kredi)* and **`Linkten Otomatik Çek`** *(0 Kredi)*
- [x] `[CLI/Agent]` For Free users only, show a quiet muted caption under the AI bar when `autoFillRemaining <= 3` (*"Bu ay X ücretsiz AI doldurma hakkın kaldı · Manuel ekleme sınırsız"*).
- [x] `[CLI/Agent]` Pass `touchUpToken` from `touchUpImageDetailed` into the paired `autoTagImage` inside `_runStudioAndTag()` so `Stüdyo + AI Doldur` never eats a Free `auto_fill` slot.
- [x] `[CLI/Agent]` Refresh `BillingProvider` after Studio/Auto-Tag/URL calls and on save; if server returns `welcomeBonusUnlocked: true`, show a warm celebratory SnackBar (*"3. parçanı ekledin — +4 Hoş Geldin Kredisi açıldı!"*).

### 7.3 Bulk Upload Gate & Upfront Credit Preview (`lib/screens/home_screen.dart` & `lib/screens/add_item/bulk_upload_screen.dart`)

- [x] `[CLI/Agent]` In [home_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/home_screen.dart): add a subtle muted gold **`Plus`** badge to the **`Toplu Fotoğraf Ekle`** tile for Free users; tapping opens `RuellaPlusSheet` when enforced (Plus users navigate directly to `BulkUploadScreen`).
- [x] `[CLI/Agent]` In [bulk_upload_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/add_item/bulk_upload_screen.dart):
  - Add a defensive `isPlus` check on entry (deep-link safety fallback).
  - Update the `AI Stüdyo Fotoğrafı Uygula` `SwitchListTile` subtitle to: **`1 Kredi / fotoğraf · Bakiyen: X Kredi`**.
  - **Upfront Credit Preview Sheet** triggered right after picking `N` photos when `_applyTouchUp == true` (before `_processQueue()` uploads or charges anything):
    - If `balance >= N`: display `N fotoğraf × 1 Kredi = N Kredi` and remaining balance → **`N Kredi ile Başlat`** · **`Stüdyosuz Devam Et (0 Kredi)`** · **`Vazgeç`**.
    - If `balance < N`: display shortfall → **`İlk B Fotoğrafa Stüdyo Uygula`** *(when `B > 0`)* · **`Stüdyosuz Devam Et (0 Kredi)`** · **`Kredi Paketi Al`**.
  - **Fix error handling in `_processQueue()`:** catch `BillingException` explicitly instead of swallowing with `catch (_) {}` — stop attempting further Studio calls immediately, refresh `BillingProvider`, and notify the user calmly.

### 7.4 Remaining Studio, Mannequin & Plus-Gated Screens

- [x] `[CLI/Agent]` Label **`1 Kredi`** on `edit_item_screen.dart` (`Stüdyo Fotoğrafı Yap` + `CreditCostPill`) and `evaluate_addition_screen.dart` (`Stüdyo Temizle` + `CreditCostPill`).
- [x] `[CLI/Agent]` Label **`2 Kredi`** on `Mankende Gör` buttons in `outfit_detail_screen.dart`, `suggestion_detail_screen.dart`, `outfit_reel_screen.dart`, `evaluate_addition_screen.dart`, and `BillingException` handling in `mannequin_preview_dialog.dart`.
- [x] `[CLI/Agent]` In [settings_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/settings/settings_screen.dart):
  - Add a calm **`Ruella Plus & Krediler`** section card showing current plan, `Aylık / Paket Kredi` split, `welcome_stage` progress hint (*"X parça daha eklediğinde +4 Hoş Geldin Kredisi açılır."* when stage 1), **Kredi Paketi Al**, **Ruella Plus'a Geç / Plan Detayları**, and **Satın Alımları Geri Yükle**.
  - Gate **`_runBatchMannequins`** to Plus and add an **upfront Credit preview dialog** (`N kombin × 2 Kredi = 2N Kredi · Bakiyen: X Kredi`). Stop cleanly on `BillingException` (`402`) instead of silent `catch (_) { failed++; }`.
  - Gate `backfillMissingFields`, `auditWardrobe`, and `organizeFolders` (`outfits_screen.dart`) to Plus.
- [x] `[CLI/Agent]` In [stats_screen.dart](file:///home/myusuf/Projects/Gardrop/lib/screens/stats/stats_screen.dart): show a subtle `Plus` badge on **Stil DNA** for Free users and route `BillingException` for both **Stil DNA** and **Gardırop Eksikleri** (`wardrobe_gaps`).
- [x] `[CLI/Agent]` In `lib/screens/admin/admin_dashboard_screen.dart`: add **Abonelik & Kredi Yükümlülüğü** card (`enforcementMode`, `activePlusUsers`, `complimentaryPlusUsers`, `totalCreditLiabilityCount`, `creditLiabilityUsd`, `todaySpendUsd / dailyBudgetUsd`) next to existing per-user Vertex AI costs.
- [x] `[CLI/Agent]` Verify `flutter analyze` (0 issues), `flutter test` (`64/64` passed), and `flutter build web --release` (`✓ Built build/web`) all pass with zero regressions.

---

## 8. Phase 5 — Shadow Mode Soak, Sandbox QA & Store Review Compliance (`[Manual]` + `[CLI/Agent]`)

- [x] `[CLI/Agent]` Deploy updated `ruella-api` (`ruella-api-00005-b5n`) with **`BILLING_ENFORCEMENT=shadow`**, `DAILY_AI_BUDGET_USD=25`, `UNLIMITED_USERS`, and `CLAIM_HASH_SALT` (`REVENUECAT_WEBHOOK_SECRET` deferred until Phase 0; webhook fails closed `503`).
- [x] `[CLI/Agent]` Grant hidden `Ruella Unlimited` to Yusuf (`IiwHRHmA4hZzKnlxrbSCzBOXimF2`) and Yusra (`TDlVEhOrIMMxrsXvU7Nh0IIxC1b2`) via `UNLIMITED_USERS` startup sync.
- [ ] `[Manual]` Monitor shadow logs for 3–7 days to verify no legitimate action triggers unexpected blocks or wrong Credit counts.
- [ ] `[Manual]` Test **Google Play License Testing** + **iOS StoreKit Sandbox**:
  - Signup gives `2` Kredi; saving 3rd item unlocks `+4` Kredi.
  - Delete & re-sign up with same test account gives `0` Welcome Credits.
  - `Stüdyo + AI Doldur` charges exactly `1` Kredi and does not decrement Free `auto_fill` quota.
  - Free user reaches 10 `auto_fill` calls → blocked at #11 with `429`, manual add still works.
  - Free user taps `Toplu Fotoğraf Ekle` → sees `Ruella Plus` sheet.
  - Plus user enables Studio toggle in Bulk Upload → sees upfront Credit preview before any upload or charge.
  - Monthly renewal resets `monthly_credits` respecting `+10` rollover cap.
  - Purchasing `20` / `60` / `150` Credit Pack adds to `pack_credits`, survives monthly reset, and spends *after* `monthly_credits`.
  - Issuing a sandbox refund claws back unspent credits.
  - Double-tapping `Mankende Gör` charges only once (concurrency guard).
- [ ] `[Manual]` **App Store Review Checklist:** Restore Purchases visible (`RuellaPlusSheet` + `Settings`), Privacy Policy + Terms linked, clear subscription renewal & cancellation disclosure, zero external payment links.

---

## 9. Phase 6 — Go-Live, FX Monitoring & Graduation (`[Manual]` + `[CLI/Agent]`)

- [ ] `[CLI/Agent]` Flip Cloud Run env `BILLING_ENFORCEMENT=on` and verify `/api/billing/status` returns `"enforcementMode": "on"`.
- [ ] `[Manual]` Set a calendar reminder every **quarter** to check `USD/TRY`: if `USD/TRY` moves **>12–15%** (e.g., crosses **58–60 TRY/$**), bump Türkiye store overrides to preserve >=30% worst-case margin on Credit Packs and >=40% on Plus Monthly.
- [ ] `[Manual]` Review `/admin` weekly for the first month: track actual average burn % on Plus (target: 40–60%), Free→Plus conversion, Welcome Credit CAC, and `creditLiabilityUsd`.
- [ ] `[CLI/Agent]` When active concurrency approaches Stage-2 Postgres graduation trigger (see [AUTH_INFRA_PLAN.md](file:///home/myusuf/Projects/Gardrop/docs/AUTH_INFRA_PLAN.md)), migrate all 6 billing tables alongside core wardrobe tables with `SELECT ... FOR UPDATE` row locks replacing SQLite `BEGIN IMMEDIATE`.
