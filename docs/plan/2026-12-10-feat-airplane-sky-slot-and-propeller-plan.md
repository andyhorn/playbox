---
title: "feat: Airplane Sky Rive slot and spinning propeller (ticket 04c, part 1)"
type: feat
date: 2026-12-10
---

## feat: Airplane Sky Rive slot and spinning propeller (ticket 04c, part 1) - Standard

> Part 1 of 2 (user decision, 2026-12-10). Part 2 is `docs/plan/2026-12-10-feat-airplane-sky-painted-world-plan.md`.

## Overview

This part does the Airplane Sky work that needs no new art:

- The plane gets a Rive slot, which shows its sprite.
- The plane keeps its own proportions, and its propeller spins.
- The five-collectible celebration becomes floating paper stars.
- The Fire Station and Dig Site stop keeping their own copies of the sway constants and star-position code.

Details:

- **Branch:** `andyhorn/airplane-sky-visual-rollout`, fast-forwarded to local `main` (`8543e2f`) on 2026-12-10. Local `main` hasn't been pushed, and other sessions merge into it, so fast-forward again before building.
- **Inputs:** `docs/brainstorm/2026-12-09-worlds-rollout-brainstorm-doc.md`, ticket `.scratch/playbox-phase-3-polish/issues/04-worlds-visual-and-animation-rollout.md` ("Moved to 04c"), and `docs/rive-contracts.md` ("Airplane").
- **Baseline:** on 2026-12-10, at `8543e2f`, `bash tool/verify.sh` exited 0: no analyzer issues, 409 tests passed.

## Problem Statement / Motivation

- **The plane can't take a Rive file.** `AirplaneToyComponent` (`lib/flame/airplane_sky_game.dart`) moves, tilts, rolls and draws itself, and `WorldStageRouter` doesn't pass `riveActors` to Airplane Sky.
- **The plane is stretched.** `airplane.png` is 640×325 (1.97:1) and is drawn in a 216×128 box (1.69:1).
- **The propeller doesn't move.** The ticket asks for a spinning one.
- **The celebration is bright confetti.** The brainstorm replaces `skyCelebration` with the floating stars the Fire Station already uses.

## Proposed Solution

### Decisions

| Question | Decision |
|---|---|
| `airplane.riv` | None (user, 2026-12-10). This replaces the 2026-12-09 decision to author one. A Rive file here can't use images, so it would be vector art in a gouache scene. The slot is wired, so a file can be added later without a code change. |
| Plane art | Keep the current painting (user, 2026-12-10). It is already gouache, and is the same image as the Airplane Sky toy on the Home Hub. |
| Propeller | Cut from that painting into its own layer. A propeller seen from the side looks like blades growing and shrinking, so its height follows a cosine; it doesn't rotate in the picture. |
| Sprite fit | The cut images are padded to the box's shape with the plane centred, so the plane still turns about its middle. `fittedSpriteRect` alone would rest it on the bottom of the box, about 9 px low, and it would wobble in a roll. |
| Who tilts and rolls | The Toy, not the slot. A Rive file gets `pitch` and `barrelRoll` instead, as `docs/rive-contracts.md` says, so nothing turns twice. |
| Propeller property in the contract | None. A file can stop its own propeller from `isSleeping`. |
| Hit areas and flight | Unchanged. `lib/controllers/` is not touched. |

### 1-0. Set up

- [ ] Create `.scratch/playbox-phase-3-polish/verify_04c_part1.sh` with the content under Success Criteria.

### 1a. Share what the Worlds copy

`fire_station_game.dart:27-47` and `construction_game.dart:21-44` hold the same code twice. The ticket asks for this before Airplane Sky.

- [ ] In `lib/flame/world_stage_primitives.dart`, add `treeSwayRadians`, `treeSwaySeconds`, `cloudDriftPixels`, and `List<Offset> stageFractions(List<(double, double)> pixels)`, which turns stage pixels into the normalised positions `NightSkyComponent` takes.
- [ ] Both games use them and drop their copies. No value changes.

### 1b. Cut the propeller

