# Playbox Phase 3 — Cohesive Warm Picture-Book Polish Spec

**Status:** Approved (Stage 1 visual checkpoint active)  
**Target Platform:** iPad landscape (`1366×1024` fixed virtual canvas), Flutter (FVM) + Flame  
**Constraints:** Ad-free, 100% offline-first, zero `Text` widgets on child-facing surfaces, zero error buzzers or fail states, preserve all Phase 1 & Phase 2 playtested mechanics and shell safety guarantees.

---

## 1. Creative North Star

- **Visual Art Direction:** **Warm Picture-Book** inspired by Sago Mini, Pok Pok, and classic gouache board books.
  - Soft warm-brown storybook edges (`#5A4032`) replacing harsh dark `#232B38` outlines.
  - Subtle watercolor-paper grain overlay tying every screen together into one hand-painted storybook.
  - Sunlit, warm, desaturated-natural palette:
    - Paper Cream `#FAF4E6`, Warm Parchment `#F2E6CE`, Birch Wood `#D8B07E`, Deep Walnut `#5A4032`
    - Terracotta Red `#D9533F`, Marigold Ochre `#E9B44C`, Sage Meadow `#7BA674`, Sky Watercolor `#9BC8DE`, Soft Slate `#6C8294`, Dusk Indigo `#2B3553`
- **Pacing & Animation Energy:** **Calm, unhurried Montessori / Pok Pok energy everywhere.**
  - Preserve all playtested gameplay mechanics exact:
    - **Shape Sorter:** `52.5px` magnetic snap radius, 12 shapes, non-repeating 3-shape boards, bidirectional tap-to-hint.
    - **Airplane Sky:** Fixed horizontal position (`x = 340`), drag anywhere in the sky to set altitude (amended 2026-12-07 after toddler playtest), barrel roll tap.
    - **Move & Go:** `5.2s` horizon obstacle approach, rear-facing runner, comical stumble/rub-head recovery, Forest Trail & Town Street cycling.
    - **Fire Station & Dig Site:** All existing Tap/Drag/Hotspot behaviors intact.
  - Upgrade transitions, ambient life, and celebrations to calm storybook motion: warm cream cross-fades between Home Hub and destinations, slow drifting clouds/sunbeams, gentle floating paper stars and soft warm sunbursts instead of rapid bright confetti bursts, and gradual Wind-Down twilight dimming.

---

## 2. Asset & Tooling Pipeline

- **OpenPencil (`design/playbox-storybook.fig`):** Visual source of truth for color & spacing tokens, Playroom Home Hub composition, child-facing tactile button chrome, Parent Corner storybook card, App Icon, and Launch Screen.
- **Google Gemini (`image-generator`):** Cohesive Warm Picture-Book gouache backdrops (`1366×1024`), Sunlit Playroom Home Hub scene, illustrated hero toys/obstacles (cleaned transparent PNGs), subtle seamless watercolor-paper grain texture, and the Storybook Wooden Toy-Box App Icon.
- **Rive (`.riv`) + Graceful Flame Fallbacks (`assets/rive/` & `docs/rive-contracts.md`):**
  - 6 pluggable Rive hero actor slots:
    1. `assets/rive/fire_truck.riv`
    2. `assets/rive/excavator.riv`
    3. `assets/rive/dump_truck.riv`
    4. `assets/rive/crane.riv`
    5. `assets/rive/airplane.riv`
    6. `assets/rive/move_runner.riv`
  - Every slot has a documented artboard size, state-machine name, and boolean/trigger inputs (`isSleeping`, action triggers, pose states).
  - When a `.riv` file is absent, the slot seamlessly renders our Warm Picture-Book Flame sprite/articulated component so Playbox ships complete immediately and upgrades automatically when `.riv` files are dropped in.

### Two-Stage Visual Sign-Off
1. **Stage 1 (Pilot Checkpoint):** OpenPencil design file + Storybook Wooden Toy-Box App Icon + Sunlit Playroom Home Hub (backdrop + 5 illustrated toys) + **Fire Station** pilot destination (backdrop + Fire Truck + Popup Flames) for user inspection and style sign-off.
2. **Stage 2 (Full Rollout):** Apply the approved style across Dig Site, Airplane Sky, Shape Sorter, Move & Go, Rive slots, shell transitions, audio engine, tactile SFX, ambient soundscapes, and warm spoken voices.

---

## 3. Home Hub & iOS Shell

- **Illustrated Playroom Home Hub:**
  - Sunlit nursery/playroom scene with a warm wooden shelf along the upper wall (sunny window with gently drifting clouds) and a cozy woven rug on warm wood flooring below.
  - **Top wooden shelf (3 toys):** **Airplane** (near the sunny window), **Shape Sorter** wooden tray, **Move & Go** wooden explorer figurine.
  - **Lower woven rug (2 toys):** **Red Fire Truck**, **Yellow Excavator**.
  - Top-right corner stays completely open above the shelf for the 3s **Parent Gate**.
  - Each toy is a generous icon-only tap target (zero `Text`) with subtle idle breathing/sway, soft wooden press-lift feedback on tap, gentle chime, and a warm cream storybook fade into the destination.
