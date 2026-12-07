# Typography and 26-item US-phonics anchor-icon catalog

Type: grilling
Status: resolved
Blocked by: 09

## Question

Grounded in [Age-3 letters and numbers pedagogy and content scope](./02-pedagogy-and-content-scope.md), [Concrete v2 Activity lineup and interaction loops](./07-v2-activity-lineup-and-core-loops.md), and the rendering approach chosen in [Rendering architecture for Activities (Flame canvas vs Flutter widgets)](./09-activity-rendering-architecture.md):

1. **Child-friendly typography:** Which offline-bundled font family (with unambiguous **single-story lowercase `a` and `g`**, distinct `I`/`l`/`1`, and high-contrast rounded numerals for `1–10`) should Playbox v2 use on **Choice Tiles** and the **Count Play** live counter, and what minimum sizing/contrast targets apply across `Uppercase`, `Aa` pairs, and `Lowercase`?
2. **26-item US-phonics anchor word & icon catalog:** Lock down the exact 26 concrete anchor words (`A`–`Z`) and matching Playbox-style visual icons for **Letter Find** reward reveals (strictly honoring standard US early phonics from ticket `02` — short vowels, hard `C`/`G`, `Q` `/kw/`, `X` `/ks/` ending sound like Box or Fox, and favoring Playbox-friendly objects like `F` → Fire truck where natural), plus the curated set of rotating **Count Play** props and **Drop Zone** containers.

## Answer

### 1. Offline-Bundled Typography
- **Font family:** Bundle **Andika** (SIL International, **SIL Open Font License 1.1**) offline under `assets/fonts/` and declare it in `pubspec.yaml` (`Andika-Bold.ttf` [weight 700] for all **Activity** glyphs and **Home Hub** mini tiles; optional `Andika-Regular.ttf` [400] for secondary labels).
- **Early-literacy glyph guarantees & open-top `4`:** Andika natively provides single-story lowercase `a` and `g`, barred uppercase `I`, curved-tail lowercase `l`, distinct numeral `1` (flag + base), and clear `b/d/p/q` differentiation. Enable Andika's handwritten-style **open-top numeral `4`** (`cv04=1`) — baked directly into the bundled `Andika-Bold.ttf` via SIL TypeTuner Web (with `FontFeature('cv04', 1)` documented as fallback) so Flutter `Text` and Flame `TextPainter` render identically with zero engine variance.
- **Choice Tile visual grammar & contrast (`1366×1024` Flame canvas):**
  - Keep all 3 **Choice Tiles** (`~240–280pt` square) visually uniform inside a **Prompt** — **warm ivory faces (`#FFFDF7`)**, **high-contrast dark charcoal ink (`#1E293B`, WCAG AAA `>12:1`)**, and a subtle soft Activity-themed border — so a 3-year-old focuses purely on letter/numeral shapes without color cues and the golden glow on success / Miss 2 spotlight reads unmistakably.
  - **Sizing targets:**
    - Single glyphs (`Uppercase` `A–Z`, `Lowercase` `a–z`, `Number Find` `1–9`): **`~136–152pt` bold** (`~124pt` bold for two-digit `10` to preserve generous interior padding).
    - `Aa` pairs (`Upper + Lower`): **`~108–116pt` bold** side-by-side (`Aa`, `Bb`, `Gg`) centered on the tile.
    - **Count Play** live written numeral counter: **`~128–144pt` bold** dark charcoal (`#1E293B`) on a high-contrast warm ivory badge beside/above the **Drop Zone** (hidden before the first drop, popping gently on each increment `1` → `N`).

### 2. Home Hub Activity Card Alignment (`08` Cross-Ref)
- **Letter Find (`A B C`) & Number Find (`1 2 3`):** Render as live Flutter mini **Choice Tiles** using the bundled **Andika Bold** font (colorful static landmarks per [Home Hub navigation for Worlds and Activities](./08-home-hub-navigation-for-worlds-and-activities.md)), guaranteeing 100% live glyph fidelity at every iPad scale with zero rasterized text drift.
- **Count Play:** Render using a dedicated bundled illustrated PNG badge (`assets/images/home_count_play.png`) depicting 3 Playbox props hopping into an open-top **Drop Zone**, drawn in the exact sprite style and palette of **Count Play**.

### 3. 26-Item Standard-US Phonics Anchor Catalog (`A–Z`)
Locked catalog strictly following [Age-3 letters and numbers pedagogy and content scope](./02-pedagogy-and-content-scope.md) (short vowels `A/E/I/O/U`, hard `C`/`G`, `Q` `/kw/`, ending `/ks/` for `X`, zero consonant-blend or digraph traps such as `tr-`/`st-`/`wh-`, concrete toddler-recognizable silhouettes):

