# Clothes Combination Suggestion Engine — Full Spec

---

## 1. Data Model Assumptions

Each clothing item has:
- `id`: unique identifier
- `name`: display name
- `category`: one of `top`, `bottom`, `dress`, `outerwear`, `shoes`, `accessory`, `headscarf`
- `season`: one of `spring`, `summer`, `fall`, `winter`, `all`
- `occasions`: list of one or more from `casual`, `formal`, `work`, `sport`, `evening`, etc.
- `colors`: ordered list of hex values (first = dominant color)

---

## 2. Combination Generation Rules

### 2.1 Category Slot Rules

A valid combination fills **slots**. There are two outfit structures:

**Structure A — Separates:**
- Exactly 1 `top` (required)
- Exactly 1 `bottom` (required)
- 0 or 1 `outerwear` (optional)
- 0 or 1 `shoes` (optional but recommended)
- 0+ `accessory` (optional)
- 0 or 1 `headscarf` (optional, required in hijabi mode)

**Structure B — Dress:**
- Exactly 1 `dress` (required, replaces top + bottom)
- 0 or 1 `outerwear` (optional)
- 0 or 1 `shoes` (optional but recommended)
- 0+ `accessory` (optional)
- 0 or 1 `headscarf` (optional, required in hijabi mode)

**Hard constraints:**
- No two items from the same category in one combination (except `accessory`)
- A `dress` cannot appear with a `top` or `bottom`
- A `top` cannot appear without a `bottom` and vice versa

### 2.2 Season Filter

User selects a season. Only items where `item.season == selectedSeason OR item.season == "all"` are eligible.

All pieces in a combination must pass this filter. There is no mixing — a winter coat cannot appear in a summer combination even if everything else is summer.

### 2.3 Occasion Filter

User selects an occasion. An item is eligible if `selectedOccasion ∈ item.occasions`.

Unlike season, **pieces can have different occasion lists** — they just all need to include the selected occasion. A shirt tagged `[casual, work]` and pants tagged `[work, formal]` can both appear in a `work` combination.

### 2.4 Hijabi Mode

A toggleable boolean setting, persisted in user preferences.

When **enabled**:
- Every combination **must** include exactly 1 `headscarf`
- Combinations without a headscarf are invalid and excluded
- If the user has no headscarves matching the season/occasion filter, no combinations are generated (show appropriate message)

When **disabled**:
- `headscarf` items are treated as optional accessories
- They may still appear in combinations but are not required

### 2.5 Exclude Already-Saved Combinations

Before presenting results, filter out any combination that matches an already-saved combination (compare by set of item IDs).

---

## 3. Color Harmony Scoring

### 3.1 Hex → HSL Conversion

For every color, convert hex to HSL:
- **H** (hue): 0–360°
- **S** (saturation): 0–100%
- **L** (lightness): 0–100%

All scoring operates on HSL values.

### 3.2 Neutral Detection

A color is **neutral** if ANY of these are true:
- `S < 12%` (grays, black, white)
- `L < 12%` (near-black regardless of hue)
- `L > 92%` (near-white regardless of hue)
- Hue 30–50° AND S < 30% AND L between 40–85% (beige/khaki/tan)
- Hue 215–245° AND S between 15–50% AND L between 10–30% (navy)
- Hue 200–230° AND S between 30–60% AND L between 40–60% (denim blue)

Neutral colors are **universal matches**. When scoring a pair where at least one color is neutral, return a fixed high score (e.g., 0.85) and skip harmony calculation.

### 3.3 Earth Tone Detection

A color is an **earth tone** if:
- Hue 0–50° AND S between 15–60% AND L between 20–55%

This captures olive, rust, tan, burgundy, terracotta, etc.

When both colors in a pair are earth tones, return a fixed score of 0.80 regardless of their hue difference. Earth tones are a recognized fashion cluster that doesn't map cleanly to geometric harmony.