- **Tactile UI Chrome:** Soft painted-wood / warm-cream buttons with warm-brown edges for the 0.8s top-left `HomeHoldButton`, 3s top-right `ParentGateButton`, and the Move & Go arrow placed around the runner (amended 2026-12-08: only the prompted arrow is shown).
- **App Icon & Launch Screen:**
  - **App Icon (`1024×1024` + full iOS `AppIcon.appiconset`):** Illustrated Storybook Wooden Toy-Box on warm cream paper with a tiny red fire truck, blue airplane, and golden star peeking out (zero text).
  - **Launch Screen:** Seamless warm watercolor-cream launch background matching the Playroom Home Hub.
- **Parent Corner:** Restyled as a warm storybook parchment card with soft rounded controls, adding a persisted **Ambient Soundscapes** toggle (default `true`, stored under a new optional `ParentSettingsKeys` entry without breaking existing keys). The toggle ships in ticket 06 together with the ambient audio (decided 2026-12-07); ticket 02 does the parchment restyle only.

---

## 4. Audio, Ambient Soundscapes & Warm Spoken Voices

- **Native iOS Audio Engine (`ios/Runner/AppDelegate.swift` + `AudioPort`):**
  - Extend `playbox/audio` MethodChannel with looping ambient bed playback (`playAmbient`, `stopAmbient`, `setAmbientVolume`) featuring smooth cross-fades (~1.2s) and optional subtle pitch variation (`rate` 0.96–1.04) on repeated one-shot SFX taps.
  - Keep headless/test fallback safe when `MissingPluginException` occurs.
- **Gentle Per-Destination Ambient Beds (muted in Quiet Mode):**
  - Default **ON** at gentle ~20% of Master Volume, persisted via Parent Corner's **Ambient Soundscapes** toggle, auto-silenced when **Quiet Mode** is ON.
  - Beds: Fire Station (soft neighborhood breeze & distant birds), Dig Site (warm outdoor breeze), Airplane Sky (airy sky wind & soft chime pad), Shape Sorter (cozy quiet playroom tone), Move & Go (gentle forest breeze / soft town hum), Wind-Down (slow lullaby music-box bed).
- **Rich Tactile SFX:** Replace harsh synthetic sine tones with warmer acoustic/Foley-crafted offline `.wav` files (wood blocks, soft water splash, gentle chimes, soft engines, puffing clouds).
- **Warm Spoken Voices (~25 offline clips, `SoundIntensity.spokenPrompt`):**
  - Destination entry greetings for all 5 destinations (*"Fire Station"*, *"Dig Site"*, *"Airplane Sky"*, *"Shape Sorter"*, *"Move and Go"*) — suppressed during Wind-Down.
  - **Shape Sorter:** Speak all 12 shape names (*"Circle!"*, *"Square!"*, *"Triangle!"*, *"Star!"*, *"Heart!"*, *"Diamond!"*, *"Hexagon!"*, *"Moon!"*, *"Cloud!"*, *"Flower!"*, *"Plus!"*, *"Oval!"*) on snap-match + gentle rotating praise (*"You did it!"*, *"Nice job!"*, *"Way to go!"*) on 3-of-3 board completion. Tap-to-hint remains a calm wooden pop.
  - **Move & Go:** All 4 directional prompts (*"Go Left!"*, *"Go Right!"*, *"Jump Up!"*, *"Duck Down!"*) + gentle celebration praise.
  - **Quiet Mode:** Spoken prompts/names play at 50% relative volume.
  - **Voice Source & Parent Drop-In:** (Amended 2026-12-09: the 4 Move & Go prompts are already done as parent-picked generated voice clips; see ticket 06.) Pause before voice generation for user to install an Apple Premium/Enhanced macOS voice (*Zoe (Premium)* or *Ava (Premium)*), plus provide `tool/import_voices.sh` so Mom/Dad can drop in custom family `.m4a`/`.wav` recordings anytime and auto-normalize them to 16-bit mono 22050 Hz WAVs.

---

## 5. Housekeeping & Verification

- Remove legacy `lib/prototype/` directory and its 3 unused PNGs (`assets/images/fire_hydrant.png`, `assets/images/tabby_cat.png`, `assets/images/traffic_cone.png`).
- Keep `fvm flutter analyze` clean (zero issues), full `fvm flutter test` green (including asset integrity, RIFF WAV validation, Rive fallback unit tests, and Parent Settings ambient toggle tests), and `fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart` green across all 5 destinations.
