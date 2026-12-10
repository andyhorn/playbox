---
title: "refactor: Rive slot leftovers and Worlds art prompts (ticket 04a, part 1)"
type: refactor
date: 2026-12-09
---

## refactor: Rive slot leftovers and Worlds art prompts (ticket 04a, part 1) - Standard

> The file name keeps the original plan's `feat-` slug, as the split skill's naming requires, although this part is a refactor.
>
> Part 1 of 3, split from `docs/plan/2026-12-09-feat-worlds-rollout-foundation-plan.md` by the technical review on 2026-12-09. Read that file for the full 04a context: the Decisions table, the stress-test merge and the evidence. This part repeats only what its build needs.

## Overview

This part makes no visible change. It finishes the Rive slot leftovers from ticket 03 that 04b depends on, and it writes the art-prompt file, so that the user can start generating the 04b and 04c art while parts 2 and 3 are built.

- **Branch:** `feat/worlds-rollout-foundation`, cut from `main` at `ab7dc0e`.
- **Uncommitted files on this branch:** the brainstorm, the 04a master plan and these part plans. They are committed with this part when the user asks.
- **Inputs:** brainstorm `docs/brainstorm/2026-12-09-worlds-rollout-brainstorm-doc.md` and ticket `.scratch/playbox-phase-3-polish/issues/04-worlds-visual-and-animation-rollout.md`.

## Problem Statement / Motivation

- **Slot disposal depends on each game remembering.** Each game must call `slot.dispose()` from its own `onRemove` (`lib/flame/rive_actor_slot.dart:315-321`), because Flame skips descendants' `onRemove` when a `GameWidget` is disposed. 04b adds three slots to one game.
- **A same-frame revert can leave neither child showing.** If the binding throws before Flame processes the fallback's pending removal, `_revertToFallback` (`:279-288`) sees `fallback.isMounted` as true and doesn't re-add it.
- **Contracts live in the port's types file.** `RiveActorContract.fireTruck` sits in `lib/ports/rive_actor_port.dart:62-74`, beside the types. 04b and 04c add four more contracts.
- **The art has to start early.** The user generates the 04b and 04c art in Gemini on their own schedule, and needs exact prompts and file names first.

## Proposed Solution

### 1-0. Verify script

- [ ] Create `.scratch/playbox-phase-3-polish/verify_04a_part1.sh` with the content under Success Criteria. It is expected to fail until the build is done.

### 1a. Slot-disposal mixin

- [ ] Add `mixin RiveSlotOwner on FlameGame` in the new `lib/flame/rive_slot_owner.dart`.
  - **Registration.** Each slot registers itself in `RiveActorSlot.onLoad`, before its Rive load starts: `final game = findGame(); if (game is RiveSlotOwner) game.registerSlot(this);`. Slots hosted by a plain `FlameGame`, such as the rig in `test/flame/rive_actor_slot_test.dart:167`, skip it. The slot unregisters in its own `onRemove` (`rive_actor_slot.dart:336-340`), so the owner never holds a removed slot. `registerSlot` and `unregisterSlot` are `@internal` on the mixin and keep a `Set`. The game itself registers nothing, so no slot can be forgotten.
    - **Why `onLoad` and not `descendants()`:** a child added to a parent that is already mounted is queued (`enqueueAdd`, `flame-1.38.2/.../component.dart:710-712`) and joins the parent's children only when it mounts (`:1052`). A slot still loading in that window would be missed by `descendants()`. Registering in `onLoad` covers that path and the immediate-add paths.
  - **Dispose.** The mixin's `onRemove` calls `dispose()` on every registered slot, iterating a copy (`.toList()`) of the set. It then calls `super.onRemove()`. `dispose()` is idempotent (`rive_actor_slot.dart:322-325`).
  - `FireStationGame` mixes it in, and its manual `_truckSlot?.dispose()` (`fire_station_game.dart:266`) is removed.
  - Update the doc comment on `RiveActorSlot.dispose()` (`rive_actor_slot.dart:315-321`). It currently says "Games must call it from their own onRemove". It should say that games get this by mixing in `RiveSlotOwner`.
  - Tests, in `test/flame/rive_slot_owner_test.dart`:
    - a game that mixes in `RiveSlotOwner` and holds two slots, one nested inside another component, disposes both bindings when its `GameWidget` is unmounted;
    - a slot whose port load is still pending when the game is removed has its late-arriving binding disposed. The fake port completes its load after the removal;
    - a slot in a plain `FlameGame`, without the mixin, still loads and shows its fallback. The existing rig covers this, and it must stay green.

