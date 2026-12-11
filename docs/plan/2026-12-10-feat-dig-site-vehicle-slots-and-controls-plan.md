---
title: "feat: Dig Site vehicle slots and storybook controls (ticket 04b, part 1)"
type: feat
date: 2026-12-10
---

## feat: Dig Site vehicle slots and storybook controls (ticket 04b, part 1) - Standard

> Part 1 of 2 (user decision, 2026-12-10). Part 2 is `docs/plan/2026-12-10-feat-dig-site-painted-world-plan.md`.

## Overview

This part does all the Dig Site work that needs no new art:

- Each vehicle gets a Rive slot, which shows its sprite.
- Sprites keep their own proportions instead of stretching.
- The Dig Site buttons get the storybook look.
- Two ticket 03 leftovers and two 04a cleanups are finished.

Apart from the buttons and less-stretched sprites, the child sees no change.

- **Branch:** `feat/dig-site-slots`, cut from `plan-04b-dig-site`, which holds these plans and the approved art.
- **Inputs:** `docs/brainstorm/2026-12-09-worlds-rollout-brainstorm-doc.md`, ticket `.scratch/playbox-phase-3-polish/issues/04-worlds-visual-and-animation-rollout.md` ("Before planning 04b", "Moved to 04b"), and `docs/rive-contracts.md`.
- **Baseline:** on 2026-12-10, at `0c9b498`, `bash tool/verify.sh` exited 0: no analyzer issues, 293 tests passed.

## Problem Statement / Motivation

- **The vehicles can't take a Rive file.** `ConstructionVehicleComponent` (`lib/flame/construction_game.dart:442`) draws all three vehicles itself. It flips the canvas, draws the truck's rocks and tilt, and draws the crane's hook block. A Rive file must own all of that (`docs/rive-contracts.md`, "The file owns its whole look").
- **Sprites stretch.** `renderSpriteOrFallback` (`lib/flame/padded_hitbox.dart:53`) fills its box whatever the image's shape. The 640×450 fire truck is stretched into 260×154.
- **The buttons look like a different app.** `lib/ui/dig_site_stage.dart` uses white, bright amber and blue Material colours, while the Home button uses `StorybookPalette`.
- **The same image loader is written three times** (`padded_hitbox.dart:39`, `fire_station_backdrop.dart:81`, `world_stage_primitives.dart:489`). Part 2 would add a fourth.

## Proposed Solution

### Decisions

| Question | Decision |
|---|---|
| Rive files | None (user, 2026-12-10). The slots show the sprites until the Dig Site redesign. |
| Tap target | `ConstructionVehicleComponent` stays. It keeps the taps, padded hitbox, size and position, and draws nothing itself. |
| Inactive vehicles | Hidden, never removed. `RiveActorSlot.onRemove` disposes its Rive file for good (`rive_actor_slot.dart:342`), so removing a slot on a vehicle switch would lose it. |
| Flip | Inside each sprite's drawing, so a Rive file is never mirrored twice. |
| `scoop` trigger | Fires on `excavatorScoop` **and** `excavatorMoundBurst`. The contract names only the first, but a scoop that hits a mound emits only the second (`construction_controller.dart`, `_triggerExcavatorScoop`), and both rotate the sprite today. |
| Sprite fit | Contain, centred, resting on the bottom of the box. Opt-in per caller, so the airplane doesn't change until 04c. Box sizes don't change, because they are the contract artboard sizes. |
| Hit areas | Unchanged. `lib/controllers/` is not touched. |

### 1-0. Set up

- [x] Create `.scratch/playbox-phase-3-polish/verify_04b_part1.sh` with the content under Success Criteria.
- [x] Part 2's step 2a, generating the images, is done and approved (2026-12-10).

### 1a. One image loader, and a home for the night tint

