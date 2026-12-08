---
title: "feat: drag-to-fly plane and arrows around the Move & Go runner"
type: feat
date: 2026-12-07
---

## feat: Drag-to-fly plane and arrows around the Move & Go runner - Standard

## Overview

The first toddler playtest of the Phase 3 build found the directional buttons in Airplane Sky and Move & Go confusing. This plan replaces them with controls whose position or gesture carries the meaning.

- **Airplane Sky:** the Fly Up and Fly Down hold buttons go away. A finger anywhere in the sky sets the plane's height. The plane glides there with nose pitch, and x stays fixed at 340. A quick tap on the plane still does the barrel roll.
- **Move & Go:** the split arrow clusters (Left and Right bottom-left, Up and Down bottom-right) move to their true positions around the runner. Jump Up sits above him, Duck Down below, and Go Left and Go Right beside him. The prompted arrow pulses. The others are dimmed but still tappable. The in-canvas direction badge is removed.

**Source:** `docs/brainstorm/2026-12-07-toddler-direction-controls-brainstorm-doc.md`.
**Branch:** `feat/playbox-phase-3-polish`. The enlarged Home and Gate buttons are already committed (`282084b`), so the brainstorm's "commit those first" step is done.

### Decisions made during planning (user-confirmed on 2026-12-07)

| # | Question | Answer |
|---|---|---|
| D1 | Move & Go's sky badge (`move_and_go_game.dart:866-873`) sits where Jump Up goes | **Remove the badge.** The pulsing arrow and the spoken prompt are the cue. |
| D2 | Accessibility once Fly Up and Fly Down are gone | **The sky gets the Semantics label `'Fly the Plane'` and no actions.** Tests fly with real drag gestures. |
| D3 | Where the plane ends up after the finger lifts | **It finishes gliding to the finger's last height, then cruises there.** This supersedes the brainstorm's "holds the altitude where it was let go", so quick flicks and taps in the sky still move the plane all the way. |
| D4 | A palm resting on an arrow | **Every new finger-down on an arrow presses it**, even while another pointer already rests there. This supersedes the brainstorm's unchanged "multi-pointer presses" (first finger only). |

**Clarification (not a change).** A pointer that lands on the plane does not steer at touch-down. It steers only after moving past the touch slop. This is the brainstorm's "a drag that starts on the plane flies it instead", made precise so a barrel-roll tap never nudges the plane.

## Problem Statement / Motivation

- **Move & Go.** A 3-year-old cannot map "Up" to an arrow in the bottom-right corner while watching a runner in the middle of the screen.
- **Airplane Sky.** Two hold buttons split attention from the plane.

Both games are playtested. Their mechanics (obstacle timing, collectibles, celebrations, Wind-Down) stay unchanged; only the input layer changes.

## Proposed Solution

The work splits into three chunks. **A** and **B** touch disjoint files, so they can go to two `builder` agents in **isolated worktrees** in parallel. **C** is docs only.

### Chunk A: Airplane Sky drag-to-fly

**Files:**
- `lib/controllers/airplane_sky_controller.dart`
- `lib/flame/airplane_sky_game.dart`
- `lib/ui/airplane_sky_stage.dart`
- `test/controllers/airplane_sky_controller_test.dart`
- `test/ui/airplane_sky_flow_test.dart`
- `integration_test/ipad_walkthrough_test.dart`, Airplane section only (about lines 216-250)

**Steps:**

1. **Remove the hold controls.**
   - Delete `AltitudeHoldButton`.
   - In the controller, delete `setHoldingUp`, `setHoldingDown`, `isHoldingUp`, `isHoldingDown`, `_isHoldingUp` and `_isHoldingDown`.
   - Delete the hold branch of `_updateAirplaneMotion` (`airplane_sky_controller.dart:567-578`). Keep the decay-and-bob `else` branch (`:579-589`).
   - Delete `_verticalAccelRate` (`:175`). Its only user was the hold branch, so the analyzer would flag it.
   - Replace `verticalFlightSpeed` (`:146`) with `maxFollowSpeed`.
