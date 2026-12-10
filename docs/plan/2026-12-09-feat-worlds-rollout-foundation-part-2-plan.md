---
title: "feat: Fire Station gradual Wind-Down, painted backdrop and paper grain (ticket 04a, part 2)"
type: feat
date: 2026-12-09
---

## feat: Fire Station gradual Wind-Down, painted backdrop and paper grain (ticket 04a, part 2) - Standard

> Part 2 of 3, split from `docs/plan/2026-12-09-feat-worlds-rollout-foundation-plan.md` by the technical review on 2026-12-09. The master plan holds the full Decisions table, the stress-test merge and the evidence. This part repeats the decisions its build needs, updated with the technical review's findings (listed at the end).

## Overview

This part makes the Fire Station fade into and out of Wind-Down over about 2.5 s, instead of switching. Fireflies and starlight fade in over the approved painted backdrop. The water arc becomes a soft painted ribbon, and the wave celebration becomes floating paper stars. It also adds paper grain to all three sandbox Worlds.

It builds the shared pieces generically: `WindDownFade`, `SleepAtmosphereComponent`, the night-sky options, `nightTintPaint`, floating stars and `PaperGrainOverlay`. 04b and 04c then only wire them in.

- **Branch:** `feat/fire-station-wind-down`, cut from `main` after part 1 is merged.
- **Inputs:** brainstorm `docs/brainstorm/2026-12-09-worlds-rollout-brainstorm-doc.md` and ticket `.scratch/playbox-phase-3-polish/issues/04-worlds-visual-and-animation-rollout.md`.

## Problem Statement / Motivation

- **Wind-Down switches instantly.** In the Fire Station today, these all switch the moment `controller.isSleeping` changes:
  - `NightSkyComponent(isVisible:)` (`lib/flame/fire_station_game.dart:70-73`);
  - the ground colour (`:161-171`);
  - the procedural backdrop colours (`lib/flame/fire_station_backdrop.dart`);
  - the truck sprite's dimming (`lib/worlds/world_assets.dart:104`).

  The spec asks for "gradual Wind-Down twilight dimming" (`.scratch/playbox-phase-3-polish/spec.md:23`).
- **The approved backdrop is never drawn.** `assets/images/fire_station_backdrop.png` is bundled, but nothing draws it. On 2026-12-09, `magick identify -format "%w x %h opaque=%[opaque]\n"` printed `1366 x 1024 opaque=True` (exit 0).
- **Celebrations are confetti bursts.** They are bright bursts falling under gravity (`createBurstParticles`, `world_stage_primitives.dart:184`). The spec asks for "gentle floating paper stars".
- **Paper grain is only on the Home Hub.** It is drawn at `lib/ui/home_hub_view.dart:389-397`. The spec says grain should be "tying every screen together" (`spec.md:13`).

## Proposed Solution

### Decisions (from the master plan, updated by the technical review)

