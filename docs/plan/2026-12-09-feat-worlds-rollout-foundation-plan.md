---
title: "feat: Worlds rollout foundation and Fire Station polish (ticket 04a)"
type: feat
date: 2026-12-09
---

## feat: Worlds rollout foundation and Fire Station polish (ticket 04a) - Standard

> **Note:** This plan has been split into parts. See the `-part-N` files in this directory: `2026-12-09-feat-worlds-rollout-foundation-part-1-plan.md` (slot leftovers and art prompts), `-part-2-plan.md` (Fire Station fade, visuals and grain), and `-part-3-plan.md` (gated sway). The parts apply the 2026-12-09 technical review, and the user moved task 3d (sprite fit) to 04b. Where this file and a part differ, the part wins.

## Overview

This plan covers stage 04a of Phase 3 ticket 04. Brainstorm: `docs/brainstorm/2026-12-09-worlds-rollout-brainstorm-doc.md`. Ticket: `.scratch/playbox-phase-3-polish/issues/04-worlds-visual-and-animation-rollout.md`. Branch: `feat/worlds-rollout-foundation`, cut from `main` at `ab7dc0e`.

04a builds the shared pieces that 04b (Dig Site) and 04c (Airplane Sky) reuse, and finishes the Fire Station. Apart from one clean-plate image for the Fire Station sway (chunk 6), it needs no new art.

It ships six chunks, in this order:

1. **Ticket 03 slot leftovers.** The slot-disposal game mixin, the same-frame revert fix, a contract catalog file and test polish.
2. **Gradual Wind-Down and sleep atmosphere.** The shared pieces, wired into the Fire Station only. Dig Site and Airplane Sky keep today's instant switch until 04b and 04c redraw them; the user decided this on 2026-12-09.
3. **Fire Station visuals.** The approved painted backdrop is drawn and tinted at night, the water arc becomes a soft painted ribbon, and the wave celebration uses floating stars.
4. **Paper-grain overlay** on all three sandbox Worlds.
5. **Art prompt file** for 04b and 04c, plus the Fire Station clean-plate prompt.
6. **Fire Station cloud and tree sway.** It is built last, from one user-generated clean plate, and moves to 04b if the plate doesn't line up with the original.

## Problem Statement / Motivation

- **Wind-Down switches instantly today.** In the Fire Station, every night element switches the moment `controller.isSleeping` changes:
  - `NightSkyComponent(isVisible:)` (`lib/flame/fire_station_game.dart:70-73`);
  - ground colour, set once from a controller listener (`:161-171`);
  - the backdrop's dark colours (`lib/flame/fire_station_backdrop.dart`);
  - the truck's sprite dimming (`WorldAssets.spritePaint(sleeping:)`, `lib/worlds/world_assets.dart:104`).

  The spec asks for "gradual Wind-Down twilight dimming" (`.scratch/playbox-phase-3-polish/spec.md:23`).
- **The approved backdrop is never drawn.** `assets/images/fire_station_backdrop.png` is bundled, but nothing draws it. On 2026-12-09, `magick identify -format "%w x %h opaque=%[opaque]\n"` on it printed `1366 x 1024 opaque=True` with exit status 0, and chunk 3a adds a test that asserts the size. `FireStationBackdrop` still paints rectangles and circles.
- **Celebrations are confetti bursts.** They are bright bursts that fall under gravity (`createBurstParticles`, `lib/flame/world_stage_primitives.dart:184`), where the spec asks for "gentle floating paper stars" (`spec.md:23`).
- **Paper grain is only on the Home Hub.** It is drawn at `lib/ui/home_hub_view.dart:389-397`, but the spec wants it "tying every screen together" (`spec.md:13`).
- **Slot disposal depends on each game remembering.** Each game must call `slot.dispose()` itself (`lib/flame/rive_actor_slot.dart:315-321`), and 04b adds three slots to one game.

## Proposed Solution

### Decisions settled in this plan

These answer the brainstorm's Open Questions, the gaps found by the flow analysis, and the stress test.