2. **Add a pointer API to the controller.** Positions are virtual. Pointer ids come from Flutter's `PointerEvent.pointer`.
   ```dart
   // lib/controllers/airplane_sky_controller.dart
   void handlePointerDown(int pointer, Offset position);
   void handlePointerMove(int pointer, Offset position);
   void handlePointerUp(int pointer, Offset position);
   void handlePointerCancel(int pointer);
   set touchSlop(double virtualUnits); // set by the game from the viewport scale
   ```
   Track each pointer's touch-down point, its touch-down time (from `_clock`), and whether it has lost steering.

   **Steering rules.** These are the complete set; there are only three:
   - **Rule 1, touch-down steering.** If nothing is steering and a pointer lands off the plane, it steers from touch-down: the target altitude is `clampFlightAltitude(position.dy)`. A finger placed and held still therefore sets the height.
   - **Rule 2, takeover by moving.** Any other tracked pointer whose distance from its own touch-down point exceeds `touchSlop` takes steering, unless it has lost steering before. The distance is measured from touch-down, not per move event. The previous steerer is marked as having lost steering. A pointer that never moves past the slop never steers. This covers later fingers and a pointer that landed on the plane alike.
   - **Rule 3, no reclaim.** A pointer that lost steering cannot steer again until it lifts. This stops two moving fingers jittering the plane.

   **Other pointer behaviour:**
   - **Pointer that lands on the plane** (`isAirplaneHit`). It is a roll candidate and does not steer at touch-down. Once it moves past `touchSlop`, it stops being a candidate (and may take steering by rule 2).
   - **Steering pointer lifts or is cancelled** (D3).
     - The target stays active after the lift. The same follow motion keeps flying the plane until it is within 4 u of the target, so velocity and nose pitch don't jump.
     - Only then does the controller set `_cruiseAltitude` to the target and hand over to the existing cruise-and-bob branch.
     - `handlePointerUp` doesn't change the target; the last move or down position sets it.
   - **Barrel roll.** It fires only from `handlePointerUp`, and only when all of these hold:
     - the pointer was a roll candidate;
     - its total movement from touch-down stayed within `touchSlop`;
     - the up came within `barrelRollTapWindow` (600 ms, a generous starting value for slow toddler presses) of the down.
   - **`handlePointerCancel`** releases steering exactly like an up, but **never** rolls.
   - **Unknown pointers.** A move, up or cancel for an untracked pointer id is a no-op.
   - **Disposal.** Add a `_disposed` flag set in `dispose()`. Every pointer handler returns early when it is set. Flutter delivers move, up and cancel to the hit-test path cached at touch-down, even after the stage is disposed (for example, under Reduce Motion the Home hold swaps screens instantly). Without the guard, a late up would add to the closed `_effectsController`.
   - **Wind-Down.**
     - On sleep, clear all pointer and steering state, as `_handleParentSettingsChanged` cleared holds before.
     - While asleep, a down plays the existing Zzz and yawn (`_interactDuringSleep`) and is not tracked. Moves and ups for it are no-ops.
     - After Wake Up, the next new touch-down steers normally.
3. **Motion.** Port Phase 2's follow logic, vertical only (`git show 0777fd3:lib/controllers/airplane_sky_controller.dart`, lines 595-607). That code has `_steeringGain = 7.5` and `maxSteeringSpeed = 680.0`, checked 2026-12-07 with `git show`:
   - While a target is active: `velocity = clamp((target - y) * followGain, ±maxFollowSpeed)`, with `followGain = 7.5` and `maxFollowSpeed = 680` as starting values, then `y = clampFlightAltitude(y + velocity * dt)`. x stays `fixedAirplaneX`.
   - When no target is active, use the existing decay-and-bob branch around `_cruiseAltitude`.
   - Pitch: replace `verticalFlightSpeed` with `maxFollowSpeed` in the pitch normalisation (`:591-594`), so the nose reaches full tilt only at full speed.
4. **Game** (`lib/flame/airplane_sky_game.dart`).
   - Replace `handlePointerDown(Offset)` with four forwarding methods that take `(int pointer, Offset widgetPosition)` and map positions through `stage.toWorldStageOffset(camera, ...)`.
   - In `onGameResize`, after `super`, set `controller.touchSlop = touchSlopPoints / viewportScale`, but only when `viewportScale > 0`. `viewportScale` is `(camera.viewport as FixedResolutionViewport).scale.x`. Flame sizes the viewport inside `super` (`flame_game.dart:199-215`), so the scale is current at that point. Use `touchSlopPoints = 18` (logical pt), so the slop feels the same on every iPad size.
   - The controller's `touchSlop` defaults to 18 virtual units, for controller tests and for use before the first resize. The controller stays free of any notion of points.
