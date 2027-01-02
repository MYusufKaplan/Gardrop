# Ruella Brand Guide (`ruella.app`)

## Positioning

> **Quiet Luxury on the eyes, Warm Honest Best Friend in the voice.**

Ruella is a calm, private, elevated personal closet and styling studio worth paying for.

- **Primary audience:** Women aged 20–40 (everyday, professional, and modest/tesettür wardrobes).
- **Inclusive by default:** Men's mode and broader wardrobes feel completely natural and never out of place. Avoid girly-pop, pastel-pink, or teenage aesthetics.

---

## Visual Direction — *Gallery First* (Editorial Closet)

Clothes are always the hero. Instead of uniform rounded SaaS cards, Ruella uses tailored `6px` framed gallery prints, crisp `1px` warm stone hairline rules, dramatic matte Espresso (`#1A1918`) editorial folio spreads, a proportional Color DNA silk ribbon, and a floating frosted-glass navigation dock so garments glide visually behind the chrome.

### Color Palette

| Role | Light Token (`#hex`) | Dark Token (`#hex`) | Usage |
| --- | --- | --- | --- |
| Canvas | `lightCanvas` (`#FAF8F4`) | `darkCanvas` (`#141312`) | Warm parchment & charcoal backdrop |
| Card | `lightCard` (`#FFFFFF`) | `darkCard` (`#1D1B18`) | Sheets & occasional elevated surfaces |
| Studio Well | `lightStudioWell` (`#ECE7DE`) | `darkStudioWell` (`#25221E`) | `6px` framed garment & outfit wells |
| Subtle | `lightSubtle` (`#F2EEE7`) | `darkSubtle` (`#2A2622`) | Full-bleed tonal linen bands |
| Border / Hairline | `lightBorder` (`#E2DDD3`) | `darkBorder` (`#2F2B26`) | Full-bleed `1px` editorial rules |
| Ink / Primary | `lightInk` (`#1A1918`) | `darkIvory` (`#F5F3EF`) | Primary text, structural controls, Espresso folios |
| Espresso Folio | `espressoSurface` (`#1A1918`) | `darkEspressoSurface` (`#201D1A`) | Dramatic Stil DNA, Voice Stylist & Login cover spreads |
| **AI Accent (Terracotta)** | `lightAccent` (`#B5654D`) | `darkAccent` (`#D4846A`) | **AI companion moments** (Voice Stylist, "Dolabıma Yakışır mı?", Smart Suggest, editorial rules & action links) |
| Accent Secondary (Gold) | `lightGold` (`#A68A5B`) | `darkGold` (`#C2A679`) | Espresso folio eyebrows & understated highlights |
| Muted | `lightMuted` (`#6C665E`) | `darkMuted` (`#A29B92`) | Secondary captions & metadata |
| Success (Sage) | `lightSuccess` (`#4F7A5B`) | `darkSuccess` (`#7DAE8A`) | High harmony scores, positive verdicts, ready states |
| Warning (Ochre) | `lightWarning` (`#A67428`) | `darkWarning` (`#D9A64C`) | Mid scores, recently-worn reminders, caution hints |

### Typography

- **Editorial Serif (`Playfair Display` — Roman & *Italic*):**
  Used selectively via `GardropTypography.editorial`, `italicEditorial`, and `numericEditorial` for mastheads, greetings (*Günaydın*), Lookbook titles, Style DNA archetypes, Almanac valuations (`₺17.310`), and live harmony scores.
- **Tracked Micro-Eyebrows (`DM Mono`):**
  Used via `GardropTypography.eyebrow` for uppercase editorial labels (`DOLAP ALMANAĞI`, `STİL DİZİNİ`, `01`–`04` indices, tab counts, dates).
- **Everyday UI Sans (`Plus Jakarta Sans`):**
  Used everywhere else—garment captions, metadata, forms, chips, and chat—so daily browsing stays breezy and scannable.