| Question | Decision |
|---|---|
| Where the fade is wired in 04a | **Fire Station only.** The user decided this on 2026-12-09. The shared pieces are generic, so 04b and 04c wire them in when they redraw Dig Site and Airplane Sky. Those two Worlds keep today's instant switch until then. |
| How the sky fades | **Not through `backgroundColor()`.** Flame reads it once per widget build into a `DecoratedBox` (`flame-1.38.2/lib/src/game/game_widget/game_widget.dart:398-401`), and says it "cannot be changed at runtime" (`game.dart:176-178`). `backgroundColor()` therefore stays a boolean toggle in every World; it only fills the letterbox margins. The Fire Station's visible sky is the backdrop PNG, tinted by the fade. 04b must add a sky-painting layer for the Dig Site, whose sky today is only this background colour. |
| Fade length and direction | The fade lasts 2.5 s with an ease-in-out curve and runs both ways, into and out of Wind-Down. If Wind-Down toggles mid-fade, the fade reverses from where it is. The length is tuned on the iPad. |
| Entering a World that is already asleep | The fade starts at 1, set in the game's constructor, so the first frame is already night. It never fades from day. |
| Elements that switch on the boolean | These keep switching instantly, and the decision is accepted: fires clearing and spawning (`fire_station_game.dart:352`), the Zzz cue and the beacon (`:304-309`), and the Rive Fire Truck. These are gameplay state, or owned by the Rive file. |
| What reads the fade | The backdrop tint, the night sky, the sleep atmosphere and the truck sprite's tint. |
| Rive Fire Truck | `RiveActorContract.fireTruck` gets **no new property**. Validation is all-or-nothing, so the shipped `fire_truck.riv` would fail it and silently fall back to the sprite. The Rive truck snaps dark on `isSleeping` while the scene fades, and this is accepted. Manual check M7 covers it. |
| Fire Station backdrop | The PNG paints sky, clouds, hills, firehouse, tree and ground; this was checked by viewing it. It replaces the ground `RectangleComponent` and the procedural shapes. The class name `FireStationBackdrop` stays, so `world_stage_view_test.dart:117` and `fire_station_flow_test.dart:157` keep working. |
| Fire Station night look | The PNG is drawn with a modulate colour filter that blends from white to a night tint, proposed as `#4A5A7A`. The night sky (stars and moon) draws above it. |
| Fire positions | The playtested positions don't move: truck `(230, 820)` 260×154, nozzle `(325, 755)`, and the six slots in `fire_station_controller.dart:92-99`. Overlaid on the PNG, no fire spot hides under painted detail. The placements on the roof, the wall and the tree canopy are intended, and so is the truck standing in front of the firehouse base. Placement is checked on the iPad in M4. |
| `NightSkyComponent` | The change is additive. It gains an optional `opacity` callback, plus optional `starPositions` and `moonCenter` (fractions of the viewport), and `isVisible` stays. Shape Sorter, Move & Go, Dig Site and Airplane Sky don't change. |
| Stars over painted objects | Today the procedural backdrop draws *after* the night sky, which hides two default stars and part of the moon. Once the night sky moves above the opaque PNG, the default positions would land on painted objects: the star at (0.18, 0.42) on the roof, the star at (0.79, 0.44) in the canopy, and the moon at (0.82, 0.22) on the canopy's edge. The Fire Station therefore passes positions inside its open-sky band, `fireStationOpenSky = Rect.fromLTRB(0, 0, 960, 180)`. That band is above the painted clouds (whose tops are at about y 180-210), left of the tree, and above the roof. Stars, the moon and starlight glints are all drawn inside it. |
| Sprite tint API | The change is additive. `renderSpriteOrFallback` gains an optional `double? nightness`, which overrides `sleeping` when given. `WorldAssets` gains `spritePaintFor(double nightness)`, and `spritePaint(sleeping:)` delegates to it. Existing callers and `test/flame/world_stage_primitives_test.dart:25` don't change. |
| Paper grain | It is a Flutter overlay with `IgnorePointer`, filled to the stage with `Positioned.fill`, in all three sandbox stages. It sits above the `GameWidget` and below the Dig Site buttons and the Home hold button. Opacity starts at 0.3. It does not dim during Wind-Down. |
| Tuning | Three named constants are tuned in one batched iPad session, with one deploy per round: `windDownFadeSeconds` (2.5), `fireStationNightTint` (`#4A5A7A`) and `worldGrainOpacity` (0.3). |
| Reduce Motion | **Cut.** Claude proposed it as new scope; the stress test judged it low value for this app. The Worlds keep ignoring the setting, as they do today. |
| Ticket 03 leftovers 1d and 1e | **Deferred to 04b.** These are the `_RiveBinding` state machine and the single validation pass. Only the real runtime exercises them, and 04b runs host-load checks for three new `.riv` files anyway. |
| Optional slot simplifications | These are skipped and stay unchecked on the ticket. |
| Ticket file split | The single ticket file stays, with a stage section added for 04a, 04b and 04c. Ticket 07's "blocked by 04" keeps meaning "after 04c". |
| Prompt file location | `.scratch/playbox-phase-3-polish/art-prompts.md`, next to the ticket and the `pilot/` folder. |

### Layer order (Fire Station, after chunk 3)

The current order (`fire_station_game.dart:97-99`) adds the night sky before the ground and backdrop. An opaque PNG would hide it. The new order:

1. `FireStationBackdrop`: the PNG, tinted by the fade.
2. The chunk 6 tree and cloud layers, if they land.
3. `NightSkyComponent`: stars and moon, with opacity from the fade.
4. `SleepAtmosphereComponent`: fireflies and starlight, with opacity from the fade.
5. Fire slots, then the truck slot, then the water arc.

### Chunk 1: ticket 03 slot leftovers

- [ ] **1-0. Verify script.** Create `.scratch/playbox-phase-3-polish/verify_04a.sh` with the content given under Success Criteria. It is expected to fail until the build is done.

This chunk is refactoring plus tests, with no visible change. Files: `lib/flame/rive_actor_slot.dart`, `lib/ports/rive_actor_port.dart`, a new `lib/ports/rive_actor_contracts.dart`, a new `lib/flame/rive_slot_owner.dart`, and `lib/flame/fire_station_game.dart`.

- [ ] **1a. Slot-disposal mixin.** Add `mixin RiveSlotOwner on FlameGame` in `lib/flame/rive_slot_owner.dart`.
  - `S ownSlot<S extends RiveActorSlot>(S slot)` records the slot and returns it.
  - `onRemove` disposes every recorded slot, then calls `super.onRemove()`.
  - `FireStationGame` uses it, and its manual `_truckSlot?.dispose()` (`fire_station_game.dart:266`) is removed.
  - Test, in `test/flame/rive_slot_owner_test.dart`: a game with two owned slots disposes both bindings when its `GameWidget` is unmounted.
- [ ] **1b. Same-frame revert.** In `_revertToFallback` (`rive_actor_slot.dart:279-288`), re-add the fallback when `!fallback.isMounted || fallback.isRemoving`.
  - `isRemoving` exists in Flame 1.38.2 (`component.dart:210`).
  - The re-add path works: `_addChild` calls `dequeueRemove` and `enqueueMove` (`:704-709`), the move's `_remove` clears the child's removing bit (`:1123-1136`), and `_mount` clears the removed bit (`:1039-1046`).
  - The case only happens when `fireTrigger` throws between the swap and the next lifecycle pass.
  - Test, in `test/flame/rive_actor_slot_test.dart`: swap to Rive, then, before the next frame, call `fireTrigger` with a binding whose `fire` throws. After one frame, the fallback is mounted and the Rive component is not.
- [ ] **1c. Contract catalog.**
  - Move `RiveActorContract.fireTruck` (`rive_actor_port.dart:62-74`) to `lib/ports/rive_actor_contracts.dart` as `abstract final class RiveActorContracts { static const fireTruck = ...; }`.
  - Update the reference in `fire_station_game.dart:82`. No test references `RiveActorContract.fireTruck` (grep on 2026-12-09).
  - Keep the contract's values exactly as they are. Add no new contracts; 04b and 04c add theirs.
  - Update `docs/rive-contracts.md:8`, which says the code mirrors the contract in `RiveActorContract` (`lib/ports/rive_actor_port.dart`). Make it name the type there and the catalog `RiveActorContracts` in `lib/ports/rive_actor_contracts.dart`.