5. **Stage** (`lib/ui/airplane_sky_stage.dart`).
   - Remove the Up/Down `Positioned` column, the `LayoutBuilder` (only the buttons used it) and the `storybook_palette` import if it becomes unused.
   - The `Listener` forwards `onPointerDown`, `onPointerMove`, `onPointerUp` and `onPointerCancel` with `event.pointer` and `event.localPosition`.
   - Wrap the `Listener` in `Semantics(label: 'Fly the Plane', container: true)` (D2). The label stays during Wind-Down, because taps there still give the Zzz.
   - Update the class doc comment.
6. **Tests.** Rewrite them; don't delete coverage. Every test that used the hold API changes, which is nearly all of both files. Each new name in bold is a success-criterion anchor.

   **`test/controllers/airplane_sky_controller_test.dart`:**
   - **Helper.** Replace `_steerVerticallyToward` (`:39-51`) with a pointer-driven helper: down, move to the target y, pump `update`, then up.
   - **`:99` initial state.** Keep it, drop its `isHoldingUp` and `isHoldingDown` asserts (`:110-111`), and add the `touchSlop` default.
   - **`:143` hold flight.** Becomes **`'drag sets target altitude, clamps to safe bounds, pitches nose, keeps fixed x'`**.
   - **`:265` "empty sky tap does not move".** Reversed by D3; becomes **`'tap in empty sky flies to that height and cruises there'`**. It also asserts that the pitch doesn't snap to level at the lift.
   - **`:288` target drift.** Unchanged.
   - **`:324`, `:370`, `:451` collisions and Quiet Mode.** Fly with the new helper.
   - **`:503` roll.** Becomes **`'barrel roll fires on tap-up on the plane, not on down, drag, slow hold or cancel'`**.
   - **`:552` Wind-Down.** Drag instead of hold. Add a mid-drag Wind-Down case, and a case where a pointer that went down asleep does nothing after Wake Up.
   - **`:646` starting asleep.** Unchanged.
   - **New tests:**
     - **`'later pointer steers only after moving past slop; a lost steerer cannot reclaim'`**. It includes the case where a pointer that landed on the plane moves past the slop while another pointer steers.
     - **`'resting palm that lands second never steers'`**.
     - **`'palm that lands first pins altitude until a moving finger takes over'`**. This pins the accepted limitation (see Risks).
     - **`'pointer events after dispose are ignored'`**.

   **`test/ui/airplane_sky_flow_test.dart`.** All 7 tests change:
   - **Helpers.** Keep `_holdAndAdvance` (`:46`): it is a generic hold helper for the Parent Gate and Home (`:412`, `:557`, `:583`, `:616`, `:648`). Replace only `_stepTowardAltitude` (`:92`) with a drag helper on `find.bySemanticsLabel('Fly the Plane')`. The sky's centre (683, 512 virtual) is outside the plane's hit rect (x 200-480, y 384-576), so a drag there steers rather than becoming a roll candidate.
   - **`:114` opening.** Assert `find.bySemanticsLabel('Fly Up')` and `'Fly Down'` find nothing, and `'Fly the Plane'` finds one. Drop the `AltitudeHoldButton` type finder (the class no longer exists), the arrow-icon finders (`:132-133`) and the Fly Up/Down rect checks (`:138-153`).
   - **`:188` main flight.** Becomes a drag-flight test. Its "ignores empty sky taps" assertion is reversed by D3.
   - **`:292` collisions and `:394` Quiet Mode.** Fly with the drag helper.
   - **`:485` palm.** Becomes **`'resting palm never freezes or fights a dragging finger'`**.
   - **`:569` Wind-Down.** Asserts that drags do nothing while asleep.
   - **`:669` compact.** Drags at 667×375 using `tester.view.physicalSize` and `devicePixelRatio = 1`, not `setSurfaceSize`. Give `_enterAirplaneSky` (`:60`, which hard-codes `setSurfaceSize` at `:67`) a `tester.view` sizing path, as `move_and_go_flow_test.dart:62-64` does.
   - **New:** **`'holding Home does not steer the plane'`**.

   **`integration_test/ipad_walkthrough_test.dart`:** replace the Fly Up/Down block (`:228-246`) with a drag on `'Fly the Plane'` that climbs, then assert `dx == fixedAirplaneX` and a smaller `dy`. Keep the barrel-roll tap at `:248-257`.

### Chunk B: Move & Go arrows around the runner

**Files:**
- `lib/flame/world_stage_primitives.dart`
- `lib/ui/move_and_go_stage.dart`
- `lib/flame/move_and_go_game.dart`
- `test/flame/world_stage_primitives_test.dart`
- `test/ui/move_and_go_flow_test.dart`