- [ ] Run the commands below. They were run on 2026-12-10: both images came out 620×367, and no pixel of the painting is lost (the 10 px border the crop removes is empty). Put back together, they differ from the painting only at 23 soft-edged pixels where the two overlap at the hub. They read from `home_airplane_sky.png`, the untouched original, so they can be run again.

  ```bash
  # from the repo root
  mkdir -p .scratch/playbox-phase-3-polish/pilot/processed && cd .scratch/playbox-phase-3-polish/pilot/processed
  src=../../../../assets/images/home_airplane_sky.png
  fit=(-compose over -crop 620x305+10+10 +repage -background none -gravity center -extent 620x367 -strip)
  blades=(
    -draw "polygon 572,40 639,40 639,150 612,149 591,147 589,136 584,120 572,105"
    -draw "polygon 593,200 612,200 639,203 639,310 578,310 578,240 586,222 590,210"
  )
  mask=(-alpha off -colorspace gray -threshold 50%)
  magick -size 640x325 xc:black -fill white "${blades[@]}" "${mask[@]}" /tmp/blades.png
  # the plane keeps 2 px of each blade's root, so scaling can't open a seam at the hub
  magick -size 640x325 xc:black -fill white "${blades[@]}" \
    -fill black -draw "rectangle 589,145 639,202" "${mask[@]}" /tmp/cutaway.png
  magick $src \( $src -alpha extract /tmp/blades.png -compose multiply -composite \) \
    -alpha off -compose copy-opacity -composite "${fit[@]}" PNG32:airplane_propeller.png
  magick $src \( $src -alpha extract \( /tmp/cutaway.png -negate \) -compose multiply -composite \) \
    -alpha off -compose copy-opacity -composite "${fit[@]}" PNG32:airplane.png
  ```

- [ ] Copy both into `assets/images/`. `home_airplane_sky.png` doesn't change. No approval is needed first, because the painting is the one you kept.
- [ ] Add `WorldAssets.airplanePropellerSprite` (`airplane_propeller.png`) to `airplaneSkySpriteFiles`, and to `sprite_assets_test.dart`: the expected list, the `airplaneSkySpriteFiles` check and the loaded set.
- [ ] Record the commands in `art-prompts.md` under `airplane.png`, and mark that entry skipped.

### 1c. The Airplane Toy

- [ ] Create `lib/flame/airplane_toy.dart` and move `AirplaneToyComponent` there. `airplane_sky_game.dart` is already 628 lines.
- [ ] `AirplaneToyComponent` takes `double Function() nightness`. Part 1 passes `() => controller.isSleeping ? 1 : 0`; part 2 swaps in the fade. It no longer sets its own position. It still sets its own `size` and `angle` (pitch plus roll). `RiveActorSlot` doesn't size its fallback, so a Toy without a size would be invisible.
- [ ] Draw the sprite with `keepAspect: true`.
- [ ] Add `AirplanePropellerComponent` (`SpriteLoader`) as the Toy's child:
  - **Built in the Toy's constructor** and held in a `final` field. `SpriteLoader.onLoad` starts the load, so a propeller built later would be read too early, and the slot would swallow the error.
  - **Placed** with the Toy's size, `anchor: Anchor(0.5, 0.53)` (the hub), and `position` at 0.5 and 0.53 of that size.
  - **Spins** by `scale.y`: `|cos(phase)|`, never below 0.1, blended to 1 by `nightness`, so it always rests with both blades showing. The phase advances at 1.5 turns a second, slowed by `1 − nightness`.
  - **Dims** with the plane: drawn with `nightTintPaint(nightness(), spriteNightTint)`.
- [ ] `ensureSpriteLoaded()` on the Toy also waits for the propeller's. `AirplaneSkyGame.hasAllSpritesLoaded` covers both.

### 1d. The slot

- [ ] Add `RiveActorContracts.airplane`, copied from `docs/rive-contracts.md`.
- [ ] `AirplaneSkyGame` mixes in `RiveSlotOwner`, takes `riveActors` (default `NoRiveActorPort`), and adds a `RiveActorSlot<AirplaneToyComponent>` to the world in place of the Toy. Build it in a `late final` field's initialiser, as `ConstructionGame._backdrop` is, so `update` can't read it before it exists:
  - syncs `isSleeping`, `pitch` (number) and `isCelebrating`;
  - `prepareFallback: toy.ensureSpriteLoaded`;
  - exposed as `@visibleForTesting airplaneSlot`.
- [ ] `AirplaneSkyGame.update` copies `controller.airplanePosition` into the slot, after `controller.update`. The plane therefore follows the finger one frame sooner than today.
- [ ] On the `barrelRoll` effect, fire `barrelRoll` with no fallback, because the Toy already rolls from the controller. Then fire `bounce`, falling back to `playBarrelRollBounce()`. The sparkle trail stays in Flame.
- [ ] `AirplaneSkyStage` takes `riveActors`, passes it on, and compares it in `didUpdateWidget`. `WorldStageRouter` passes it (`world_stage_view.dart:118`).

