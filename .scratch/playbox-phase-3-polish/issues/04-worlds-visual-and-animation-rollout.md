# 04 — Worlds Visual & Calm Animation Rollout (Fire Station, Dig Site, Airplane Sky)

Status: ready-for-agent
Blocked by: 01, 03

## Goal
Roll out Warm Picture-Book backdrops, illustrated gouache hero sprites, subtle paper grain, calm ambient life, and soft Pok Pok celebrations across all 3 sandbox Worlds while keeping all playtested interactions intact.

## Scope
- **Fire Station:** Wire approved sunlit gouache firehouse backdrop, Fire Truck (Rive slot + Warm Picture-Book fallback), friendly storybook flames, softer painted-ribbon water arc, gentle cloud/tree sway, and soft floating starlight celebration.
- **Dig Site:** Generate & wire warm sunlit hills backdrop, gouache Excavator, Dump Truck, Crane, Dirt Mound, and painted wooden Block Pad with calm ambient dust/sparkle effects and Rive slots.
- **Airplane Sky:** Generate & wire layered sunlit sky/rolling hills parallax backdrop, gouache Airplane (Rive slot + spinning propeller), soft watercolor drifting clouds, warm painted stars & pastel rainbow ribbons, and gentle floating-star celebration.
- Smooth Wind-Down twilight dimming and firefly/starlight sleep atmosphere across all 3 Worlds.
- Wire this ticket's Actors through `RiveActorSlot` (`lib/flame/rive_actor_slot.dart`), following `docs/rive-contracts.md`. Ship a `.riv` only where it beats the sprite.

## Stages

The ticket ships in stages, each with its own plan, build and merge. Brainstorm: `docs/brainstorm/2026-12-09-worlds-rollout-brainstorm-doc.md`. Master plan for 04a: `docs/plan/2026-12-09-feat-worlds-rollout-foundation-plan.md`.

- **04a part 1:** Rive slot leftovers from ticket 03, plus the Gemini art prompts (`.scratch/playbox-phase-3-polish/art-prompts.md`). Plan: `docs/plan/2026-12-09-feat-worlds-rollout-foundation-part-1-plan.md`. **Done:** merged to `main` as `74c7cbf`; the user confirmed the manual checks M10 and M12 on 2026-12-09.
- **04a part 2:** the gradual Wind-Down fade, sleep atmosphere, floating-star celebration, the drawn Fire Station backdrop, the painted water ribbon and the paper grain. Plan: `docs/plan/2026-12-09-feat-worlds-rollout-foundation-part-2-plan.md`. **Done:** merged to `main` as `3200f4b`; the user confirmed the manual checks M1-M7 on 2026-12-09.
- **04a part 3:** Fire Station cloud and tree sway. Plan: `docs/plan/2026-12-09-feat-worlds-rollout-foundation-part-3-plan.md`. **Done:** merged to `main` as `7409006`; the user marked it resolved on 2026-12-10. No result was reported for the manual sway check M9.
- **04b: Dig Site.** Planned in two parts (user decision, 2026-12-10). **Done:** both parts are merged, and the user confirmed the manual checks on 2026-12-10.
  - **Part 1:** vehicle slots, storybook controls, the sprite-box fit and the cleanups. Plan: `docs/plan/2026-12-10-feat-dig-site-vehicle-slots-and-controls-plan.md`. **Done:** merged to `main` as `af190d4`; the user confirmed the manual checks M1 and M2 on 2026-12-10.
  - **Part 2:** the art, painted backdrop, Wind-Down fade, sway and dust. Plan: `docs/plan/2026-12-10-feat-dig-site-painted-world-plan.md`. **Done:** merged to `main` as `5c66b2f`; the user confirmed the manual checks M3-M6 on 2026-12-10. Part 2 also smooths every scaled sprite and backdrop in the three Worlds (user decision, 2026-12-10); its speed on a physical iPad has not been measured.
- **04c: Airplane Sky.** Planned in two parts (user decision, 2026-12-10).
  - **Part 1:** the Rive slot, the sprite fit, the spinning propeller and the floating-star celebration. Plan: `docs/plan/2026-12-10-feat-airplane-sky-slot-and-propeller-plan.md`. **Done:** merged to `main` as `1ee84bc`; the user approved the merge on 2026-12-11. No result was reported for the manual checks M1 and M2.
  - **Part 2:** the art, the painted sky and hills, the painted clouds, stars and ribbons, the Wind-Down fade and the sleep atmosphere. Plan: `docs/plan/2026-12-10-feat-airplane-sky-painted-world-plan.md`. **Built** on `feat/airplane-sky-painted-world` (2026-12-11): the user approved all eight images on the review sheet (M3), and `bash .scratch/playbox-phase-3-polish/verify_04c_part2.sh` passes (SC1-SC6). The manual checks M4 (painted scene, hill seams) and M5 (Wind-Down on the iPad) are still open.