**Steps:**

1. **Virtual-to-widget mapping** (`world_stage_primitives.dart`). Add a pure function, the inverse of `toWorldStageOffset`:
   ```dart
   /// Maps a virtual World [point] into widget-local coordinates for a stage of [widgetSize].
   Offset fromWorldStageOffset(Size widgetSize, Offset point, {Size virtualSize = worldStageVirtualSize});
   ```
   It matches Flame 1.38.2's `FixedResolutionViewport`: scale `s = min(w / 1366, h / 1024)`, centred letterbox offset `((w - 1366s) / 2, (h - 1024s) / 2)`. This was checked in `~/.pub-cache/hosted/pub.dev/flame-1.38.2/lib/src/camera/viewports/fixed_resolution_viewport.dart:44-47` and `fixed_aspect_ratio_viewport.dart:43-47`. Also add `worldStageScale(Size widgetSize)`.
2. **Arrow anchors** (`move_and_go_stage.dart`). Use static virtual anchors derived from `MoveAndGoController.defaultRunnerPosition` (683, 640):

   | Arrow | Virtual centre | Reason |
   |---|---|---|
   | Jump Up | (683, 220) | Just above the old badge slot (250), in the sky above the horizon (`horizonY = 1024 * 0.36 ≈ 369`) |
   | Duck Down | (683, 900) | Below the runner's feet |
   | Go Left | (343, 640) | Beside the runner, outside his 130 u hit circle |
   | Go Right | (1023, 640) | Beside the runner, outside his 130 u hit circle |

   These are starting values. The layout tests check invariants rather than these numbers, so device tuning can move them.
3. **Layout.**
   - Wrap the stage `Stack` in a `LayoutBuilder` and map each anchor with `fromWorldStageOffset(constraints.biggest, anchor)`.
   - Place each arrow as a `Positioned` centred on its mapped point, at today's sizes: 124 pt, or 76 pt compact. The compact flag stays `MediaQuery.sizeOf(context).height < 500`, consistent with the Home and Gate buttons.
   - Clamp each arrow rect to sit at least 8 pt inside `MediaQuery.paddingOf(context)` on every edge.
   - Delete both `SafeArea` `Row`/`Column` clusters.
   - Arrows stay hidden during Wind-Down.
   - Pull the four arrows into one private `StatelessWidget` (`_RunnerArrows`) per the widgets-over-helpers rule.
4. **Dimming.**
   - While a prompt is active, the prompted arrow pulses (existing) and the other three render at `Opacity` 0.5.
   - In the reacting, stumbled and celebrating phases (`activePrompt == null`), all four render at 0.5 with no pulse. `pressDirection` ignores them there already (`move_and_go_controller.dart:360`).
   - Dimmed arrows still hit-test.
5. **Every finger-down presses** (D4). In `_DirectionalArrowButtonState._handlePointerDown`, call `widget.onPressed()` on every new pointer, not only on the empty-to-non-empty change. Keep the pressed visual driven by `_activePointers.isNotEmpty`.
6. **Remove the sky badge** (D1) in `move_and_go_game.dart`:
   - Delete the `if (controller.isPrompting)` badge block (`:866-873`), `_renderDirectionBadge` (`:1854`+), `triggerPulse` (`:782`) and `_pulseBoost`.
   - Remove the three `triggerPulse()` calls in `_handleEffect` (`:125-156`).
   - **Dart 3 gotcha:** `case promptCue: case promptNudge:` with an emptied body falls through into `stepReward`'s body. Give it an explicit `break;`. Keep `_elapsed`: it is still used at `:1116`, `:1415`, `:1522` and `:1537`.
   - Update the doc comments at `:74`, `:740` and the constructor doc at `:742`.
