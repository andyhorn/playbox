# Triage — PR #72 (`feature/coloring-game` vs `origin/main`)

Source: `/code-review` output in conversation (14 findings, 14 entries)
Verdicts: 1 necessary · 6 beneficial · 1 defer · 6 discard · 0 needs your call (confirmed)
Rule set: workflow:triage · 2026-12-22

## Necessary

### T1 · FINDING-12 · `spec/wrong-behavior` · N1 Breaks behavior · high · **[confirmed]**
- **Claim:** Wind-Down defer can get stuck awake after `clearCurrentPage()` or `_switchPage()`.
- **Truth:** confirmed — `clearCurrentPage()` (`lib/controllers/coloring_controller.dart:288-302`) and `_switchPage()` (`lib/controllers/coloring_controller.dart:396-410`) both call `_activePointers.clear()` without checking `_parentSettings.windDownActive` or calling `_enterSleepMode()`.
- **Consequence:** If Wind-Down activates mid-stroke (`isWindDownPending == true`) and a second finger taps Previous/Next Page or Clear Page, `_activePointers` becomes empty while `_isSleeping` stays `false`, allowing new strokes instead of transitioning to Wind-Down sleep.
- **Scope:** introduced. **Cost:** trivial.
- **Source:** Spec reviewer; triage agrees.

## Beneficial

### T2 · FINDING-05 · `smell/duplicated-code` · B1 Cheap and material · high · **[confirmed]**
- **Claim:** `handlePointerMove` and `handlePointerUp` duplicate the spacing check, `_addPoint`, `_regionById`, and `_applyCoverageSegment` sequence.
- **Truth:** confirmed — `lib/controllers/coloring_controller.dart:354-386`.
- **Consequence:** Future changes to stroke point spacing or coverage sampling must be edited in two places.
- **Scope:** introduced. **Cost:** trivial.
- **Source:** Standards reviewer (judgement call); triage promotes to Beneficial.

### T3 · FINDING-04 · `smell/duplicated-code` · B1 Cheap and material · high · **[confirmed]**
- **Claim:** `_ClearPageConfirmButtonState` duplicates the `TapConfirmController` + `Ticker` + pointer-tracking lifecycle from `_HomeButtonState`.
- **Truth:** confirmed — `lib/ui/coloring_stage.dart:234-315` vs `lib/ui/home_button.dart:49-158`.
- **Consequence:** Two separate copies of ticker syncing, clock-change re-initialization, and single-pointer press tracking can drift.
- **Scope:** introduced. **Cost:** moderate.
- **Source:** Standards reviewer (judgement call); triage agrees.

### T4 · FINDING-06 · `smell/duplicated-code` · B1 Cheap and material · high · **[confirmed]**
- **Claim:** `_FakeClock` and `_FakeAudioPort` are duplicated inline across both new test files.
- **Truth:** confirmed — `test/controllers/coloring_controller_test.dart:11-36` and `test/ui/coloring_flow_test.dart:15-40`.
- **Consequence:** Minor test-helper duplication; easy to consolidate in `test/helpers/`.
- **Scope:** introduced. **Cost:** trivial.
- **Source:** Standards reviewer (judgement call); triage agrees.

### T5 · FINDING-13 · `spec/doc-mismatch` · B1 Cheap and material · high · **[confirmed]**
- **Claim:** Rocket page doc comment claims `"blasting past a planet."`, but `_buildRocketPage()` renders a `bigStar` and dot stars with no planet.
- **Truth:** confirmed — `lib/coloring/coloring_pages.dart:17` vs `lib/coloring/coloring_pages.dart:543-585`.
- **Consequence:** Misleading doc comment for future readers/contributors.
- **Scope:** introduced. **Cost:** trivial.
- **Source:** Spec reviewer; triage agrees.

### T6 · FINDING-14 · `spec/weak-test` · B1 Cheap and material · high · **[confirmed]**
- **Claim:** `coloring_controller_test.dart` checks `overlaps(paperRect)` instead of full containment inside `paperRect`.
- **Truth:** confirmed — `test/controllers/coloring_controller_test.dart:76-82`.
- **Consequence:** A region that extends far outside the paper sheet still passes the test.
- **Scope:** introduced. **Cost:** trivial.
- **Source:** Spec reviewer; triage agrees.

### T8 · FINDING-01 · `glossary/world-vs-activity` · F1 Pre-existing · high · **[rescued to Beneficial — design-level]**
- **Claim:** `WorldId.coloring` mixes an `Activity` into `World` types.
- **Truth:** confirmed — `lib/worlds/world_definition.dart:20`, matching existing `shapeSorter` and `moveAndGo` entries.
- **Consequence:** Terminology drift between `GLOSSARY.md` and `WorldId`/`WorldRegistry`.
- **Scope:** pre-existing. **Cost:** design-level.
- **Source:** Standards reviewer (note); rescued by user from Defer.

## Defer

