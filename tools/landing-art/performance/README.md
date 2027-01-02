# Ask Ruella motion sources

The [approved storyboard](../../../docs/landing/intro/) establishes the look of Ela, Su and the boutique. The [player](../../../landing/README.md) ships 12 short muted intro clips, three boutique gestures and local image layers. The artwork here is for editing and rebuilding the film. The hosted page only needs the output in `landing/public/_l/`.

## Rebuild

The clips use Bash, a C++17 compiler with OpenMP, and FFmpeg with libx264 and libwebp. The phone inserts also use Python 3 with fontTools and Brotli for the local typefaces. The sources are already in the repository. Rebuilding needs no image service or network access.

From the repository root, render the two cuts for a single performance.

```sh
tools/landing-art/performance/render.sh snap snap-tall
```

To rebuild the performances, posters, phone inserts, typography and icon, run these scripts in order.

```sh
tools/landing-art/performance/render.sh
tools/landing-art/performance/inserts.sh
tools/landing-art/performance/ambient.sh
(cd landing && npm test)
```

For experiments, choose an absolute `OUT_DIR` ending in `intro`. The inserts script places fonts and the monogram one level above it. This example keeps the existing film intact.

```sh
OUT_DIR="$PWD/tmp/motion-test/intro" FPS=12 CRF=22 tools/landing-art/performance/render.sh call reveal
OUT_DIR="$PWD/tmp/motion-test/intro" tools/landing-art/performance/inserts.sh
```

The release clips use 60 fps, CRF 18, BT.709, H.264, 4:2:0 and a fast-start MP4 container. Keep the sequence length in [the player model](../../../landing/src/story/model.ts) aligned with the durations in [render.sh](render.sh). The optional FFprobe test checks all 12 files. Exporting a whole film including the localized phone UI is a [separate step](../../../landing/README.md#export-review-movies).

## Where to make an edit

| Source | Motion and registration |
| --- | --- |
| [studio.h](studio.h) | Reference-space masks, joints, perspective, head surface, eyelids, mouth and floor shadows. Positions use reference pixels with positive Z toward the lens. The neutral pose samples the reference at its original coordinates. |
| [chair.h](chair.h) | Ela looks down at the chair. The landscape opening and the portrait opening have separate references and facial coordinates. |
| [snap.h](snap.h) | The wrist lifts the camera. The image on the handset follows the shirt until the pad touches the shutter. A short exposure change freezes the capture. |
| [closet.h](closet.h) | The shirt, trousers, shoes and trench follow distinct trajectories. Their impact times also drive Ela’s wrist and gaze. |
| [call.h](call.h) | The two performances share one 1672 × 940 clip. The React stage crops each 836 × 940 half independently when needed. Keep the seam and the response at 1.75 seconds aligned with the subtitles. |
| [scan.h](scan.h) | Su raises the handset toward the black blazer and the viewfinder settles on the garment. |
| [decision.h](decision.h) | Su lifts the camel blazer and lowers the phone. The lining moves across this shot in the browser, covering the edit to the store. |
| [reveal.h](reveal.h) | Su’s legs solve from hip to planted ankle. A separate shoulder and hanger pivot let the blazer swing. The last stride settles into the pose used on the overview poster. |
| [ambient.cpp](ambient.cpp) | The mirror pose and reflection, Su’s coat lift and the checkout exchange begin and end on the reveal poster. Rebuild one 3-second, 30 fps crop with `ambient.sh mirror`, `ambient.sh coat` or `ambient.sh counter`. |
| [film.cpp](film.cpp) | Reads uncompressed RGB textures and emits ordered frames from the pose functions. |
| [inserts.sh](inserts.sh) | Crops the four mannequin views and product details. [fonts.py](fonts.py) subsets the project fonts with distinct family names and retains the original copyright and license. |

The C++ renderer follows the UV-registered mesh approach in the sibling Tabak project’s `tools/plate-art/acting.cpp`. The poses and masks here use Ruella’s own references. The renderer projects textured triangles over clean room plates, draws the articulated parts in depth order and uses explicit contact shadows. A new pose that uncovers part of the set may need a matching change to the background plate.

[Stage.tsx](../../../landing/src/stage/Stage.tsx) owns camera framing, the cloth transition, captions and the split call. [Phone.tsx](../../../landing/src/stage/Phone.tsx) handles the inserts and [Gesture.tsx](../../../landing/src/stage/Gesture.tsx) handles the taps and swipes. After changing a grip, measure the usable screen corners again in [phone.css](../../../landing/src/stage/phone.css). Check both arms against the bottom edge at 320 × 568, 390 × 844 and 16:9.

## Source art and provenance

- [Storyboard prompts](../intro-prompts.json) describe the approved references. [Performance prompts](prompts.json) record the OpenAI built-in image generations for the new plates and cutouts, with their references, file paths and transparency. The selected WebP files are the masters for this pipeline.
- Paths in `file` are relative to this directory. Image references are relative to the manifest’s `referenceBase`. Keep the sources in [plates/](plates/) registered to the references before adjusting a mask.
- The six direct-use assets in [the deployed artwork](../../../landing/public/_l/intro/) are `pieces.webp`, `lining.webp`, `ela-view.webp`, `su-view.webp`, `ela-grip.webp` and `su-grip.webp`. Preserve them during a rebuild. Other deployed image layers and clip posters are derived by the scripts.
- The boutique gestures sample the 1672 × 940 reveal poster. Keep the crop rectangles in [ambient.sh](ambient.sh) and [Moments.tsx](../../../landing/src/Moments.tsx) aligned. The checkout uses a hand from the call and Su’s gesture also samples the empty shop plate. The browser projects the rotating fabric swatches onto the wheel inside the stationary brass rim.