7. **Tests.**
   - `test/flame/world_stage_primitives_test.dart`: **`'fromWorldStageOffset round-trips toWorldStageOffset'`**. Mount a camera at 1366×1024, 1194×834 and 667×375. Map virtual points to the widget and back through `toWorldStageOffset(camera, ...)`, and expect a delta of at most 0.5.
   - `test/ui/move_and_go_flow_test.dart`:
     - Keep the two layout tests (`:148-166`, `:199-220`). Each must still pass unchanged.
     - Add **`'arrows sit around the runner on iPad, 11-inch and compact'`**. Make it one `testWidgets` with `variant: ValueVariant<Size>({...})` over 1366×1024, 1194×834 and 667×375, so the literal name stays greppable. Set the size via `tester.view.physicalSize` with `devicePixelRatio = 1`. Map the runner centre with `fromWorldStageOffset` and assert:
       - the Up rect lies wholly above the runner centre, with its bottom above the mapped horizon y (`1024 * 0.36`);
       - the Down rect lies wholly below the runner centre;
       - the Left and Right rect centres sit left and right of the runner centre within ±1 rect height vertically;
       - no arrow rect intersects the mapped 130 u runner hit circle;
       - every rect sits at least 8 pt inside the screen.
     - Add **`'tap on runner centre reaches tapRunner, not an arrow'`**: tap the mapped runner centre and expect the spoken prompt to replay with `promptPulseVersion` bumped.
     - Add **`'non-prompted arrows are dimmed but still trigger the wiggle'`**.
     - Add **`'second finger on an arrow with a resting palm still presses'`**. The test must tell D4 apart from today's first-finger-only behaviour:
       - The palm lands on Duck Down while Down is **not** the active prompt: another direction is prompted, or the runner is reacting.
       - Assert the palm alone causes no matching reaction.
       - Advance until Down is the active prompt, with the palm still held, and assert there is still no reaction. Pass a seeded `random` to `MoveAndGoStage`, or bound the advance loop at 20 prompts and fail if Down never comes, so a bad build can't hang the test.
       - Then put a second finger on Duck Down. Assert that `isReacting` becomes true and the step reward cue plays.
       - Under today's code (`move_and_go_stage.dart:266-273`), this second press is swallowed, so the test fails before D4 is applied.
     - Add **`'prompt cue spawns no burst particles'`**. This guards the fall-through gotcha, and it must account for Flame's deferred mounting. `world.add` from a mounted parent only enqueues the child (`component.dart:710-712`). The queue is processed at the start of the next `update` (`flame_game.dart:182`), and `promptCue` is emitted inside `controller.update`, after `super.update` (`move_and_go_game.dart:221-223`). So:
       - record the world's `ParticleSystemComponent` count, and the runner's effect count, before the first prompt cue (right after entry, before the 300 ms `initialPromptDelay`), with no earlier particles alive;
       - advance past the cue, then pump **at least two more frames** at the existing 50 ms cadence, so anything enqueued is mounted;
       - assert within 0.3 s of the cue frame, before a stray runner `ScaleEffect` (0.3 s) or burst (0.6 s) could expire;
       - assert the particle count is unchanged and no `ScaleEffect` was added to the `TrailRunnerComponent`;
       - the builder confirms the test fails when the `break;` is temporarily removed, and says so in its report.

### Chunk C: Spec amendments (docs only)

Replace the superseded passages:
- `.scratch/playbox-phase-3-polish/spec.md:20`: "raw-pointer Up/Down altitude hold buttons" becomes "drag anywhere in the sky to set altitude (amended 2026-12-07 after toddler playtest)".
- `spec.md:56`: "Airplane Up/Down hold buttons, and Move & Go 4-way arrow buttons" becomes "Move & Go arrows placed around the runner".
- `.scratch/playbox-phase-3-polish/issues/02-playroom-home-hub-app-icon-and-shell-polish.md:12`: replace "Airplane Up/Down buttons, and Move & Go 4-way buttons" with "and the Move & Go arrows placed around the runner (amended 2026-12-07: Airplane Sky now flies by dragging, with no buttons)". The phrase "Airplane Up/Down buttons" must not remain in the file in any form, struck-through text included.

## Technical Considerations

- **Architecture.** The work stays in the existing layers: a pure-Dart `ChangeNotifier` controller, a Flame game that maps coordinates, and a Flutter stage. The only new shared code is a pure mapping function beside its inverse. No new dependencies.
- **Input.** The app keeps its raw-`Listener` pointer pattern with per-pointer tracking. There is no `GestureDetector`, so a resting palm never wins a gesture arena.
- **Performance.** The changes are trivial: four `Positioned` widgets and one `LayoutBuilder`. One Flame draw is removed.
- **Phase 3 overlap.** Ticket 04 (Worlds visual rollout) may replace the runner and plane art with Rive actors. The arrow anchors use the controller's virtual runner position, not the art, so they survive that change.
- **Security.** None. The app is offline.

## Success Criteria

