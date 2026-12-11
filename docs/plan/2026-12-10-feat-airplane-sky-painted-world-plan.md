---
title: "feat: Airplane Sky painted world and gradual Wind-Down (ticket 04c, part 2)"
type: feat
date: 2026-12-10
---

## feat: Airplane Sky painted world and gradual Wind-Down (ticket 04c, part 2) - Standard

> Part 2 of 2. Part 1 is `docs/plan/2026-12-10-feat-airplane-sky-slot-and-propeller-plan.md`.

## Overview

Airplane Sky gets a painted sky, two layers of rolling hills that scroll at different speeds, and painted clouds, stars and ribbons to fly through. It fades into Wind-Down with fireflies and starlight, as the other two Worlds do. This finishes ticket 04.

- **Branch:** `feat/airplane-sky-painted-world`, cut from `main` after part 1 is merged.
- **Inputs:** the brainstorm and ticket listed in part 1, and `.scratch/playbox-phase-3-polish/art-prompts.md` ("04c: Airplane Sky").

## Problem Statement / Motivation

- **The scene is drawn from flat shapes.** `AirplaneSkyBackdrop` paints a gradient, a sun and circle clouds in code, and `SkyTargetsLayer` draws every cloud, star and rainbow ring in code.
- **Wind-Down switches instantly.** The sky, stars, plane and contrail all switch on `controller.isSleeping`, and every cloud, star and ring vanishes at once.

## Proposed Solution

### Decisions

| Question | Decision |
|---|---|
| Images | Eight: the sky, sun, far hills, near hills, two clouds, star and ribbon. The plane was settled in part 1. |
| The sun | Its own image, which fades out with Wind-Down. `art-prompts.md` paints it into the sky, where the night tint would leave a grey disc beside the moon. |
| Hills that tile | Mirror each strip (`image + flipped image`), so its edges always match. Asking the image tool for a seamless strip is unreliable, and each retry costs an approval. |
| Background clouds | None. Today's faint clouds and cloud bank are replaced by the hills. A painted cloud that does nothing would look just like the ones that puff when flown through. |
| What fades | The sky, hills, sun, plane, propeller, contrail, night sky and sleep atmosphere. The clouds, stars and ribbons fade out, but not in. |
| Clouds, stars and ribbons at sleep | They stop and fade out where they are. The controller removes them at once, so the layer keeps drawing the last ones it saw. They can't be flown into. |
| Clouds, stars and ribbons on Wake Up | The new ones appear at full strength at once, as today, dimmed only by the night tint. The plane can hit them straight away, so a slow fade-in would ring chimes from empty sky. |
| What still snaps | The Zzz cue and closed eyes, the slower scroll, and `backgroundColor()`, which only fills the letterbox. |
| Bursts | Same motion, recoloured to match the art, as 04b did for the crane blocks. |
| Placement numbers | Starting values below. Measure the final ones from the approved art, in one look. |

### 2-0. Set up

- [ ] Create `.scratch/playbox-phase-3-polish/verify_04c_part2.sh` with the content under Success Criteria.

### 2a. Generate the art (start during part 1)

During part 1, only generate and review, inside `.scratch/playbox-phase-3-polish/pilot/`. `/build` on part 1 doesn't run this step, so start it separately.

