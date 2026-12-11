---
title: "feat: Dig Site painted world and gradual Wind-Down (ticket 04b, part 2)"
type: feat
date: 2026-12-10
---

## feat: Dig Site painted world and gradual Wind-Down (ticket 04b, part 2) - Standard

> Part 2 of 2. Part 1 is `docs/plan/2026-12-10-feat-dig-site-vehicle-slots-and-controls-plan.md`.

## Overview

The Dig Site gets its painted backdrop and gouache sprites. Its tree and clouds sway, dust and sparkle drift over the yard, and it fades into Wind-Down with fireflies and starlight, as the Fire Station does.

- **Branch:** `feat/dig-site-painted-world`, cut from `main` after part 1 is merged.
- **Inputs:** the brainstorm and ticket listed in part 1, and `.scratch/playbox-phase-3-polish/art-prompts.md` ("04b: Dig Site").

## Problem Statement / Motivation

- **The scene is drawn from flat shapes.** `DigSiteBackdrop` (`lib/flame/dig_site_backdrop.dart`) paints hills, a fence and a sign in code, and four of the five sprites are the old vector style.
- **Wind-Down switches instantly.** The sky, ground, hills, mounds, blocks and sprites all switch on `controller.isSleeping`.

## Proposed Solution

### Decisions

| Question | Decision |
|---|---|
| Excavator | Keep the current one (user, 2026-12-10). It is already gouache, and it is the same image as the Dig Site toy on the Home Hub. Seven images, not eight. |
| What fades | The backdrop, clouds, tree, stars, moon, sprites, mound pits and pebbles, truck rocks and crane blocks. |
| What still snaps | The buttons hiding, the Zzz cue, and `backgroundColor()`, which only fills the letterbox. The Fire Station does the same. |
| "Calm dust and sparkle" | New ambient dust and glints over the yard by day, gone at night. Tap bursts keep their motion, per the brainstorm; 2g changes one burst's colours to match its blocks. |
| Night tint | Painted scene: `digSiteNightTint`, starting at the Fire Station's `#4A5A7A`. Code-drawn pieces: the same tint as the sprites, so they match. |
| Placement numbers | Starting values below. Measure the final ones from the approved art, in one look. |

### 2-0. Set up

- [ ] Create `.scratch/playbox-phase-3-polish/verify_04b_part2.sh` with the content under Success Criteria.

### 2a. Generate the art (start during part 1)

> **Done 2026-12-10.** The user approved all seven. They are in `.scratch/playbox-phase-3-polish/pilot/processed/`, and the prompts and commands are in `art-prompts.md`. What is left is to copy them into `assets/images/` on this part's branch.

Seven images, using the prompts and processing commands in `art-prompts.md`: `dig_site_backdrop`, `dig_site_tree`, `dig_site_cloud_1`, `dump_truck`, `crane`, `dirt_mound` and `block_pad`. Skip the `excavator.png` entry.

During part 1, only generate and review, inside `.scratch/playbox-phase-3-polish/pilot/`. `/build` on part 1 doesn't run this step, so start it separately. Copying into `assets/images/` happens on this part's branch. Otherwise the new sprites would land in part 1's diff, because they keep the old file names.

- [ ] Run each prompt with `agy -p`, in an isolated scratch folder, without `--dangerously-skip-permissions`.
- [ ] Process each with its command in `art-prompts.md`. Then give the four replacement sprites an exact canvas, because the `sprite` mode leaves a 16 px border and an arbitrary size, so they would float above the ground and miss their overlays:

  ```bash
  # dump_truck 690x438, crane 588x828, dirt_mound 570x324; block_pad: only -trim +repage
  # run in .scratch/playbox-phase-3-polish/pilot
  magick processed/dump_truck.png -trim +repage -resize 690x438 -background none \
    -gravity south -extent 690x438 -strip PNG32:processed/dump_truck_fit.png
  ```

  To move the crane's hook or the truck's bed into place, resize a little smaller and add an offset to `-extent`. For the tree, use `-trim +repage` so its trunk meets the ground. The kept excavator has an 11 px border, so its tracks sit about 3 px higher than the other wheels; that is accepted. The command was tried on a test image on 2026-12-10 and gave exactly 690×438.