```success-criteria
GOAL: Airplane Sky flies by dragging anywhere in the sky (height only, tap-up barrel roll) and Move & Go shows its four arrows around the runner with the prompted one pulsing, with all suites green.

SUCCESS CRITERIA:
- Fly Up/Down controls and hold API are gone (tests may name 'Fly Up'/'Fly Down' only in absence assertions) | verify: ! grep -rnE "Fly Up|Fly Down|AltitudeHoldButton|setHolding(Up|Down)|isHolding(Up|Down)" lib integration_test && ! grep -rnE "AltitudeHoldButton|setHolding(Up|Down)|isHolding(Up|Down)" test
- Sky is labelled for tests and VoiceOver | verify: grep -q "'Fly the Plane'" lib/ui/airplane_sky_stage.dart
- Move & Go sky badge removed | verify: ! grep -nE "_renderDirectionBadge|triggerPulse|_pulseBoost" lib/flame/move_and_go_game.dart
- Drag flight, tap-in-sky, barrel-roll tap, slop/reclaim, palm, dispose behaviours are tested | verify: grep -q "'drag sets target altitude, clamps to safe bounds, pitches nose, keeps fixed x'" test/controllers/airplane_sky_controller_test.dart && grep -q "'tap in empty sky flies to that height and cruises there'" test/controllers/airplane_sky_controller_test.dart && grep -q "'barrel roll fires on tap-up on the plane, not on down, drag, slow hold or cancel'" test/controllers/airplane_sky_controller_test.dart && grep -q "'later pointer steers only after moving past slop; a lost steerer cannot reclaim'" test/controllers/airplane_sky_controller_test.dart && grep -q "'resting palm that lands second never steers'" test/controllers/airplane_sky_controller_test.dart && grep -q "'palm that lands first pins altitude until a moving finger takes over'" test/controllers/airplane_sky_controller_test.dart && grep -q "'pointer events after dispose are ignored'" test/controllers/airplane_sky_controller_test.dart && grep -q "'resting palm never freezes or fights a dragging finger'" test/ui/airplane_sky_flow_test.dart && grep -q "'holding Home does not steer the plane'" test/ui/airplane_sky_flow_test.dart
- Arrow placement, runner-tap reach, dimming, palm press, badge fall-through and mapping are tested | verify: grep -q "'fromWorldStageOffset round-trips toWorldStageOffset'" test/flame/world_stage_primitives_test.dart && grep -q "'arrows sit around the runner on iPad, 11-inch and compact'" test/ui/move_and_go_flow_test.dart && grep -q "'tap on runner centre reaches tapRunner, not an arrow'" test/ui/move_and_go_flow_test.dart && grep -q "'non-prompted arrows are dimmed but still trigger the wiggle'" test/ui/move_and_go_flow_test.dart && grep -q "'second finger on an arrow with a resting palm still presses'" test/ui/move_and_go_flow_test.dart && grep -q "'prompt cue spawns no burst particles'" test/ui/move_and_go_flow_test.dart
- Analyzer clean | verify: fvm flutter analyze
- Full unit and widget suite green, including the unchanged Move & Go layout tests | verify: fvm flutter test
- iPad walkthrough green with the drag flight and labelled arrows | verify: fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart
- Phase 3 spec and ticket 02 no longer promise the old controls | verify: ! grep -n "Up/Down altitude hold buttons" .scratch/playbox-phase-3-polish/spec.md && ! grep -n "Airplane Up/Down hold buttons" .scratch/playbox-phase-3-polish/spec.md && ! grep -n "Airplane Up/Down buttons" .scratch/playbox-phase-3-polish/issues/02-playroom-home-hub-app-icon-and-shell-polish.md
- On-device feel is right | verify: manual 1. Build and install on the iPad (`fvm flutter run --release`). 2. Airplane Sky: place a finger high in the sky and hold still; the plane climbs to it with its nose up. 3. Swipe down fast and lift; the plane glides to where the finger left and bobs there. 4. Tap the plane quickly; it rolls without moving up or down. 5. Rest a palm low on the screen, then drag another finger; the plane follows the finger. 6. Move & Go: in each prompt, the glowing arrow is on the matching side of the runner; tap the runner and hear the prompt again; during a jump, the Up arrow doesn't hide the runner's head (check on the smallest device you have). 7. While a non-Down prompt is showing, rest a palm on Duck Down and keep it there; when the next Down prompt comes, tap Duck Down with another finger; the runner ducks. 8. Turn on Wind-Down; arrows hide, plane drags do nothing, taps give Zzz.

NON-GOALS:
- Changing obstacle timing, prompt logic, collectibles, celebrations or Wind-Down rules.
- VoiceOver increase/decrease actions on the sky (D2).
- Telling a palm from a finger by touch radius (see Risks).
- Fixing the setSurfaceSize-only compact tests in other worlds (dig site, fire station, shape sorter, playbox_app).
- Restyling the arrows beyond dimming.
- A repo-wide `dart format` gate or reformat. At the start, `fvm dart format --output=none --set-exit-if-changed lib test integration_test` exited 1, printing "Formatted 73 files (42 changed)" (run 2026-12-07 before any edits). Whole-file reformatting would bury this diff, so builders match the surrounding style and don't reformat files.

VERIFICATION COMMAND: ! grep -rnE "Fly Up|Fly Down|AltitudeHoldButton|setHolding(Up|Down)|isHolding(Up|Down)" lib integration_test && ! grep -rnE "AltitudeHoldButton|setHolding(Up|Down)|isHolding(Up|Down)" test && grep -q "'Fly the Plane'" lib/ui/airplane_sky_stage.dart && ! grep -nE "_renderDirectionBadge|triggerPulse|_pulseBoost" lib/flame/move_and_go_game.dart && grep -q "'drag sets target altitude, clamps to safe bounds, pitches nose, keeps fixed x'" test/controllers/airplane_sky_controller_test.dart && grep -q "'tap in empty sky flies to that height and cruises there'" test/controllers/airplane_sky_controller_test.dart && grep -q "'barrel roll fires on tap-up on the plane, not on down, drag, slow hold or cancel'" test/controllers/airplane_sky_controller_test.dart && grep -q "'later pointer steers only after moving past slop; a lost steerer cannot reclaim'" test/controllers/airplane_sky_controller_test.dart && grep -q "'resting palm that lands second never steers'" test/controllers/airplane_sky_controller_test.dart && grep -q "'palm that lands first pins altitude until a moving finger takes over'" test/controllers/airplane_sky_controller_test.dart && grep -q "'pointer events after dispose are ignored'" test/controllers/airplane_sky_controller_test.dart && grep -q "'resting palm never freezes or fights a dragging finger'" test/ui/airplane_sky_flow_test.dart && grep -q "'holding Home does not steer the plane'" test/ui/airplane_sky_flow_test.dart && grep -q "'fromWorldStageOffset round-trips toWorldStageOffset'" test/flame/world_stage_primitives_test.dart && grep -q "'arrows sit around the runner on iPad, 11-inch and compact'" test/ui/move_and_go_flow_test.dart && grep -q "'tap on runner centre reaches tapRunner, not an arrow'" test/ui/move_and_go_flow_test.dart && grep -q "'non-prompted arrows are dimmed but still trigger the wiggle'" test/ui/move_and_go_flow_test.dart && grep -q "'second finger on an arrow with a resting palm still presses'" test/ui/move_and_go_flow_test.dart && grep -q "'prompt cue spawns no burst particles'" test/ui/move_and_go_flow_test.dart && ! grep -n "Up/Down altitude hold buttons" .scratch/playbox-phase-3-polish/spec.md && ! grep -n "Airplane Up/Down hold buttons" .scratch/playbox-phase-3-polish/spec.md && ! grep -n "Airplane Up/Down buttons" .scratch/playbox-phase-3-polish/issues/02-playroom-home-hub-app-icon-and-shell-polish.md && fvm flutter analyze && fvm flutter test && fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart
```

