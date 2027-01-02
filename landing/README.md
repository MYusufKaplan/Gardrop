# Ask Ruella

A 49.5-second silent introduction to Ruella, followed by an interactive boutique. Ela photographs a shirt, previews an outfit and sees its score. Su calls from a shop and checks two blazers against her closet. The last shot becomes the boutique overview.

## Run the landing page

From the repository root, use Node 22.13 or newer and npm.

```sh
cd landing
npm ci
npm run dev -- --port 5179 --strictPort
```

Open [the story](http://127.0.0.1:5179/story) or [the Turkish version](http://127.0.0.1:5179/story?lang=tr). Use [the front page](http://127.0.0.1:5179/) to check first visits. Finishing or skipping stores `ruella.seenIntro.v1` and opens the overview. Subsequent visits start in the boutique. **Replay story** always plays from the beginning. Blocking local storage leaves an in-memory preference for the current page.

The EN/TR control changes both the captions and the phone screens without moving the playhead. The initial language follows a saved choice, then the browser language. A `lang` parameter overrides both for review.

| Review point | What to check |
| --- | --- |
| [0:00 · The chair](http://127.0.0.1:5179/story?from=0) | Ela’s expression and the two-part opening line |
| [0:03 · Camera](http://127.0.0.1:5179/story?from=3) | The striped shirt stays framed through the tap and cleanup |
| [0:10 · Closet](http://127.0.0.1:5179/story?from=10) | The miniature clothes land, then the wardrobe becomes a suggested look |
| [0:17 · Mannequin](http://127.0.0.1:5179/story?from=17) | Four swipes lead into the score breakdown at 22 seconds |
| [0:26.5 · Call](http://127.0.0.1:5179/story?from=26.5) | Ela answers, then both friends share the frame at 29 seconds |
| [0:32.5 · Shopping](http://127.0.0.1:5179/story?from=32.5) | Two similar jackets appear before the alternative and its suggested outfits |
| [0:44 · The decision](http://127.0.0.1:5179/story?from=44) | Su lowers the phone and a passing garment hides the cut into the store |

Use `?from=29` to play a scene or [`?t=30.2`](http://127.0.0.1:5179/story?t=30.2) to pause at a precise time. The [shot list](src/story/model.ts) defines timings in seconds.

### Controls and fallbacks

- Space toggles playback. Left and right arrows step between shots. On the progress bar the native range keys seek, including Home and End. Dragging temporarily pauses a playing scene. Escape dismisses a dialog or enters the store.
- The book opens the transcript, with direct jumps to the bedroom, boutique and individual shots. Opening the transcript or download dialog suspends the film. Closing it preserves a manual pause. Leaving the tab suspends the clock.
- A browser that requires a gesture offers **Play story**. The player reuses up to two muted, inline video elements, loading the current performance and the next shot. Failed video loads use local stills. Skip stays available during loading.
- Reduced motion and browser Data Saver use six manual panels with a complete transcript and no video downloads. System preference changes preserve the closest relevant part of the story.
- The camera, closet, call and styling results are demonstrations. The story needs no authentication, API keys, camera access or live AI requests.

## What is implemented

[Story.tsx](src/Story.tsx) and [useClock.ts](src/story/useClock.ts) control one timeline. Seven shots use [pre-rendered character performances](../tools/landing-art/performance/README.md) with browser camera moves. Seven use [localized phone screens](src/stage/Phone.tsx), image layers and [timed gestures](src/stage/Gesture.tsx). The call uses one source video. On narrow screens two canvases crop each side independently and stack the friends. The last camera position and the overview use the same store dimensions.

The featured score is **91/100**. The [Dart fixture test](../test/landing_story_test.dart) evaluates four outfits using the Flutter service. The example shopping verdict is illustrative. Each outfit score comes from the formula, independently of the AI advice. See [the data](src/story/looks.json) and [the product flow](../docs/LANDING_PAGE_PLAN.md#3-what-the-product-actually-does).

### Explore the boutique

Open the [portrait preview](http://127.0.0.1:5179/tools/phone.html) in the development server to watch from 44 seconds and explore the live store. Choose a phone or tablet width without changing the playhead. Portrait MP4s end on “Rediscover your wardrobe.” The interactive controls appear on the site.

- [The overview](http://127.0.0.1:5179/atelier) shares the last camera position with the film. On phones, the frame cuts off some furnishings at the two edges while keeping the people, the door and all four destinations in view.
- [The fitting rooms](http://127.0.0.1:5179/fitting-rooms) show the closet and lookbook. [The rail](http://127.0.0.1:5179/should-i-buy) includes a shopping check and two examples from Su’s story. Browse or enlarge the localized examples. Escape dismisses the enlarged view first.
- [The bench](http://127.0.0.1:5179/the-science) keeps the camel blazer and changes the rest of the outfit. The two sets of weighted bars use the Dart fixtures for Su’s 91 and 86. [The counter](http://127.0.0.1:5179/pricing) compares plan benefits. [The entrance](http://127.0.0.1:5179/download) opens the app options.
- [Moments.tsx](src/Moments.tsx) schedules one short gesture at a time. The mirror and fitting rooms share Closet. Su and the rack share Shopping. The wheel and bench share Scoring. Both people at the counter and the counter itself open Plans. Hover or focus to see a gesture, then select to zoom. One camera keeps the gesture running as you move in or out. The character lines are placeholders in [language.ts](src/story/language.ts). Touch screens show them under the close-up. Pause leaves dialogue available. Reduced motion and Data Saver skip the clips. Hidden tabs suspend them.

**Get the app** links to the [App Store](https://apps.apple.com/app/id6853576351) and `/app/`. Android stays marked as coming soon until the public listing is verified. Log in and Sign up use the existing Google sign-in flow at `/login`. On phones the account icon opens the same page. Vite development links to the production account pages. Use [the combined local build](../README.md#run-the-web-app-locally) for end-to-end checks. The [production image](../Dockerfile.cloudrun) serves the landing page and Flutter from one Go server.

## Test and build

Run in `landing/`. Browser tests start and stop a production preview on 127.0.0.1 port 4197.

```sh
npm test
npm run build
npm run test:browser
```

The default browser is installed Google Chrome. Set `PW_CHANNEL=chromium` for a Playwright Chromium install. With Playwright Firefox or WebKit installed, run `PW_BROWSER=firefox npm run test:browser` or `PW_BROWSER=webkit npm run test:browser`. The full playback test watches all 14 shots, checks that each character clip actually plays and reports any off-site requests.

From the repository root, verify or intentionally refresh the scoring data after a change to the featured garments or formula.

```sh
flutter test test/landing_story_test.dart
flutter test --dart-define=EXPORT_STORY=true test/landing_story_test.dart
```

## Export review movies

With Chrome and FFmpeg including libx264 available, run in `landing/`.

```sh
npm run render -- en both 60
npm run render -- tr both 60
npm run review
```

Arguments select language (`en` or `tr`), shape (`wide`, `tall`, `both`), frame rate (2–60, default 30) and an optional output directory. [The renderer](tools/render.mjs) builds an isolated review version and steps the real scene clock. It keeps the wordmark, captions and phone UI and hides interactive controls. At 60 fps, each silent H.264 file has 2,970 frames at 1600 × 900 or 900 × 1600. The default destination is `build/ruella-intro/` at the repository root, outside the public bundle.

**Compare the cuts offline.** `npm run review` uses FFprobe to check the exported formats and durations and creates `build/ruella-intro/review.html`. Open it in a browser. Keep the MP4s and `review-fonts/` next to it. The viewer synchronizes desktop and phone, keeps the current time across languages and offers half and quarter speed. Use the arrow keys to inspect individual frames or the bracket keys to step between shots. For a different output folder, run `npm run review -- /path/to/movies`.

To serve the default export directory locally, run `npm run review:serve` and open [the comparison viewer](http://127.0.0.1:5180/review.html).

Production assets live under `public/_l/`. The browser uses the individual clips, never the exported review movies. The [font notice](public/_l/fonts/OFL.txt) and [library notices](public/_l/THIRD-PARTY-NOTICES.txt) ship with the preview.