- [ ] Check each result before showing it:

  | Image | Must be true | Why |
  |---|---|---|
  | Backdrop | 4:3; the yard is clear; the ground line is between y 600 and 780 | Wheels sit at y ≈ 845 and mounds end at y ≈ 824, so both must land on the ground. |
  | Dump truck | The bed is solid across 13-55% of the width from 30% to 36% down | The game draws rocks behind the bed at fixed fractions of the box. |
  | Crane | The hook tip is at 82% ± 2% across and 42-48% down | The controller drops blocks 62 px right of centre (`craneHookOffsetX`), which is 82% of the box. |
  | Tree and cloud | Clean edges: no white or green rim | The flood-fill can leave one. |

- [ ] Build **one review sheet**: the scene assembled at stage size, with each vehicle, beside the individual images. You approve or reject from that sheet, in one sitting.
- [ ] **Cap: two regenerations per image.** Then:
  - a rejected sprite keeps today's image;
  - a rejected tree or cloud is left out, along with its sway layer, its `WorldAssets` entry and its tests. Remove the `drawWidth` test name from the verify script only if both are rejected;
  - a rejected backdrop gets one try by hand in Gemini. If that fails, this part stops until you decide.
- [ ] Only approved images are copied into `assets/images/`. Record the result, the processing commands and the skipped excavator in `art-prompts.md`.

### 2b. Backdrop

- [ ] Add a `PaintedBackdrop` base class in the new `lib/flame/painted_backdrop.dart`: one full-stage image drawn with `nightTintPaint`, using part 1's `SpriteLoader`. `FireStationBackdrop` and a rewritten `DigSiteBackdrop` extend it, so the tests that name them keep passing. Keep `fireStationBackdropPaint`, which a test calls directly. 04c will be the third user.
- [ ] `ConstructionGame.preloadSprites()` also awaits the backdrop and sway layers, as `FireStationGame`'s does.
- [ ] Add the backdrop, tree and cloud to `WorldAssets` and `digSiteImageAssetPaths`, and to `sprite_assets_test.dart`: the expected list, the loaded set, and the 1366×1024 backdrop check.
- [ ] Remove `_ground`, `groundColor`, `_currentGroundColor` and `_syncVisualState` from `ConstructionGame`, and the pass-through in `dig_site_stage.dart`.
- [ ] Layer order: backdrop, clouds, tree, dust, night sky, sleep atmosphere, mounds, vehicle, block stack.

### 2c. Wind-Down fade

- [ ] `ConstructionGame` owns a `WindDownFade`, advanced first in `update`, as at `fire_station_game.dart:310`. Expose `fade` with `@visibleForTesting`.
- [ ] Every visual reads `_fade.nightness`: sprites through their `nightness` argument, and the code-drawn colours through a new `nightTintColor(day, nightness)` in `lib/flame/night_tint.dart`, which dims a colour just as `nightTintPaint` dims a sprite. That replaces every day/night colour pair.

### 2d. Night sky

- [ ] Add `digSiteOpenSky` in `dig_site_backdrop.dart`. Start from `Rect.fromLTRB(150, 20, 1216, 230)`: above the clouds, and clear of the Home button and Parent Gate.
- [ ] Replace `NightSkyComponent`'s `isVisible: () => controller.isSleeping` (`construction_game.dart:88`) with `opacity: () => _fade.nightness`. Otherwise the stars pop in and out. Give it ten stars and a moon inside `digSiteOpenSky`. `SleepAtmosphereComponent` takes it as `starlightRegion`.

### 2e. Sway

- [ ] Add an optional `drawWidth` to `AmbientSwayComponent`, which keeps the image's proportions; `pivot` stays in stage pixels. It draws at the image's own size today, and the new art is processed at twice its stage size.
- [ ] Three clouds from the one image, at 260, 200 and 150 px wide, between y 240 and 420, drifting ±12 px over 10-14 s.
- [ ] One tree, about 300 wide, with its base on the ground line, rocking ±0.6° about the trunk base over 7 s. Place it clear of the fence and the sign.

### 2f. Dust and sparkle

- [ ] Move the drift-and-twinkle code in `SleepAtmosphereComponent` into a base class that takes its level, regions, colours and counts. `SleepAtmosphereComponent` keeps its constructor and tests.
- [ ] Add `AmbientDustComponent` on that base: 10 warm cream motes at up to 35% alpha and 4 small glints at up to 60%, inside `Rect.fromLTRB(0, 600, 1366, 900)`, at level `1 − nightness`. It sits behind the mounds and vehicles.