## Success Metrics

- **Next toddler playtest.** He flies the plane and answers Move & Go prompts without an adult pointing at the buttons. The parent observes this; nothing is instrumented, since the app is offline with no analytics.
- **No regressions.** Both worlds keep their existing celebration and Wind-Down tests green.

## What the stress test changed

**Fixed:**
- **Verification command contradicted itself.** The negative grep covered `test/`, where absence assertions must name `'Fly Up'`. It now covers `lib` and `integration_test` for the labels, and `test/` only for the deleted API names.
- **Format gate removed.** The baseline is already dirty (see Non-goals).
- **Test inventory completed.** It now lists all 7 flow tests and all 10 controller tests, with the real helper names `_stepTowardAltitude` and `_steerVerticallyToward` (both replaced). `_holdAndAdvance` is kept, since it drives the Gate and Home holds.
- **Unused constant.** The plan now deletes `_verticalAccelRate`, which would otherwise fail the analyzer.
- **Steering rules made unambiguous.** They are now three numbered rules, which settle the "plane-landed pointer moves while another steers" case.
- **Motion continuity on lift (D3).** The follow motion keeps running to the target instead of handing straight to the cruise lerp, so the nose doesn't level mid-glide.
- **Touch slop.** It gets a default of 18 u and a scale-0 guard.
- **Roll tap window.** Widened from 300 ms to 600 ms for slow toddler presses.