### T7 · FINDING-03 · `smell/duplicated-code` · F2 Bigger than the change · high
- **Claim:** `defaultViewportSize` (`Size(1366, 1024)`) repeats `worldStageVirtualSize`.
- **Truth:** confirmed — `lib/controllers/coloring_controller.dart:141` vs `lib/flame/world_stage_primitives.dart:27`. Because `coloring_controller.dart` stays Flame-free (`docs/adr/0001-flame-play-canvas.md`) and `world_stage_primitives.dart` imports `package:flame/*`, reusing it requires extracting the constant out of `lib/flame/` first.
- **Consequence:** Low; cross-cutting refactor beyond this PR.
- **Scope:** introduced. **Cost:** moderate.
- **Source:** Standards reviewer (judgement call); triage defers.

## Discard

### T9 · FINDING-09 · `spec/missing-test` · D1 Refuted · high
- **Claim:** No direct multi-viewport assertion was added for `667×375` Parent Gate clearance in `test/ui/home_hub_view_test.dart`.
- **Truth:** refuted — `test/ui/home_hub_view_test.dart:152-227` already asserts non-overlap, screen bounds, minimum touch targets, and `rect.overlaps(gateRect) == false` for all 9 cards (`_allCardLabels`) across `667×375`, `1024×768`, `1180×820`, and `1366×1024`.
- **Consequence:** None; coverage already exists.
- **Scope:** outside. **Cost:** trivial.
- **Source:** Spec reviewer; triage refutes.

### T10 · FINDING-02 · `smell/duplicated-code` · D3 Intentional · high
- **Claim:** `_starPath` in `lib/coloring/coloring_pages.dart` reimplements `buildStarPath` from `lib/flame/world_stage_primitives.dart`.
- **Truth:** confirmed (`lib/coloring/coloring_pages.dart:296` vs `lib/flame/world_stage_primitives.dart:100`), but `lib/coloring/coloring_pages.dart` must stay Flame-free per `docs/adr/0001-flame-play-canvas.md`, while `world_stage_primitives.dart` imports `package:flame/*`.
- **Consequence:** None beyond a small pure-geometry helper honoring the ADR boundary.
- **Scope:** introduced. **Cost:** trivial.
- **Source:** Standards reviewer (judgement call); triage discards.

### T11 · FINDING-10 · `spec/scope-creep` · D3 Intentional · high
- **Claim:** `lib/controllers/ambient_soundscape_controller.dart` adds `WorldId.coloring => AmbientBed.shapeSorter` without the PR description listing it.
- **Truth:** confirmed (`lib/controllers/ambient_soundscape_controller.dart:51`), required by the exhaustive `switch (world.id)` when adding `WorldId.coloring`. Reusing the calm `shapeSorter` bed avoids adding an unrequested audio asset.
- **Consequence:** None; required to compile cleanly.
- **Scope:** introduced. **Cost:** trivial.
- **Source:** Spec reviewer; triage discards.

### T12 · FINDING-07 · `smell/speculative-generality` · D5 Preference · high
- **Claim:** `ColoringDetailPainter` declares an unused `nightness` parameter.
- **Truth:** confirmed (`lib/coloring/coloring_pages.dart:172-176`).
- **Consequence:** None beyond a small callback signature parameter.
- **Scope:** introduced. **Cost:** trivial.
- **Source:** Standards reviewer (judgement call); triage discards.

### T13 · FINDING-08 · `smell/primitive-obsession` · D5 Preference · high
- **Claim:** `regionId` and swatch `id` use raw `String`s instead of dedicated types.
- **Truth:** confirmed (`lib/coloring/coloring_pages.dart`, `lib/controllers/coloring_controller.dart`).
- **Consequence:** None beyond taste; IDs are scoped to the internal catalog and controller.
- **Scope:** introduced. **Cost:** moderate.
- **Source:** Standards reviewer (judgement call); triage discards.

### T14 · FINDING-11 · `spec/scope-creep` · D5 Preference · high
- **Claim:** Per-region mini-celebrations (`regionCompleted`), praise voice & fanfare, and pulsing golden halo go beyond the terse PR summary.
- **Truth:** confirmed. Matches the Coloring feature's celebration behavior and breaks no constraint.
- **Consequence:** None; desirable toddler feedback.
- **Scope:** introduced. **Cost:** moderate.
- **Source:** Spec reviewer; triage discards.

## Handoff

| T | Finding | Why it still needs you | Proposed options |
|---|---------|------------------------|------------------|
| T1 | FINDING-12 | Confirm fix for Wind-Down stuck awake on page turn/clear | Fix (`_enterSleepMode()` when `_parentSettings.windDownActive`) · Accept |
| T2 | FINDING-05 | Extract shared stroke-segment helper? | Fix · Skip |
| T3 | FINDING-04 | Extract shared `TapConfirmButton` lifecycle or leave local? | Fix · Skip |
| T4 | FINDING-06 | Move `_FakeClock` / `_FakeAudioPort` to `test/helpers/`? | Fix · Skip |
| T5 | FINDING-13 | Fix Rocket page doc comment? | Fix · Skip |
| T6 | FINDING-14 | Tighten `overlaps` to full containment in `coloring_controller_test.dart` | Fix · Skip |
| T8 | FINDING-01 | Design-level: split `WorldId.coloring` into `ActivityId` (and decide whether to move `shapeSorter`/`moveAndGo` too) | Move only `coloring` · Split all 3 Activities · Keep as-is |