- [ ] **1f. Slot test polish**, in `test/flame/rive_actor_slot_test.dart` and `test/ui/fire_station_flow_test.dart`:
  - replace the real-time delays in `_settle` (`rive_actor_slot_test.dart:189`) with awaited futures;
  - add a test where `binding.dispose` throws;
  - add a direct `NoRiveActorPort` test;
  - split the `isSleeping`/`isReacting` flow test into two tests.

  The ticket item "give the fake ports a distinct asset path" is **dropped**, for two reasons:
  - The log line uses `contract.assetPath` (`rive_actor_slot.dart:185`), and `FireStationGame` hard-codes the contract (`fire_station_game.dart:82`). A fake port can change neither without a test-only seam in production code.
  - Real-runtime evidence already comes from the device route in `docs/rive-contracts.md` step 4, never from test logs.
- [ ] **Ticket bookkeeping.** Update the ticket's "Carried over from ticket 03 review" checklist:
  - Tick "Same-frame revert edge case", "Slot disposal ownership" and "Contract catalog".
  - Tick "Slot test polish", and note under it that the fake-port asset path sub-item was dropped, with the reason.
  - Mark "`_RiveBinding` state machine" and "Port validation" "→ 04b".
  - Mark "Slot simplifications (optional)" "skipped".

### Chunk 2: gradual Wind-Down and sleep atmosphere (shared pieces, Fire Station wiring)

- [ ] **2a. `WindDownFade`**, in the new `lib/flame/wind_down_fade.dart`. It is plain Dart, not a component.

  ```dart
  // lib/flame/wind_down_fade.dart (sketch)
  const double windDownFadeSeconds = 2.5;

  class WindDownFade {
    WindDownFade({required this.isSleeping, this.duration = windDownFadeSeconds});
    final bool Function() isSleeping;
    final double duration;
    double _value; // initialised to isSleeping() ? 1 : 0
    double get value => _value;                             // linear 0..1
    double get eased => Curves.easeInOut.transform(_value); // what visuals read
    void advance(double dt) { /* step toward target by dt/duration, clamp 0..1 */ }
  }
  ```

  - `FireStationGame` creates its fade in its constructor, so the first frame is correct.
  - It calls `_fade.advance(dt)` at the start of `update(dt)`, before `super.update(dt)`. The fade is driven by Flame's ticker `dt` (`game_loop.dart:42-46`), not the injected `Clock`.
  - Unit test, in `test/flame/wind_down_fade_test.dart`, covering:
    - it starts at 0 or 1 from `isSleeping`;
    - it reaches 1 after 2.5 s of 1/60 s steps, and is strictly between 0 and 1 at 1.25 s;
    - toggling mid-fade reverses from the current value;
    - a large `dt` (10 s) clamps to 0..1;
    - `eased` is 0 at 0 and 1 at 1.
- [ ] **2b. Fire Station wiring.** This is every Fire Station read of `isSleeping` that drives a visual, from the 2026-12-09 read of `fire_station_game.dart`:

  | Site | Today | Becomes |
  |---|---|---|
  | `:62` `backgroundColor()` | toggle | Unchanged. It fills only the letterbox; see the decision above. |
  | `:70-73` `NightSkyComponent(isVisible: () => controller.isSleeping)` | toggle | `isVisible: () => _fade.value > 0, opacity: () => _fade.eased`, plus the sky-only `starPositions` and `moonCenter` (2d) |
  | `:74-78, 161-167` ground rectangle and its colour in `_syncSleepState` | set once by listener | Removed in chunk 3a, because the PNG paints the ground. `_syncSleepState` keeps only the `_waterStreamArc.clear()` at `:168-170`. |
  | `:99` `FireStationBackdrop(isSleeping:)` | toggle | `FireStationBackdrop(nightness: () => _fade.eased)` (chunk 3a) |
  | `:302-303` truck `renderSpriteOrFallback(sleeping:)` | toggle | Also passes `nightness: nightness()`. `FireTruckComponent` gains a `double Function() nightness` constructor argument. |
  | `:304-309` beacon and Zzz cue; `:352` hidden fires | toggle | Unchanged, as decided. |

- [ ] **2c. `SleepAtmosphereComponent`**, in `lib/flame/world_stage_primitives.dart`, next to `NightSkyComponent`.
  - Constructor:
    - `viewportSize`;
    - `double Function() nightness`;
    - `math.Random? random`;
    - `fireflyCount = 8`;
    - `starlightCount = 6`;
    - `Rect? starlightRegion` (defaults to the upper 40% of the viewport). The Fire Station passes `fireStationOpenSky.deflate(12)`, so each glint's drawn disk stays inside the band.
  - **Fireflies:**
    - warm `#FFF3A0` cores, radius 3, with a 10 px glow at 0.35 alpha (two circles; no blur filter);
    - they wander on slow sine paths of 12-20 px/s across the lower 55-95% of the height;
    - each pulses over 2-4 s.
  - **Starlight:** soft four-point glints placed inside `starlightRegion`, twinkling between 0.3 and 1 alpha over 3-5 s.
  - **Fade:** all alpha is multiplied by `nightness()`. `render` and `update` return early at 0.
  - `FireStationGame` adds it directly after its night sky.
  - Tests, in `test/flame/world_stage_primitives_test.dart`, with a seeded `Random`:
    - nothing is drawn at nightness 0;
    - it draws at 1;
    - firefly positions change across updates;
    - every starlight glint's drawn bounds lie inside `starlightRegion`.
