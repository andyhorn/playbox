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

## Carried over from ticket 03 review

These are deferred review items from the ticket 03 build. They touch `lib/flame/rive_actor_slot.dart`, `lib/ports/` and the slot tests, which this ticket extends.

- [ ] **Same-frame revert edge case.** If the binding throws in the same frame as the swap, `_revertToFallback` sees `fallback.isMounted` still true while its removal is pending. The removal then goes ahead and neither child shows. Handle `fallback.isRemoving`, or cancel the pending removal, and add a test. The real port validates its accessors first, so this is unlikely today.
- [ ] **Slot disposal ownership.** Each game must call `slot.dispose()` from its own `onRemove`, because Flame skips descendant `onRemove` on `GameWidget` disposal. With five more slots, add a game mixin that tracks and disposes its slots, or a re-entry dispose test for each wired Actor.
- [ ] **Contract catalog.** Move `RiveActorContract.fireTruck` and the new contracts out of `lib/ports/rive_actor_port.dart` into their own catalog file, so the port file keeps only the types.
- [ ] **`_RiveBinding` state machine.** It keeps a `_stateMachine` field beside `_resources.stateMachine`. Keep a single source of truth.
- [ ] **Slot simplifications** (optional):
  - fold `RiveEnumSync` into a string sync;
  - drop `prepareFallback` if the revert path doesn't need a pre-warmed sprite;
  - replace the `Future.wait` result cast in `_load`;
  - use one try/catch around binding dispose;
  - replace the `throw AssertionError` in `_syncsMatchContract` with per-sync `assert`s;
  - default `NoRiveActorPort` only at the ends of the widget chain.
- [ ] **Port validation.** `_hasProperties` and `_RiveBinding.tryCreate` both check properties. Keep one pass.
- [ ] **Slot test polish:**
  - replace the real-time delays in `_settle` with awaited futures;
  - cover a throwing `binding.dispose` and add a direct `NoRiveActorPort` test;
  - split the `isSleeping`/`isReacting` flow test into reacting and sleeping tests;
  - give the fake ports in `fire_station_flow_test.dart` a distinct asset path, so their `showing Rive` log lines can't be mistaken for real-runtime evidence.
