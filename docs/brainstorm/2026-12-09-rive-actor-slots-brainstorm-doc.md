---
date: 2026-12-09
topic: rive-actor-slots
---

# Pluggable Rive Actor Slots with Flame Fallback (Phase 3, ticket 03)

## What We're Building

A reusable Flame `RiveActorSlot` component. It sits where an Actor's component sits today. When it loads, it looks for `assets/rive/<actor>.riv`:

- **File present and valid:** the slot shows the Rive artboard through `flame_rive`'s `RiveComponent`. Each frame, it pushes the Actor's current state from its controller into the file's bound view model.
- **File absent or failing:** the slot shows today's component unchanged. That is a PNG sprite for the five vehicles, and procedural canvas drawing for the Move & Go runner.

Ticket 03 delivers the following. Source: `.scratch/playbox-phase-3-polish/issues/03-rive-actor-contracts-and-fallback-architecture.md`.

- The slot, with a loader port and a binding seam.
- `docs/rive-contracts.md`, covering all six Actors: fire truck, excavator, dump truck, crane, airplane and Move & Go runner.
- A wiring of the **Fire Truck only** in Fire Station.
- One proof file, `assets/rive/fire_truck.riv`, built with the OpenRive tools. It proves the pipeline end to end.

The other five Actors stay on today's components. Tickets 04 and 05 wire their slots. They add a `.riv` file only where the Rive version looks better than the sprite.

## Why This Approach

Three options were considered:

- **A. `RiveActorSlot` wrapper component (chosen).** It applies one fallback rule everywhere. Per-Actor work is a small table that maps state to properties. Today's components are kept untouched as the fallback child. Tests fake the loader and the binding.
- **B. Each game decides at load time.** Rejected. The choice and the effect forwarding (`playBounce()` and similar) would be repeated in five games, and the ticket explicitly asks for a reusable slot.
- **C. A Flutter `RiveWidget` overlay over the `GameWidget`.** Rejected. It conflicts with `docs/adr/0001-flame-play-canvas.md`, under which Flame owns the play canvas, and it would put Actors out of step with the camera and hit-testing.

A also fits the existing state flow. Controllers hold the state. Components poll controller getters in `update` and `render`, and games forward controller `effects` events to component methods. One example is `FireStationEffectType.fireTruckBounce` → `FireTruckComponent.playBounce()`, in `lib/flame/fire_station_game.dart`. The slot slots into that flow: it reads the same getters and receives the same effect calls.

## Key Decisions

- **We make the `.riv` files with the OpenRive tools, not an artist.** Because a file is coming now, the `rive` / `flame_rive` dependency is added in 03 rather than deferred.
  - **This overrides the recommendation.** The recommendation was to ship only the contract, the seam and the fallback in 03, and to add the dependency when a real `.riv` arrived. The user chose to build the files now.
  - **The accepted risk:** the native `rive_native` dependency lands in 03 for a single proof file. That brings a build-time download of prebuilt libraries and unknowns about whether the test host can run it. On top of that, OpenRive-built art may not beat the gouache sprites.
  - **Mitigations:** Open Questions 1-3 gate the dependency before any slot code is written, and tickets 04 and 05 decide per Actor whether a Rive version ships.
- **03 builds one proof file, `fire_truck.riv`, not all six.** Hand-built vector art may look plainer than the painted gouache sprites. OpenRive offers shapes and paths; whether it can import a PNG is unconfirmed. Tickets 04 and 05 decide per Actor whether a Rive version beats the sprite.
- **The contract uses view-model data binding, not state-machine inputs.**
  - Rive's current Flutter docs bind a `ViewModelInstance` to the state machine with `stateMachine.bindViewModelInstance(vmi)`. Source: Context7 `/rive-app/rive-docs`, `runtimes/flutter/data-binding.mdx`.
  - The `flame_rive` 1.11.2 example does the same, using `ViewModelInstanceNumber` properties. Source: `example/lib/main.dart` in the pub.dev archive.
  - The OpenRive tooling describes inputs as deprecated.
  - So ticket 03's "boolean/trigger inputs" wording changes to "view-model boolean, number, enum and trigger properties". The runner's 13 poses become one property rather than 13 booleans.
