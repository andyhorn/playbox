---
title: "feat: Color Sort — color-matching drag game (WorldId, drag-only batch)"
type: feat
date: 2026-12-22
---

# feat: Color Sort (ticket: sorting game)

## Overview

Build **Color Sort**, a new destination where the child drags loose pieces into
open bins by **color**. It is deliberately not a Shape Sorter extension:
Shape Sorter matches one shape to one silhouette cutout (`52.5px` magnetic
snap, `lib/controllers/shape_sorter_controller.dart`); Color Sort is
**many-to-one** — three pieces of each color go into one color-matched bin,
and the shape of a piece carries no matching information.

Color Sort is a `WorldId` like Shape Sorter, so it reuses that proven shape
end-to-end: a coordinate-aware pure-Dart controller, a Flame game on the
`1366×1024` cover-stage camera, a raw-`Listener` stage widget, `WindDownFade`
nightness, Quiet Mode subdued effects, tap-to-hint, gentle bounce-back with
zero error buzzers, and a calm celebration before a fresh batch. It does
**not** use the v2 `ActivityId` / `VoicePort` / Parent Corner settings
machinery (Letter Find, Number Find, Count Play).

- **Branch:** `feat/color-sort`, cut from `main`.
- **Inputs:** this plan; the Shape Sorter controller/game/stage as the
  template; `docs/plan/2026-12-10-feat-shape-sorter-visual-rollout-plan.md`
  for the Warm Picture-Book look.

## Decisions (settled 2026-12-22)

1. **Sorting rule: color.** Pre-literate and unambiguous at age 3. Shapes are
   reused only as visual variety — a piece's `SorterShapeKind` never decides
   its bin. Core-4 palette (red, blue, yellow, green), three colors dealt
   per batch (see below); orange and purple are a later expansion.
2. **Entry sound: new generated chime.** Synthesize a distinct
   `color_sort_entry` in `tool/generate_sfx.py` (4-note ascending marimba,
   ~0.58 s like its siblings) — do not reuse `shape_sorter_entry`. The
   greeting and color-name voices are *recorded* family voice via
   `tool/voice_phrases.md` + `tool/import_voices.sh` (v1 style), not the v2
   `generate_voice_clips.py` (`say` → `.m4a`) pipeline.
3. **Destination type: `WorldId` like Shape Sorter.** Entry sound + greeting
   voice via `PlayboxController.enterWorld`, routed in `WorldStageRouter`,
   precached automatically through the `WorldId.values` loop in
   `playbox_app.dart`. No `ActivityDefinition`, no `VoicePort`, no
   `ActivitySettingsController` entry.
4. **V1 scope: one batch, drag only.** Fixed batch of 9 pieces (3 per color
   × 3 bins), drag to sort, tap-to-hint, celebration, fresh batch. No levels,
   timer, score, tap-to-place, or Parent Corner setting.
5. **Draft-gated until playtested.** Add `showColorSort`
   (`SHOW_COLOR_SORT`, default `false`) to `DevFlags` and gate on it in
   `isWorldEnabled`, exactly as `showMoveAndGo` works today. Playtest with
   `--dart-define=SHOW_COLOR_SORT=true`; remove the flag in a **separate
   PR** after iPad playtest sign-off, all voice clips bundled, and
   `bash tool/verify.sh` green — never in the first build PR (then it is
   visible by default, like the other Worlds).