| Question | Decision |
|---|---|
| Fade scope | The Fire Station only (user, 2026-12-09). Dig Site and Airplane Sky keep the instant switch until 04b and 04c. |
| How the sky fades | `backgroundColor()` stays a boolean toggle. Flame reads it once per widget build (`flame-1.38.2/lib/src/game/game_widget/game_widget.dart:398-401`, `game.dart:176-178`), and it only fills the letterbox. The visible sky is the backdrop PNG, tinted by the fade. |
| Fade | 2.5 s, ease-in-out, in both directions. It reverses from its current value if toggled mid-fade. It starts at 1, in the constructor, when the World is entered asleep. |
| Instant by design | Fires clearing and spawning (`fire_station_game.dart:352`), the Zzz cue and beacon (`:304-309`), and the Rive Fire Truck all switch instantly. The truck's contract gets **no new property**: validation is all-or-nothing, so the shipped `.riv` would fall back. |
| One name for the fade | The eased 0-1 value is called **nightness** everywhere: `WindDownFade.nightness`, the `nightness:` parameters, and `GLOSSARY.md`. `NightSkyComponent` takes it through a general `opacity` callback. |
| Night tint | One helper, `nightTintPaint(double nightness, Color tint)`, as a top-level function in `lib/worlds/world_assets.dart`. That file needs only `dart:ui`, so `lib/worlds` doesn't start importing the Flame layer. It returns a plain `Paint()` at 0, and otherwise a modulate filter with `Color.lerp(white, tint, nightness)`. Sprites use tint `#7B8CA8`, unchanged from today at 1. The backdrop uses `fireStationNightTint` `#4A5A7A`, tuned on the iPad. |
| Sprite tint API | `renderSpriteOrFallback(sleeping: bool)` becomes `nightness: double`, and `WorldAssets.spritePaint(sleeping:)` becomes `spritePaint(nightness:)`, built on `nightTintPaint`. Dig Site and Airplane Sky callers pass `controller.isSleeping ? 1 : 0`, so they look the same as today. The fallback silhouette uses its sleeping colour when `nightness >= 0.5`. |
| Stars over painted objects | With the night sky above the opaque PNG, the default star at (0.18, 0.42) would sit on the roof, the star at (0.79, 0.44) in the canopy, and the moon at (0.82, 0.22) on the canopy edge. The Fire Station places stars, moon and starlight inside `fireStationOpenSky = Rect.fromLTRB(0, 0, 960, 180)`, above the clouds (tops at about y 180-210), left of the tree and above the roof. |
| Fire positions | Unchanged and playtested: truck `(230, 820)` 260×154, nozzle `(325, 755)`, slots at `fire_station_controller.dart:92-99`. Overlaid on the PNG, no fire spot hides under painted detail. The roof, wall and canopy placements are intended. |
| Sprite stretching | **Deferred to 04b** (user, 2026-12-09). The truck (640×450 in a 260×154 box) and flames stay as drawn today. |
| Paper grain | `IgnorePointer`, `Positioned.fill`, in all three sandbox stages, above the `GameWidget` and below the Dig Site buttons and Home hold button. It doesn't dim at night. |
| Tuning | `windDownFadeSeconds` (2.5), `fireStationNightTint` (`#4A5A7A`) and `worldGrainOpacity` (0.3) are tuned in one batched iPad session. |
| Where constants live | `windDownFadeSeconds` in `lib/flame/wind_down_fade.dart`. `fireStationOpenSky`, `fireStationNightTint` and `fireStationBackdropPaint` in `lib/flame/fire_station_backdrop.dart`. `worldGrainOpacity` in `lib/ui/paper_grain_overlay.dart`. |
| Comments | Every new public API gets a doc comment, per `CLAUDE.md`. No other comments unless one explains a non-obvious why. |
| Formatting | Format only new files. The `dart format` baseline is dirty, so match the surrounding style by hand in modified files. |

### Layer order (Fire Station)

The night sky is added before the ground and backdrop today (`fire_station_game.dart:97-99`), so an opaque PNG would hide it. The new order:

1. `FireStationBackdrop`
2. The part 3 tree and cloud layers, if they land
3. `NightSkyComponent`
4. `SleepAtmosphereComponent`
5. Fire slots, then the truck slot, then the water arc

### 2-0. Verify script

- [ ] Create `.scratch/playbox-phase-3-polish/verify_04a_part2.sh` with the content under Success Criteria.

### 2a. `WindDownFade`

- [ ] Add `WindDownFade` in the new `lib/flame/wind_down_fade.dart`. It is a plain class, not a component, and it uses Flutter's `Curves`.

  ```dart
  // lib/flame/wind_down_fade.dart (sketch; doc comments required in the real file)
  const double windDownFadeSeconds = 2.5;

  class WindDownFade {
    WindDownFade({required this.isSleeping, this.duration = windDownFadeSeconds});
    final bool Function() isSleeping;
    final double duration;
    double _progress; // linear, initialised to isSleeping() ? 1 : 0
    double get nightness => Curves.easeInOut.transform(_progress);
    void advance(double dt) { /* step _progress toward target by dt/duration, clamp 0..1 */ }
  }
  ```

  - `FireStationGame` creates it in its constructor. It calls `_fade.advance(dt)` first in `update(dt)`, before `super.update(dt)`.
  - The fade is driven by Flame's ticker `dt` (`game_loop.dart:42-46`), not by the injected `Clock`.
  - Tests, in `test/flame/wind_down_fade_test.dart`:
    - it starts at 0 or 1 from `isSleeping`;
    - it reaches 1 after 2.5 s of 1/60 s steps;
    - it is strictly between 0 and 1 at 1.25 s;
    - toggling mid-fade reverses from the current value;
    - a 10 s `dt` clamps to 0..1.