### 1e. The celebration

- [ ] `skyCelebration` spawns `createFloatingStarParticles` at the same five origins, 7 stars each, or 3 when `subdued`, as the Fire Station does. The other bursts don't change here.

### 1f. Tests and documents

- [ ] Reach the Toy through `game.airplaneSlot.fallback` in the tests that look for it in `world.children`: `airplane_sky_flow_test.dart:153, 166, 185, 384`, `world_stage_view_test.dart:265` and `sprite_assets_test.dart:295`.
- [ ] Import `airplane_toy.dart` where the analyzer asks. `_enterAirplaneSky` gains a `riveActors` parameter, as `_enterFireStation` has.
- [ ] Add to `airplane_sky_flow_test.dart`:
  - `'the Airplane shows its sprite and follows the controller without a Rive file'`: the fallback is mounted, its size is 216×128, and its centre is `airplanePosition`;
  - `'the propeller spins by day and rests open in Wind-Down'`, which also checks that it dims with the Toy;
  - `'a Rive Airplane receives sleep, pitch and celebration'`;
  - `'a Rive Airplane rolls and bounces once per tap without Flame effects'`;
  - `'leaving Airplane Sky disposes the Rive Airplane'`.
- [ ] In the existing five-collectibles test, also expect five `FloatingStarParticles`. In the Quiet Mode test, expect three stars in each. Pump once first: both loops end on a drag, before Flame mounts the stars.
- [ ] `sprite_assets_test.dart`: `'Airplane art matches its box proportions'`, for both images, within 3% of 216×128.
- [ ] `world_stage_primitives_test.dart`: `'stageFractions normalises stage pixels'`.
- [ ] `docs/rive-contracts.md`: mark the Airplane **wired, no file yet**, correct its size reference to `rive_actor_contracts.dart`, widen that status's meaning beyond the Dig Site, say that its file isn't planned, and remove "Ticket 04 may add a propeller property".
- [ ] Ticket 04: add both 04c parts under "Stages". Under "Moved to 04c", mark the sprite fit and the shared helpers done.
- [ ] Brainstorm: add one amendment under the "authored `.riv`" decision, as was done for the Dig Site. It also covers "The Airplane contract gains a propeller property in 04c", which no longer holds.

### Conventions

Doc comments on new public APIs, and no other comments unless one explains a non-obvious why. Format only new files, because the format baseline is dirty. The main session commits, and only when asked.

## Technical Considerations

- **The Toy is also the slot's child.** The slot centres it and turns it about its middle, so its `angle` still works as it does today.
- **Draw order.** Flame draws a child after its parent, so the propeller is in front of the nose. At 10% height the blades cross the hub for a frame, as a real propeller's do.

## Success Criteria

```success-criteria
GOAL: The Airplane is drawn through its own Rive slot, showing the painted plane in proportion with a spinning propeller, and a celebration floats paper stars, with every playtested interaction unchanged.

SUCCESS CRITERIA:
- SC1 Analyzer and the full test suite pass | verify: bash tool/verify.sh
- SC2 The named new tests exist | verify: bash .scratch/playbox-phase-3-polish/verify_04c_part1.sh
- SC3 No controller changed or added since main | verify: git diff --quiet "$(git merge-base main HEAD)" -- lib/controllers/ && test -z "$(git ls-files --others --exclude-standard lib/controllers)"
- SC4 rive is imported only by the port, and no new .riv is bundled | verify: test "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" = "lib/ports/bundled_rive_actor_port.dart" && test "$(ls assets/rive)" = "fire_truck.riv"
- SC5 Neither World keeps its own sway constants or star conversion | verify: ! grep -nE '_treeSway|_cloudDriftPixels' lib/flame/fire_station_game.dart lib/flame/construction_game.dart && test "$(grep -l 'stageFractions(' lib/flame/fire_station_game.dart lib/flame/construction_game.dart | wc -l)" -eq 2
- SC6 The Home Hub toy is untouched | verify: git diff --quiet "$(git merge-base main HEAD)" -- assets/images/home_airplane_sky.png
- SC7 New Dart files are formatted | verify: bash .scratch/playbox-phase-3-polish/verify_04c_part1.sh
- M1 The plane | verify: manual 1. Airplane Sky on the iPad. 2. The plane isn't stretched, its propeller spins calmly, and there is no seam at the hub. 3. Drag to fly it, then tap it: it tilts, rolls about its middle and bounces as before. 4. Sleep Now: the closed eyes sit where they did, and no line shows between the blades and the hub. Do this before merging; it takes two minutes.
- M2 The celebration | verify: manual 1. Collect five stars or rings. 2. Paper stars drift up gently instead of confetti. Done with M1.

NON-GOALS:
- Any Rive file, or any change to how the plane flies.
- New art, the painted sky, and the Wind-Down fade (part 2).

VERIFICATION COMMAND: bash .scratch/playbox-phase-3-polish/verify_04c_part1.sh
```