### 1b. Same-frame revert

- [ ] In `_revertToFallback`, re-add the fallback when `!fallback.isMounted || fallback.isRemoving`.
  - `isRemoving` exists in Flame 1.38.2 (`component.dart:210`).
  - The re-add path works:
    - `_addChild` calls `dequeueRemove` and `enqueueMove` (`:704-709`);
    - the move's `_remove` clears the child's removing bit (`:1123-1136`);
    - `_mount` clears the removed bit (`:1039-1046`).
  - The case happens only when `fireTrigger` throws between the swap and the next lifecycle pass.
  - Test, in `test/flame/rive_actor_slot_test.dart`: swap to Rive, then, before the next frame, call `fireTrigger` with a binding whose `fire` throws. After one frame, the fallback is mounted and the Rive component is not.

### 1c. Contract catalog

- [ ] Move `RiveActorContract.fireTruck` to the new `lib/ports/rive_actor_contracts.dart`, as `abstract final class RiveActorContracts { static const fireTruck = ...; }`, with doc comments.
  - Keep its values exactly as they are, and add no new contracts. 04b and 04c add theirs.
  - Update the reference in `fire_station_game.dart:82`. No test references `RiveActorContract.fireTruck` (grep on 2026-12-09).
  - Update `docs/rive-contracts.md:8` so it names both: the type in `lib/ports/rive_actor_port.dart` and the catalog `RiveActorContracts` in `lib/ports/rive_actor_contracts.dart`.

### 1f. Slot test polish

- [ ] In `test/flame/rive_actor_slot_test.dart` and `test/ui/fire_station_flow_test.dart`:
  - In `_settle` (`rive_actor_slot_test.dart:189`), replace the real-time delays with an awaited load future plus `await tester.pump()`. If the fake port exposes no load future, add a `Completer` to it.
  - Add a test where `binding.dispose` throws.
  - Add a direct `NoRiveActorPort` test.
  - Split the `isSleeping`/`isReacting` flow test into two tests.

  The ticket's "give the fake ports a distinct asset path" sub-item is **dropped**, for two reasons:
  - The log line uses `contract.assetPath` (`rive_actor_slot.dart:185`), and `FireStationGame` hard-codes the contract (`:82`). Changing it would need a test-only seam in production code.
  - Real-runtime evidence comes from the device route (`docs/rive-contracts.md` step 4), never from test logs.

### 5a. Art prompts (main session, not delegated)

- [ ] Write `.scratch/playbox-phase-3-polish/art-prompts.md`. Prompt writing is a judgment call, so the main session writes it, working from the pilot images in `.scratch/playbox-phase-3-polish/pilot/`. Each entry has:
  - the exact output file name;
  - the canvas and background: 1366×1024 opaque for backdrops, and a plain white background for sprites, which `tool/process_storybook_assets.py sprite` flood-fills away;
  - the view angle;
  - a shared style paragraph ("Warm Picture-Book gouache", matching `pilot/fire_station_backdrop.png` and `pilot/fire_truck.png`);
  - the exact processing command;
  - the size the code draws it at:
    - Excavator 220×150, Dump Truck 230×146 and Crane 196×276 (`construction_game.dart:464-466`);
    - Airplane 216×128 (`airplane_sky_controller.dart:137`);
    - Dirt Mound 190×108 (`construction_game.dart:275`);
    - Block Pad 104×120, drawn at the base of its 104×170 component (`:331, 395-396`).

  The file names:
  - **Clean plate (part 3):** `fire_station_backdrop_plate.png`. It is the same picture as `assets/images/fire_station_backdrop.png`, with the tree and the four clouds removed and the sky, hills and bushes filled in. The composition must not move.
  - **04b (Dig Site):**
    - `dig_site_backdrop.png`, a clean plate with no tree or clouds;
    - `dig_site_tree.png` and `dig_site_cloud_1.png`, as separate sprites;
    - `excavator.png`, `dump_truck.png`, `crane.png`, `dirt_mound.png` and `block_pad.png`.
  - **04c (Airplane Sky):**
    - `airplane_sky_backdrop.png` (the sky);
    - `airplane_sky_hills_far.png` and `airplane_sky_hills_near.png`;
    - `airplane.png`;
    - `sky_cloud_1.png` and `sky_cloud_2.png`;
    - `sky_star.png` and `sky_ribbon.png`.