| Letter | Sound | Anchor Word | Sprite Source |
|---|---|---|---|
| **A** | `/æ/` | **Apple** | New (`anchors/anchor_a_apple.png`; also reused in **Count Play**) |
| **B** | `/b/` | **Bus** | New (`anchors/anchor_b_bus.png`) |
| **C** | `/k/` | **Cat** | **Reused v1** (`assets/images/tabby_cat.png`) |
| **D** | `/d/` | **Duck** | New (`anchors/anchor_d_duck.png`) |
| **E** | `/ɛ/` | **Egg** | New (`anchors/anchor_e_egg.png`) |
| **F** | `/f/` | **Fire truck** | **Reused v1** (`assets/images/fire_truck.png`) |
| **G** | `/g/` | **Goat** | New (`anchors/anchor_g_goat.png`) |
| **H** | `/h/` | **Hat** | New (`anchors/anchor_h_hat.png`) |
| **I** | `/ɪ/` | **Igloo** | New (`anchors/anchor_i_igloo.png`) |
| **J** | `/dʒ/` | **Jet** | New (`anchors/anchor_j_jet.png`) |
| **K** | `/k/` | **Kite** | New (`anchors/anchor_k_kite.png`) |
| **L** | `/l/` | **Lion** | New (`anchors/anchor_l_lion.png`) |
| **M** | `/m/` | **Moon** | New (`anchors/anchor_m_moon.png`) |
| **N** | `/n/` | **Nest** | New (`anchors/anchor_n_nest.png`) |
| **O** | `/ɑ/` | **Octopus** | New (`anchors/anchor_o_octopus.png`) |
| **P** | `/p/` | **Pig** | New (`anchors/anchor_p_pig.png`) |
| **Q** | `/kw/` | **Queen** | New (`anchors/anchor_q_queen.png`) |
| **R** | `/ɹ/` | **Rocket** | New (`anchors/anchor_r_rocket.png`) |
| **S** | `/s/` | **Sun** | New (`anchors/anchor_s_sun.png`) |
| **T** | `/t/` | **Turtle** | New (`anchors/anchor_t_turtle.png`) |
| **U** | `/ʌ/` | **Umbrella** | New (`anchors/anchor_u_umbrella.png`) |
| **V** | `/v/` | **Van** | New (`anchors/anchor_v_van.png`) |
| **W** | `/w/` | **Wagon** | New (`anchors/anchor_w_wagon.png`) |
| **X** | `/ks/` | **Fox** | New (`anchors/anchor_x_fox.png`) |
| **Y** | `/j/` | **Yo-yo** | New (`anchors/anchor_y_yoyo.png`) |
| **Z** | `/z/` | **Zebra** | New (`anchors/anchor_z_zebra.png`) |

- **Uniform spoken reinforcement frame (all 26 letters including `X`):** `"A! A says /æ/ — Apple!"` … `"X! X says /ks/ — Fox!"` … `"Z! Z says /z/ — Zebra!"` — keeping identical cadence across all 26 voice clips in [Spoken voice sourcing and Parent Voice Recorder decision](./06-voice-sourcing-and-parent-voice.md).

### 4. Count Play Props, Drop Zones & Sprite Pipeline
- **Sprite reuse & visual cohesion:** Reuse existing v1 World PNG sprites directly whenever an anchor or **Count Play** prop overlaps a v1 World object (`tabby_cat.png`, `fire_truck.png`, `traffic_cone.png`, `fire_hydrant.png`). Illustrate all new v2 PNG sprites in the identical bold-outline warm storybook-toy style under `assets/images/activities/` (explicitly listed in `pubspec.yaml` and typed via a new `ActivityAssets` class mirroring `WorldAssets` in `lib/worlds/world_assets.dart`).
- **6 rotating Count Play props:**
  1. **Traffic Cone** *(reused `traffic_cone.png`)*
  2. **Fire Hydrant** *(reused `fire_hydrant.png`)*
  3. **Tabby Cat** *(reused `tabby_cat.png`)*
  4. **Mini Fire Truck** *(reused `fire_truck.png`)*
  5. **Apple** *(reused `anchors/anchor_a_apple.png`)*
  6. **Wooden Block** *(new `count_play/prop_wooden_block.png`)*
  - Plus 1 new **Golden Star** sprite (`count_play/fx_star.png`) for the 5-prompt mini-round star/prop shower finale.
- **3 oversized open-top Drop Zone containers** *(new wide-mouth PNGs under `assets/images/activities/count_play/` so up to 10 props visibly settle inside)*:
  1. **Dump Truck Bed** (`drop_zone_dump_truck_bed.png`)
  2. **Toy Crate** (`drop_zone_toy_crate.png`)
  3. **Woven Basket** (`drop_zone_woven_basket.png`)
- **Curated thematic pairings (rotated via shuffle bag, zero back-to-back repeats):**
  - **Dump Truck Bed:** Traffic Cones, Wooden Blocks, Mini Fire Trucks
  - **Toy Crate:** Wooden Blocks, Mini Fire Trucks, Traffic Cones, Fire Hydrants
  - **Woven Basket:** Apples, Tabby Cats, Fire Hydrants
- **Total net-new v2 PNG assets:** 30 PNGs (`24` new anchor icons + `1` Wooden Block + `1` Golden Star + `3` open-top **Drop Zones** + `1` `home_count_play.png`).

### 5. Domain Modeling & ADR Check
- **`GLOSSARY.md`:** No new pure-domain terms needed; all decisions use existing canonical terms (**Activity**, **Prompt**, **Choice Tile**, **Drop Zone**, **Home Hub**).
- **ADR:** No ADR needed — bundled font choice and asset/word catalogs are straightforward to revise and well-documented directly in the v2 spec.

## Comments

- **2026-12-06 (Cross-ref from `08`):** Per [Home Hub navigation for Worlds and Activities](./08-home-hub-navigation-for-worlds-and-activities.md), the 3 **Home Hub** **Activity** cards use static `"A B C"` tiles (**Letter Find**), `"1 2 3"` tiles (**Number Find**), and 3 Playbox props hopping into a **Drop Zone** (**Count Play**) — align their glyph style and illustrated props with the font and prop catalog finalized here.
- **2026-12-06 (Unblocked):** [Rendering architecture for Activities (Flame canvas vs Flutter widgets)](./09-activity-rendering-architecture.md) is now resolved with **All-Flame** (`PlayboxActivityGame` at `1366×1024`). Offline-bundled TTF/OTF fonts render identically via `TextPainter` on Flame **Choice Tiles** and the **Count Play** live counter (and via Flutter `Text` on **Home Hub** cards), while anchor icons, **Count Play** props, and **Drop Zone** containers load as bundled 2D PNG sprites via generalized `BundledSprite`.
