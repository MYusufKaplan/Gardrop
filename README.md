# Ruella 👗

Ruella is a digital wardrobe for iOS, Android, and the web, available in English and Turkish. Photograph your clothes, plan outfits with pieces you own, and see how a potential purchase would work with your closet.

The Flutter app connects to a Go API. **You need an account and a network connection to load and save your wardrobe.** You can organize clothes, build outfits, and use the calendar with AI features turned off.

[Explore the boutique](https://ruella.app/atelier) · [Download for iPhone](https://apps.apple.com/app/id6853576351) · [Open the web app](https://ruella.app/app/)

## Features

- **Wardrobe** — Add photos from your camera or gallery. Tag colors, patterns, seasons, and occasions. Filter, favorite, archive, or move pieces to your wishlist.
- **Outfits** — Build a look by hand or pin a piece and get suggestions. Filter by season or occasion, include a headscarf in modest mode, and rate or schedule your favorite looks.
- **Shopping** — Use *Will This Fit My Closet?* to spot similar items and try a potential purchase in outfits before saving it.
- **Styling** — Get AI help with garment tags, studio photos, mannequin previews, and outfit feedback.
- **Statistics** — Explore your color palette, most-worn pieces, wardrobe value, and cost per wear.

Ruella has a free plan, an optional Ruella Plus subscription, and credit packs for image generation. See the [billing plan](docs/MONETIZATION_PLAN.md) for feature limits.

## How scoring works

**Outfit scores** are calculated in Flutter. The [outfit generator](lib/services/outfit_suggestion_service.dart) builds combinations from eligible pieces. The [scoring formula](lib/services/outfit_scoring_service.dart) weighs eight factors before blending in learned preferences when enough ratings are available.

| Factor | Base weight |
| --- | ---: |
| [Color harmony](lib/services/color_harmony_service.dart) | 30% |
| Color proportions (inspired by 60–30–10) | 13% |
| Formality | 13% |
| Pattern balance | 11% |
| Silhouette | 10% |
| Fabric | 8% |
| Seasonal color fit | 8% |
| Elongation | 7% |

**Will This Fit My Closet?** gives a separate shopping verdict. The [Go API](server/internal/handlers/ai_evaluate.go) sends Gemini the candidate photo, a wardrobe summary, and up to eight saved favorites or highly rated outfits when available. Gemini returns the overall fit score, reasoning, and suggested looks. The server checks the combinations and removes duplicates.

The [Flutter screen](lib/screens/wardrobe/evaluate_addition_screen.dart) then pins the candidate temporarily and generates up to 20 looks locally. Outfit cards in both the AI and Algorithm tabs use the same eight-factor formula. Checking an item leaves your saved wardrobe unchanged.

## Data and privacy

- Production uses Firebase Authentication. The Go server stores wardrobe records in SQLite and uploads as separate files. Both live on a Google Cloud Storage mount in production.
- The app asks permission to send relevant photos, style notes, and requests to Gemini through Vertex AI. Change this under **Settings → AI Data Permission**.
- Settings also lets you export and import clothing and outfit records as JSON. See the [privacy policy](site/privacy.html) and [account deletion instructions](site/delete-account.html).

## Getting started

### Run the web app locally

Use Flutter with Dart `^3.11.3`, Go 1.22 or later, Node 22.13 or later, npm, Make and OpenSSL. Run these commands from the repository root in Bash. The web target builds both the landing page and Flutter.

```bash
touch .env
flutter pub get
make web
```

Flutter bundles `.env` with the client. Keep it empty for same-origin web builds or set only a public `API_URL`. Keep credentials and API keys in the server environment.

Start the Go server with a temporary local login. This development mode lets you try the web app without configuring Firebase or Gemini.

```bash
cd server
dev_password="$(openssl rand -hex 16)"
printf 'Local login for dev is %s\n' "$dev_password"
AUTH_MODE=legacy AUTH_CREDS="[{\"user\":\"dev\",\"pass\":\"$dev_password\"}]" \
  LANDING_DIR=../landing/dist WEB_DIR=../build/web SITE_DIR=../site go run ./cmd/server
```

Open the [public landing page](http://localhost:10180/) or [web app](http://localhost:10180/app/). Sign in as `dev` with the printed password. The server writes to `server/data/` and `server/uploads/` by default. Keep test data out of commits. For optional local AI features, set `GEMINI_API_KEY` in the server environment before starting it.

### Run checks

From the repository root, run the Flutter and Go checks separately.

```bash
flutter analyze
flutter test
(cd server && go test ./...)
```

## Project map

| Path | Contents |
| --- | --- |
| [lib/](lib/) | Flutter screens, Provider state, services, and English and Turkish translations |
| [server/](server/) | Go API, authentication, database, AI integrations, and billing |
| [site/](site/) | Public privacy, terms, and account deletion pages |
| [docs/BRAND.md](docs/BRAND.md) | Visual design and product voice |
| [landing/](landing/README.md) | Run the bilingual intro locally, preview the boutique and export a review film |
| [docs/LANDING_PAGE_PLAN.md](docs/LANDING_PAGE_PLAN.md) | Art direction, shot list, boutique design and rollout plan |
| [docs/INFRA.md](docs/INFRA.md) | Cloud Run, Firebase, storage, and domain configuration |
| [docs/IOS_HANDOFF.md](docs/IOS_HANDOFF.md) | iOS setup and release steps |

## License

MIT
