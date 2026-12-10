---
title: "feat: Fire Station cloud and tree sway (ticket 04a, part 3)"
type: feat
date: 2026-12-09
---

## feat: Fire Station cloud and tree sway (ticket 04a, part 3) - Standard

> Part 3 of 3. It was split from `docs/plan/2026-12-09-feat-worlds-rollout-foundation-plan.md` by the technical review on 2026-12-09. The master plan holds the full decisions and evidence.

## Overview

This part makes the Fire Station's painted tree rock gently and its four clouds drift. Both settle still as Wind-Down deepens. The user chose this on 2026-12-09, over leaving the backdrop still.

The approved backdrop is one opaque painting (`assets/images/fire_station_backdrop.png`, 1366×1024), so the tree and clouds can't move on their own. This part builds separate layers from:
- one user-generated **clean plate**, which is the same picture with the tree and clouds removed;
- the **original** painting, from which the tree and clouds are cut.

**This part is gated.** If the plate fails the registration check in 3b, or the user decides not to spend more Gemini retries, sway moves to 04b. 04a is complete without it.

- **Branch:** `feat/fire-station-sway`, cut from `main` after part 2 is merged.

## Problem Statement / Motivation

The ticket's Fire Station scope asks for "gentle cloud/tree sway" (`.scratch/playbox-phase-3-polish/issues/04-worlds-visual-and-animation-rollout.md:10`). Nothing in the opaque backdrop can move today.

## Proposed Solution

### 3-0. Verify script

- [ ] Create `.scratch/playbox-phase-3-polish/verify_04a_part3.sh` with the content under Success Criteria.

### 3a. User step: the clean plate

- [ ] Generate the plate with the "Clean plate" prompt in `.scratch/playbox-phase-3-polish/art-prompts.md` (written in part 1). Save it as `.scratch/playbox-phase-3-polish/pilot/fire_station_backdrop_plate.png`.

### 3b. Registration check

Use ImageMagick 7 at `/opt/homebrew/bin/magick` (confirmed 2026-12-09). Work in the scratchpad.

- [ ] If the plate is not 1366×1024, resize it to that size only if its aspect ratio is within 1% of 4:3. Otherwise the plate fails.
- [ ] Build the difference mask:

  ```bash
  magick original.png plate.png -compose difference -composite -colorspace gray -threshold 12% -morphology Close Disk:6 mask.png
  ```

- [ ] **Components.** List the mask's large connected components:

  ```bash
  magick mask.png -define connected-components:verbose=true -define connected-components:area-threshold=400 -connected-components 8 null:
  ```

  Every component must fall inside a hand-checked box around the tree or one of the four clouds.
- [ ] **Mean difference.** Draw those boxes, each grown by 24 px, in black on a white `keep.png`. Then run:

  ```bash
  magick original.png plate.png -compose difference -composite -colorspace gray keep.png -compose multiply -composite -format "%[fx:mean]" info:
  ```

  Divide the result by the white fraction of `keep.png`. It must be under 0.03.
- [ ] Record both results in `art-prompts.md` on a line starting `Registration result: PASS` or `Registration result: FAIL`, with the component list and the mean. If either check fails, stop and move sway to 04b.

> **Amended 2026-12-09 (user decision).** The components check failed as written: one component, `100x76+375+405`, is a 1px outline difference along the firehouse roof from `agy`'s upscaled JPEG, and the clouds don't register at 12% gray. The user accepted the plate anyway, because the base keeps the original outside the holes, the mean was 0.00945, and the hole edges showed no step. The cloud boxes came from a 6% max-channel mask. SC11's `PASS` line records this as a user-accepted deviation; the details are in `art-prompts.md`.

### 3c. Layers (only the holes come from Gemini)

- [ ] **Base.** Use the original painting everywhere except inside the dilated tree and cloud masks, where the plate is used. Every pixel outside the holes stays the approved art.
- [ ] **Layers.** Cut the tree and each cloud from the **original**, through the mask, each cropped to its box and saved with alpha:
  - `fire_station_tree.png`;
  - `fire_station_cloud_1.png` to `fire_station_cloud_4.png`.

  Record each crop offset as a constant in `lib/flame/fire_station_backdrop.dart`, with a doc comment.
- [ ] **User approval before bundling.** Show the user the base beside the original, plus the layers. Only after they approve:
  - copy the base over `assets/images/fire_station_backdrop.png`, keeping the same name;
  - copy the layers into `assets/images/`.

  This follows the brainstorm rule that every image is approved before it is bundled.
- [ ] Add the five layer files to `WorldAssets` (`fireStationImageAssetPaths`) and to both assertions in `test/ui/sprite_assets_test.dart` (`:27-43` and `:228-242`).
- [ ] Record every `magick` command used in `art-prompts.md`, under the clean-plate entry.

### 3d. `AmbientSwayComponent`