- [ ] **2d. `NightSkyComponent` opacity and positions.** In `world_stage_primitives.dart:105-109`, add three optional parameters:
  - `double Function()? opacity`. When it is given, the star, moon and veil paints take `alpha × opacity`, and nothing is drawn at 0.
  - `List<Offset>? starPositions`, which defaults to today's `_starPositions` (`:139-150`).
  - `Offset? moonCenter`, which defaults to today's `(0.82, 0.22)` (`:110-113`).

  The Fire Station passes positions inside `fireStationOpenSky`:
  - ten stars with stage y between 30 and 170, and x at most 930;
  - the moon at `(0.55, 0.11)`, about (751, 113). With radius 38, it spans y 75-151, so it stays inside the band.

  The existing test at `test/flame/world_stage_primitives_test.dart:153` and `test/ui/shape_sorter_flow_test.dart` must pass unchanged.

  Add these tests:
  - at opacity 0.5, the star paint alpha is half;
  - in `fire_station_flow_test.dart`, every star's and the moon's drawn disk lies inside `fireStationOpenSky`. Each disk is its centre in stage pixels plus its radius: 4.5 for the large stars and 38 for the moon. Expose the resolved positions and radii with `@visibleForTesting`. Since the band ends at y 180 and x 960, this also keeps them off the firehouse, the tree and the clouds.
- [ ] **2e. Sprite tint.**
  - `WorldAssets.spritePaintFor(double nightness)` returns a plain `Paint()` at 0. Otherwise it returns a modulate filter with `Color.lerp(white, #7B8CA8, nightness)`, so at 1 it is exactly today's `#7B8CA8`.
  - `spritePaint({required bool sleeping})` delegates to it.
  - `renderSpriteOrFallback` (`lib/flame/padded_hitbox.dart:51-57`) gains `double? nightness`, which overrides `sleeping` when not null.
  - Test, in a new `test/worlds/world_assets_test.dart`: `spritePaintFor(0)` has no colour filter, and `spritePaintFor(1)` matches `spritePaint(sleeping: true)`.
- [ ] **2f. Fade tests in the Fire Station World**, in `test/ui/fire_station_flow_test.dart`:
  - 1.25 s after Sleep Now, the game's fade `value` is strictly between 0 and 1, and the night sky's `opacity()` equals the fade's `eased`;
  - after 3 s it is 1;
  - after wake and 3 s more it is 0;
  - a Fire Station entered while Wind-Down is active has fade 1 on its first frame.

  Expose the fade with `@visibleForTesting`. The existing `backgroundColor()` assertion at `:413` stays as it is and keeps passing.

### Chunk 3: Fire Station visuals

- [ ] **3a. Backdrop PNG.**
  - Add `WorldAssets.fireStationBackdrop = 'fire_station_backdrop.png'` and `fireStationBackdropAsset`. Include it in `fireStationImageAssetPaths`, but **not** in `fireStationSpriteFiles`, which are actor sprites.
  - Update `test/ui/sprite_assets_test.dart` in two places:
    - `expectedActiveAssets` (`:27-43`);
    - the loaded-paths assertion (`:228-242`). Add `WorldAssets.fireStationBackdropAsset` to the expected set, because it comes from the backdrop component, not from a sprite component.
  - Rewrite `FireStationBackdrop` (`lib/flame/fire_station_backdrop.dart`) as a `PositionComponent` at `(0, 0)`, size 1366×1024, with `HasGameReference<FlameGame>`:
    - constructor `FireStationBackdrop({required double Function() nightness})`;
    - `onLoad` starts `ensureLoaded()` without awaiting it. `ensureLoaded()` loads the image through `game.images.load` and caches it, and `preloadSprites()` awaits it;
    - until the image loads it draws nothing, so the `backgroundColor()` fill shows through;
    - it draws with `fireStationBackdropPaint(nightness)`: a modulate from white to `fireStationNightTint` (`#4A5A7A`), exposed as a top-level function so the chunk 6 layers share it.
  - Remove `_ground` from `FireStationGame`. Delete `groundColor` from `FireStationGame`, and its pass-through at `fire_station_stage.dart:82`, unless a test still reads it; grep on 2026-12-09 found none.
  - Reorder `onLoad` to match the layer order above.
  - Tests:
    - `world_stage_view_test.dart:117` and `fire_station_flow_test.dart:157` keep passing;
    - a new test in `fire_station_flow_test.dart` asserts that `NightSkyComponent` comes after `FireStationBackdrop` in `world.children`;
    - a new test asserts that `fireStationBackdropPaint(0)` has no colour filter;
    - a new test in `sprite_assets_test.dart` decodes `assets/images/fire_station_backdrop.png` and asserts it is 1366×1024, the size the component draws at.
- [ ] **3b. Painted-ribbon water arc.** Replace `_drawArc`'s two hard strokes (`fire_station_game.dart:429-456`) with:
  - a soft halo stroke: width 30, `#9AD4F5` at `0.28 × alpha`, `MaskFilter.blur(BlurStyle.normal, 8)`;
  - a tapered filled ribbon along the same quadratic curve: 20 px wide at the nozzle to 10 px at the target, `#7CC6EE` at `0.7 × alpha`;
  - a 3 px cream highlight stroke, `#F4FBFF` at `0.8 × alpha`;
  - three small droplets near the target.

  Geometry, lifespans and `clear()` don't change. The look is checked on the iPad in M3.
- [ ] **3c. Floating-star celebration.** Add `createFloatingStarParticles({required Offset origin, int count = 7, double lifespan = 1.8, List<Color> colors = _paperStarColors, math.Random? random})` to `world_stage_primitives.dart`.
  - Each star is a `MovingParticle`. It moves from a small random offset to an offset of ±40 px across and 140-220 px up, with an ease-out curve.
  - The child is a `ComputedParticle` that draws `buildStarPath` with an outer radius of 9-14 and an inner radius of half that.
  - `Particle.generate` passes its lifespan down to the children (`particle.dart:28-39`, `single_child_particle.dart:28-32`).
  - Alpha rises over the first 15% of the life and falls to 0 at the end, with a gentle rotation of ±0.6 rad over the life.
  - Colours: cream `#FFF3C4`, butter `#FFE08A` and peach `#FFC9A8`.
  - In `_spawnWaveCelebration` (`fire_station_game.dart:233-255`), replace the yellow `createBurstParticles` with `createFloatingStarParticles(origin: target, count: event.subdued ? 3 : 7)`. The water stream particles and the fountain arc stay.
  - Tests:
    - in `world_stage_primitives_test.dart`, the generated particle has `count` children, and a star's rendered y is lower at progress 0.8 than at 0.1 (the star rises);
    - in `fire_station_flow_test.dart`, after a `waveCelebration`, the world holds exactly three `FloatingStarParticles`. `createFloatingStarParticles` returns a marker subclass, `FloatingStarParticles extends ParticleSystemComponent`, so the test can count them. The same wave also adds other plain systems (the `fireExtinguished` bursts and the streams), so the test counts only the marker type.