### 2g. Match the code-drawn pieces to the art

- [ ] Recolour them. Shapes and sizes don't change.

  | Piece | Day colour |
  |---|---|
  | Crane blocks, hook block and smash burst | `#D9533F`, `#9BC8DE`, `#7BA674`, `#E9B44C` |
  | Truck rocks | `#A89A8C`, `#C2B5A3`, `#8F6F55` |
  | Mound pit | `#9C7656` |
  | Pebbles | `#8F6F55` |
  | Block and rock outlines | `#5A4032`, replacing `#263238` |

- [ ] Raise the truck's rocks by 9% of the box height. The new bed shows its back rim, which hides them at today's height; the review mock used this offset.
- [ ] Place the block pad so its top meets the lowest block's underside (y 143 in the component).

### 2h. Tests and documents

- [ ] `dig_site_flow_test.dart`, following the Fire Station's tests:
  - `'Dig Site layers stack backdrop, sway, dust, night sky, atmosphere, then Toys'`;
  - `'Dig Site eases into Wind-Down and back out'`, checking that the night sky's `opacity()`, the backdrop and each Toy all read the fade;
  - `'a Dig Site opened during Wind-Down is fully night'`;
  - `'Dig Site stars and moon sit inside the open sky'`.
- [ ] `world_stage_primitives_test.dart`:
  - `'AmbientSwayComponent draws at drawWidth'`;
  - `'ambient dust draws by day and not at night'`.
- [ ] `sprite_assets_test.dart`: `'Dig Site vehicle art matches its box proportions'`, for the dump truck and crane: image width ÷ height within 3% of the box's. Today's two images are 0.2% and 2.5% off, so a kept image passes.
- [ ] Ticket 04: mark 04b done, with its plans and checks.

### Conventions

As in part 1.

## Technical Considerations

- **Memory.** One more 1366×1024 image, about 5.6 MB decoded. It stays in Flame's global image cache after the World closes, as the Fire Station's does, because nothing clears that cache.
- **First frame.** Until the backdrop decodes, the sky colour shows, as in the Fire Station. The cream entry fade covers it.
- **Switcher buttons.** They show the same PNGs as the World, so the new dump truck and crane appear there too.

## Success Criteria

```success-criteria
GOAL: The Dig Site is a painted gouache scene with gentle sway and dust that fades into and out of Wind-Down over about 2.5 s, with every playtested interaction unchanged.

SUCCESS CRITERIA:
- SC1 Analyzer and the full test suite pass | verify: bash tool/verify.sh
- SC2 The named new tests exist | verify: bash .scratch/playbox-phase-3-polish/verify_04b_part2.sh
- SC3 No controller changed or added since main | verify: git diff --quiet "$(git merge-base main HEAD)" -- lib/controllers/ && test -z "$(git ls-files --others --exclude-standard lib/controllers)"
- SC4 The backdrop is bundled and no Dig Site .riv is | verify: test -f assets/images/dig_site_backdrop.png && test "$(ls assets/rive)" = "fire_truck.riv"
- SC5 No colour, tint or night sky in the Dig Site switches on sleep, except the letterbox | verify: bash .scratch/playbox-phase-3-polish/verify_04b_part2.sh
- SC6 The excavator still matches the Home Hub toy | verify: cmp -s assets/images/excavator.png assets/images/home_dig_site.png
- SC7 New Dart files are formatted | verify: bash .scratch/playbox-phase-3-polish/verify_04b_part2.sh
- M3 Art approval | verify: manual 1. You approved every new image on the review sheet before it was copied into assets/images/.
- M4 The painted scene | verify: manual 1. Dig Site on the iPad, by day. 2. Vehicles and mounds stand on the ground; nothing looks stretched; rocks sit in the bed; crane blocks hang from the hook and land on the pad. 3. The tree and clouds move gently with no rim or seam, and the dust is faint.
- M5 Wind-Down | verify: manual 1. Sleep Now, then close the Parent Corner at once. 2. The scene dims smoothly over about 2.5 s, fireflies and stars fade in, the sway settles, and the stars are only in open sky. 3. Wake Up fades it back. 4. Start Wind-Down on the Home Hub, then open the Dig Site: it is already night.
- M6 Carried checks | verify: manual 1. Part 1's M1 and M2. 2. The Fire Station's tree and clouds sway with no seams (04a part 3's M9, never reported). Better done now: it takes two minutes, and it shows whether you like the sway before it is built again here.

NON-GOALS:
- New vehicle actions, Rive files, or a bigger site (Dig Site redesign).
- Softening the tap bursts, or dust behind moving wheels.
- Sound; Reduce Motion; Airplane Sky (04c).

VERIFICATION COMMAND: bash .scratch/playbox-phase-3-polish/verify_04b_part2.sh
```