- [x] Add the mixin `SpriteLoader` in the new `lib/flame/sprite_loader.dart`, moved out of `BundledSprite`. It is `on PositionComponent, HasGameReference<FlameGame>` and holds `spriteAssetFile`, `sprite`, `hasSprite`, `ensureSpriteLoaded()` and the `onLoad` that starts the load.
- [x] `BundledSprite` becomes `on ... SpriteLoader` and keeps only `renderSpriteOrFallback`. `FireStationBackdrop` and `AmbientSwayComponent` use `SpriteLoader` and drop their own copies. Add `SpriteLoader` to the `with` clause of every `BundledSprite` user, including the two test classes (`rive_actor_slot_test.dart:29`, `world_stage_primitives_test.dart:16`).
- [x] Move `nightTintPaint` from `lib/worlds/world_assets.dart:147` to the new `lib/flame/night_tint.dart`, with `const Color spriteNightTint = Color(0xFF7B8CA8)`. Remove `WorldAssets.spritePaint`; its only caller in `lib/` (`padded_hitbox.dart:68`) uses `nightTintPaint(nightness, spriteNightTint)`. Move `test/worlds/world_assets_test.dart` to `test/flame/night_tint_test.dart`, and rewrite its `spritePaint` test (`:29`) for `spriteNightTint`.
- [x] Fix the imports these moves leave behind, or the analyzer fails: `world_assets.dart` no longer needs `dart:ui`; `world_stage_primitives.dart`, `fire_station_backdrop.dart` and `padded_hitbox.dart` need `night_tint.dart`; the two test classes need `sprite_loader.dart`.

### 1b. Ticket 03 leftovers in `lib/ports/bundled_rive_actor_port.dart`

- [x] **State machine.** Remove `_RiveBinding._stateMachine`. `apply()` uses the one in `_resources`.
- [x] **Validation.** Move the name and type checks from `_hasProperties` into `tryCreate`'s loop, so each property is checked once, in one place, and remove `_hasProperties`. Keep both checks and their `[rive]` messages. Don't rely on the accessors alone to reject a wrong type: it is unconfirmed that Rive returns null for one, and `docs/rive-contracts.md` ("All or nothing") promises that it is rejected.
- [x] **Try it on the Mac** with a throwaway test that is not committed, because unit tests use fake ports. Run `fvm dart run rive_native:setup --clean --platform macos`, then load `assets/rive/fire_truck.riv` through `BundledRiveActorPort`:
  1. with its own contract: an Actor loads. This must pass first, or the next two prove nothing;
  2. with a property that isn't in the file: null;
  3. with `isSleeping` declared as a number: null.

  **Result, 2026-12-10:** the setup worked, and all three cases passed before and after the change. Cases 2 and 3 printed `property "nope" missing.` and `property "isSleeping" has type DataType.boolean, expected number.` So M1 doesn't block merging.

  If the setup doesn't work on the first try, don't chase it: check M1 on the iPad before merging. M1 proves only that a good file still loads, which is enough here because the checks themselves are moved, not rewritten.

### 1c. Vehicle slots

- [x] Add `excavator`, `dumpTruck` and `crane` to `RiveActorContracts` (`lib/ports/rive_actor_contracts.dart`), copied from `docs/rive-contracts.md`.
- [x] `RiveActorSlot` mixes in Flame's `HasVisibility`.
- [x] Create `lib/flame/construction_vehicles.dart`. Move `ConstructionVehicleComponent`, `constructionVehicleSpriteFile` and the crane block colours there. `construction_game.dart` is already 635 lines.
- [x] Add the base class `VehicleToyComponent` (a `PositionComponent` with `SpriteLoader` and `BundledSprite`) and three subclasses, `ExcavatorToy`, `DumpTruckToy` and `CraneToy`. They replace `VehicleSpriteLayer`.

  | Class | Draws | Reactions |
  |---|---|---|
  | `VehicleToyComponent` | flips when `facingLeft`, calls `renderToy(canvas)`, unflips, then the Zzz cue when asleep | `playBounce()` |
  | `ExcavatorToy` | the sprite | `playScoop()`: the `RotateEffect` from `playActionFeedback` |
  | `DumpTruckToy` | rocks, sprite, tilt | – |
  | `CraneToy` | sprite, hook block | – |

  Each sets its own `size` in its constructor, from `_sizeFor(vehicle)`. `RiveActorSlot` doesn't size its fallback (`:72-74`), so a Toy without a size would be invisible. Each also takes the controller and `double Function() nightness`. Part 1 passes `() => controller.isSleeping ? 1 : 0`; part 2 swaps in the fade.