### 2b. Fire Station wiring

- [ ] Change each Fire Station read of `isSleeping` that drives a visual:

  | Site | Today | Becomes |
  |---|---|---|
  | `:62` `backgroundColor()` | toggle | Unchanged. It only fills the letterbox. |
  | `:70-73` `NightSkyComponent` | `isVisible: () => controller.isSleeping` | `opacity: () => _fade.nightness`, plus sky-only `starPositions` and `moonCenter` (2d) |
  | `:74-78, 161-167` ground and its colour in `_syncSleepState` | set by listener | Removed (2e). `_syncSleepState` keeps only `_waterStreamArc.clear()` (`:168-170`). |
  | `:99` `FireStationBackdrop(isSleeping:)` | toggle | `_backdrop = FireStationBackdrop(size: controller.viewportSize, nightness: () => _fade.nightness)`, held in a field |
  | `:302-303` truck `renderSpriteOrFallback(sleeping:)` | toggle | `nightness: nightness()`. `FireTruckComponent` gains a `double Function() nightness` constructor argument. |
  | `:371` popup flames `renderSpriteOrFallback(sleeping: false)` | — | `nightness: 0` |
  | `:304-309` beacon and Zzz cue; `:352` hidden fires | toggle | Unchanged |

### 2c. `SleepAtmosphereComponent`

- [ ] Add `SleepAtmosphereComponent` in `lib/flame/world_stage_primitives.dart`.
  - **Constructor parameters:**
    - `viewportSize`;
    - `double Function() nightness`;
    - `math.Random? random`;
    - `Rect? starlightRegion`, defaulting to the upper 40% of the viewport. The Fire Station passes `fireStationOpenSky.deflate(12)`.

    Counts are private constants: 8 fireflies and 6 glints.
  - **Fireflies:**
    - warm `#FFF3A0` cores, radius 3, with a 10 px glow at 0.35 alpha (two circles, no blur);
    - each wanders on slow sine paths at 12-20 px/s across the lower 55-95% of the height;
    - each pulses over 2-4 s.
  - **Starlight:** soft four-point glints inside `starlightRegion`, twinkling between 0.3 and 1 alpha over 3-5 s.
  - **Fade:** every alpha is multiplied by `nightness()`, and `render` and `update` return early at 0.
  - **Testing hook:** `@visibleForTesting List<Rect> get starlightBounds`.
  - Tests, in `test/flame/world_stage_primitives_test.dart`, with a seeded `Random`:
    - nothing is drawn at 0;
    - it draws at 1;
    - firefly positions change across updates;
    - every `starlightBounds` rect lies inside `starlightRegion`.

### 2d. `NightSkyComponent` options

- [ ] Change `NightSkyComponent` (`world_stage_primitives.dart:105-109`). Every change is additive:
  - `isVisible` becomes optional and defaults to always true.
  - Add `double Function()? opacity`. Star, moon and veil alpha are multiplied by it, and nothing is drawn at 0.
  - Add `List<Offset>? starPositions`, defaulting to `_starPositions` (`:139-150`), and `Offset? moonCenter`, defaulting to `(0.82, 0.22)` (`:110-113`).
  - Add `@visibleForTesting` getters for the resolved stage-pixel centres and radii.