- [ ] Add `AmbientSwayComponent` in `lib/flame/world_stage_primitives.dart`, with doc comments. 04b reuses it.
  - It draws one image at a fixed offset, with:
    - an optional rotation about an anchor, `swayRadians × sin(2πt/period + phase)`;
    - an optional horizontal drift, `driftPixels × sin(2πt/period + phase)`.
  - The amplitude is multiplied by `(1 − nightness())`. The scene settles still as Wind-Down deepens, as the Home Hub's sway stops in Wind-Down (`lib/ui/home_hub_view.dart:42`).
  - It draws with `nightTintPaint(nightness(), tint)` from `lib/worlds/world_assets.dart` (part 2). The `tint` is a constructor parameter, so the component knows nothing about the Fire Station; the Fire Station passes `fireStationNightTint`.
  - It loads its image with the `ensureSpriteLoaded()` name and pattern used by `FireStationBackdrop`.
- [ ] Settings:
  - tree: rotation of ±0.6° about the trunk base, period 7 s;
  - clouds: drift of ±12 px, periods 10-14 s, phases staggered.
- [ ] Tests, in `test/flame/world_stage_primitives_test.dart`:
  - offset and rotation are 0 at nightness 1;
  - they are not 0 at nightness 0 a quarter period in;
  - the paint at nightness 1 carries the given tint.

### 3e. Wiring

- [ ] In `FireStationGame.onLoad`, add the tree and cloud layers between `FireStationBackdrop` and `NightSkyComponent`, reading `_fade.nightness`.
- [ ] `preloadSprites()` awaits their `ensureSpriteLoaded()`.
- [ ] Test, in `fire_station_flow_test.dart`: the world's children run backdrop, then the five sway layers, then the night sky.

### Conventions

- Add doc comments on new public APIs.
- Format only new files. The format baseline is dirty.
- The main session commits, and only when the user asks.

## Technical Considerations

- **Fringe pixels.** Cutting the tree through a difference mask leaves fringe pixels, but they sit over the plate's similar fill. M9 checks for seams.
- **Fire spot in the tree.** The fire slot at (1110, 370) is inside the canopy. It does not follow the ±0.6° sway. At the canopy that is about ±4 px, which is accepted.
- **Draw cost.** Five extra image draws. They are small, so the cost is low.

## Success Criteria

```success-criteria
GOAL: The Fire Station's painted tree rocks gently and its clouds drift by day, settling still during Wind-Down, built from the approved art plus a registered Gemini clean plate, with every playtested interaction unchanged.

SUCCESS CRITERIA:
- SC1 Analyzer and the full test suite pass, including the sway and layer-order tests | verify: bash tool/verify.sh
- SC4 No controller changed or added | verify: git diff --quiet main -- lib/controllers/ && test -z "$(git ls-files --others --exclude-standard lib/controllers)"
- SC10 Layer assets bundled | verify: (for n in tree cloud_1 cloud_2 cloud_3 cloud_4; do test -f "assets/images/fire_station_$n.png" || exit 1; done)
- SC11 Registration passed and recorded | verify: grep -q "^Registration result: PASS" .scratch/playbox-phase-3-polish/art-prompts.md
- M9 Sway | verify: manual 1. Fire Station by day on the iPad. 2. The tree rocks gently about its trunk and the clouds drift; there are no seams, holes or doubled edges at the tree or clouds. 3. During Wind-Down they settle still. 4. The fire in the tree still looks placed.
- M11 Approval | verify: manual 1. The user approved the composited base and the layers before they were copied into assets/images/.

NON-GOALS:
- Sway in Dig Site or Airplane Sky (04b, 04c).
- Changing any approved pixel outside the tree and cloud holes.

VERIFICATION COMMAND: bash .scratch/playbox-phase-3-polish/verify_04a_part3.sh
```

```bash
#!/usr/bin/env bash
# 04a part 3 success criteria SC1, SC4, SC10, SC11. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC4 controllers untouched"
git diff --quiet main -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC10 layer assets"
for n in tree cloud_1 cloud_2 cloud_3 cloud_4; do
  [[ -f "assets/images/fire_station_$n.png" ]] || fail "missing assets/images/fire_station_$n.png"
done

echo "SC11 registration numbers recorded"
grep -q "^Registration result: PASS" .scratch/playbox-phase-3-polish/art-prompts.md || fail "no passing registration result recorded"

echo "04a part 3: all green"
```

## Success Metrics

- The Fire Station feels alive by day and still at night, with no visible seams.

## Dependencies & Risks

| Risk | Mitigation |
|---|---|
| Gemini shifts the composition. | The 3b numeric check, and only the holes come from the plate. If the check fails, sway moves to 04b. |
| Fringe or seams show around the tree. | Tune the mask threshold and dilation, then check M9. |
| The user tires of retrying. | The user can stop at any point. 04a is complete without this part. |

**Depends on:** part 2 merged into `main` (for `nightTintPaint`, `WindDownFade` and the layer order), and the user's clean plate.

## References & Research

- Master plan: `docs/plan/2026-12-09-feat-worlds-rollout-foundation-plan.md`.
- Home Hub sway rule: `lib/ui/home_hub_view.dart:42`.
