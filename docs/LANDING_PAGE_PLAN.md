# Ruella landing page · The Atelier

**2 January 2027 · A approved · Interactive boutique and authenticated web app**

On the first visit, **Ask Ruella** follows two friends through a morning decision and a shopping decision. Ela photographs her clothes, previews a look on a mannequin and sees why it works. Her friend Su calls from a boutique. Su puts back a black blazer after seeing two similar ones in her closet, then checks a camel one. The view pulls back to reveal the same boutique as an interactive store. Each stop answers a question, from “How do I add my clothes?” to “How did you get that score?”

[Brand guide](BRAND.md) · [Billing plan](MONETIZATION_PLAN.md) · [Product overview](../README.md) · [Art prompts](../tools/landing-art/prompts.json)

**Current build.** [Run the preview](../landing/README.md) to see all 14 shots in English or Turkish. The [phone preview](http://127.0.0.1:5179/tools/phone.html) starts with Su at 44 seconds and opens into the interactive boutique. The boutique keeps people at their stations, shows one gesture at a time and zooms the same scene into each feature. The feature links also work on a fresh visit.

## 1. Selected look · A, the handmade miniature

[Original boutique](landing/atelier-a-miniature.png) · [Intro storyboard](landing/intro/index.html) · [Earlier studies](landing/compare.html)

**Use A throughout the story and the store.** Keep the small wooden faces, expressive brows, yarn hair, miniature tailoring, warm walnut, linen and brass. At home and in the boutique, shoot at the characters’ eye level and move close for the phone inserts. For the reveal, raise the isometric viewpoint slightly so the awning clears Su and the path to the counter is easy to read. Preserve the first image as the set reference.

### Earlier explorations · second round

[![Five new boutique concepts and the original miniature](landing/round-two.png)](landing/compare.html)

| Direction | What to look for | How to animate it |
| --- | --- | --- |
| [C · Sculpted gallery](landing/atelier-c-gallery.png) | Travertine, brass, a fluted red counter and a central olive tree. The aisle stays open around Su. | Pose a reusable 3D figure and render its walking and scanning frames from the store camera. |
| [D · Pop-up atelier](landing/atelier-d-paper.png) | Folded clothes, a working paper theatre and a ribbon at the door. | Rotate the sleeve around a brass fastener. The phone stays in Su’s hand. The boutique can unfold from the lookbook during the reveal. |
| [E · Pixel boutique](landing/atelier-e-pixel.png) | An evening shop with a warm interior and compact silhouettes. | Draw a short walk cycle, snap positions to the pixel grid and use separate action frames at each stop. |
| [F · Animated city boutique](landing/atelier-f-cel.png) | Flat colors, clean outlines and a Bosphorus view. | Reuse a walk cycle, switch the upper body to reach or scan, and move the ferry behind the windows on a separate layer. |
| [G · The cats of Ruella](landing/atelier-g-cats.png) | A playful alternate cast inspired by Istanbul’s cats. | Ears and tails provide idle motion, with extra space in the queue for tails. This is a character experiment only. Keep the human cast unless this concept is selected. |

Before producing the cast, test a short sequence with one character walking to the rail, stopping, lifting the phone, then taking the blazer to checkout. Check that the phone clears Su’s face, shoes stay on the floor and the door leaves the scan unobstructed. Keep the phone hand consistent when changing direction. Each study is a still. Production will use a separate empty shop, animated characters and accessible controls.

### First round

| [A · The handmade miniature](landing/atelier-a-miniature.png) | [B · The fashion illustration](landing/atelier-b-gouache.png) |
| --- | --- |
| [![Stitched miniature clothes and wooden figures in a warm boutique](landing/atelier-a-miniature.png)](landing/atelier-a-miniature.png) | [![Ink and gouache boutique with long shadows and expressive fashion silhouettes](landing/atelier-b-gouache.png)](landing/atelier-b-gouache.png) |
| Timber, wool, brass and linen. The little phone and Su’s expression carry the story. Closest to Tabak’s warmth. | Espresso ink, dry gouache, broken edges and geometric shadows. The black and camel jackets read immediately across the room. |
| For production, raise the viewpoint so the awning clears Su and the rack leaves room for walkers. | For production, keep the elongated silhouettes and thicken fine marks at phone scale. Separate floor shadows from people so they can move. |

The loose brushwork in B would take extra work to keep consistent from frame to frame. Retain B as a reference for fashion silhouettes only.

**Art direction checks.** Keep the original Ruella hanger-R, the terracotta awning and the fabric color wheel identifiable at 390 px. Use consistent garment silhouettes and real stitching or brush marks. Draw Su’s bob, the blazer lapels and phone grip consistently across views. Check fingers, shadows, mirror reflections, feet, sight lines and hanger spacing at full size. Remove generated lettering from production plates and set it in live type.

### Confirmed decisions and working defaults

| Confirmed by owner | Behavior |
| --- | --- |
| First visit plus replay | Play the skippable intro on the first visit to `/`. Keep a visible **Replay story** button in the store. |
| Front door for downloads | Give the entrance a persistent, readable **Get the app** tag and make the whole doorway clickable. Repeat the action in the header. |
| Ela and Su | Keep both names. Su appears without a headscarf throughout. The studies give her a dark bob, an ivory blouse and espresso wide-leg trousers. |
| Visual style | A, the handmade miniature. Use a slightly higher isometric view for the store. |
| Flutter location | Reserve `/app/` for the authenticated web app. The public landing page gets `/`. |

Working defaults for unanswered launch details are English and Turkish, Turkish for a Turkish browser and English otherwise, with manual switching. Launch without analytics or email collection. Offer the web app and the verified iOS listing. Keep Android marked as coming soon. Label any price examples with their market and refer visitors to in-app prices until the listings are verified. These defaults can change independently of the artwork.

## 2. What carries over from Tabak

The reference is the local [town specification](../../dytyusra/docs/design/town-website-spec.md), [Pass the Plate story](../../dytyusra/docs/design/pass-the-plate.md) and the [marketing source](../../dytyusra/web/src/marketing). Tabak creates depth with a single illustrated world, zoomed detail images, moving sprites and cutouts that pass in front of them. Ruella can use this technique with the miniature set without a WebGL dependency.

| Reference | Ruella implementation |
| --- | --- |
| `town-master.webp`, `townCoords.ts` and detail plates | One empty store with normalized coordinates. Fade in a sharper, registered crop for a destination at about 2.2× zoom. |
| `TownCamera.tsx` and `TownWorldStage.tsx` | Mount one store for every route. Apply translate and scale to the world. Support pinch, pointer-centered wheel zoom, drag and a threshold that prevents a pan from opening a zone. |
| `LandmarkTargets.tsx` and `PropCardOverlay.tsx` | Trace the silhouettes with SVG hit regions, pair each with a keyboard-accessible label, and open a real product preview from each prop. |
| `CitizenLayer.tsx`, `townNavGrid.ts`, `TownOcclusionLayer.tsx` | Adapt the walkable grid, A* paths, activity anchors, front/back sprites, y-order and foreground masks to furniture and curtains. Add a queue. |
| `PlateExperience.tsx`, `plateModel.ts`, `useShotClock.ts` and `motion.ts` | Use a shot timeline with localized HTML phone screens, captions and pause. Replace the cloud transition with the fabric of Su’s blazer. |
| [Art tooling](../../dytyusra/tools/plate-art) | Record prompts and approved references. Keep room, characters, phone and moving garments separable. |

Tabak now opens on the town. Ruella keeps the first-visit film. Carry over immediate access to downloads, direct links, camera history, sparse copy in the overview and reduced-motion support. Design portrait layouts alongside desktop from the first prototype for [social traffic](MARKETING_FACTORY.md).

## 3. What the product actually does

### The shopping verdict and the outfit scores

**Public wording** — “AI checks the piece against your closet. Ruella scores each suggested outfit across eight style factors.”

**Turkish** — “Yapay zekâ bu parçayı dolabındakilerle karşılaştırır. Ruella her kombin önerisini sekiz ölçüte göre puanlar.”

1. The [Go handler](../server/internal/handlers/ai_evaluate.go) checks that there are at least two owned items, then sends the photo, a compact closet catalog and up to eight **already saved** favorites or highly rated outfits to Gemini. Optional context includes price, note and season. These outfits provide taste context.
2. Gemini returns detected garment attributes, verdict, reasons, similar pieces, `fitScore` and suggested outfits. Go clamps the overall score to 0–100, validates and repairs combinations against wardrobe rules, and removes duplicate looks. The verdict and its explanation come from Gemini.
3. After the response, the [Flutter screen](../lib/screens/wardrobe/evaluate_addition_screen.dart) builds an in-memory `__ephemeral__candidate`. It pins that item in the [local generator](../lib/services/outfit_suggestion_service.dart) for up to 20 additional outfits. The check leaves the wardrobe unchanged. This generated list never goes back to Gemini for the verdict.
4. The **AI** and **Algorithm** tabs both call [OutfitScoringService.evaluate](../lib/services/outfit_scoring_service.dart) for each outfit card. The Algorithm explanations use formula highlights. The AI tab shows Gemini’s explanations alongside calculated outfit scores. The impact count uses the larger list size. It does not measure net-new outfits or sum the tabs.

The [saved wishlist score](../lib/services/wishlist_score_service.dart) is a separate calculation based on rated outfits and optional cost. Keep it out of this scan demo.

### Other claims and limits

| Feature | How to show it |
| --- | --- |
| Add clothes | Unlimited manual entry. Show **Studio + AI Fill · 1 Credit** for image cleanup and paired tags. Bulk photo upload requires Plus. |
| Mannequin | Four swipeable angles of the same outfit, **2 Credits** per look. Use consistent pieces across all four views. |
| Styling | Give Smart Suggest, Voice Stylist, Style DNA and wardrobe gaps secondary previews. Label Plus analysis features. Include men’s and modest wardrobes in the cast. |
| Pricing | Free includes 10 AI fills a month and 2 welcome credits plus 4 after the third saved item for eligible users. Plus includes 30 credits a month. Packs contain 20, 60 or 150 credits. Verify prices and limits against [billing](MONETIZATION_PLAN.md) before publishing. |
| Privacy | The app uses an account, server storage and optional AI processing with consent. The public demo uses only sample data. Link privacy, terms and deletion help. |

**Availability** — The iOS badge uses [Ruella on the App Store](https://apps.apple.com/app/id6853576351) and opens the visitor’s storefront. The alternative web link uses `/app/`. Enable the Android badge once its public listing is verified.

## 4. Entry, navigation and replay

```mermaid
flowchart TD
    A["Home"] --> B{"First visit?"}
    B -- Yes --> I["Ask Ruella"]
    B -- No --> S["The Atelier"]
    I -- Skip --> S
    I -- Finish --> P["Fabric sweep and pull-back"]
    P --> S
    S -- Replay --> I
    S --> FR["Fitting rooms · Add clothes"]
    S --> RK["Racks · Check a purchase"]
    S --> TB["Tailor’s bench · Explain the score"]
    S --> RG["Register · Plans and credits"]
    S --> DR["Front door · Get the app"]
    RK -- Explain a look --> TB
    H["Header · Get the app"] --> DR
    DR --> W["Web app or available stores"]
```

| Entry | What happens |
| --- | --- |
| First visit to `/` | Start H1 silently. **Skip to store**, **Pause** and **Get the app** are available immediately. |
| Return to `/` | Show the whole store and a labeled **Replay story** button. |
| `/story` | Play from the beginning even if previously seen. Replay from the store uses this same route. |
| A zone URL | Open that destination directly. A link from a campaign must work without watching the intro. |
| `/app/` | Open the authenticated Flutter experience or sign in. See §8. |

Set `ruella.seenIntro.v1` on completion or explicit skip. If storage is blocked, fall back to in-memory state. A skip goes immediately to the overview, even while art is streaming. Only a completed film plays the pull-back. Replace the story entry on exit so Back avoids a replay loop. Returning from a direct zone link via **Back to store** always shows the overview in that session.

Opening downloads during the film pauses it, saves the current shot and moves focus to the dialog. Closing returns to the same shot and respects a manual pause. A direct `/download` visit closes to the overview. Hide off-screen controls from keyboard navigation and restore focus to the invoking button.

## 5. Ask Ruella · 14 shots, about 50 seconds

[Play the eight-frame storyboard](landing/intro/index.html) · [Portrait opening](landing/intro/01-the-chair-portrait.png) · [Portrait score](landing/intro/04-the-score-portrait.png) · [Intro prompts](../tools/landing-art/intro-prompts.json)

[![Ask Ruella storyboard with four stills of Ela at home and four of Su in the boutique](landing/intro/storyboard.png)](landing/intro/index.html)

The board above preserves the eight approved illustrations. The [playable version](../landing/README.md) follows the timing below. It uses localized HTML for the phone close-ups and [separately rendered performances](../tools/landing-art/performance/README.md) for the characters. The running time is 49.5 seconds. Review the transition from photo to cleaned shirt at 6.5 seconds, the call at 29 seconds, and Su’s last step into the overview at 49 seconds.

### 5.1 Cast and visual continuity

Ela is about 28. The studies give her an auburn yarn bun, tiny gold studs, a camel knit and wide navy trousers. Her bedroom uses parchment, espresso wood and a terracotta throw. Keep the ivory shirt with fine navy stripes recognizable on the chair, in the viewfinder and under the open trench. The tiny clothes can hop into the phone one by one in the closet montage.

Su’s short dark bob and small gold hoops distinguish her from Ela in the split screen. Keep Su’s ivory blouse and espresso trousers through checkout. The black blazer stays on the rail when Su picks up the camel version. In the [final reveal](landing/intro/08-the-reveal.png), she is already crossing the rug with the camel blazer. Settle her last stride into the first frame of her coat lift. Use the same brass rail, awning stripe, curved counter and swatch wheel throughout.

### 5.2 Act I · Ela at home

| Shot | Picture and phone interaction | Seconds |
| --- | --- | ---: |
| H1 · The chair | Ela looks at a chair piled with clothes. “So many clothes. Nothing to wear.” | 3 |
| H2 · Snap | Over her shoulder, the phone frames a striped shirt on the bed. Freeze the viewfinder on tap without a white flash. | 3.5 |
| H3 · Studio | The background clears. Show the 1-credit action, then shirt, stripes, cotton and color swatches. | 3.5 |
| H4 · Closet | The striped shirt, trousers, loafers and trench hop into Ela’s phone. Her wrist reacts as the pieces land. | 4 |
| H5 · Suggest | A Color DNA ribbon appears under the closet grid. Smart Suggest selects the striped shirt, navy trousers, espresso loafers and a camel trench. | 3 |
| H6 · Mannequin | Show the 2-credit action and swipe through the four studio views. Keep the phone stable for legibility. | 5 |
| H7 · Score | **91/100** with eight bars. Highlight strong color harmony and tonal flow. The bench reopens the same example. | 4.5 |
| H8 · Ring | Su calls. Ela answers. | 2.5 |

### 5.3 Act II · Su in the boutique

| Shot | Picture and phone interaction | Seconds |
| --- | --- | ---: |
| S1 · Split | Su holds a black blazer. “Should I buy this?” Ela smiles. “Ask Ruella.” Stack the friends on phones and place them side by side on desktop. Move into Su’s view. | 3.5 |
| S2 · Scan | Su photographs the blazer with **Will This Fit My Closet?** | 2.5 |
| S3 · Duplicate | “I’d skip this one. You have two black blazers just like it.” Reveal both closet thumbnails with the AI verdict. | 4 |
| S4 · Swap | She puts it back and scans the camel version. “Try it with your navy trousers.” Reveal the **Algorithm** tab and three example looks. Show the score on a single outfit, with a link to its explanation in the rack demo. | 5 |
| S5 · Decision | Su lowers her phone and takes the camel blazer toward checkout. | 2 |
| S6 · Reveal | A nearby garment fills the frame. Cut under the fabric to a wider view, then settle on the store. Su continues toward the counter with the same jacket. | 3.5 |

Use a demo label on all sample results. Only show an *Algorithm (8)* count if the sample wardrobe actually yields eight results. Keep the purchase verdict, outfit count and individual score visually distinct. Save the optional second mannequin preview for the rack so viewers have time to read.

**A small connection between scenes.** Let the edge of Su’s camel jacket reveal a strip of lining in the colors of the app’s Color DNA ribbon. When it clears the frame, the same strip hangs from the download tag on the door. This gives the viewer a place to look after the camera stops.

### 5.4 Controls and accessibility

- Provide Play/Pause, Next shot, Home and Boutique chapter jumps, Skip and the header action. Keep bilingual captions readable with sound off. No autoplay audio.
- Pause the shot clock when the document is hidden or the story leaves the viewport. Wait for required images before advancing. Never trap the visitor on a loading frame.
- Reduced motion gives six manually advanced stills covering the chair, snap, mannequin, score, duplicate and swap. Use an instant transition into the store. Provide a transcript and a direct store link.
- The rack demo offers three sample choices. Consider bringing that choice into S2 after testing the linear story. No demo requests camera access, credentials or real AI calls.

### 5.5 Production

Use separate room plates, consistent character poses, a hand and phone with a measured screen rectangle, and garment assets shared between shots. Render localized screens as HTML using [Ruella’s tokens](../lib/design_system/gardrop_theme.dart). Use the shot clock for framing, swipes and the fabric transition. Pose changes should follow natural hand and shoulder motion. Use individually drawn or posed frames for acting. Keep still alternatives for reduced motion and data saving.

Compose both portrait and landscape from the start. Preload H1 first, stream later shots, then fetch the overview during Act II. A lightweight store poster and ordinary navigation links must work on an early skip.

## 6. The interactive boutique

### 6.1 Floor plan

| Back left | Back center | Back right |
| --- | --- | --- |
| Arched mirror and two curtained fitting rooms | Dress form and a clear sight line | Tailor’s bench, measuring tape and swatch wheel |
| **Middle left** · Brass rail with the black and camel blazers | **Middle** · Clear walking path, rug and space for Su | **Middle right** · Checkout queue |
| **Front left** · Small sitting area | **Front center** · Open glass door, striped awning, download tag | **Front right** · Curved walnut counter |

Use parchment `#FAF8F4`, espresso `#1A1918`, terracotta `#B5654D`, antique brass `#A68A5B` and sage `#4F7A5B`. Use Playfair Display for the wordmark and score, Plus Jakarta Sans for controls, and DM Mono for indices. Use the [original mark](../assets/branding/ruella_monogram_transparent.png) on the bag and door tag.

### 6.2 Five destinations

The current fitting rooms have a closet and lookbook gallery. The rail pairs the app’s shopping check with Su’s two examples. The bench compares two outfits around Su’s blazer, and the register compares plan benefits and credit costs. The table also describes possible follow-up interactions.

| Stop and route | First thing visitors see | Props and actions |
| --- | --- | --- |
| Fitting rooms · `/fitting-rooms` | “Start with the clothes you wear most.” | Curtain opens a photo-to-closet sequence. A phone on a stool opens a studio before/after slider. Hangers explain bulk upload and Plus. |
| Racks · `/should-i-buy` | “Would you wear it with what you own?” | Pick the duplicate black blazer, versatile camel blazer or a party top Su rarely needs. Reveal a sample verdict, owned pieces and suggested looks. Tap a scored look to see its eight factors or a mannequin preview. |
| Tailor’s bench · `/the-science` | “Why did this outfit get 91?” | The color wheel opens harmony. Measuring tape, swatch book and chalkboard explain proportions, textures and weights. Let visitors swap an item and see what changes. |
| Register · `/pricing` | Free, Plus and optional credit packs | Card reader compares monthly and annual plans. Receipt shows an example cost of one studio image and one mannequin look. Bag explains packs. Keep downloads available without opening pricing. |
| Front door · `/download` | “Take Ruella home.” | The door, tag and header link open the same accessible download surface. Show available store badges and web access as defined in §3. |

**The door must read as a control before any movement.** Anchor a high-contrast espresso luggage tag with an ivory download icon and **Get the app** / **Uygulamayı indir** at the brass handle. Render it in screen space above the walkers so the text stays legible during zoom. Use one accessible link with an enlarged hit region covering the entrance. Keep its touch target at least 44 × 44 CSS px. Use a pointer cursor, visible focus outline and a warm glow at the brass lights on hover or focus. Keep the entrance open so it always looks available. With reduced motion, the tag stays still. Keep the label clear of the mobile dock and test with the longer Turkish copy.

**Register content.** Populate a single pricing file from [the tier matrix](MONETIZATION_PLAN.md). Current planning examples for Plus are $5.99 monthly or $49.99 annually in the US and ₺179,99 monthly or ₺1.599,99 annually in Türkiye. Show the market explicitly. Language alone cannot tell us the visitor’s storefront. Omit unverified amounts from public copy.

**Acceptance test.** Show a stationary phone overview with the header temporarily covered. Ask a first-time viewer where they would get Ruella. If they need to pan, wait for an animation or try checkout first, adjust the tag or the framing.

### 6.3 The tailor’s bench

Give visitors a number they can check. Start with Ela’s outfit, offer one change, then reveal the arithmetic. Keep plain-language explanations next to each factor and provide a table for screen readers.

| Base factor | Weight | What changes it | Ela’s H7 result, out of 100 |
| --- | ---: | --- | ---: |
| Color harmony | 30% | Perceptual color relationships in OKLCH, neutrals and garment area | 96.25 |
| Color proportions | 13% | Neutral area and dominant color groups, inspired by 60–30–10 | 88 |
| Formality | 13% | Spread between pieces and the selected occasion | 93.7 |
| Pattern | 11% | Number, strength and overlap of patterns | 100 |
| Silhouette | 10% | How the cuts balance volume | 90 |
| Fabric | 8% | Seasonal suitability and texture | 97 |
| Season and color | 8% | Palette relative to the season | 50 |
| Elongation | 7% | Tonal flow down the outfit | 100 |

**Verified story example.** The current [Dart scorer](../lib/services/outfit_scoring_service.dart) returns **91.256 → 91/100** for the spring work look below. Color harmony contributes 28.875 points. The visitor can follow the same calculation for the other seven rows. The [taste profile](../lib/services/preference_learning_service.dart) can blend in up to 35% from ratings in the app. This example uses no ratings.

- Inputs are `İlkbahar`, `İş`, `Normal` fit throughout and `Düz` except for the shirt. Use the category and subcategory strings below as the fixture values, with the subcategory as the item name.
- Shirt · `Üst Giyim / Gömlek`, `Pamuk`, `Çizgili`, ivory `F5F3EF` and navy `26324A` in a 70/30 split.
- Trousers · `Alt Giyim / Pantolon`, `Pamuk`, `26324A`.
- Loafers · `Ayakkabı / Düz Ayakkabı`, `Deri`, `482E25`.
- Trench · `Dış Giyim / Trençkot`, `Pamuk`, `C29B72`.

**Try a swap.** Keep the trench fixed. Offer three tops, three bottoms and three pairs of shoes, including Ela’s originals. Present the changing total, before/after bars, fabric swatches and one sentence about the largest change. A different color can change several factors. If the rounded score stays the same, name the factor that moved. The optional deep dive shows how [color harmony](../lib/services/color_harmony_service.dart) combines hue, lightness and area.

**Keep one scoring implementation.** For these 27 combinations, use a Flutter test harness to export the actual Dart results to `landing/src/science/looks.json`. Include garment IDs, context, color data, eight component scores, total and display score. Export sample rack outfits by ID using the same process, with their own context. The browser selects the corresponding record instantly. Regenerate in CI and fail on missing or duplicate keys, changed outputs, invalid weights or a mismatch between the story and the bench. No personal data, network call or second formula implementation is needed.

### 6.4 Customers

**Current build.** Keep the four figures in place after Su finishes her walk. The room is small enough that even one moving shopper could pass in front of several controls. Su lifts her camel blazer, the shopper at the mirror poses with her reflection, and the man gestures as the cashier nods in reply. The swatch wheel also turns briefly. Wait 1.9 seconds between gestures in the overview and 3.3 seconds in a close-up. In the close-up only the selected gesture repeats.

Each feature has one logical button. **Closet** pairs the fitting rooms with the woman by the mirror. **Shopping** pairs Su with the rack. **Scoring** pairs the wheel with the tailor’s bench. **Plans** covers the counter, cashier and customer. Hover or focus to play a gesture. Clicking or tapping anywhere in the group zooms into the feature. Keep the same camera and performance mounted during the transition.

Character bubbles leave all four labels visible. Escape dismisses a bubble. On touch screens the dialogue appears below the close-up. The pause control, reduced motion and Data Saver keep the room still while preserving the quotes.

**Optional walking experiment.** If the room still feels empty after testing the gestures, try a single arrival or departure. The earlier eight-character concept below is a possible expansion. Stagger arrivals so a visitor can see each destination.

| ID | Character | Routine | Sample bubble or role |
| --- | --- | --- | --- |
| k1 | Su, dark bob, camel blazer in hand | Scan → join queue → leave | “I nearly brought home a third black blazer.” |
| k2 | Office worker | Browse → fitting room → mirror | “I picked Monday’s outfit on Sunday.” |
| k3 | Student | Mirror selfie → sit → browse | “I started with my five favorite pieces.” |
| k4 | Man in a tailored jacket | Browse → queue → leave | “I found three ways to wear this jacket.” |
| k5 | Shopper in her forties | Voice Stylist in chair → rail | “I asked what would work with my loafers.” |
| k6 | Shopper in a headscarf | Fitting room → mirror → bench | “I can build a look around my scarf.” |
| k7 | Shop assistant | Checkout → fold garments when the queue is empty | Staff label only |
| k8 | Arriving shopper | Street → entrance → browse | “I wanted to see what went with this color.” |

The current lines are fictional character dialogue. Keep the bubbles free of extra labels and out of review markup. Replace the lines with approved testimonials when available. If walkers are introduced, hold each shopper in place while a bubble is open. Clamp to the viewport, allow 250 ms to move into it, and support dismissal with tap or Escape. Provide a stationary alternative list so nobody must chase a moving target.

**Movement rules for the optional walking experiment**

- Start with Tabak’s 160 × 90 grid, block furniture footprints and assign approach points. Reserve action positions and queue slots. Permit up to three walkers in wide view, fewer on small screens or while a sheet is open.
- Serve a three-place checkout line in arrival order. A full queue sends shoppers to browse. The assistant returns before checkout. Customers leaving carry a Ruella bag.
- Hide shoppers behind a curtain for 4–6 seconds. Use a clipped, synchronized mirror pose for a selfie. Let a shopper lift a hanger or hold up a phone at the rail. Reserve the mirror so two people never share a reflection.
- Sort people by foot position and furniture by its front edge. Split foreground masks where depth changes. Keep hit targets above moving artwork. Pause offscreen work and offer a global motion toggle.

### 6.5 Secondary previews

The dress form opens the four-view mannequin. The mirror opens Smart Suggest and daily looks. The chair opens Voice Stylist and Style DNA. Keep these optional and visible only after a relevant stop is selected.

### 6.6 Camera and mobile layout

For the overview, aim for an isometric three-quarter view looking down roughly 35–36° from horizontal. Use this as a framing guide. The bench top, a clear walking route and the front faces of the jackets should all be visible. Match the viewpoint in the background, character poses, shadows and foreground masks. A pan or zoom of the original A image cannot reveal hidden floor area.

Use a single registered frame for the last shot and the interactive overview. Show the full room on desktop. On portrait phones, crop the outer furnishings and keep the mirror, rail, both sides of the counter, Su and the entrance visible. The image can reach 140% of viewport width. Set “Rediscover your wardrobe” above it and keep four labelled shortcuts below it. The exported portrait film ends with the site address in that lower space.

On desktop, put a short explanation and action at left, a close-up of the prop in the middle and a dedicated gallery, score or plan comparison at right. On phones, stack the explanation, stop selector, close-up and example in one scrolling view with a sticky header. Keep each example large enough to read. Allow the app captures to open in their own view.

Opening a stop from the overview creates a history entry. Switching stops updates that entry. Back returns to the boutique. Escape closes an enlarged example before closing the stop. A direct link returns to the overview via the header arrow.

### 6.7 Persistent controls

Use the Ruella wordmark, language switch, **Log in**, **Sign up** and **Get the app**. Narrow phones use one account icon. Keep **Replay story** on the overview only and skip in the film. The download dialog also links to the web app, privacy, terms and account deletion.

## 7. Light, dark and motion

Ship one daylight boutique. Use the app’s light and dark tokens for readable controls, with visible focus rings over either backdrop. A later evening version can relight the room, detail plates and masks together. Preserve silhouettes, door position and legible contrast. Reduced motion keeps the store static, switches instantly between zones and offers every interaction by button.

## 8. Technical architecture

### 8.1 Serving the landing page and Flutter together

[Go](../server/internal/webapp/) serves the public landing page when `LANDING_DIR` is set. Flutter lives under `/app/` behind [authentication](../server/internal/middleware/auth.go). The static `site/` folder supplies legal pages. The [Firebase configuration](../firebase.json) redirects to the main domain.

| Surface | Routing contract |
| --- | --- |
| Public pages | Serve `/`, `/story`, `/atelier`, `/fitting-rooms`, `/should-i-buy`, `/the-science`, `/pricing` and `/download` as explicit GET/HEAD routes from `LANDING_DIR`. Allow these paths and isolated `/_l/` assets through both auth modes. Keep unrelated paths out of the allowlist. |
| Flutter | Canonicalize `/app` to `/app/`. Build with `flutter build web --release --base-href /app/`. Strip the prefix before serving `WEB_DIR`. Restrict Flutter’s index fallback to app navigation and return 404 for missing assets. Keep the existing authentication requirement. |
| Login and admin | Update ordinary sign-in destinations in the Go and browser branches of [login.go](../server/internal/handlers/login.go) to `/app/`. Keep the protected Go dashboard at `/admin` and preserve its admin sign-in redirects. Remove the special root-to-admin behavior from the old Flutter fallback. |
| Existing links | Use the [Flutter route list](../lib/main.dart) to allowlist former app links. Map `/wardrobe` to `/app/#/wardrobe` and equivalent routes for outfits, stylist, stats, add, welcome and settings. Detect old root fragments such as `/#/outfits` in the browser **before** starting the intro. Preserve valid destination and query through sign-in. Restrict return destinations to the allowlisted app paths. |
| Existing services | Keep `/api/*`, `/uploads/*`, `/login`, `/privacy`, `/terms`, `/delete-account`, their existing HTML aliases and billing callbacks working. Provide contact help on the homepage for the existing [Settings support link](../lib/screens/settings/settings_screen.dart). |

**Release checks**

1. Update the [local build](../Dockerfile), [Cloud Run build](../Dockerfile.cloudrun) and [make web](../Makefile). Ensure a clean checkout can reproduce the intended base tag, Ruella manifest, icons, start URL and app scope. Check the local container includes legal files.
2. Scope Flutter caching to `/app/`. Test a previously installed build and retire any obsolete root service worker without clearing user data. Verify requests for app assets, CanvasKit, fonts and API calls on a cold load and refresh.
3. Exercise anonymous, signed-in and admin sessions in legacy and Firebase modes. Update the [middleware tests](../server/internal/middleware/auth_test.go) for public root and protected app. Check direct URLs, history, login/logout, old bookmarks and callbacks. Keep the current deployment available for rollback until all pass.

### 8.2 Project layout

The independent [landing project](../landing/) uses Vite, React 19, TypeScript, the browser History API and typed EN/TR copy. The player and previews share their assets and the app’s sample scores. Keep source art and rendering tools outside the deployed bundle. Lazy-load QR creation and detailed previews when those features arrive.

```
landing/
  index.html  vite.config.ts  package.json
  public/_l/intro/            performances, posters and screen artwork
  public/_l/ambient/          mirror, coat and counter gestures
  public/_l/examples/         English and Turkish app examples
  public/_l/fonts/            local brand typefaces
  src/
    main.tsx  Story.tsx  Atelier.tsx  Feature.tsx  Moments.tsx  ui.tsx
    story/                    timing, playback, languages, looks.json
    stage/                    framing, phone screens, hand gestures, media
  tests/                      timing, media, navigation and playback checks
  tools/render.mjs            exports the actual player as review movies
test/landing_story_test.dart   exports and checks the app scores
tools/landing-art/             concept references, prompts and performance renderer
docs/landing/                 art direction studies
```

Prerender each public route with its title, description, social image, heading, short copy and ordinary links. The site must remain usable if the scene fails to load or scripts are disabled. Build the landing bundle in a Node stage, place `landing/dist` in `/app/landing` in the image, and set `LANDING_DIR`. Cache hashed assets long term and revalidate HTML. Keep private config, user images and application credentials out of this bundle.

### 8.3 Acceptance budgets

| Area | Target |
| --- | --- |
| Entry | H1 or the overview visible and interactive in under 1.5 seconds on a representative mid-range Android device on 4G. H1 image budget 350 KB. Measure load and interaction separately. |
| Transfer | Initial JavaScript ≤180 KB gzipped. Store master ≤600 KB on phone and ≤1.2 MB on desktop. Load detailed crops only when needed. |
| Motion | Aim for 60 fps using transforms and opacity. Pause hidden work. Verify with reduced motion and slow image loads. |
| Interaction | Test 320, 390, 768 and 1440 px widths, landscape rotation, keyboard, touch, screen reader, 200% text and browser zoom. No hover-only action. Maintain 44 px tap targets for main controls. |
| Content | EN/TR key parity and manual review. Verify the longest Turkish labels. No sample testimonials presented as real reviews. No API, AI, tracking or upload requests during the demo. |

## 9. Art production list

The [concept images](landing/) are visual references. The first cut includes Ela’s bedroom, both friends on the call, Su scanning the blazer and a short walk to the counter. The [production source](../tools/landing-art/performance/) includes clean backgrounds, masks, timing and hand poses. The next store test should continue Su’s path from the end of the film and add a second moving customer to verify occlusion and scale.

| Asset | Production spec |
| --- | --- |
| Store master | Empty, at least 2688 × 1512 with extra breathing room for controls. Document floor anchors, camera presets, door handle and every mask boundary. |
| Detail and occlusion | Five exact crops. Pixel-aligned transparent foreground layers for rack, desk, curtains, mirror, entrance and dress form. Keep shadows separate for moving props. |
| Eight customers | Four columns by three rows with registered feet. Front and back rows contain idle, two walk frames and an action. Third row carries selfie, hanger, bag and scan poses. Add seated or staff poses where needed. |
| Intro plates | Wide and tall bedroom and boutique interiors. Ela and Su pose sets, grip layers with measured screen rectangles, fabric sweep and reduced-motion stills. |
| Garments and looks | Nine bench garments plus trench, both blazers and party top. Four consistent views for Ela’s outfit and optional rack try-on. Use the same references for all occurrences. |
| Screen previews | Use localized, sanitized captures or HTML equivalents with sample data. Local Fastlane screenshots can guide the layout. Copy approved exports into tracked landing assets because the screenshot directory is ignored. |
| Social | 1200 × 630 previews for public routes with safe margins and live page metadata. |

Record source, prompt, selected output and any manual corrections. Check that reflections do not remain on the empty plate. Compare the chosen style with the [app’s visual system](BRAND.md) side by side on a real phone.

## 10. Execution sequence

| Phase | Deliverable | Ready when |
| --- | --- | --- |
| **0 · Art direction · approved** | A selected and storyboard approved. | Character poses, phone and garments remain readable in close-up and at store scale. |
| **1 · Store** | App shell, five destinations, empty master, pan/zoom, visible door action, EN/TR, availability states | A visitor can discover downloads without hints. All five deep links, Back/Forward, Escape, keyboard and touch work. |
| **2 · Customers** | Gesture prototype, mirror reflection, counter exchange, coat lift, swatches and bubbles | One action plays at a time. Verify static mode, no automatic bubbles and a clean return to the resting pose. |
| **3 · Bench and racks** | Dart fixture export, 27 combinations, before/after explanation, three shopping choices | Every score matches the app, all keys are covered, AI verdicts and calculated scores are clearly distinguished. |
| **4 · Intro · first cut** | Both acts, localized screens, controls, transition, reduced-motion alternative | Review a full take in portrait and landscape. Skip and download work from every shot. Completion and replay preserve the right state. |
| **5 · Release** | Public Go routes, Flutter migration, builds, prerender, store URLs, local review and rollout | Routing matrix, accessibility and performance checks pass. Verify approved artwork, prices and links in the release build before deployment. |
| **Later** | Interactive intro choice, evening relight, additional acting frames, approved testimonials and release notes | Prioritize after observing the first version in use. |

**Current release.** Includes the intro, five destinations, a two-outfit comparison, placeholder dialogue, the iOS listing and the protected Flutter app. The larger scoring playground, approved testimonials, per-page prerendering and Google Play listing remain open.