- **Files load with `Factory.flutter`.** `RiveComponent` draws through `Renderer.make(canvas)` into Flame's canvas, and the `flame_rive` example uses `File.asset(..., riveFactory: Factory.flutter)`. The contract doc must state that authors are limited to features the Flutter renderer supports. Rive's docs (https://rive.app/docs/runtimes/flutter/flutter and https://rive.app/docs/feature-support) say Vector Feathering is available only with `Factory.rive` and that Layer Masks need the Rive renderer, so authors must avoid both.
- **Contracts cover only the state the controllers expose today.** Each Actor's entry in `docs/rive-contracts.md` still states its artboard name and size, its state-machine name, and its view-model name, as the ticket requires. Tickets 04 and 05 add properties when they need them, such as the airplane propeller from 04. The candidate properties come from the current code:
  - **All Actors:** `isSleeping` (boolean) and a `bounce` trigger.
  - **Fire Truck:** adds `isReacting` (boolean, from `FireStationController.isTruckReacting`). Water spraying is a world-level particle arc, not truck state.
  - **Excavator, Dump Truck, Crane:** one slot per vehicle, inside `ConstructionVehicleComponent` (`lib/flame/construction_game.dart:438`), which shows the active vehicle. Each also gets:
    - `facingRight` (boolean)
    - `isDriving` (boolean)
    - **Excavator:** a scoop trigger.
    - **Dump Truck:** `isLoaded` and `isTipping` (booleans).
    - **Crane:** `stackHeight` (number) and `isReacting` (boolean). There is no Crane-specific getter: `isReacting` maps from the shared `ConstructionController.isReacting` (`lib/controllers/construction_controller.dart:207`) and applies only while the Crane is the active vehicle.
  - **Airplane:** `pitch` (number), a barrel-roll trigger and `isCelebrating` (boolean).
  - **Runner:** `pose` (an enum or number mapped from `RunnerPose`, 13 values, in `lib/controllers/move_and_go_controller.dart:83`) and `reactionProgress` (number).
- **Triggers fire on the rising edge.** Controller events, such as an effect event or a `false` → `true` transition, fire a trigger once. They are not re-fired every frame.
- **Name: "Actor".** Add an **Actor** entry to `GLOSSARY.md`: "any animated hero figure that can have a Rive slot — the World Toys plus the Move & Go runner". Code names follow the ticket (`RiveActorSlot`). This is needed because "Toy" excludes the runner, which belongs to an Activity.
- **Tests use fakes only.** No `.riv` file is loaded in `flutter test`.
  - A loader port, matching the `AudioPort` / `_FakeAudioPort` convention, and a binding interface let unit and widget tests check two things:
    1. The fallback child is used when the file is absent or fails to load.
    2. Controller state is forwarded to the binding, including triggers firing once.
  - The real `fire_truck.riv` is checked manually and on the iPad.
  - The user chose this over a host smoke test. The accepted risk is that a mismatch between the real file and the contract is not caught by `tool/verify.sh`.
- **Assets:** `pubspec.yaml` lists `assets/rive/`. That directory exists because it contains `fire_truck.riv`. `test/ui/sprite_assets_test.dart` keeps requiring only PNG sprites; `.riv` files are optional by design.
- **Offline:** files load only through `File.asset` from the bundle. No URL or CDN loading is used.

## Open Questions

These are for planning. Each must be verified, not assumed.

1. **Compatibility, as a first gate.** The current versions on pub.dev, checked on 2026-12-09:
   - `rive` 0.14.11 needs Flutter >=3.28 and pins `rive_native` 0.1.11.
   - `flame_rive` 1.11.2 needs `flame ^1.38.0`, `rive ^0.14.6` and Flutter >=3.41.
   - Prereleases also exist: `rive` 0.15.0-dev.5, `flame_rive` 2.0.0-dev.1 and `rive_native` 0.2.0-dev.5. Planning should deliberately pin the stable versions.

   That is compatible on paper with Flutter 3.47.8 and Flame 1.38.2, but no build has run yet. The plan's first step should be a throwaway step: `pub get`, `analyze`, the full test suite, and an iOS release build to the iPad.
2. **Build-time network.**
   - `rive_native` downloads prebuilt native libraries during the build. It depends on `http`, and the rive-flutter README describes the setup script.
   - Confirm that this happens only at build time and is cached afterwards, and that the app makes zero network calls at runtime.
   - Decide whether to build `rive_native` from source (`--build`) instead of downloading. This is probably unnecessary.
3. **Can `flutter test` run without the native library?** Code that imports `rive` but never calls `RiveNative.init()` or `File.asset` may still fail when the library is missing. This is unconfirmed. If it fails, the real loader must sit behind the port so that test code never imports `rive` transitively.
4. **`RiveNative.init()`.** Where it runs (`main` before `runApp`, as the `flame_rive` example does), and what happens on failure: every slot should fall back. Rive's docs say init-failure reporting arrives in `rive` 0.15.0, so a 0.14.11 pin needs its own way to detect a failed init.
5. **How presence is detected.** Either check `AssetManifest` for the path, or attempt `File.asset` and catch failures. Check the current API with Context7 during planning. Either way, a file that loads but lacks a required view-model property should also fall back.
6. **What shows while the file loads.** Load is async. The likely choice is to show the fallback child until Rive is ready, then swap, to avoid a blank frame or a flash.
7. **The Wind-Down look.** Sprites dim through `WorldAssets.spritePaint(sleeping:)`. Decide whether the Rive file handles dimming itself through `isSleeping` (preferred, and documented in the contract), or whether the slot applies a paint.
8. **Hit-testing and size.** `FireTruckComponent` sizes from `controller.truckSize` with anchor center. The slot must keep the same position, size and tap area, so that Fire Station's taps and `integration_test/ipad_walkthrough_test.dart` are unchanged.
9. **OpenRive output vs. the runtime.** Confirm that a file exported by OpenRive (`export_riv`) loads in `rive` 0.14.11 with `Factory.flutter` and that its view model binds. Check this on the iPad, since host tests won't load it.
10. **Ticket and spec amendments.** Amend ticket 03's scope, including the inputs → data-binding wording and "wire Fire Truck only". Point tickets 04 and 05 at the slot. Update `.scratch/playbox-phase-3-polish/spec.md:39`, which still says "boolean/trigger inputs" (`isSleeping`, action triggers, pose states).