### Signature Geometry & Components

- **Gallery prints:** `6px` corners (`GardropRadii.gallery`), zero borders around photos.
- **Full-bleed hairlines:** `AtelierHairlineRule`, `AtelierTabRow`, `AtelierCategoryRail`, `AtelierIndexRow`.
- **Feature spreads:** `AtelierEspressoFolio` (`8px` corners, gold eyebrow, `26px × 1.5px` terracotta accent rule).
- **Color DNA Ribbon:** `AtelierColorDnaRibbon` (proportional segmented silk bar + `DM Mono` legend).
- **Floating frosted dock:** Translucent blurred pill dock (`extendBody: true`) with centered circular Espresso `+` orb.

> **Naming note:** Existing `Atelier*` Dart widget names above are legacy internal identifiers kept only to avoid unnecessary churn. Do not surface them in user-facing copy or replicate the prefix in new components.

### App Icon & Splash

- **Active mark:** Champagne Ivory (`#F5F3EF`) serif `"R"` monogram with integrated hanger hook on matte Espresso Ink (`#1A1918`).
- **Source:** `assets/branding/ruella_monogram.png` (legacy master: `images/ruella_icon.png`).
- **Android:** Adaptive icon (`mipmap-anydpi-v26/ic_launcher.xml` with transparent foreground + monochrome layer) and seamless `#1A1918` splash screen with 432×432px `drawable-xxhdpi/launch_logo.png` (`drawable/launch_background.xml`, `drawable-v21/launch_background.xml`, `values-v31/styles.xml`).

---

## Voice & Microcopy — *Stylish, Honest Best Friend*

Speak in natural Turkish using **"sen"**. Sound like a chic, observant, supportive friend helping someone get dressed at 8 AM—or gently talking them out of an unnecessary fitting-room impulse buy.

### Core Rules

1. **Never robotic or dashboard-dry.**
2. **Never cheesy or overly cutesy:** Avoid excessive exclamation marks, teenage slang, and emoji spam.
3. **Zero-guilt & encouraging:** Empty states, onboarding, and unworn-item nudges should feel supportive and low-friction.
4. **Honest on shopping checks:** Celebrate great additions, yet candidly point out duplicates or weak versatility.
5. **Gender-natural copy:** Effortlessly aligned with our primary audience while completely natural in Men's mode.
6. **No "Atelier" / "Atölye" jargon:** Never use `"Atelier"`, `"Atelier Archive"`, `"Warm Atelier"`, or Turkish `"Atölye"` in user-facing copy, notifications, marketing posts, image prompts, or store metadata. Prefer plain, warm terms (`closet`, `wardrobe`, `studio`, `boutique`, `lookbook`, `editorial` / `dolap`, `gardırop`, `stüdyo`, `butik`, `kombin`).

### Do / Don't Examples

| Context | Avoid | Prefer |
| --- | --- | --- |
| Weather banner | `14°C — Önerilen Kombin` | `Biraz serin bir gün, ceket veya trençkotluk tam katman havası` |
| Empty wardrobe | `Henüz kıyafet eklenmedi.` | `Önce en sık giydiğin 5 parçayla başlayalım, gerisi kolay.` |
| Unused items | `Hiç Giyilmeyenler (5)` | `Henüz hiç giyilmemişler — 5 parça sırasını bekliyor, birine şans vermek ister misin?` |
| Forgotten items | `Unutulan Parçalar` | `Uzun süredir dolapta bekleyenler` |
| Voice stylist | `Dinleniyor... Türkçe konuşun` | `Seni dinliyorum...` |
| Shopping check | `Uyum skoru: %82` | `Çok yakışır ama dolabında buna çok benzeyen 2 siyah ceket zaten var — yine de 8 farklı kombin açıyor.` |
| Random outfit | `Rastgele Kombin 🎲` | `Sürpriz Kombin` |