- [x] `ConstructionVehicleComponent` builds one `RiveActorSlot` per vehicle, as its children:
  - the Excavator's slot in its own field, typed `RiveActorSlot<ExcavatorToy>`, so `playScoop()` compiles;
  - sized by `_sizeFor(vehicle)` and placed at half that size, so the active slot fills the component;
  - `prepareFallback: toy.ensureSpriteLoaded`;
  - `isVisible` set in `_syncGeometry()`, which also runs in the constructor.

  Syncs, from the contracts:

  | Slot | Syncs |
  |---|---|
  | All three | `isSleeping`, `facingRight`, `isDriving` |
  | Dump Truck | also `isLoaded`, `isTipping` |
  | Crane | also `stackHeight` (number), and `isReacting`, true only while the Crane is active |

- [x] `playActionFeedback()` acts on the active slot only. The effects now sit on the Toy, so they never touch a Rive file:

  ```dart
  // lib/flame/construction_vehicles.dart (sketch)
  void playActionFeedback() {
    activeSlot.fireTrigger('bounce', orElse: (toy) => toy.playBounce());
    if (controller.activeVehicle == ConstructionVehicle.excavator) {
      excavatorSlot.fireTrigger('scoop', orElse: (toy) => toy.playScoop());
    }
  }
  ```

- [x] Add `@visibleForTesting VehicleToyComponent get activeToy`. `spriteLayers` returns the three Toys, so `spriteComponents` still has six entries (`sprite_assets_test.dart`).

### 1d. Wiring and tests

- [x] `ConstructionGame` takes `riveActors` (default `NoRiveActorPort`) and mixes in `RiveSlotOwner`. `DigSiteStage` takes `riveActors`, passes it on, and compares it in `didUpdateWidget`. `WorldStageRouter` passes it (`world_stage_view.dart:110`).
- [x] Move `_FakeRiveActorPort` and `_FakeRiveActorBinding` from `fire_station_flow_test.dart:50-82` to `test/helpers/fake_rive_actor_port.dart`. Have the port record which contract each binding is for. `_enterDigSite` gains a `riveActors` parameter, as `_enterFireStation` has.
- [x] Follow the move to `construction_vehicles.dart`: import it in `construction_game.dart`, `dig_site_stage.dart` (for `constructionVehicleSpriteFile`) and `dig_site_flow_test.dart`. Make the crane block colours public, because `CraneBlockStackComponent` stays behind and uses them. Remove any import the move leaves unused, such as `flame/effects.dart`.
- [x] Point the existing effect assertions at `game.vehicleComponent.activeToy.children`: `dig_site_flow_test.dart:235, 356-408` and `playbox_app_test.dart:646`.
- [x] Add to `dig_site_flow_test.dart`:
  - `'each Dig Site vehicle has a slot and only the active one shows'`, which also checks that `activeToy.size` equals `vehicleComponent.size`;
  - `'Rive vehicles receive their state and only an active Crane reacts'`;
  - `'a Rive excavator bounces and scoops once per scoop without Flame effects'`, for a scoop on a mound and one off it;
  - `'switching vehicles keeps every Rive slot alive'`;
  - `'leaving Dig Site disposes every Rive slot'`.

### 1e. Sprite-box fit

- [x] In `BundledSprite`, add `bool keepAspect = false` to `renderSpriteOrFallback`, and `Rect fittedSpriteRect(Rect box)`, which returns the box until the sprite loads.
- [x] Pass `keepAspect: true` from the three vehicles, the dirt mound, the block pad, the fire truck and the flames.
- [x] `FireTruckComponent._renderBeaconFlash` places its flash at 74% across and 13% down `fittedSpriteRect`, which is the painted beacon's position. The truck narrows from 260 to 219 wide. This sprite shows only if `fire_truck.riv` fails to load.
- [x] Test, in `world_stage_primitives_test.dart`: `'sprites keep their own proportions inside their box'`, for a wide and a tall image, and that the default still stretches.

### 1f. Storybook controls