**Considered and kept:**
- **Compact 667×375 coverage.** The operator suggested cutting it. It stays, because the existing Move & Go layout test already runs at 667×375 and must keep passing. The cost is low.
- **The palm rules and D4.** Kept, because you chose them in the brainstorm and in D4.
- **The test-name gate.** Kept, matching the previous plan. It only proves a name exists; the full suite and the review prove the content.

**Accepted risks:** a palm that lands first, and a triple wiggle under D4 (see below).

## Dependencies & Risks

- **A palm that lands first pins the plane (accepted, most likely to show in the next playtest).**
  - The first pointer steers from touch-down, so a palm that lands before any finger sets the height. A finger held still doesn't take over; only a moving finger does.
  - This narrows the brainstorm's "resting palm never blocks": a palm that lands second never blocks, but one that lands first does until a finger moves.
  - Telling a palm from a finger by touch radius is out of scope (YAGNI) until the playtest shows it matters. A test pins the behaviour, and manual step 5 checks it on device.
- **Jump arc vs Up arrow at compact size (device check).** The flow analysis estimated the jump apex near virtual y ≈ 336. This is unconfirmed: it was estimated, not measured. The Up anchor moved to y = 220 to leave headroom. The automated test only proves the Up arrow is above the horizon. Manual step 6 confirms on device.
- **Dodges slide under the side arrows.** The ±178 u dodge pose (`move_and_go_game.dart:2000-2010`) may pass briefly beneath Go Left or Go Right on smaller screens. This is cosmetic and lasts under 700 ms. Accepted; check on device.
- **Overhead Duck Down obstacles may pass behind the Up arrow.** Not measured; check on device.
- **A drifting second palm can take steering.** Under rule 2, a resting palm that slides more than 18 pt takes steering until it lifts. Phase 2 used a 12 u per-move reclaim threshold instead. Accepted for now: measuring from touch-down is more robust on 120 Hz screens. If the playtest shows steals, raise `touchSlopPoints` for takeover only.
- **Several fingers on a wrong arrow (D4).** Three fingers on a wrong arrow fire three wiggles and three spoken cues. This is cosmetic; accepted.
- **Tuning constants.** These are starting values to tune on device, not to re-plan:
  - `touchSlopPoints` 18 pt
  - `barrelRollTapWindow` 600 ms
  - `followGain` 7.5
  - `maxFollowSpeed` 680
  - the arrow anchors
- **Parallel builders.** Chunks A and B share no files. Chunk A edits only the Airplane section of the integration test, and B doesn't touch that file. Merge A, then B, then run the full verification command once on the merged branch.
- **Base.** Requires `282084b` (enlarged Home and Gate), which is already committed.

## References & Research

- Brainstorm: `docs/brainstorm/2026-12-07-toddler-direction-controls-brainstorm-doc.md`
- Airplane:
  - `lib/controllers/airplane_sky_controller.dart`: hold API `:280-300`, `handlePointerDown` `:307-316`, `_updateAirplaneMotion` `:566-598`, sleep reset `:623-644`
  - `lib/ui/airplane_sky_stage.dart`: Listener `:100-106`, buttons `:108-137`
- Phase 2 follow-finger code: commit `0777fd3` (controller lines 138-175, 268-335, 595-625), replaced by `495fd1f`
- Move & Go:
  - `lib/ui/move_and_go_stage.dart`: clusters `:117-184`, `DirectionalArrowButton` `:193-355`
  - `lib/controllers/move_and_go_controller.dart`: runner `:208-211`, `pressDirection` `:355`, `tapRunner` `:377`
  - `lib/flame/move_and_go_game.dart`: `handlePointerDown` `:112-121`, `_handleEffect` `:123-218` (the `triggerPulse` calls are in `:125-156`), obstacle path `:753-778`, badge `:866-873`, runner poses `:1983-2030`
- Coordinate mapping: `lib/flame/world_stage_primitives.dart:38-54`, and Flame 1.38.2 `FixedResolutionViewport` and `FixedAspectRatioViewport` (pub-cache paths above)
- Flow analysis (this session): it added the dispose guard, cancel-never-rolls, slop measured from touch-down in points, no reclaim after losing steering, dimming between prompts, the palm-on-arrow fix, safe-area clamping, the badge fall-through and the round-trip mapping test.