- [ ] **3d. Stop stretching the Fire Station sprites.** This item was deferred to ticket 04 by `docs/plan/2026-12-07-feat-playroom-home-hub-shell-polish-plan.md:260`.
  - `renderSpriteOrFallback` draws the image at the full box size (`lib/flame/padded_hitbox.dart:62-67`), which distorts both Fire Station sprites:
    - `fire_truck.png` is 640×450 (aspect 1.42) in a 260×154 box (aspect 1.69);
    - `popup_flames.png` is 351×420 (aspect 0.84) in a 136×146 box (aspect 0.93).

    These sizes are from `magick identify` on 2026-12-09.
  - Fix: add an optional `bool containFit = false` to `renderSpriteOrFallback`. When it is true, the image is scaled to fit inside the target rect with its aspect ratio kept, centred horizontally and bottom-aligned, so the vehicle keeps standing on the ground.
  - `FireTruckComponent` and `FireSlotComponent` pass `containFit: true`.
  - The boxes don't change, so the hit areas, the controller sizes and the Fire Truck Rive artboard size (260×154, which validation checks exactly) are all untouched. Dig Site and Airplane Sky sprites don't change; 04b and 04c decide for their new art.
  - The beacon flash is drawn at box-relative `(0.77, 0.17)` (`fire_station_game.dart:314`). Compute it from the contain-fit rect instead, so it stays on the painted light (about 73% across and 13% down in `fire_truck.png`). The nozzle `(325, 755)` is a controller constant, and SC4 keeps controllers unchanged. M4 checks that water still leaves from the painted cab top; if it doesn't, the nozzle offset is raised for 04b and not changed here.
  - Test, in `test/flame/world_stage_primitives_test.dart`: add a synthetic 2:1 image with `game.images.add`, and use `PictureRecorder`, which the file already uses (`:54-60`). With a 1:1 box and `containFit: true`, the drawn rect is full width, half height and bottom-aligned.

### Chunk 4: paper-grain overlay (all three sandbox Worlds)

- [ ] **4a. `PaperGrainOverlay`** is a new `StatelessWidget` in `lib/ui/paper_grain_overlay.dart`.
  - It is `IgnorePointer` around a `DecoratedBox` with a repeating `WorldAssets.paperGrainAsset`.
  - Its `opacity` parameter defaults to 0.4, the Home Hub value. `const double worldGrainOpacity = 0.3;` lives in the same file.
  - The Home Hub's `_PlayroomOverlay` (`home_hub_view.dart:389-397`) uses it with the default, so the Home Hub's look does not change. That overlay is already in a `Stack(fit: StackFit.expand)`.
- [ ] **4b. Placement.** It always goes in as `Positioned.fill(child: PaperGrainOverlay(opacity: worldGrainOpacity))`. An unsized `DecoratedBox` in a loose `Stack` would be 0×0.
  - `FireStationStage`: `Listener(child: Stack(children: [Positioned.fill(child: GameWidget(...)), Positioned.fill(child: PaperGrainOverlay(...))]))`. The `Listener` stays the outer widget, so it still gets every pointer.
  - `DigSiteStage`: insert it directly after the `GameWidget` `Positioned.fill` (`dig_site_stage.dart:89-91`), below the buttons.
  - `AirplaneSkyStage`: wrap its `GameWidget` (`airplane_sky_stage.dart:104`) in the same two-child `Stack`, keeping its existing pointer handling outside the `Stack`.
  - The Home hold button is in `WorldStageView`, above every stage, so it stays on top.
- [ ] **4c. Tests.**
  - In `test/ui/world_stage_view_test.dart`, each of the three stages contains exactly one `PaperGrainOverlay`, and its rendered size (`tester.getSize`) equals the stage's size.
  - A new `test/ui/paper_grain_overlay_test.dart` checks that `IgnorePointer` wraps the decoration, and that a tap through the overlay reaches a `Listener` underneath.
  - The existing Fire Station, Dig Site and Airplane Sky tap and drag tests must stay green.

### Chunk 5: art prompts (main session, not delegated)

- [ ] **5a.** Write `.scratch/playbox-phase-3-polish/art-prompts.md`. Prompt writing is a judgment call, so the main session writes it from the pilot images in `.scratch/playbox-phase-3-polish/pilot/`. Each entry has:
  - the exact output file name;
  - the canvas size and background (1366×1024 opaque for backdrops; a plain white background for sprites, so `tool/process_storybook_assets.py sprite` can flood-fill it away);
  - the view angle;
  - a shared style paragraph ("Warm Picture-Book gouache", matching `pilot/fire_station_backdrop.png` and `pilot/fire_truck.png`);
  - the exact processing command;
  - the size the code draws it at, read from the code:
    - Excavator 220×150, Dump Truck 230×146 and Crane 196×276 (`construction_game.dart:464-466`);
    - Airplane 216×128 (`airplane_sky_controller.dart:137`);
    - Dirt Mound 190×108 (`construction_game.dart:275`);
    - Block Pad 104×120, drawn at the base of its 104×170 component (`construction_game.dart:331, 395-396`).

  File names:
  - **Clean plate:** `fire_station_backdrop_plate.png`.
  - **04b (Dig Site):**
    - `dig_site_backdrop.png`, a clean plate with no tree or clouds;
    - `dig_site_tree.png` and `dig_site_cloud_1.png`, as separate sprites so they can sway from the start;
    - `excavator.png`, `dump_truck.png`, `crane.png`, `dirt_mound.png` and `block_pad.png`.
  - **04c (Airplane Sky):**
    - `airplane_sky_backdrop.png` (sky);
    - `airplane_sky_hills_far.png` and `airplane_sky_hills_near.png`;
    - `airplane.png`;
    - `sky_cloud_1.png` and `sky_cloud_2.png`;
    - `sky_star.png` and `sky_ribbon.png`.
