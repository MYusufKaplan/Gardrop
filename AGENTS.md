# Ruella (`Gardrop`) — Agent Guidelines

## Brand & Copy Vocabulary Rule

**Do NOT use `"Atelier"`, `"Atelier Archive"`, `"Warm Atelier"`, or Turkish `"Atölye"`** in:
- User-facing copy, UI labels, empty states, paywalls, credit packs, or notifications
- Landing page copy or store metadata (App Store / Google Play)
- Marketing plans, eyebrows, headlines, captions, alt text, or image-generation prompts
- Newly created documentation, comments, or identifiers

Ruella's voice is a **warm, honest best friend** (see [docs/BRAND.md](docs/BRAND.md)). Prefer plain, warm vocabulary instead:
- **English:** `closet`, `wardrobe`, `studio`, `boutique`, `lookbook`, `editorial`
- **Turkish:** `dolap`, `gardırop`, `stüdyo`, `butik`, `kombin`

### Legacy Internal Names (Do Not Spread)
A few existing internal code identifiers still carry the old design-system prefix (`Atelier*` Flutter widgets in `lib/design_system/gardrop_components.dart` and `lib/widgets/share_cards/`, `.atelier` CSS / `Atelier.tsx`, and the live `/atelier` compatibility route). Keep those intact unless asked to refactor them to avoid churn, **but never mirror their names into user-facing text or invent new `Atelier*` identifiers.**

## Key References
- Brand, visual tokens & voice: [docs/BRAND.md](docs/BRAND.md)
- Content factory operations: [docs/MARKETING_FACTORY.md](docs/MARKETING_FACTORY.md) — use `$0` Vertex AI for marketing (Gemini subscription + local rendering only), and **never** print, log, or commit anything under `~/.config/ruella/social/`.