- [x] In `lib/ui/dig_site_stage.dart`, replace every colour with `StorybookPalette`, following `HomeButton`'s pattern (`home_button.dart:196-262`): face, walnut outline, and a hard birch ledge that shrinks when pressed. Sizes, positions, semantics labels, pointer handling and the press-to-shrink animation don't change. The selected vehicle's glow stays, in `marigoldOchre`.

  | Control | Face | Icon or border |
  |---|---|---|
  | Switcher tray | `paperCream` at 0.92, ledge `birchLedge` | – |
  | Vehicle button | `marigoldOchre` selected, `warmParchment` otherwise | border `deepWalnut`: 4 px selected, 2 px at 35% otherwise |
  | Drive button | `paperCream` at 0.92, `marigoldOchre` pressed | `deepWalnut` |
  | Action: scoop, or load | `marigoldOchre` | `deepWalnut` |
  | Action: dump, or smash | `terracottaRed` | `paperCream` |
  | Action: stack | `skyWatercolor` | `deepWalnut` |

- [x] Put the round face shared by the drive and Action buttons in one private widget.

### 1g. Documents

- [x] `docs/rive-contracts.md`: mark the three vehicles **wired**, correct their line references, add `excavatorMoundBurst` to the `scoop` row, and change "ticket 04" for the files to "waits for the Dig Site redesign".
- [x] Ticket 04: tick the two leftovers, and mark the sprite-box fit, the controls restyle and the two cleanups as done.

### Conventions

Doc comments on new public APIs, and no other comments unless one explains a non-obvious why. Format only new files, because the format baseline is dirty. The main session commits, and only when asked.

## Technical Considerations

- **Hidden slots keep updating.** `HasVisibility` stops drawing, not updating. With no `.riv` bundled this costs nothing. When files arrive, three will animate while one shows.
- **Bounce and hit area.** The squash now scales the drawing, not the tap target, so the target holds still during a bounce.
- **Glossary.** The classes are named Toy, per `GLOSSARY.md`.

## Success Criteria

```success-criteria
GOAL: Each Dig Site vehicle is drawn through its own Rive slot showing its sprite, with sprites in proportion and storybook buttons, and every playtested interaction unchanged.

SUCCESS CRITERIA:
- SC1 Analyzer and the full test suite pass | verify: bash tool/verify.sh
- SC2 The named new tests exist | verify: bash .scratch/playbox-phase-3-polish/verify_04b_part1.sh
- SC3 No controller changed or added since main | verify: git diff --quiet "$(git merge-base main HEAD)" -- lib/controllers/ && test -z "$(git ls-files --others --exclude-standard lib/controllers)"
- SC4 rive is imported only by the port, and no Dig Site .riv is bundled | verify: test "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" = "lib/ports/bundled_rive_actor_port.dart" && test "$(ls assets/rive)" = "fire_truck.riv"
- SC5 Both ticket 03 leftovers are gone | verify: ! grep -qE '_hasProperties|\b_stateMachine\b' lib/ports/bundled_rive_actor_port.dart
- SC6 One image loader in lib/flame, and no tint helper in lib/worlds | verify: test "$(grep -rl 'images.load(' lib/flame)" = "lib/flame/sprite_loader.dart" && ! grep -rq 'nightTintPaint' lib/worlds
- SC7 The Dig Site controls use only StorybookPalette | verify: ! grep -qE 'Color\(0x|Colors\.' lib/ui/dig_site_stage.dart
- SC8 New Dart files are formatted | verify: bash .scratch/playbox-phase-3-polish/verify_04b_part1.sh
- M1 Fire Truck still shows Rive | verify: manual 1. On the iPad, open Fire Station. 2. The truck is the Rive art, not the gouache sprite: tap it and the beacon flashes and it squashes; in Wind-Down it dims and shows its Zzz. Needed before merging only if the Mac check in 1b could not run; otherwise do it in part 2's iPad session.
- M2 Dig Site plays the same | verify: manual 1. On the iPad, drive each vehicle both ways, use its action, tap it directly, and switch vehicles mid-action. 2. Everything reacts as before, the buttons look like the Home button, and the pressed and selected states are easy to tell apart. Done in part 2's iPad session.

NON-GOALS:
- Any Rive file, or any change to what the vehicles do (Dig Site redesign).
- New art, the Wind-Down fade, sky, sway and dust (part 2).
- The airplane's fit (04c).
- The optional ticket 03 slot simplifications.

VERIFICATION COMMAND: bash .scratch/playbox-phase-3-polish/verify_04b_part1.sh
```

