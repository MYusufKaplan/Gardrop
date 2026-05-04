# Gardırop 👗

A fully offline virtual wardrobe app for iOS. Photograph your clothes, organize them, and let the app suggest color-harmonious outfit combinations using real color theory.

Built for a single user — no accounts, no servers, no subscriptions. Everything stays on the phone.

## Features

**Wardrobe Management**
- Add clothes via camera or gallery with crop support
- Categorize: tops, bottoms, dresses, outerwear, shoes, bags, accessories, headscarves, sportswear
- Tag with multiple colors (hex-accurate), patterns, seasons, and occasions
- Custom colors via hex picker, custom patterns
- Search, filter by category, favorites, archive

**Outfit Combinations**
- Create outfits by selecting pieces from your wardrobe
- Collage/mood board visualization of combinations
- Rate outfits, track wear count, add notes
- Edit outfits anytime

**Smart Outfit Suggestions (Akıllı Öneri)**
- Color harmony scoring based on HSL color wheel theory
- Neutral detection (black, white, gray, beige, navy, denim)
- Earth tone clustering
- Clash zone penalty (46-104° hue difference)
- Saturation similarity + lightness contrast bonuses
- Dominance weighting (first color = primary)
- Season and occasion filtering
- Tesettür (hijabi) mode — requires headscarf in every suggestion
- Exclude specific items from suggestions
- Infinite scroll — keeps generating until all combinations exhausted

**Statistics**
- Category and color distribution
- Most/least worn items
- Total wardrobe value
- Cost per wear potential

**Data & Privacy**
- 100% offline — zero network calls in normal use
- SQLite local database
- JSON backup export via share sheet
- No analytics, no tracking, no telemetry

## Screenshots

*Coming soon*

## Tech Stack

- **Flutter** (Dart)
- **SQLite** via sqflite — local database
- **Provider** — state management
- **image_picker** + **image_cropper** — photo capture
- **flex_color_picker** — custom color selection
- **flutter_dotenv** — environment configuration

## Getting Started

### Prerequisites

- Flutter SDK 3.11+
- Xcode 16+ (for iOS)
- A physical iPhone or iOS Simulator

### Setup

```bash
# Clone
git clone https://github.com/YOUR_USERNAME/gardrop.git
cd gardrop

# Install dependencies
flutter pub get

# Create environment file
cp .env.example .env
# Edit .env and add your Pexels API key (only needed for seed data)
```

### Run

```bash
# On simulator
make run

# On physical device (USB)
make device-run

# Release build on device
make device-release
```

### Seed Test Data

The app includes a seed function that populates the wardrobe with ~52 clothing items and 12 outfits using real photos from Pexels.

1. Get a free API key at [pexels.com/api](https://www.pexels.com/api/)
2. Add it to `.env`: `PEXELS_API_KEY=your_key_here`
3. In the app: Ayarlar → Test Verisi Yükle

Without the API key, seed data will use colored placeholder images.

## Project Structure

```
lib/
├── main.dart                          — Entry point, theme, providers
├── constants/
│   ├── categories.dart                — Categories, seasons, occasions (Turkish)
│   └── colors.dart                    — Built-in color palette
├── models/
│   ├── clothing_item.dart             — Clothing item + ClothingColor model
│   ├── outfit.dart                    — Outfit/combination model
│   └── calendar_entry.dart            — Calendar planning model
├── providers/
│   ├── wardrobe_provider.dart         — Wardrobe state management
│   ├── outfit_provider.dart           — Outfit state + filtering
│   └── custom_tags_provider.dart      — User-added colors & patterns
├── services/
│   ├── database_service.dart          — SQLite database layer
│   ├── image_service.dart             — Camera/gallery + crop
│   ├── backup_service.dart            — JSON export
│   ├── seed_service.dart              — Test data generator (Pexels images)
│   ├── color_harmony_service.dart     — HSL color theory engine
│   └── outfit_suggestion_service.dart — Smart combination generator
├── widgets/
│   ├── outfit_collage.dart            — Mood board layout widget
│   ├── color_picker_chips.dart        — Color selection with hex picker
│   └── pattern_chips.dart             — Pattern selection with custom add
└── screens/
    ├── home_screen.dart               — Bottom navigation
    ├── wardrobe/                      — Wardrobe grid, detail, edit
    ├── add_item/                      — Add new clothing item
    ├── outfits/                       — Outfit list, detail, create, edit, smart suggest
    ├── stats/                         — Statistics dashboard
    └── settings/                      — Settings, backup, seed
```

## Color Harmony Algorithm

The suggestion engine implements a full color theory scoring system:

1. **Hex → HSL conversion** for all clothing colors
2. **Neutral detection** — grays, blacks, whites, beige, navy, denim auto-detected as universal matches
3. **Earth tone clustering** — warm muted colors scored as a group
4. **Harmony classification** based on hue difference:
   - Monochromatic (0-15°): 1.0
   - Analogous (16-45°): 0.9
   - Complementary (166-180°): 0.8
   - Split-complementary (136-165°): 0.7
   - Triadic (105-135°): 0.6
   - Clash zone (46-104°): 0.0
5. **Saturation similarity bonus** (up to +0.2)
6. **Lightness contrast bonus** (up to +0.2)
7. **Dominance weighting** — first color per item weighted 2x
8. **Weakest-link penalty** — one clashing pair drags down the whole outfit

See [docs/combination-suggestion-spec.md](docs/combination-suggestion-spec.md) for the full specification.

## Language

The entire UI is in **Turkish** — designed for a single Turkish-speaking user.

## License

MIT