- [ ] Edit `art-prompts.md` first (the one tracked file this step changes; commit it with part 1), so that it stays the one place to run prompts from:
  - **`airplane_sky_backdrop`**: replace ", with a soft, round, warm-yellow sun in the upper left, about one sixth of the way down and one quarter of the way across, with a faint glow. No clouds, no hills" with ". No sun, no clouds, no hills".
  - **`sky_sun`** (new, 1:1), followed by the shared style paragraph:

    ```text
    A single soft, round sun for a children's picture book: a plain, chunky warm-yellow circle with a lighter cream highlight on its upper left and a soft warm-brown outline all the way round. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No rays, no glow, no shadow, no other objects, no face.
    ```

    Processing: `sprite` mode, `--width 360 --height 360`.
  - **Both hill strips**: ask for 16:9, because `agy` has no 21:9. Replace the processing command and seam check with:

    ```bash
    # from .scratch/playbox-phase-3-polish/pilot; N is airplane_sky_hills_far or airplane_sky_hills_near
    magick ${N}_raw.jpg -alpha set -bordercolor white -border 2x2 -fuzz 10% -fill none -draw "color 0,0 floodfill" -shave 2x2 \
      -channel A -morphology Erode Disk:0.7 -blur 0x0.6 -level 15%,95% +channel +fuzz \
      -define trim:edges=north -trim +repage -resize 1366x -strip PNG32:/tmp/$N.png
    magick /tmp/$N.png \( +clone -flop \) +append -strip PNG32:processed/$N.png
    ```

    It was tried on a synthetic hill on 2026-12-10: the result was 2732 px wide and its edges matched exactly. A plain `-trim` would also remove the solid hill at the bottom, which is why it trims the top edge only. Where the mirror joins, two slopes can meet in a V, which reads as one hill in front of another.
- [ ] Run each prompt with `agy -p`, in an isolated scratch folder, without `--dangerously-skip-permissions`. Process each with its command.
- [ ] Check each result before showing it:

  | Image | Must be true | Why |
  |---|---|---|
  | Sky | 4:3, no sun, no clouds, no white paper corners | 04b's backdrop came with white corners, which had to be cropped. |
  | Hills | No white patches inside; the mirrored join isn't an obvious spike; far is at least 304 px tall and near at least 174 px (`magick identify`) | Each strip must reach the bottom of the stage from its top edge (2b). |
  | Clouds | No green rim | Their command skips the edge softening. |
  | Ribbon | The centre is transparent | The flood-fill doesn't reach the enclosed hole. |

- [ ] Build **one review sheet**: the assembled scene by day and dimmed, beside the individual images. You approve or reject from that sheet, in one sitting.
- [ ] **Cap: two regenerations per image.** Then:
  - a rejected cloud uses the other cloud; if both are rejected, the clouds keep today's drawing;
  - a rejected star or ribbon keeps today's drawing;
  - to fade anything still drawn in code, wrap it in `canvas.saveLayer` with the fade's alpha, because its overlapping colours can't fade one by one;
  - a rejected sun or hill layer is left out, with its `WorldAssets` entry, its tests, and their names in the verify script;
  - a rejected sky gets one try by hand in Gemini. If that fails, this part stops until you decide.
- [ ] Only approved images are copied into `assets/images/`. Record the result and the commands used in `art-prompts.md`.

### 2b. Sky and hills

- [ ] Create `lib/flame/airplane_sky_backdrop.dart` with:
  - `AirplaneSkyBackdrop`, rewritten to extend `PaintedBackdrop`. Keep the name; the tests that use it change their import.
  - `ScrollingHillsComponent` (`SpriteLoader`): draws its strip as an `ImageShader` across the stage, repeating sideways (`TileMode.repeated`) and not up or down (`TileMode.clamp`), shifted by `skyScrollOffset × factor`. Two images side by side would show a hairline at fractional offsets; one repeating shader can't. Build the shader once, move the canvas, and dispose of both shaders from `AirplaneSkyGame.onRemove`, because Flame doesn't call a component's own `onRemove` when the World closes. Start its paint from `nightTintPaint`, which also smooths it; a bare `Paint` would leave jagged edges.
  - `SkySunComponent` (`SpriteLoader`).
  - `airplaneSkyNightTint`, starting at the other Worlds' `#4A5A7A`.
  - `airplaneSkyOpenSky`, starting at `Rect.fromLTRB(150, 20, 1216, 520)`: above the hills, and clear of the Home button and Parent Gate.