### 3.4 Hue Difference Calculation

Hue is circular (0° == 360°), so:

```
Δhue = min(|H1 - H2|, 360 - |H1 - H2|)
```

This always gives a value between 0° and 180°.

### 3.5 Harmony Classification

Given Δhue, classify the pair using a **tolerance of ±15°**:

| Harmony | Target Δhue | Range | Base Score |
|---|---|---|---|
| Monochromatic | 0° | 0–15° | 1.0 |
| Analogous | 30° | 16–45° | 0.9 |
| Triadic | 120° | 105–135° | 0.6 |
| Split-complementary | 150° | 136–165° | 0.7 |
| Complementary | 180° | 166–180° | 0.8 |
| **No harmony (clash)** | — | 46–104° | 0.0 |

The 46–104° dead zone is the "clash zone" — colors that are too far apart to be analogous but too close to be triadic. These look unintentional.

### 3.6 Saturation Similarity Bonus

```
sat_diff = |S1 - S2| / 100
saturation_bonus = 0.2 × (1 - sat_diff)
```

Range: 0.0 to 0.2. Identical saturation = full bonus. Muted + vivid = no bonus.

### 3.7 Lightness Contrast Bonus

```
light_diff = |L1 - L2| / 100
lightness_bonus = 0.2 × light_diff    (capped at 0.2)
```

Range: 0.0 to 0.2. Some contrast is good. Identical lightness = no bonus.

### 3.8 Pair Score Formula

```
pair_score = harmony_base_score + saturation_bonus + lightness_bonus
```

Maximum possible: 1.0 + 0.2 + 0.2 = **1.4**

For neutral pairs: fixed **0.85** (skip the formula).
For earth tone pairs: fixed **0.80** (skip the formula).

### 3.9 Combination Score (Multi-Color Palette Scoring)

Given a combination of items, each with 1+ colors:

**Step 1:** Collect all cross-piece color pairs.
- For items A (colors [a1, a2]) and B (colors [b1, b2]):
  - Pairs: (a1,b1), (a1,b2), (a2,b1), (a2,b2)
- Do NOT pair colors within the same item.

**Step 2:** Weight by dominance.
- First color in an item's list = dominant (weight 2.0)
- All other colors = accent (weight 1.0)
- Pair weight = `weight(Ci) × weight(Cj)`

**Step 3:** Compute weighted average and weakest-link penalty.

```
weighted_avg = Σ(pair_score × pair_weight) / Σ(pair_weight)
min_score = min(all pair_scores)
clash_penalty = max(0, 0.4 - min_score) × 0.5

combination_score = weighted_avg - clash_penalty
```

The clash penalty kicks in when any pair scores below 0.4, dragging down the whole combination. One bad pair ruins an outfit.

### 3.10 Normalize Final Score

Normalize to 0–100 for display:

```
display_score = clamp(combination_score / 1.4 × 100, 0, 100)
```

---

## 4. Output

For a given season + occasion + hijabi mode selection:

1. Generate all valid combinations per slot rules (§2)
2. Filter by season (§2.2), occasion (§2.3), hijabi mode (§2.4)
3. Exclude already-saved combinations (§2.5)
4. Score each combination (§3)
5. Sort by `display_score` descending
6. Return the ranked list with score and harmony breakdown per pair (for optional UI detail)

---

## 5. Tuning Notes for the Implementing Agent

- The **±15° tolerance**, **harmony base scores**, and **clash zone range** are the primary knobs. Start with these values and adjust based on testing with real wardrobe data.
- The **neutral detection thresholds** may need expansion — test with actual clothing photos to see if common neutrals are being missed.
- For performance: if the wardrobe is large, the combination space explodes combinatorially. Consider generating only top+bottom+shoes first, scoring those, then layering in outerwear/accessories only for top-N candidates.
- Accessory limit: cap at 2–3 accessories per combination to keep the space manageable.