### 5b. Ticket bookkeeping

- [ ] Add a "Stages" section to the ticket file. It gives 04a parts 1-3, 04b and 04c one line each, and links the master plan and the part plans.
  - **Moved to 04b:**
    - the Dig Site chrome restyle (`docs/plan/2026-12-07-feat-playroom-home-hub-shell-polish-plan.md:261`);
    - the sprite-box fit (`:260`): the Fire Station truck and flames, which the user deferred from 04a on 2026-12-09, plus the Dig Site's new sprites;
    - the Dig Site sky layer, fade wiring and sleep atmosphere;
    - ticket 03 leftovers 1d and 1e.
  - **Moved to 04c:** the airplane sprite fit, plus Airplane Sky's fade wiring and sleep atmosphere.
- [ ] In the ticket's "Carried over from ticket 03 review" checklist:
  - tick "Same-frame revert edge case", "Slot disposal ownership", "Contract catalog" and "Slot test polish", and note the dropped fake-port sub-item with its reason;
  - mark "`_RiveBinding` state machine" and "Port validation" as "→ 04b";
  - mark "Slot simplifications (optional)" as "skipped".
- [ ] Update the stale note at `.scratch/playbox-art/issues/02-picture-content-pipeline.md:4`. Gemini is available again.

### Conventions for this part

- Every new public API gets a doc comment (the `CLAUDE.md` rule). Use no other comments unless they explain a non-obvious why.
- Format only new files. The `dart format` baseline is dirty, so in modified files match the surrounding style by hand.

## Technical Considerations

- **No behaviour change.** Controllers are untouched, and the Rive port stays the only importer of `rive`. `fire_truck.riv` loads against an identical contract.
- **Hooks.** Subagents cannot run git writes or a formatter auto-fix. The main session commits, and only when the user asks.

## Success Criteria

```success-criteria
GOAL: Rive slots dispose through one game mixin, the same-frame revert shows the fallback, the Fire Truck contract lives in a catalog file unchanged, and the art-prompt file and ticket stages are written, with no visible change to the app.

SUCCESS CRITERIA:
- SC1 Analyzer and the full test suite pass, including the new slot-owner, revert, dispose-throws and NoRiveActorPort tests | verify: bash tool/verify.sh
- SC2 New test file exists | verify: test -f test/flame/rive_slot_owner_test.dart
- SC4 No controller changed or added | verify: git diff --quiet main -- lib/controllers/ && test -z "$(git ls-files --others --exclude-standard lib/controllers)"
- SC5 Fire Truck contract moved with unchanged values | verify: (c=lib/ports/rive_actor_contracts.dart; for s in "'assets/rive/fire_truck.riv'" "'FireTruck'" "Size(260, 154)" "'FireTruckMachine'" "'FireTruck Data'" "RivePropertySpec('isSleeping', RivePropertyType.boolean)" "RivePropertySpec('isReacting', RivePropertyType.boolean)" "RivePropertySpec('bounce', RivePropertyType.trigger)"; do grep -qF "$s" "$c" || exit 1; done; test "$(grep -c 'RivePropertySpec(' "$c")" = 3 && ! grep -q "fireTruck" lib/ports/rive_actor_port.dart)
- SC6 rive imports stay in the port | verify: test "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" = "lib/ports/bundled_rive_actor_port.dart"
- SC7 Art prompt file names every asset | verify: (f=.scratch/playbox-phase-3-polish/art-prompts.md; for n in fire_station_backdrop_plate.png dig_site_backdrop.png dig_site_tree.png dig_site_cloud_1.png excavator.png dump_truck.png crane.png dirt_mound.png block_pad.png airplane_sky_backdrop.png airplane_sky_hills_far.png airplane_sky_hills_near.png airplane.png sky_cloud_1.png sky_cloud_2.png sky_star.png sky_ribbon.png; do grep -qF "$n" "$f" || exit 1; done)
- SC8 New Dart files are formatted | verify: (files=$({ git diff --name-only --diff-filter=A main -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u); test -n "$files" && fvm dart format --output=none --set-exit-if-changed $files)
- M12 Rive truck still loads | verify: manual 1. With fire_truck.riv bundled, run the app on the iPad per docs/rive-contracts.md step 4. 2. The Fire Station truck shows the Rive art, bounces on tap, and flashes its beacon. 3. Leave and re-enter the Fire Station three times; no crash.
- M10 Prompts usable | verify: manual 1. User reads art-prompts.md and confirms each prompt is clear enough to paste into Gemini as-is.

NON-GOALS:
- Any visual change (parts 2 and 3).
- Ticket 03 leftovers 1d/1e (04b) and the optional slot simplifications.
- New Rive contracts or properties.

VERIFICATION COMMAND: bash .scratch/playbox-phase-3-polish/verify_04a_part1.sh
```