- [ ] The Fire Station passes ten stars with a stage y of 30-170 and an x of at most 930, and the moon at `(0.55, 0.11)` (about (751, 113); radius 38, so it spans y 75-151).
- [ ] The existing test at `test/flame/world_stage_primitives_test.dart:153`, plus Shape Sorter, Move & Go, Dig Site and Airplane Sky, keep the current behaviour.
- [ ] Add these tests:
  - at opacity 0.5, star alpha is half;
  - in `fire_station_flow_test.dart`, every star's drawn disk (centre plus 4.5) and the moon's (centre plus 38) lies inside `fireStationOpenSky`.

### 2e. Painted backdrop

- [ ] Assets:
  - Add `WorldAssets.fireStationBackdrop = 'fire_station_backdrop.png'` and `fireStationBackdropAsset`. Include it in `fireStationImageAssetPaths` (and update that getter's doc, which says "sprite"), but not in `fireStationSpriteFiles`.
  - Update `test/ui/sprite_assets_test.dart` in two places: `expectedActiveAssets` (`:27-43`), and the loaded-paths set (`:228-242`), which must add `WorldAssets.fireStationBackdropAsset`.
- [ ] Rewrite `FireStationBackdrop` (`lib/flame/fire_station_backdrop.dart`) as a `PositionComponent` with `HasGameReference<FlameGame>`, at `(0, 0)`:
  - Its size is the game's `controller.viewportSize`, passed in, not a hard-coded 1366×1024.
  - Constructor: `FireStationBackdrop({required Size size, required double Function() nightness})`.
  - It loads through `game.images.load` with a cached future, under the same name as `BundledSprite`: `ensureSpriteLoaded()` (`lib/flame/padded_hitbox.dart:39-41`). `onLoad` starts it without awaiting. `FireStationGame.preloadSprites()` awaits `_backdrop.ensureSpriteLoaded()`.
  - Until the image loads, it draws nothing, so the `backgroundColor()` fill shows.
  - It draws with `fireStationBackdropPaint(nightness) = nightTintPaint(nightness, fireStationNightTint)`, with `nightTintPaint` imported from `lib/worlds/world_assets.dart`.
- [ ] Remove `_ground` and `groundColor` from `FireStationGame`, and the pass-through at `fire_station_stage.dart:82`. No test reads `groundColor` (grep, 2026-12-09). Update the `FireStationStage.world` doc, which says it supplies "sky and ground colors".
- [ ] Reorder `onLoad` to the layer order above.
- [ ] Tests:
  - `world_stage_view_test.dart:117` and `fire_station_flow_test.dart:157` keep passing;
  - `NightSkyComponent` comes after `FireStationBackdrop` in `world.children`;
  - `sprite_assets_test.dart` decodes `fire_station_backdrop.png` and asserts it is 1366×1024.

### 2f. Sprite tint

- [ ] Change the sprite paint:
  - `WorldAssets.spritePaint({required double nightness})` returns `nightTintPaint(nightness, Color(0xFF7B8CA8))`.
  - `renderSpriteOrFallback` takes `required double nightness` in place of `sleeping` (`padded_hitbox.dart:51-57`).
  - Update its callers:
    - `airplane_sky_game.dart:585` and `construction_game.dart:314, 392, 526, 535, 567` pass `sleeping ? 1 : 0` from their existing local;
    - `test/flame/world_stage_primitives_test.dart:25` passes `sleeping ? 1 : 0`.
- [ ] Test, in the new `test/worlds/world_assets_test.dart`: `nightTintPaint(0, any)` has no colour filter, `nightTintPaint(1, c)` is a modulate with `c`, and `spritePaint(nightness: 1)` is a modulate with `#7B8CA8`.

### 2g. Fade tests in the World

- [ ] In `test/ui/fire_station_flow_test.dart`, advancing time in 100 ms `tester.pump` steps:
  - 1.25 s after Sleep Now, `game.fade.nightness` is strictly between 0 and 1, and the night sky's `opacity()` equals it;
  - after 3 s it is 1;
  - after waking and 3 s more, it is 0;
  - a Fire Station entered during Wind-Down has nightness 1 on its first frame.

  Expose `fade` with `@visibleForTesting`. The existing `backgroundColor()` assertion at `:413` stays as it is.

### 2h. Painted-ribbon water arc

- [ ] Replace the two hard strokes in `_drawArc` (`fire_station_game.dart:429-456`) with:
  - a soft halo stroke: width 30, `#9AD4F5` at `0.28 × alpha`, `MaskFilter.blur(BlurStyle.normal, 8)`;
  - a tapered filled ribbon along the same quadratic, 20 px wide at the nozzle and 10 px at the target, in `#7CC6EE` at `0.7 × alpha`;
  - a 3 px cream highlight stroke in `#F4FBFF` at `0.8 × alpha`.

  Geometry, lifespans and `clear()` are unchanged. The look is checked in M3.

### 2i. Floating-star celebration

- [ ] Add `FloatingStarParticles extends ParticleSystemComponent` and `createFloatingStarParticles({required Offset origin, int count = 7, double lifespan = 1.8, math.Random? random})` in `world_stage_primitives.dart`.
  - Each star is a `MovingParticle`, from a small random offset to ±40 px across and 140-220 px up, with an ease-out curve. Its child is a `ComputedParticle` drawing `buildStarPath`, with an outer radius of 9-14 and an inner radius of half that.
  - `Particle.generate` passes its lifespan down (`particle.dart:28-39`, `single_child_particle.dart:28-32`).
  - Alpha rises over the first 15% and falls to 0 at the end. Each star rotates by up to ±0.6 rad.
  - Colours: `#FFF3C4`, `#FFE08A` and `#FFC9A8`.
  - The named subclass is a deliberate choice, so the flow test can count celebration stars apart from the other particle systems in the same wave. It is a production type, not a seam into hard-coded configuration, which is why this differs from the dropped fake-port item in part 1.
- [ ] In `_spawnWaveCelebration` (`fire_station_game.dart:233-255`), replace the yellow `createBurstParticles` with `createFloatingStarParticles(origin: target, count: event.subdued ? 3 : 7)`. The water streams and the fountain arc stay.
- [ ] Tests:
  - the generated particle has `count` children, and a star's y is lower at progress 0.8 than at 0.1;
  - after a `waveCelebration`, the world holds exactly three `FloatingStarParticles`.

### 2j. Paper grain

- [ ] Add `PaperGrainOverlay` in the new `lib/ui/paper_grain_overlay.dart`.
  - It is `IgnorePointer` around a `DecoratedBox` that repeats `WorldAssets.paperGrainAsset`.
  - `opacity` defaults to `worldGrainOpacity` (0.3).
  - The Home Hub's `_PlayroomOverlay` (`home_hub_view.dart:389-397`) uses it with `opacity: 0.4`, so the Home Hub looks the same. It is already inside `Stack(fit: StackFit.expand)`.
- [ ] Place it as `Positioned.fill(child: PaperGrainOverlay())` in each sandbox stage. Without `Positioned.fill`, a loose `Stack` gives it a 0×0 size.
  - `FireStationStage`: `Listener(child: Stack(children: [Positioned.fill(child: GameWidget(...)), Positioned.fill(child: PaperGrainOverlay())]))`.
  - `DigSiteStage`: directly after the `GameWidget` `Positioned.fill` (`dig_site_stage.dart:89-91`).
  - `AirplaneSkyStage`: wrap its `GameWidget` (`airplane_sky_stage.dart:104`) in the same two-child `Stack`, inside the existing `Listener`.
- [ ] Tests:
  - in `test/ui/world_stage_view_test.dart`, each of the three stages has exactly one `PaperGrainOverlay`, and `tester.getSize` equals the stage size;
  - `test/ui/paper_grain_overlay_test.dart` checks that a tap through the overlay reaches a `Listener` underneath;
  - the existing tap and drag tests stay green.

### 2k. Glossary

- [ ] Add **Nightness** to `GLOSSARY.md`, after **Wind-Down** (`:55-57`), in the same format:
  - "The 0-1 eased value by which a World's visuals have dimmed into Wind-Down; 0 is day, 1 is full night. Components such as `NightSkyComponent` may take it through a general-purpose parameter, for example `opacity`."
  - _Avoid_: dim level, fade value, opacity.

## Technical Considerations

- **Presentation only.** `lib/controllers/` is unchanged (SC4), and the Rive port stays the only `rive` importer.
- **Performance.**
  - The tint is one colour filter on one image draw.
  - The atmosphere draws about 14 circles and returns early by day.
  - The halo blur is drawn only while a stream shows.
  - The backdrop is decoded once, about 5.6 MB RGBA, the same as the Home Hub backdrop.
- **Shared code.** Dig Site and Airplane Sky change only mechanically: `nightness: sleeping ? 1 : 0` and the grain overlay. Shape Sorter and Move & Go don't change.
- **Hooks.** Subagents cannot run git writes or a formatter auto-fix. The main session commits, and only when the user asks.

## Success Criteria

```success-criteria
GOAL: The Fire Station fades into and out of Wind-Down over about 2.5 s with fireflies and starlight over its approved painted backdrop, with a soft ribbon arc and floating-star celebration, and all three sandbox Worlds carry paper grain, with every playtested interaction unchanged.

SUCCESS CRITERIA:
- SC1 Analyzer and the full test suite pass, including the new fade, atmosphere, night-sky, tint, backdrop, star and grain tests | verify: bash tool/verify.sh
- SC2 New test files exist | verify: test -f test/flame/wind_down_fade_test.dart && test -f test/ui/paper_grain_overlay_test.dart && test -f test/worlds/world_assets_test.dart
- SC4 No controller changed or added | verify: git diff --quiet main -- lib/controllers/ && test -z "$(git ls-files --others --exclude-standard lib/controllers)"
- SC6 rive imports stay in the port | verify: test "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" = "lib/ports/bundled_rive_actor_port.dart"
- SC8 New Dart files are formatted | verify: (files=$({ git diff --name-only --diff-filter=A main -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u); test -n "$files" && fvm dart format --output=none --set-exit-if-changed $files)
- SC9 Nightness is in the glossary | verify: grep -q '^\*\*Nightness\*\*:' GLOSSARY.md
- M1 Wind-Down fade | verify: manual 1. Fire Station on the iPad, daytime. 2. Parent Corner, Sleep Now, close the Corner at once. 3. The painted scene dims smoothly over about 2.5 s with no hard jump; stars, moon, fireflies and starlight fade in. 4. Stars, moon and starlight sit only in open sky, never on the roof, the clouds or the tree. 5. Wake: it fades back the same way. 6. Tune windDownFadeSeconds and fireStationNightTint in the same session if needed.
- M2 Enter asleep | verify: manual 1. Start Wind-Down on the Home Hub. 2. Open the Fire Station. 3. Its first frame is already night (no flash of day).
- M3 Water arc | verify: manual 1. Drag from the truck to a fire. 2. The arc reads as a soft painted ribbon (soft edge, taper, cream highlight), not two hard stroked lines; extinguishing still works.
- M4 Backdrop fit | verify: manual 1. Fire Station by day. 2. The painted scene fills the screen; the truck stands on the ground in front of the firehouse; each fire spot looks placed (roof, wall, sky, tree, bushes, ground) and none hides under painted detail.
- M5 Floating stars | verify: manual 1. Put out a full wave. 2. Stars drift up slowly and fade; nothing bursts and falls; the water fountain arc still plays.
- M6 Paper grain | verify: manual 1. In Fire Station, Dig Site and Airplane Sky, by day and in Wind-Down, grain is faintly visible over the whole stage, not heavy over the painted Fire Station backdrop, and doesn't read as haze at night. 2. All taps, drags and Dig Site buttons still work. 3. Tune worldGrainOpacity if needed.
- M7 Rive truck snap accepted | verify: manual 1. With fire_truck.riv bundled, Sleep Now. 2. The truck dims at once while the scene fades; accept, or raise it for 04b.

NON-GOALS:
- Cloud and tree sway (part 3).
- Sprite-box fit for the truck and flames (04b, user decision).
- Dig Site and Airplane Sky fade wiring, sky layer, atmosphere, art and Rive slots (04b, 04c).
- Airplane Sky's skyCelebration change (04c).
- Shape Sorter and Move & Go visuals, grain and Wind-Down (ticket 05).
- New Rive contract properties; Reduce Motion handling; golden-image tests.

VERIFICATION COMMAND: bash .scratch/playbox-phase-3-polish/verify_04a_part2.sh
```

```bash
#!/usr/bin/env bash
# 04a part 2 success criteria SC1, SC2, SC4, SC6, SC8, SC9. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC2 new test files"
for t in test/flame/wind_down_fade_test.dart test/ui/paper_grain_overlay_test.dart test/worlds/world_assets_test.dart; do
  [[ -f "$t" ]] || fail "missing $t"
done

echo "SC4 controllers untouched"
git diff --quiet main -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC6 rive imports only in the port"
[[ "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" == lib/ports/bundled_rive_actor_port.dart ]] || fail "rive imported outside the port"

echo "SC8 new Dart files formatted"
files=()
while IFS= read -r line; do files+=("$line"); done < <({ git diff --name-only --diff-filter=A main -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u)
(( ${#files[@]} > 0 )) || fail "no new Dart files found"
fvm dart format --output=none --set-exit-if-changed "${files[@]}"

echo "SC9 glossary"
grep -q '^\*\*Nightness\*\*:' GLOSSARY.md || fail "GLOSSARY.md lacks Nightness"

echo "04a part 2: all green"
```

## Success Metrics

- The parent sees Wind-Down settle the Fire Station instead of switching it. This is checked in one iPad session (M1-M7).
- 04b and 04c wire in `WindDownFade`, `SleepAtmosphereComponent`, `nightTintPaint`, the night-sky options, floating stars and `PaperGrainOverlay` without changing them.

## Dependencies & Risks

| Risk | Mitigation |
|---|---|
| A modulate tint on an opaque painting may look muddy rather than twilight. | Tune `fireStationNightTint` in M1. If no tint looks right, add a `duskIndigo` veil through `NightSkyComponent.veilColor` (`world_stage_primitives.dart:108`). |
| The letterbox margins don't follow the fade. Flame only rebuilds them on the next widget build (`game.dart:176-178`). | On a 4:3 iPad the margins are close to zero. Accepted. |
| Grain doubles up on the textured PNG, or reads as haze at night. | Tune `worldGrainOpacity` in M6. |
| The fade runs behind the Parent Corner, which is 45% opaque and doesn't pause the game. | M1 closes the Corner at once. Either outcome is acceptable. |

**Depends on:** part 1 merged into `main`, because both edit `fire_station_game.dart`.

## Technical review changes (2026-12-09)

These are applied above:
- `nightTintPaint` is now shared.
- The sprite API takes `nightness` instead of a boolean plus an override.
- The fade concept is named nightness everywhere.
- `isVisible` is optional.
- The backdrop reuses the name `ensureSpriteLoaded` and is held in a field.
- The backdrop is sized from the viewport.
- Stale docs are updated.
- Doc comments are required on new public APIs.
- The fixed counts are private.
- Ribbon droplets are dropped.
- The grain overlay defaults to the World opacity.
- The structural `IgnorePointer` test is dropped.
- A glossary entry is added.
- Constant locations are named.
- The 100 ms pump steps are specified.
- 3d is moved to 04b (user).

## References & Research

- Master plan: `docs/plan/2026-12-09-feat-worlds-rollout-foundation-plan.md`, with the stress test and the layout overlay check.
- Flame 1.38.2:
  - `game/game.dart:176-178`
  - `game/game_widget/game_widget.dart:398-401`
  - `game/game_loop.dart:42-46`
  - `particles/computed_particle.dart`
  - `particles/moving_particle.dart`
  - `particles/particle.dart:28-39`
  - `components/mixins/single_child_particle.dart:28-32`
