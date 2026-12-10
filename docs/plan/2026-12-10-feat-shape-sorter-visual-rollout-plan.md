---
title: "feat: Shape Sorter Warm Picture-Book visual & calm animation rollout (ticket 05a)"
type: feat
date: 2026-12-10
---

# feat: Shape Sorter Warm Picture-Book visual & calm animation rollout (ticket 05a)

> Stage 05a of `.scratch/playbox-phase-3-polish/issues/05-activities-visual-and-animation-rollout.md`. Stage 05b (Move & Go + `move_runner.riv`) is planned separately after 05a merges.

## Overview

Upgrade the **Shape Sorter** Activity (`lib/flame/shape_sorter_game.dart`, `lib/ui/shape_sorter_stage.dart`) to the Warm Picture-Book aesthetic and calm Montessori / Pok Pok animation polish while preserving every playtested mechanic (`52.5px` magnetic snap radius, 12 shapes, non-repeating 3-shape boards, bidirectional tap-to-hint, and raw `Listener` multi-touch dragging).

## Decisions (settled 2026-12-10)

1. **Art pipeline:** Generate one `1366×1024` Warm Picture-Book **soft linen playmat** PNG (`assets/images/shape_sorter_playmat.png`), and keep `ShapeSorterBoardComponent`, `ShapeCutoutComponent` (3 cutouts), and `ShapePieceComponent` (12 shapes) procedurally painted in Flame with birch/beech wood tones, soft bevels, and `#5A4032` Deep Walnut edges.
2. **Calm celebration & snap feedback:** Replace `ShapeCelebrationOverlayComponent`'s 44 falling confetti pieces and 6-band rainbow arch with a **soft, slower warm sunburst** + `stage.createFloatingStarParticles` (halved in Quiet Mode). Soften individual snap-match feedback to a warm-gold glow + gentle rising stars (`createFloatingStarParticles` / `createRisingParticles`).
3. **Atmosphere & Wind-Down:** Wire `PaperGrainOverlay` in `ShapeSorterStage`, and replace the abrupt `controller.isSleeping` snap in `ShapeSorterGame` with `WindDownFade` (`Nightness` `0.0 → 1.0`) + `stage.SleepAtmosphereComponent` + `stage.NightSkyComponent(opacity: () => _fade.nightness)`.

## Implementation Plan

### 1. Asset Generation & Registration
- [ ] Generate `.scratch/playbox-phase-3-polish/pilot/shape_sorter_playmat.png` using the `05a: Shape Sorter` prompt in `.scratch/playbox-phase-3-polish/art-prompts.md`.
- [ ] Process to `1366×1024` via `python3 tool/process_storybook_assets.py backdrop ...` and get visual sign-off before copying to `assets/images/shape_sorter_playmat.png`.
- [ ] Add `shapeSorterPlaymat` (`'shape_sorter_playmat.png'`) and `shapeSorterPlaymatAsset` to `lib/worlds/world_assets.dart`, and include it in `test/ui/sprite_assets_test.dart` if applicable.

### 2. Playmat Backdrop & Warm Picture-Book Wood / Block Palette (`lib/flame/shape_sorter_game.dart`)
- [ ] Add a playmat backdrop component (priority `0`) loading `WorldAssets.shapeSorterPlaymat` with graceful fallback to `skyColor` when sprite loading is skipped/unavailable in headless tests, and dim cleanly with `nightness` during Wind-Down.
- [ ] Update `ShapeSorterBoardComponent`:
  - Warm birch/beech wood tones (warm cream/birch rim & face, recessed lower tray, `#5A4032` Deep Walnut `6–7px` outer stroke, subtle soft bevel highlight, and warm wood grain lines).
  - Dim smoothly via `nightness` (`_fade.nightness`) instead of a binary `isSleeping` branch.
- [ ] Update `ShapeCutoutComponent`:
  - Warm walnut interior recess + soft inner bevel shadow + `#5A4032` Deep Walnut outline.
  - Keep the tap-to-hint pulse, softening its stroke glow to warm marigold/cream.
- [ ] Update `ShapePieceComponent`:
  - Replace `#263238` charcoal outlines with `#5A4032` Deep Walnut edges (`8px` rounded join/cap).
  - Add soft top-left bevel highlight + warm lower-right inner shading for a hand-painted wooden block feel.
  - Dim smoothly via `nightness`, drawing closed sleep eyes + `Zzz` cue once sleeping.

### 3. Calm Snap Feedback & 3-of-3 Celebration (`lib/flame/shape_sorter_game.dart`)
- [ ] In `_handleEffect` (`ShapeSorterEffectType.shapeSnapped`):
  - Keep `stage.playBounceEffect` on the snapped piece (`1.16, 0.90` gentle wooden settle).
  - Replace the dual high-count burst particles with a calm warm-gold glow + `stage.createFloatingStarParticles` (halved in Quiet Mode).
- [ ] In `ShapeCelebrationOverlayComponent` + `_handleEffect` (`boardCompleted`):
  - Remove `_renderRainbowArch` and `_renderConfetti` (44 falling confetti pieces).
  - Keep a **soft, slower warm sunburst** (`_renderSunburst` with muted warm gold/cream rays and gentle alpha fade).
  - Spawn `stage.createFloatingStarParticles` across the board (halved in Quiet Mode) so 3-of-3 completion matches the calm Pok Pok / `FireStationGame` starlight feel.

### 4. Smooth Wind-Down & Paper Grain (`lib/flame/shape_sorter_game.dart`, `lib/ui/shape_sorter_stage.dart`)
- [ ] Add `WindDownFade` (`_fade`) to `ShapeSorterGame`, ticking it in `update(dt)` and exposing `@visibleForTesting WindDownFade get fade => _fade;`.
- [ ] Replace the binary `stage.NightSkyComponent(isVisible: () => controller.isSleeping, ...)` with:
  - `stage.NightSkyComponent(viewportSize: size, opacity: () => _fade.nightness, ...)`
  - `stage.SleepAtmosphereComponent(viewportSize: size, nightness: () => _fade.nightness)`
- [ ] In `ShapeSorterStage.build`, wrap `GameWidget<ShapeSorterGame>` in a `Stack` with `const Positioned.fill(child: PaperGrainOverlay())` (matching `FireStationStage`, `DigSiteStage`, and `AirplaneSkyStage`, inside the `Listener` or with `IgnorePointer` inside `PaperGrainOverlay`).

### 5. Verification
- [ ] Run `fvm flutter analyze` (zero issues).
- [ ] Run `fvm flutter test` — verify all existing Shape Sorter tests (`test/ui/shape_sorter_flow_test.dart`, `test/controllers/shape_sorter_controller_test.dart`, etc.) pass with the `52.5px` snap radius, 12 shapes, and Wind-Down behavior intact, and add tests for `ShapeSorterGame.fade` (`WindDownFade` progression) and `PaperGrainOverlay` presence.
- [ ] Run `fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart`.
- [ ] Visual check on iPad / simulator (playmat + board contrast, block bevels, calm celebration, Wind-Down fade).