### Before planning 04b

- **No new `.riv` files (user decision, 2026-12-10).** 04b wires the Excavator, Dump Truck and Crane slots, and each slot shows its sprite. The files wait for the Dig Site redesign (`.scratch/playbox-backlog/issues/04-dig-site-redesign.md`), which changes the vehicle actions they bind to. The two ticket 03 leftovers below were deferred to 04b because it would test three new files; the plan checks them against `assets/rive/fire_truck.riv`, or moves them.
- **Plan from:** `docs/brainstorm/2026-12-09-worlds-rollout-brainstorm-doc.md` and `docs/rive-contracts.md`.
- **Art:** the prompts for all eight images are in `.scratch/playbox-phase-3-polish/art-prompts.md`, under "04b: Dig Site". Seven were generated and approved on 2026-12-10, and part 2 copied them into `assets/images/`. The user kept the current `excavator.png` on 2026-12-10, because it is already gouache and matches the Home Hub toy.

### Moved to 04b

- **Done in part 1.** The Dig Site chrome restyle (`docs/plan/2026-12-07-feat-playroom-home-hub-shell-polish-plan.md:261`).
- **Done in part 1.** The sprite-box fit (`docs/plan/2026-12-07-feat-playroom-home-hub-shell-polish-plan.md:260`): the Fire Station truck and flames, which the user deferred from 04a on 2026-12-09, plus the Dig Site's new sprites.
- **Done in part 2.** The Dig Site sky layer, its Wind-Down fade wiring and its sleep atmosphere.
- **Done in part 1.** Ticket 03 leftovers "`_RiveBinding` state machine" and "Port validation" (below).
- **Done in part 1.** Two cleanups from the 04a part 3 review: a shared sprite-loader mixin (`lib/flame/sprite_loader.dart`), and a better home for `nightTintPaint` (`lib/flame/night_tint.dart`).

### Moved to 04c

- **Done in part 1.** The airplane sprite fit.
- **Done in part 2.** Airplane Sky's Wind-Down fade wiring and sleep atmosphere.
- **Done in part 1.** The sway constants and the star-position helper, which the Fire Station and Dig Site games each copied. They are shared in `lib/flame/world_stage_primitives.dart`.

## Carried over from ticket 03 review

These are deferred review items from the ticket 03 build. They touch `lib/flame/rive_actor_slot.dart`, `lib/ports/` and the slot tests, which this ticket extends.

- [x] **Same-frame revert edge case.** If the binding throws in the same frame as the swap, `_revertToFallback` sees `fallback.isMounted` still true while its removal is pending. The removal then goes ahead and neither child shows. Handle `fallback.isRemoving`, or cancel the pending removal, and add a test. The real port validates its accessors first, so this is unlikely today.
- [x] **Slot disposal ownership.** Each game must call `slot.dispose()` from its own `onRemove`, because Flame skips descendant `onRemove` on `GameWidget` disposal. With five more slots, add a game mixin that tracks and disposes its slots, or a re-entry dispose test for each wired Actor.
- [x] **Contract catalog.** Move `RiveActorContract.fireTruck` and the new contracts out of `lib/ports/rive_actor_port.dart` into their own catalog file, so the port file keeps only the types.
- [x] **`_RiveBinding` state machine.** → 04b part 1. It keeps a `_stateMachine` field beside `_resources.stateMachine`. Keep a single source of truth.
- [ ] **Slot simplifications** (optional): skipped.
  - fold `RiveEnumSync` into a string sync;
  - drop `prepareFallback` if the revert path doesn't need a pre-warmed sprite;
  - replace the `Future.wait` result cast in `_load`;
  - use one try/catch around binding dispose;
  - replace the `throw AssertionError` in `_syncsMatchContract` with per-sync `assert`s;
  - default `NoRiveActorPort` only at the ends of the widget chain.
- [x] **Port validation.** → 04b part 1. `_hasProperties` and `_RiveBinding.tryCreate` both check properties. Keep one pass.
- [x] **Slot test polish:**
  - replace the real-time delays in `_settle` with awaited futures;
  - cover a throwing `binding.dispose` and add a direct `NoRiveActorPort` test;
  - split the `isSleeping`/`isReacting` flow test into reacting and sleeping tests;
  - give the fake ports in `fire_station_flow_test.dart` a distinct asset path, so their `showing Rive` log lines can't be mistaken for real-runtime evidence. **Dropped:** the log line uses `contract.assetPath` and `FireStationGame` hard-codes the contract, so this would need a test-only seam in production code; real-runtime evidence comes from the device route (`docs/rive-contracts.md` step 4), never from test logs.