```bash
#!/usr/bin/env bash
# 04b part 2 success criteria SC1-SC7. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }
base=$(git merge-base main HEAD) || fail "no local main branch (see part 1's Orca worktree risk)"

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC2 named tests exist"
while IFS= read -r name; do
  grep -rqF "'$name'" test || fail "missing test: $name"
done <<'NAMES'
Dig Site layers stack backdrop, sway, dust, night sky, atmosphere, then Toys
Dig Site eases into Wind-Down and back out
a Dig Site opened during Wind-Down is fully night
Dig Site stars and moon sit inside the open sky
AmbientSwayComponent draws at drawWidth
ambient dust draws by day and not at night
Dig Site vehicle art matches its box proportions
NAMES

echo "SC3 controllers untouched"
git diff --quiet "$base" -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC4 backdrop bundled, no new .riv"
[[ -f assets/images/dig_site_backdrop.png ]] || fail "missing dig_site_backdrop.png"
[[ "$(ls assets/rive)" == fire_truck.riv ]] || fail "unexpected file in assets/rive"

echo "SC5 nothing snaps on sleep"
for f in lib/flame/construction_game.dart lib/flame/construction_vehicles.dart lib/flame/dig_site_backdrop.dart; do
  # whole-file match, so a line break inside the expression can't hide one; backgroundColor() is the one allowed switch
  snap=$(perl -0777 -ne 's/isSleeping\s*\?\s*nightSkyColor//g; print $& if /[sS]leeping\s*\?|isVisible:\s*\(\)\s*=>\s*controller\.isSleeping/' "$f")
  [[ -z "$snap" ]] || fail "$f still switches on sleep: $snap"
done

echo "SC6 excavator matches the Home Hub toy"
cmp -s assets/images/excavator.png assets/images/home_dig_site.png || fail "excavator differs from home_dig_site"

echo "SC7 new Dart files formatted"
files=()
while IFS= read -r line; do files+=("$line"); done < <({ git diff --name-only --diff-filter=A "$base" -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u)
(( ${#files[@]} > 0 )) || fail "no new Dart files found"
fvm dart format --output=none --set-exit-if-changed "${files[@]}"

echo "04b part 2: all green"
```

## Success Metrics

- One art-review sitting and one iPad session cover all of 04b.

## Dependencies & Risks

| Risk | Mitigation |
|---|---|
| An image needs many retries. | The cap of two, and a fallback for each image, in 2a. |
| The crane's hook or truck's bed doesn't line up with what the game draws. | Checked on the art before approval, and fixed by shifting the image on its canvas, not by changing the controller. |
| The four new images don't match the kept excavator. | The review sheet shows them side by side. |
| The Dig Site redesign rebuilds this scene. | Accepted: Phase 3 comes first, and the sprites and shared pieces carry over. |

**Depends on:** part 1, merged. The art is approved.

## References & Research

- Fire Station pattern: `lib/flame/fire_station_game.dart:53-185` and `lib/flame/fire_station_backdrop.dart`.
- 04a part 2 plan: `docs/plan/2026-12-09-feat-worlds-rollout-foundation-part-2-plan.md`.
- Placement: vehicle centres `_centerYFor` in `construction_vehicles.dart`; mounds and crane hook `lib/controllers/construction_controller.dart`.

## What the reviews changed (2026-12-10)

- The art gets an exact-canvas step. The processing tool alone would have left sprites floating and the crane's blocks off its hook.
- The stars and moon now fade; the draft left them popping in.
- The day colours are listed, with one rule for night in place of hand-picked pairs.
- The snap check reads whole files, because some of the code it looks for is split across lines.
- The Fire Station's tint keeps its name, so its test doesn't break.

**Kept against advice:** *drop the tree and cloud sway.* The ticket doesn't list it for the Dig Site, and dropping it saves two images. It stays because the painted sky would be bare without clouds, the code already exists, and a rejected image drops its layer anyway.