- [ ] **5b.** Add a "Stages" section to the ticket file. It lists 04a, 04b and 04c with one line each and links this plan. It also records what moves to 04b:
  - the Dig Site chrome restyle (`docs/plan/2026-12-07-feat-playroom-home-hub-shell-polish-plan.md:261`);
  - the sprite-box fit for the Dig Site's new sprites (from `:260`; 04c does the same for the airplane);
  - the Dig Site sky layer;
  - fade wiring and sleep atmosphere for the Dig Site;
  - leftovers 1d and 1e.

  It records what moves to 04c: fade wiring and sleep atmosphere for Airplane Sky.

  Also update the stale note in `.scratch/playbox-art/issues/02-picture-content-pipeline.md:4`: Gemini is available again.

### Chunk 6: Fire Station cloud and tree sway (last, gated on one image)

The user chose this on 2026-12-09, over leaving the Fire Station still. If the plate fails the 6b check, or the user would rather not spend the Gemini retries, sway moves to 04b. 04a still ships complete without it.

- [ ] **6a. User step.** Generate the Fire Station clean plate: the same picture with the tree and the four clouds removed, and the sky, hills and bushes filled in. Save it as `.scratch/playbox-phase-3-polish/pilot/fire_station_backdrop_plate.png`. The prompt is in chunk 5.
- [ ] **6b. Registration check.** Use ImageMagick 7 at `/opt/homebrew/bin/magick`, checked on 2026-12-09.
  - If the plate is not 1366×1024, resize it to exactly that size only if its aspect ratio is within 1% of 4:3.
  - Build a difference mask: `magick original plate -compose difference -composite -colorspace gray -threshold 12% -morphology Close Disk:6 mask.png`.
  - Accept the plate only if both hold:
    - **Components.** The mask's large connected components all fall inside hand-checked boxes around the tree and the four clouds. List them with `magick mask.png -define connected-components:verbose=true -define connected-components:area-threshold=400 -connected-components 8 null:`.
    - **Mean difference.** It is under 3% outside the boxes. Draw the boxes, each grown by 24 px, in black on a white `keep.png`, then run `magick original plate -compose difference -composite -colorspace gray keep.png -compose multiply -composite -format "%[fx:mean]" info:`. Divide the result by the white fraction of `keep.png`.

  Otherwise sway moves to 04b. Record the numbers in the build notes.
- [ ] **6c. Build the layers so that only the filled holes come from Gemini.**
  - **Base:** the original `fire_station_backdrop.png` everywhere, except inside the dilated tree and cloud masks, where the plate's pixels are used. The result replaces `assets/images/fire_station_backdrop.png` under the same name. Every pixel outside the holes stays the approved art.
  - **Layers:** cut the tree and each cloud from the **original** through the mask, cropped to their boxes, and saved with alpha as `assets/images/fire_station_tree.png` and `fire_station_cloud_1.png` to `_4.png`. Record their crop offsets as constants.
  - **User approval before bundling.** Build the composited base and the layers in the scratchpad first. Show the user the base beside the original, plus the layers, and copy them into `assets/images/` only after the user approves. This follows the brainstorm rule that every image is approved before it is bundled.
  - Add the new files to `WorldAssets` (`fireStationImageAssetPaths`), and to both `sprite_assets_test.dart` assertions.
  - Record every `magick` command used in `art-prompts.md`.
- [ ] **6d. `AmbientSwayComponent`**, in `world_stage_primitives.dart`.
  - It draws one image at a fixed offset, with:
    - an optional rotation about an anchor of `swayRadians × sin(2πt/period + phase)`;
    - an optional horizontal drift of `driftPixels × sin(...)`.
  - Amplitude is multiplied by `(1 − nightness)`, so the scene settles still as Wind-Down deepens, matching the Home Hub's sway stopping in Wind-Down (`home_hub_view.dart:42`).
  - It draws with `fireStationBackdropPaint(nightness)`.
  - Tree: rotation ±0.6° about the trunk base, period 7 s.
  - Clouds: drift ±12 px, periods 10-14 s, with staggered phases.
  - Tests:
    - offset and rotation are 0 when nightness is 1;
    - they are not 0 at nightness 0 after a quarter period.
- [ ] **6e.** Add the layers between `FireStationBackdrop` and `NightSkyComponent`.

## What the stress test changed

- **Cut:**
  - Reduce Motion: chunk 2d and check M8. It was new scope with low value here.
  - The Dig Site and Airplane Sky fade wiring and their backdrop crossfades, which would have been throwaway. The user decided this.
  - Leftovers 1d and 1e, deferred to 04b, along with the host-load criterion SC3.
  - The test churn from forcing `backgroundColor()` night assertions through a fade.
- **Fixed:**
  - **The sky can't fade through `backgroundColor()`** (adversary show-stopper; confirmed in Flame's source). `backgroundColor()` stays a toggle. The fade lives in the tinted PNG and the night layers.
  - **The format criterion SC8 could not pass.** It now checks only new Dart files. Modified files keep their existing format, because the format baseline is dirty.
  - **Paper grain would have been 0×0** in a loose `Stack`. It is now `Positioned.fill`, with a size test.
  - **Two test sites the plan missed.** `sprite_assets_test.dart:228-242` is now handled. `world_stage_primitives_test.dart:25` no longer changes, because the sprite tint API is now additive.
  - **The chunk 6 base no longer swaps the whole approved PNG for Gemini's version.** Only the filled holes come from the plate.
  - **SC7 now checks specific file names.**
- **Added:**
  - Named tuning constants and one batched iPad session.
  - Explicit acceptance of the boolean elements: fires and the Rive truck.