```bash
#!/usr/bin/env bash
# 04c part 1 success criteria SC1-SC7. Exit 0 = all green.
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
the Airplane shows its sprite and follows the controller without a Rive file
the propeller spins by day and rests open in Wind-Down
a Rive Airplane receives sleep, pitch and celebration
a Rive Airplane rolls and bounces once per tap without Flame effects
leaving Airplane Sky disposes the Rive Airplane
Airplane art matches its box proportions
stageFractions normalises stage pixels
NAMES

echo "SC3 controllers untouched"
git diff --quiet "$base" -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC4 rive stays in the port, no new .riv"
[[ "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" == "$port" ]] || fail "rive imported outside the port"
[[ "$(ls assets/rive)" == fire_truck.riv ]] || fail "unexpected file in assets/rive"

echo "SC5 shared sway constants and star conversion"
if grep -nE '_treeSway|_cloudDriftPixels' lib/flame/fire_station_game.dart lib/flame/construction_game.dart; then
  fail "a World still has its own sway constants"
fi
for f in lib/flame/fire_station_game.dart lib/flame/construction_game.dart; do
  grep -q 'stageFractions(' "$f" || fail "$f doesn't use stageFractions"
done

echo "SC6 Home Hub toy untouched"
git diff --quiet "$base" -- assets/images/home_airplane_sky.png || fail "home_airplane_sky.png changed"

echo "SC7 new Dart files formatted"
files=()
while IFS= read -r line; do files+=("$line"); done < <({ git diff --name-only --diff-filter=A "$base" -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u)
(( ${#files[@]} > 0 )) || fail "no new Dart files found"
fvm dart format --output=none --set-exit-if-changed "${files[@]}"

echo "04c part 1: all green"
```

## Success Metrics

- Adding `airplane.riv` later needs no code change.

## Dependencies & Risks

| Risk | Mitigation |
|---|---|
| The slot can't be seen working without a file. | Accepted, as for the Dig Site. The flow tests drive it through a fake port. |
| Ticket 05's branch (`review-activities-rollout-next`) also edits `rive_actor_contracts.dart`, `world_stage_view.dart`, `world_assets.dart` and `sprite_assets_test.dart`. | The edits are additions in different places. Whichever merges second resolves them and reruns the verify script. |
| `main` moves while this is built; it took the Letters and Numbers Activities during planning. | Merge it into this branch and rerun the verify script before merging. |
| Local `main` can vanish when an Orca worktree that holds it is removed. | Run `git worktree list` and `git log -1 main` before merging. |

**Depends on:** 04b, merged to local `main`.

## What the reviews changed (2026-12-10)

An operator review, an adversary review and a flow analysis ran on both plans. None found a show-stopper. They changed this part as follows:

- The propeller is cut with a hard-edged mask, and the two images overlap by 2 px at the hub. The draft's soft mask would have left a faint seam.
- The propeller's construction, position and night tint are spelled out. The draft left it bright at night.
- The celebration tests pump once before counting stars. As drafted, they would have failed.
- M1 and M2 happen before this part merges, so a bad propeller cut doesn't reach `main`.

**Kept against advice:** *defer the slot, because no file will use it yet.* The ticket asks for it, and the Dig Site did the same.

## References & Research

- Slot pattern to copy: `lib/flame/fire_station_game.dart` (`onLoad`, `_handleEffect`) and its tests, `test/ui/fire_station_flow_test.dart:593-742`.
- Fake Rive port for tests: `test/helpers/fake_rive_actor_port.dart`.
- Dig Site part 1: `docs/plan/2026-12-10-feat-dig-site-vehicle-slots-and-controls-plan.md`.