```bash
#!/usr/bin/env bash
# 04a part 1 success criteria SC1, SC2, SC4-SC8. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC2 new test file"
[[ -f test/flame/rive_slot_owner_test.dart ]] || fail "missing test/flame/rive_slot_owner_test.dart"

echo "SC4 controllers untouched"
git diff --quiet main -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC5 Fire Truck contract"
c=lib/ports/rive_actor_contracts.dart
for s in "'assets/rive/fire_truck.riv'" "'FireTruck'" "Size(260, 154)" "'FireTruckMachine'" "'FireTruck Data'" \
  "RivePropertySpec('isSleeping', RivePropertyType.boolean)" \
  "RivePropertySpec('isReacting', RivePropertyType.boolean)" \
  "RivePropertySpec('bounce', RivePropertyType.trigger)"; do
  grep -qF "$s" "$c" || fail "$c lacks $s"
done
[[ "$(grep -c 'RivePropertySpec(' "$c")" == 3 ]] || fail "$c must have exactly 3 properties"
if grep -q fireTruck lib/ports/rive_actor_port.dart; then fail "fireTruck still in rive_actor_port.dart"; fi

echo "SC6 rive imports only in the port"
[[ "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" == lib/ports/bundled_rive_actor_port.dart ]] || fail "rive imported outside the port"

echo "SC7 art prompt file names"
f=.scratch/playbox-phase-3-polish/art-prompts.md
for n in fire_station_backdrop_plate.png dig_site_backdrop.png dig_site_tree.png dig_site_cloud_1.png \
  excavator.png dump_truck.png crane.png dirt_mound.png block_pad.png \
  airplane_sky_backdrop.png airplane_sky_hills_far.png airplane_sky_hills_near.png airplane.png \
  sky_cloud_1.png sky_cloud_2.png sky_star.png sky_ribbon.png; do
  grep -qF "$n" "$f" || fail "$f lacks $n"
done

echo "SC8 new Dart files formatted"
files=()
while IFS= read -r line; do files+=("$line"); done < <({ git diff --name-only --diff-filter=A main -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u)
(( ${#files[@]} > 0 )) || fail "no new Dart files found"
fvm dart format --output=none --set-exit-if-changed "${files[@]}"

echo "04a part 1: all green"
```

The script is written for macOS's default `/bin/bash` 3.2, so it avoids `mapfile`. The master plan records the checks run against its loop pattern on 2026-12-09.

## Success Metrics

- 04b adds three Rive slots without any disposal code of its own.
- The user can paste each prompt into Gemini straight from the file.

## Dependencies & Risks

| Risk | Mitigation |
|---|---|
| A slot is removed before the game is. | Its own `onRemove` disposes it and unregisters it (`rive_actor_slot.dart:336-340`), so the owner keeps no reference. `dispose()` is idempotent (`:322-325`). |
| The prompts go stale before 04b starts. | The prompts are cheap to edit. File names are fixed now so `WorldAssets` stays stable. |

**Depends on:** nothing. Merge this part into `main` before part 2 starts, because part 2 edits the same lines of `fire_station_game.dart`.

## References & Research

- Master plan: `docs/plan/2026-12-09-feat-worlds-rollout-foundation-plan.md`, covering decisions, the stress test and the Flame source citations.
- Flame 1.38.2 `components/core/component.dart`: `:210`, `:698-712`, `:1039-1046` and `:1123-1136`.