- **Kept against the operator's advice:**
  - Chunk 6, because the user chose it. It is last and gated, and 04a ships complete without it.
  - Chunk 5's 04b and 04c prompts, because the brainstorm put them here so the user can generate art while 04a is built.
- **Corrected the adversary:** it said ImageMagick was not installed; `command -v magick` returned `/opt/homebrew/bin/magick`.
- **Resolved:** no code pauses the game (no `pauseEngine`, `TickerMode` or `Offstage` in `lib`, per the adversary's grep). So a fade started from the Parent Corner runs behind its 45%-opaque overlay. M1 has the parent close the Corner promptly.

## Technical Considerations

- **Architecture.** All fade logic is presentation-only. Controllers don't change: `isSleeping` stays the source of truth, and `lib/controllers/` gets no edits. The Rive port stays the only importer of `rive`.
- **Performance.**
  - The tint is one modulate filter on one image draw.
  - The atmosphere draws about 14 circles and returns early while it is day.
  - The halo blur on the water arc draws only while a stream is showing.
  - The backdrop PNG is decoded once, about 5.6 MB RGBA. The Home Hub's backdrop is the same size.
- **Shared code and out-of-scope Worlds.** All shared API changes are additive: `NightSkyComponent.opacity`, `renderSpriteOrFallback(nightness:)` and `spritePaintFor`. Shape Sorter, Move & Go, Dig Site and Airplane Sky render exactly as today, apart from the paper grain on Dig Site and Airplane Sky.
- **Format baseline.** `dart format` reports pre-existing churn. Format only the files this plan creates, never whole pre-existing files. In modified files, hand-match the surrounding style.
- **Hooks.** Subagents cannot run git writes or formatter auto-fix. The main session commits, and only when the user asks.

## Success Criteria

```success-criteria
GOAL: The Fire Station fades into and out of Wind-Down over about 2.5 s with fireflies and starlight over its approved painted backdrop, with a soft ribbon arc and floating-star celebration; all three sandbox Worlds carry paper grain; Rive slots dispose through one game mixin; the 04b/04c art prompts are written; every playtested interaction is unchanged.

SUCCESS CRITERIA:
- SC1 Analyzer and the full test suite pass, including the new fade, atmosphere, star, sprite-tint, grain, slot-owner, revert and (if chunk 6 lands) sway tests | verify: bash tool/verify.sh
- SC2 New test files exist | verify: test -f test/flame/wind_down_fade_test.dart && test -f test/flame/rive_slot_owner_test.dart && test -f test/ui/paper_grain_overlay_test.dart && test -f test/worlds/world_assets_test.dart
- SC4 No controller changed or added | verify: git diff --quiet main -- lib/controllers/ && test -z "$(git ls-files --others --exclude-standard lib/controllers)"
- SC5 Fire Truck contract moved with unchanged values | verify: (c=lib/ports/rive_actor_contracts.dart; for s in "'assets/rive/fire_truck.riv'" "'FireTruck'" "Size(260, 154)" "'FireTruckMachine'" "'FireTruck Data'" "RivePropertySpec('isSleeping', RivePropertyType.boolean)" "RivePropertySpec('isReacting', RivePropertyType.boolean)" "RivePropertySpec('bounce', RivePropertyType.trigger)"; do grep -qF "$s" "$c" || exit 1; done; test "$(grep -c 'RivePropertySpec(' "$c")" = 3 && ! grep -q "fireTruck" lib/ports/rive_actor_port.dart)
- SC6 rive imports stay in the port | verify: test "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" = "lib/ports/bundled_rive_actor_port.dart"
- SC7 Art prompt file names every 04b/04c asset and the clean plate | verify: (f=.scratch/playbox-phase-3-polish/art-prompts.md; for n in fire_station_backdrop_plate.png dig_site_backdrop.png dig_site_tree.png dig_site_cloud_1.png excavator.png dump_truck.png crane.png dirt_mound.png block_pad.png airplane_sky_backdrop.png airplane_sky_hills_far.png airplane_sky_hills_near.png airplane.png sky_cloud_1.png sky_cloud_2.png sky_star.png sky_ribbon.png; do grep -qF "$n" "$f" || exit 1; done)
- SC8 New Dart files are formatted | verify: files=$({ git diff --name-only --diff-filter=A main -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u); test -n "$files" && fvm dart format --output=none --set-exit-if-changed $files
- M1 Wind-Down fade | verify: manual 1. Fire Station on the iPad, daytime. 2. Parent Corner, Sleep Now, close the Corner at once. 3. The painted scene dims smoothly over about 2.5 s with no hard jump; stars, moon, fireflies and starlight fade in. 4. Stars, moon and starlight sit only in open sky, never on the roof or in the tree. 5. Wake: it fades back the same way. 6. Tune windDownFadeSeconds and fireStationNightTint in the same session if needed.
- M2 Enter asleep | verify: manual 1. Start Wind-Down on the Home Hub. 2. Open the Fire Station. 3. Its first frame is already night (no flash of day).
- M3 Water arc | verify: manual 1. Drag from the truck to a fire. 2. The arc reads as a soft painted ribbon (soft edge, taper, cream highlight), not two hard stroked lines; extinguishing still works.
- M4 Backdrop fit | verify: manual 1. Fire Station by day. 2. The painted scene fills the screen; the truck and flames look correctly proportioned (not squashed); the beacon flash sits on the painted light; water leaves from the painted cab top; the truck stands on the ground in front of the firehouse; each fire spot looks placed (roof, wall, sky, tree, bushes, ground) and none hides under painted detail.
- M5 Floating stars | verify: manual 1. Put out a full wave. 2. Stars drift up slowly and fade; nothing bursts and falls; the water fountain arc still plays.
- M6 Paper grain | verify: manual 1. In Fire Station, Dig Site and Airplane Sky, by day and in Wind-Down, grain is faintly visible over the whole stage, not heavy over the painted Fire Station backdrop, and doesn't read as haze at night. 2. All taps, drags and Dig Site buttons still work. 3. Tune worldGrainOpacity if needed.
- M7 Rive truck snap accepted | verify: manual 1. With fire_truck.riv bundled, Sleep Now. 2. The truck dims at once while the scene fades; accept, or raise it for 04b.
- M9 Sway (only if chunk 6 lands) | verify: manual 1. Fire Station by day. 2. The tree rocks gently about its trunk and the clouds drift; there are no seams, holes or doubled edges at the tree or clouds. 3. During Wind-Down they settle still.

NON-GOALS:
- Dig Site and Airplane Sky art, sprites, Rive slots, .riv files, sky layer and fade wiring (04b, 04c).
- Airplane Sky's skyCelebration change (04c).
- Dig Site chrome restyle (04b).
- Shape Sorter and Move & Go visuals, grain and Wind-Down (ticket 05).
- Any new Rive contract property, including on the Fire Truck.
- Ticket 03 leftovers 1d/1e (04b) and the optional slot simplifications.
- Reduce Motion handling in the Worlds.
- Golden-image tests (user chose iPad checks, 2026-12-09).

VERIFICATION COMMAND: bash .scratch/playbox-phase-3-polish/verify_04a.sh
```

The VERIFICATION COMMAND joins SC1, SC2 and SC4 to SC8 into one script. The first build task creates it with exactly this content, next to the ticket. It is written for the macOS default `/bin/bash` 3.2, so it doesn't use `mapfile`. It uses `if grep ...; then fail` rather than `! grep`, because `set -e` ignores a negated command's failure.

Checked on 2026-12-09:
- `/bin/bash --version` reports `GNU bash, version 3.2.57(1)-release`.
- `/bin/bash -n` exits 0, both on the draft and on this exact block extracted from the final plan.
- The SC8 read loop under `set -euo pipefail`:
  - with empty input, it reaches the explicit `fail` branch and exits 1;
  - with two input lines, it prints `count=2 files=a.dart b.dart` and exits 0.

The one-line `verify:` commands above are wrapped in `( ... )`, so their `exit 1` cannot close an interactive shell. If they ever disagree with the script, the script is the source of truth.

```bash
#!/usr/bin/env bash
# 04a success criteria SC1, SC2, SC4-SC8. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC2 new test files"
for t in test/flame/wind_down_fade_test.dart test/flame/rive_slot_owner_test.dart test/ui/paper_grain_overlay_test.dart test/worlds/world_assets_test.dart; do
  [[ -f "$t" ]] || fail "missing $t"
done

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

echo "04a criteria: all green"
```

Criterion numbers SC3 and M8 are retired, because the stress test cut them. The remaining numbers are unchanged, so review notes stay traceable.

## Success Metrics

- The parent sees Wind-Down settle the Fire Station instead of switching it, and the child keeps playing through it without a jarring flash. Checked through M1 and M2 in one iPad session.
- 04b and 04c start from finished shared pieces: they wire in the fade, the atmosphere, floating stars, `PaperGrainOverlay`, `RiveSlotOwner`, the sprite contain-fit option, and the prompt file. They add no new shared primitive apart from the Dig Site sky layer, plus `AmbientSwayComponent` if chunk 6 moves to 04b.

## Dependencies & Risks

| Risk | Mitigation |
|---|---|
| The visible night look rests on the PNG tint. A modulate filter on an opaque painting may look muddy rather than twilight. | `fireStationNightTint` is tuned in M1. If no tint looks right, add a translucent `duskIndigo` veil through `NightSkyComponent.veilColor`, which already exists (`world_stage_primitives.dart:108`). |
| The Fire Station's letterbox margins don't follow the fade. `FireStationStage.build` doesn't listen to `isSleeping` (`fire_station_stage.dart:94-104`), and Flame doesn't rebuild on a colour change (`game.dart:176-178`). So the margins change only on the next widget build. | On the iPad (4:3, matching the 1366×1024 stage) the margins are close to zero, so this is accepted. |
| Gemini edits often shift the composition, so the clean plate doesn't line up. | The 6b numeric check, and the base keeps the original pixels outside the holes. If it fails, sway moves to 04b. The user can also skip it. |
| Cutting the tree through a difference mask leaves fringe pixels. | The fringe sits over the plate's similar fill. M9 checks for seams. |
| The grain doubles up on the already-textured Fire Station PNG, or reads as haze at night. | `worldGrainOpacity` constant. M6. |
| The fade runs behind the Parent Corner, which is 45% opaque. | M1 closes the Corner at once. Either outcome is acceptable. |

**Depends on:** ticket 03, merged at `52e4ab4`, and ticket 01's pilot assets, which are bundled. Chunk 6 depends on the user's clean-plate PNG.

## References & Research

- Brainstorm: `docs/brainstorm/2026-12-09-worlds-rollout-brainstorm-doc.md`
- Ticket: `.scratch/playbox-phase-3-polish/issues/04-worlds-visual-and-animation-rollout.md`, including the carried-over checklist from ticket 03
- Rive contracts: `docs/rive-contracts.md`
- Slot and port: `lib/flame/rive_actor_slot.dart` and `lib/ports/rive_actor_port.dart`
- Shared primitives: `lib/flame/world_stage_primitives.dart` (`buildStarPath:80`, `NightSkyComponent:103`, `createBurstParticles:184`)
- Home Hub precedents: grain at `lib/ui/home_hub_view.dart:389-397`, sway rules at `:42`
- Flame 1.38.2 source, checked in the pub cache:
  - `game/game.dart:176-178` and `game/game_widget/game_widget.dart:398-401` (`backgroundColor` is read once per build)
  - `game/game_loop.dart:42-46` (ticker `dt`)
  - `particles/computed_particle.dart`, `particles/moving_particle.dart`, `particles/particle.dart:28-39` and `components/mixins/single_child_particle.dart:28-32`
  - `components/core/component.dart`: `isRemoving` at `:210`, `_addChild` at `:698-712`, `_remove` at `:1123-1136`
- Layout overlay check (2026-12-09): the truck, nozzle and six fire-slot boxes, composited onto `fire_station_backdrop.png`, are clear of painted conflicts. The composite is a scratch file, not committed.
- Reviews on 2026-12-09: the user-flow analysis, and the operator and adversary stress test. Their findings are merged above.