- [ ] Starting placement, in stage pixels:

  | Layer | Placement | Scroll factor |
  |---|---|---|
  | Sun | 150 px wide, centred on (330, 170) | – |
  | Far hills | top edge at y 720 | 0.25 |
  | Near hills | top edge at y 850 | 0.55 |

  The factors are today's daytime ones, and are the same at night, so the hills never jump.
- [ ] Remove the old backdrop drawing, and `horizonColor` from `AirplaneSkyGame` and `airplane_sky_stage.dart`. Keep `skyColor`: it fills the letterbox, and the stage until the sky decodes.
- [ ] Layer order: sky, sun, far hills, near hills, night sky, sleep atmosphere, Hotspots, plane.
- [ ] `WorldAssets`, `preloadSprites()`, `hasAllSpritesLoaded` and `sprite_assets_test.dart` cover all eight images, including the 1366×1024 backdrop check.

### 2c. Clouds, stars and ribbons

- [ ] `SkyTargetsLayer` draws images in place of its three `_render` methods, each contained in a box around the Hotspot's centre, at today's sizes:

  | Kind | Box, as a multiple of `radius` | Motion |
  |---|---|---|
  | Cloud | 2.32 × 1.56 (167×112) | none; image 1 or 2 by `id` |
  | Star | 2 × 2 (96×96) | today's pulse |
  | Ribbon | 1.62 × 2.51 (120×186) | today's pulse |

- [ ] Each image is loaded by a small `SpriteLoader` child, built in the layer's constructor and held in a `final` field, so that `preloadSprites()` can't reach it too early. This way `sprite_loader.dart` stays the only loader. Until an image decodes, its Hotspots aren't drawn; the entry fade covers it.
- [ ] Recolour the bursts. Motion and the count per colour don't change, so the ribbon's five colours give 30 sparkles where six gave 36.

  | Burst | Day colours |
  |---|---|
  | Cloud puff | `#FFF8EA`, `#DCE9F0` |
  | Star | `#E9B44C`, `#FFF3C4` |
  | Ribbon | `#F4B6C2`, `#F7C6A3`, `#F6E3A1`, `#B9DFC0`, `#B5D3EA` |
  | Barrel roll | unchanged |

### 2d. Wind-Down fade

- [ ] `AirplaneSkyGame` owns a `WindDownFade`, advanced first in `update`, and exposes `fade` with `@visibleForTesting`. Every layer and the Toy read `_fade.nightness`.
- [ ] Replace `NightSkyComponent`'s `isVisible: () => controller.isSleeping` with `opacity: () => _fade.nightness`. Its default stars and moon already sit inside `airplaneSkyOpenSky`, so it needs no custom positions.
- [ ] Add `SleepAtmosphereComponent` with `starlightRegion: airplaneSkyOpenSky`.
- [ ] Add `double opacity = 1` to `nightTintPaint` (`lib/flame/night_tint.dart`), which scales the paint's alpha. The sun passes `1 − nightness`. The contrail scales its own alpha the same way.
- [ ] `SkyTargetsLayer` remembers the last awake targets in `syncTargets()`, and draws them with `nightTintPaint` and `spriteNightTint`, as the plane is:

  ```dart
  // lib/flame/airplane_sky_game.dart (sketch)
  void syncTargets() {
    if (!controller.isSleeping) _shownTargets = controller.targets;
  }

  // in render
  final opacity = controller.isSleeping ? 1 - nightness() : 1.0;
  ```

  `_shownTargets` starts empty, so a World opened at night draws none. `AirplaneSkyGame.update` calls `syncTargets()` after `controller.update`. Doing this in the layer's own `update` would keep a star that was collected on the last frame, and it would come back as a ghost.
- [ ] Put the Toy's closed eyes and Zzz cue in one method, called by `if (controller.isSleeping) _renderSleepFace(canvas);`.

### 2e. Tests and documents