```bash
#!/usr/bin/env bash
# 04b part 1 success criteria SC1-SC8. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }
base=$(git merge-base main HEAD) || fail "no local main branch (see the Orca worktree risk in the plan)"
port=lib/ports/bundled_rive_actor_port.dart

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC2 named tests exist"
while IFS= read -r name; do
  grep -rqF "'$name'" test || fail "missing test: $name"
done <<'NAMES'
each Dig Site vehicle has a slot and only the active one shows
Rive vehicles receive their state and only an active Crane reacts
a Rive excavator bounces and scoops once per scoop without Flame effects
switching vehicles keeps every Rive slot alive
leaving Dig Site disposes every Rive slot
sprites keep their own proportions inside their box
NAMES

echo "SC3 controllers untouched"
git diff --quiet "$base" -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC4 rive stays in the port, no new .riv"
[[ "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" == "$port" ]] || fail "rive imported outside the port"
[[ "$(ls assets/rive)" == fire_truck.riv ]] || fail "unexpected file in assets/rive"

echo "SC5 ticket 03 leftovers"
if grep -nE '_hasProperties|\b_stateMachine\b' "$port"; then fail "leftover still in the port"; fi

echo "SC6 one loader, tint out of lib/worlds"
[[ "$(grep -rl 'images.load(' lib/flame)" == lib/flame/sprite_loader.dart ]] || fail "more than one image loader in lib/flame"
if grep -rn 'nightTintPaint' lib/worlds; then fail "tint helper still in lib/worlds"; fi

echo "SC7 storybook controls"
if grep -nE 'Color\(0x|Colors\.' lib/ui/dig_site_stage.dart; then fail "hard-coded colour in the Dig Site controls"; fi

echo "SC8 new Dart files formatted"
files=()
while IFS= read -r line; do files+=("$line"); done < <({ git diff --name-only --diff-filter=A "$base" -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u)
(( ${#files[@]} > 0 )) || fail "no new Dart files found"
fvm dart format --output=none --set-exit-if-changed "${files[@]}"

echo "04b part 1: all green"
```

## Success Metrics

- Adding a vehicle's `.riv` later needs no code change.
- 04c reuses `SpriteLoader` and `keepAspect` unchanged.

## Dependencies & Risks

| Risk | Mitigation |
|---|---|
| The port change breaks the shipped `fire_truck.riv`, and every slot quietly shows its sprite. | The Mac check in 1b, case 1 first. M1 on the iPad. |
| The slot wiring can't be seen working without a file, and the redesign will change the contracts. | Accepted by the user's decision. The flow tests drive it through a fake port. |
| Part 1 merges before anyone plays it on the iPad. | Accepted. The flow tests drive every interaction, and M2 runs in part 2's session. |
| `SpriteLoader` touches every sprite class. | No behaviour changes, and `sprite_assets_test.dart` loads them all. |
| Local `main` can vanish when an Orca worktree that holds it is removed. | Run `git worktree list` and `git log -1 main` before merging. |

**Depends on:** 04a, merged.

## References & Research

- Slot pattern to copy: `lib/flame/fire_station_game.dart:128-144` and `:266-270`.
- Flame `HasVisibility`: `flame-1.38.2/lib/src/components/mixins/has_visibility.dart`.
- Rive accessors return null when the native lookup fails: `rive_native-0.1.11/lib/src/ffi/rive_ffi.dart:2513-2558`. Whether a wrong type counts as a failed lookup is unconfirmed, so 1b keeps the type check.

## What the reviews changed (2026-12-10)

A flow analysis, an operator review and an adversary review ran on both plans. They changed this part as follows:
- Each Toy sets its own size. Without that, the vehicles would have been invisible and every test would still have passed.
- The import and test edits that 1a and 1b cause are listed.
- The Mac check gets one try, then falls back to a one-minute iPad check.
- One of the six slot tests is cut.

**Kept against advice:**
- *Leave the Fire Station truck and flames out of the sprite fit.* You moved them here from 04a, and the change is one argument each.
- *Drop the verify scripts.* `/build` needs a runnable check, and 04a used the same pattern.