6. **Name: "Color Sort"** (`WorldId.colorSort`, accessibility label
   `Color Sort`). No glossary entry yet — Shape Sorter has none either; add
   one only if the term stabilises. Internal target name is `ColorSortBin`
   (not `Drop Zone`, which is Count Play's term, and not `cutout`, which is
   Shape Sorter's).

## Play design

### Batch

- **Palette (core 4, high-contrast, Deep Walnut `#5A4032` outlines):** red
  `#E53935`, blue `#1E88E5`, yellow `#FFCA28`, green `#43A047`. Reuse the
  hue values already used by `ShapeSorterController.colorForShape` so the
  two games read as one family. Orange `#FB8C00` and purple `#8E24AA`
  exist only as a later expansion: with only the core 4, the red/orange and
  purple/blue confusion pairs are eliminated by construction, no deal-time
  exclusion needed.
- **Deal:** pick 3 of the 4 colors, then 3 pieces per color (9 total).
  Avoid repeating the previous batch's color set where possible.
- **Pieces:** each piece gets a random `SorterShapeKind` (repeats allowed —
  shape is decoration, not the key). Tray order is shuffled, and no piece
  starts in the tray column directly beneath its own bin (swap once with a
  random other piece if a deal violates this).
- **Bins:** one open basket per dealt color, across the top row. A bin shows
  its color three ways so the match never depends on color alone in
  isolation: a colored rim, a light interior tint, and a small sample disc
  of that color inside the rim. Zero text on child-facing elements.

### Layout (starting values, measure on iPad)

Virtual viewport `1366×1024`, same as Shape Sorter.

| Element | Starting value |
|---|---|
| Bin centers | `(363, 338)`, `(683, 338)`, `(1003, 338)` — same x as the Shape Sorter cutouts, clear of the top-left Home button and top-right Parent Gate |
| Bin size | ~`280×240`, drawn procedurally (rim + interior) |
| Settle slots inside a bin | offsets `(-62, 28)`, `(62, 28)`, `(0, -38)` from bin center, in arrival order |
| Tray | 3 rows × 3 columns at x `363 / 683 / 1003`, y `610 / 740 / 870`, piece size ~`150` |
| Drag clamp | Shape Sorter's `_dragMarginX 110`, top `140`, bottom `110` |
| Piece size while dragged | scale `1.16` (Shape Sorter) |

### Interactions

| Gesture | Behavior |
|---|---|
| Drag a piece within `90px` of its **matching-color** bin center | Snaps into the next free settle slot, `shapeSnapChime`, spoken color cue (e.g. "Red!"), floating-star burst |
| Drag a piece over a **wrong-color** bin or off all bins | Bounces back to its tray spot, `shapeBounceBack`, no buzzer, no red X |
| Tap a loose piece (no drag) | Pulses its matching bin (hint) |
| Tap a bin that is not full | Pulses one unsorted piece of that color |
| Tap a sorted piece or a full bin | Gentle bounce only — no dead touches |
| Second finger / resting palm | Ignored while a drag is active (single active pointer, as in Shape Sorter) |
| All 9 sorted | Calm celebration ~`1500ms`, `celebrationFanfare`, rotating praise cue, then a fresh batch |

Tuning constants are carried over unchanged unless playtesting says
otherwise: grab radius `125`, drag threshold `16`, hint pulse `1100ms`,
celebration `1500ms`. The one new number is the bin snap radius (`90`, wider
than a cutout's `52.5` because a bin is a bigger target and takes 3 pieces).

### Wind-Down & Quiet Mode

Mirror Shape Sorter exactly: finish an in-progress drag, then dim via
`WindDownFade` (`Nightness 0 → 1`) with `SleepAtmosphereComponent` +
`NightSkyComponent(opacity: () => _fade.nightness)`; any tap in sleep plays
alternating `windDownChime` / `windDownYawn` with rising Zzz particles.
Quiet Mode halves celebration star counts and softens spoken cues through
the existing `SoundIntensity.spokenPrompt` routing. Reuse
`shapeSnapChime`, `shapeHintPop`, `shapeBounceBack`, `celebrationFanfare`,
and `praiseCues` — no new SFX.

## Implementation plan

### 1. Controller — `lib/controllers/color_sort_controller.dart`

- [x] `SortColor` enum (core-4 values) with `colorForSortColor` and
      `voiceCueForSortColor` (new cues, §4).
- [x] `ColorSortBin` (color, position, sorted count) and `ColorSortPiece`
      (id `0..8`, color, shape, tray position, position, `isSorted`,
      `isDragged`) immutable models with `copyWith`.
- [x] `ColorSortController extends ChangeNotifier` on `AudioPort`, `Clock`,
      `ParentSettingsController`, injectable `math.Random`; `effects`
      broadcast stream of `ColorSortEffectEvent` (`pieceSorted`,
      `pieceHintBounce`, `binHintPulse`, `pieceBounceBack`,
      `batchCelebration`, `sleepyZzz`).
- [x] Pointer handlers mirroring Shape Sorter: `handlePointerDown/Move/Up/
      Cancel`, single active pointer, drag-threshold check, clamping,
      `_trySortActivePiece` (color must match the bin under the snap radius,
      otherwise return `false` and bounce back on release), bidirectional
      tap-to-hint, `tick()` for hint/celebration expiry, Wind-Down
      finish-drag-then-sleep and Wake Up handling, `dispose()`.
- [x] `_dealFreshBatch()` with the core-4 palette (3 of 4 colors, 9 pieces)
      and the no-piece-under-its-own-bin swap described above.

### 2. Flame game — `lib/flame/color_sort_game.dart`

- [x] `ColorSortGame extends FlameGame` with `createCoverStageCamera`,
      `WindDownFade`, `update(dt)` calling `controller.tick()` then
      `_fade.advance(dt)`, `@visibleForTesting WindDownFade get fade`, and
      `handlePointerDown/Move/Up/Cancel` translating widget → world offsets
      via `stage.toWorldStageOffset`.
- [x] `ColorSortPlaymatComponent` (priority `0`) loading a new
      `1366×1024` `color_sort_playmat.png` with graceful fallback to
      `skyColor` headlessly, dimmed by nightness — same pattern as
      `ShapeSorterPlaymatComponent`.
- [x] `ColorSortBinComponent` (priority `5`): procedural basket, colored
      rim/interior tint/sample disc, hint-pulse glow, settled pieces drawn
      by their piece components.
- [x] `ColorSortPieceComponent` (priority `10`, `20` while dragged):
      reuses `buildSorterShapePath` from `shape_sorter_game.dart` (do not
      duplicate the 12 shape paths), colored fill + Deep Walnut outline,
      dragged scale `1.16`, bounce-back tween, hint pulse, nightness dimming
      and sleep eyes/Zzz when sleeping.
- [x] `ColorSortCelebrationOverlayComponent` (priority `22`): adapt the
      Shape Sorter sunburst/hero-star/floating-star overlay to a 9-piece
      batch. Copy/adapt inside this file — do **not** refactor
      `ShapeCelebrationOverlayComponent` in this ticket.
- [x] `_handleEffect` wiring: bounce + floating stars on sort, rising
      particles on hint, burst on bounce-back, celebration overlay, Zzz in
      sleep. Quiet Mode halves star counts via `event.subdued`.

### 3. Stage widget — `lib/ui/color_sort_stage.dart`

- [x] `ColorSortStage` mirroring `ShapeSorterStage`: builds controller +
      game from `world.skyColor` / `world.groundColor`, `didUpdateWidget`
      re-init on port change, `Listener` with raw pointer handlers wrapping
      a `Stack` of `GameWidget` + `PaperGrainOverlay`.

### 4. Audio & voice (new cues only)

- [x] `SoundCue`: `colorSortEntry`, `voiceGreetingColorSort`, and
      `voiceColorRed/Blue/Yellow/Green` (core 4 only) in
      `lib/ports/audio_port.dart`; map each in
      `BundledAudioPort.assetForCue` to `color_sort_entry.wav` and
      `voice_*.wav` files.
- [x] Entry chime: add `cue_color_sort_entry` (4-note ascending marimba,
      ~0.58 s) to `tool/generate_sfx.py` and register it in `CUES`, then run
      the script — do not reuse `shape_sorter_entry` (§ Decisions 2).
- [x] Greeting and color-name voices are *recorded* family voice (v1
      style): add phrases to `tool/voice_phrases.md` ("Color Sort!",
      "Red!", …) and import via `tool/import_voices.sh`. That script's
      known-phrase grep only allows `greeting|shape|praise|move` — extend
      it to include `color` first. Not `tool/generate_voice_clips.py`
      (that is the v2 `say` → `.m4a` pipeline). Phrases and
      `import_voices.sh` support done 2026-12-22. The 5 clips were
      generated 2026-12-22 with `voice speak` (the
      `~/Development/voice-tools` CLI, Qwen3-TTS) in the
      `~/Voices/ms_rachel` voice and imported via `import_voices.sh`
      — `bash tool/verify.sh` is green. Approved by Andrew
      2026-12-22. That voice is a description-designed
      preschool-teacher voice, not a recording of Ms Rachel
      herself; family recordings can still overwrite via the same
      import command.
- [x] Ambient: **reuse `AmbientBed.shapeSorter`** for Color Sort in
      `AmbientSoundscapeController._desiredBed` (the switch is exhaustive, so
      this is a forced compile-time reminder). No new ambient asset in v1.

### 5. Shell wiring

- [x] `WorldId.colorSort` in `lib/worlds/world_definition.dart` (append
      after `moveAndGo`) with entry sound, greeting voice, and a palette
      distinct from Shape Sorter's purple.
- [x] `DevFlags.showColorSort` (`SHOW_COLOR_SORT`, default `false`), wired
      into `isWorldEnabled`, `allEnabled`, `==`, `hashCode` (§ Decisions 5).
- [x] `WorldStageRouter` case in `lib/ui/world_stage_view.dart`.
- [x] `_worldOrder` in `lib/ui/home_hub_view.dart`. Note: with the flag
      off the Hub still shows 5 Worlds (3-column grid); with it on, 6
      Worlds still fit the 3-column grid (`useFourColumns` is `count > 6`)
      before any v2 Activities are enabled.
- [x] `WorldAssets`: `colorSortPlaymat` / `colorSortPlaymatAsset`,
      `colorSortImageAssetPaths` included in `activeImageAssetPaths`, and
      `home_color_sort.png` in `homeCardImageAsset`. Home Hub precaching
      picks it up via the existing `WorldId.values` loop.

### 6. Art

- [x] Generate one `1366×1024` Warm Picture-Book playmat
      (`color_sort_playmat.png`) and one Home Hub tile
      (`home_color_sort.png`) via the existing `agy` →
      `tool/process_storybook_assets.py backdrop` pipeline; visual sign-off
      before copying into `assets/images/`. Cap: two regenerations per
      image; if the playmat is rejected, fall back to reusing
      `shape_sorter_playmat.png` and record the fallback.
      **Done 2026-12-22:** generated with `agy -p` (after an HTTP 429
      quota reset) and processed with `tool/process_storybook_assets.py
      backdrop` (ImageMagick 7.1.2). Signed off by Andrew 2026-12-22 and
      copied from `.scratch/color-sort-art/processed/` into
      `assets/images/`, replacing the interim fallbacks (Shape Sorter
      playmat copy and stdlib-Python home tile).
- [x] Bins and pieces are procedural Flame drawing (no sprites).

### 7. Tests

- [x] `test/controllers/color_sort_controller_test.dart` (mirror
      `shape_sorter_controller_test.dart`): core-4 deal — 3 of the 4
      colors, 9 pieces, 3 per color; no piece starts under its own bin;
      correct-bin snap sorts and increments; wrong-bin drop bounces back
      with no state change; release off all bins bounces back; tap piece
      hints its bin, tap unfilled bin hints a matching piece; sorted piece
      tap bounces; 9/9 triggers celebration then a fresh batch; second
      pointer ignored during a drag; Wind-Down finishes an active drag then
      sleeps; Wake Up restores play; Quiet Mode marks effects `subdued`.
- [x] `test/ui/color_sort_flow_test.dart` (mirror
      `shape_sorter_flow_test.dart`): enter from the Home Hub with the flag
      on, drag a piece into its bin, hint on tap, celebration on batch
      completion, Home return.
- [x] `test/ports/bundled_audio_port_test.dart`: new cues map to bundled
      files. `test/ui/sprite_assets_test.dart`: playmat + Home tile present
      and correctly sized. `test/config/dev_flags_test.dart`: new flag
      defaults off, `allEnabled` turns it on, `isWorldEnabled` honors it.
      All passing (see §4 for the TTS stand-ins).
- [x] Extend `integration_test/ipad_walkthrough_test.dart` only if it
      enumerates `WorldId`s — check at build time, do not force it.

### 8. Verification

- [x] `bash tool/verify.sh` (`fvm flutter analyze` + `fvm flutter test`)
      passes with zero issues.
- [ ] `fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart`
      (if extended in §7).
- [ ] iPad playtest with `--dart-define=SHOW_COLOR_SORT=true`: bin
      contrast (yellow on the cream playmat), snap radius feel, hint
      clarity, Wind-Down mid-drag, celebration calmness. Sign-off, all
      voice clips bundled, `verify.sh` green — then remove the
      `SHOW_COLOR_SORT` flag in a separate PR (§ Decisions 5), never in
      the first build PR.

## Non-goals

- Progressive rounds (more bins/pieces), size or shape sorting, themed
  sorting (animals, fruit, laundry), tap-to-place, scores, timers, Parent
  Corner settings, a new ambient bed, Rive actors.
- Refactoring Shape Sorter's controller, game, or celebration overlay.
- A glossary entry (add later if "Color Sort" / "Bin" stabilise).

## Settled questions (2026-12-22, recorded in § Decisions)

- **Palette:** core 4 for v1 (red, blue, yellow, green); orange and
  purple are a later expansion — confusion pairs eliminated by
  construction.
- **Entry sound:** new synthesized `color_sort_entry` in
  `tool/generate_sfx.py`; greeting/color voices recorded via
  `tool/voice_phrases.md` + `tool/import_voices.sh`.
- **Flag removal:** separate PR, only after iPad playtest sign-off, all
  voice clips bundled, and `bash tool/verify.sh` green.

## Risks

| Risk | Mitigation |
|---|---|
| Color confusion (yellow on cream playmat) | Core-4 palette eliminates red/orange and purple/blue pairs by construction; bins carry rim + tint + sample disc; playtest checks yellow contrast first |
| Snap radius feels wrong for a 3-piece bin (too eager / too tight) | `90` is a starting value only; tune in playtest before removing the flag |
| Reusing `buildSorterShapePath` couples the two games | Acceptable — the paths are pure functions of shape + size; a future extraction can move them to `world_stage_primitives.dart` without touching either game |

## References

- Template: `lib/controllers/shape_sorter_controller.dart`,
  `lib/flame/shape_sorter_game.dart`, `lib/ui/shape_sorter_stage.dart`,
  `test/controllers/shape_sorter_controller_test.dart`,
  `test/ui/shape_sorter_flow_test.dart`.
- Shell: `lib/worlds/world_definition.dart`, `lib/config/dev_flags.dart`,
  `lib/ui/world_stage_view.dart`, `lib/ui/home_hub_view.dart`,
  `lib/controllers/ambient_soundscape_controller.dart`,
  `lib/ui/playbox_app.dart` (precache loop).
- Audio: `lib/ports/audio_port.dart`, `lib/ports/bundled_audio_port.dart`,
  `tool/generate_sfx.py` (entry chime), `tool/voice_phrases.md` +
  `tool/import_voices.sh` (recorded greeting/color voices).
- Art: `lib/worlds/world_assets.dart`, `tool/process_storybook_assets.py`,
  `docs/plan/2026-12-10-feat-shape-sorter-visual-rollout-plan.md`.