- [ ] `airplane_sky_flow_test.dart`, following the Dig Site's tests (`dig_site_flow_test.dart:978-1197`):
  - `'Airplane Sky layers stack sky, sun, hills, night sky, atmosphere, Hotspots, then the Airplane'`;
  - `'Airplane Sky eases into Wind-Down and back out'`, checking that every layer and the Toy read the fade;
  - `'an Airplane Sky opened during Wind-Down is fully night'`, with no Hotspots drawn;
  - `'Airplane Sky stars and moon sit inside the open sky'`;
  - `'sky Hotspots fade out where they are when Wind-Down starts'`: drawn halfway, gone at full night, and `controller.targets` empty throughout;
  - `'waking mid-fade shows the new Hotspots at full strength'`.
- [ ] `test/flame/airplane_sky_backdrop_test.dart` (new):
  - `'scrolling hills repeat without a gap'`, rasterised at a fractional offset that puts the wrap mid-stage;
  - `'near hills scroll faster than far hills'`.
- [ ] `test/flame/night_tint_test.dart`: `'nightTintPaint scales its alpha by opacity'`.
- [ ] Ticket 04: mark 04c done, with its plans and checks, and tick "Moved to 04c". With 04a and 04b done, this finishes the ticket, so ask the user whether to close it.

### Conventions

As in part 1.

## Technical Considerations

- **Memory.** About 14 MB decoded: the sky is 5.6 MB and each mirrored strip about 4 MB. They stay in Flame's global image cache after the World closes, as the other Worlds' do.
- **Speed.** This is the first World whose painted layers move every frame. 04b recorded that its image smoothing has not been measured on a physical iPad, so M5 checks for stutter here.
- **`ImageShader` on Impeller.** It is a standard Flutter shader, but this repo hasn't used it, so M4 looks for a seam on the iPad.

## Success Criteria

```success-criteria
GOAL: Airplane Sky is a painted gouache scene with scrolling hills that fades into and out of Wind-Down over about 2.5 s, with every playtested interaction unchanged.

SUCCESS CRITERIA:
- SC1 Analyzer and the full test suite pass | verify: bash tool/verify.sh
- SC2 The named new tests exist | verify: bash .scratch/playbox-phase-3-polish/verify_04c_part2.sh
- SC3 No controller changed or added since main | verify: git diff --quiet "$(git merge-base main HEAD)" -- lib/controllers/ && test -z "$(git ls-files --others --exclude-standard lib/controllers)"
- SC4 The sky is bundled and this branch adds no .riv | verify: test -f assets/images/airplane_sky_backdrop.png && test -z "$(git diff --name-only --diff-filter=A "$(git merge-base main HEAD)" -- 'assets/rive/*.riv')"
- SC5 Airplane Sky reads isSleeping only where this plan allows | verify: bash .scratch/playbox-phase-3-polish/verify_04c_part2.sh
- SC6 New Dart files are formatted | verify: bash .scratch/playbox-phase-3-polish/verify_04c_part2.sh
- M3 Art approval | verify: manual 1. You approved every new image on the review sheet before it was copied into assets/images/.
- M4 The painted scene | verify: manual 1. Airplane Sky on the iPad, by day, for a full minute. 2. The hills scroll at two speeds with no seam, jump or hairline. 3. Clouds, stars and ribbons have clean edges and stand out against the sky and the hills. 4. Flying through each one works as before.
- M5 Wind-Down | verify: manual 1. Sleep Now, then close the Parent Corner at once. 2. The scene dims smoothly over about 2.5 s without stutter; the sun, clouds, stars and ribbons fade out; stars, moon and fireflies fade in; the propeller slows to rest. 3. Wake Up fades it back. 4. Start Wind-Down on the Home Hub, then open Airplane Sky: it is already night.

NON-GOALS:
- Any Rive file, or any change to how the plane flies or what it collects.
- Changing the bursts' motion; sound; Reduce Motion.

VERIFICATION COMMAND: bash .scratch/playbox-phase-3-polish/verify_04c_part2.sh
```

```bash
#!/usr/bin/env bash
# 04c part 2 success criteria SC1-SC6. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }
base=$(git merge-base main HEAD) || fail "no local main branch (see part 1's Orca worktree risk)"

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC2 named tests exist"
while IFS= read -r name; do
  grep -rqF "'$name'" test || fail "missing test: $name"
done <<'NAMES'
Airplane Sky layers stack sky, sun, hills, night sky, atmosphere, Hotspots, then the Airplane
Airplane Sky eases into Wind-Down and back out
an Airplane Sky opened during Wind-Down is fully night
Airplane Sky stars and moon sit inside the open sky
sky Hotspots fade out where they are when Wind-Down starts
waking mid-fade shows the new Hotspots at full strength
scrolling hills repeat without a gap
near hills scroll faster than far hills
nightTintPaint scales its alpha by opacity
NAMES

echo "SC3 controllers untouched"
git diff --quiet "$base" -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC4 sky bundled, no new .riv"
[[ -f assets/images/airplane_sky_backdrop.png ]] || fail "missing airplane_sky_backdrop.png"
[[ -z "$(git diff --name-only --diff-filter=A "$base" -- 'assets/rive/*.riv')" ]] || fail "new .riv file added by this branch"

echo "SC5 nothing else switches on sleep"
# every code line that mentions sleeping must be one of these six. A threshold
# on nightness would slip past, so look for one in review.
while IFS= read -r line; do
  code=${line#*:*:}
  case "$code" in
    *'=> controller.isSleeping ? nightSkyColor : skyColor;'*) ;;
    *'WindDownFade(isSleeping: () => controller.isSleeping)'*) ;;
    *"RiveBoolSync('isSleeping', () => controller.isSleeping)"*) ;;
    *'if (!controller.isSleeping) _shownTargets = controller.targets;'*) ;;
    *'final opacity = controller.isSleeping ? 1 - nightness() : 1.0;'*) ;;
    *'if (controller.isSleeping) _renderSleepFace(canvas);'*) ;;
    *) fail "still switches on sleep: $line" ;;
  esac
done < <(grep -HnE '[sS]leeping' lib/flame/airplane_*.dart | grep -vE ':[[:space:]]*///' || true)

echo "SC6 new Dart files formatted"
files=()
while IFS= read -r line; do files+=("$line"); done < <({ git diff --name-only --diff-filter=A "$base" -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u)
(( ${#files[@]} > 0 )) || fail "no new Dart files found"
fvm dart format --output=none --set-exit-if-changed "${files[@]}"

echo "04c part 2: all green"
```

## Success Metrics

- One art-review sitting and one iPad session cover this part.

## Dependencies & Risks

| Risk | Mitigation |
|---|---|
| An image needs many retries. | The cap of two, and a fallback for each image, in 2a. |
| Cream clouds are hard to see against the cream horizon or the hills. | The review sheet shows them in the assembled scene; M4 checks again. |
| A 2.5 s fade plus two scrolling layers stutters on the iPad. | M5. If it does, draw the hills with `FilterQuality.low` first. |

**Depends on:** part 1, merged, and the art, approved.

## What the reviews changed (2026-12-10)

The same three reviews as part 1. They changed this part as follows:

- On Wake Up, the new clouds, stars and ribbons appear at once. The draft faded them in while the plane could already hit them.
- The last-seen Hotspots are recorded after the controller updates, so a collected star can't come back.
- A rejected image now has a fallback that still fades, and still passes the verify script.
- The hill shader is smoothed and disposed of.

**Kept against advice:** *skip the sun and the painted clouds, stars and ribbons, and do only the sky and hills.* The ticket asks for all of them except the sun, and code-drawn circles would look out of place on a painted sky. The sun is one image, and dropping it is already its fallback.

## References & Research

- Painted World pattern: `lib/flame/construction_game.dart`, `lib/flame/dig_site_backdrop.dart` and `docs/plan/2026-12-10-feat-dig-site-painted-world-plan.md`.
- Pixel tests: `test/helpers/raster.dart`.
- Default star and moon positions: `NightSkyComponent` in `lib/flame/world_stage_primitives.dart`.
