---
title: "feat: Rive actor slots with Flame fallback, wired for the Fire Truck"
type: feat
date: 2026-12-09
---

## feat: Rive actor slots with Flame fallback, wired for the Fire Truck - Standard

## Overview

This plan adds a reusable Flame `RiveActorSlot`. The slot shows an Actor from `assets/rive/<actor>.riv` when that file loads and binds. Otherwise it shows today's component unchanged. The plan also does four more things:

- It writes `docs/rive-contracts.md` for all six Actors.
- It wires the slot for the **Fire Truck only**.
- It ships one OpenRive-built proof file, `assets/rive/fire_truck.riv`.
- It amends ticket 03 and the Phase 3 spec to use data-binding wording.

**Source:** `docs/brainstorm/2026-12-09-rive-actor-slots-brainstorm-doc.md`, commit `f84db3b`.
**Ticket:** `.scratch/playbox-phase-3-polish/issues/03-rive-actor-contracts-and-fallback-architecture.md`.
**Branch:** `feat/phase-3-rive-actor-slots`. There is no git remote, so the merge is local.

### Decisions carried from the brainstorm

- **Approach A:** a `RiveActorSlot` wrapper component. B (each game decides) and C (a Flutter overlay) were rejected.
- **Authoring:** OpenRive builds the files. This overrides the recommendation to defer the dependency. The accepted risk is that the native `rive_native` dependency arrives for one proof file. Task 0 gates it.
- **Data binding:** the contract uses view-model properties, not state-machine inputs.
- **Renderer:** files load with `Factory.flutter`, so authors must avoid feathering and layer masks.
- **Tests:** tests use fakes only. The real file is checked on the iPad, with `inspect_riv` as a name check. The accepted risk is that a mismatch between the file and the contract is not caught by `tool/verify.sh`.

### Decisions made during planning (user-confirmed 2026-12-09)

| # | Question | Answer |
|---|---|---|
| P1 | How to check "zero runtime network calls" | A grep shows that `lib/` has no URL, path or `http` loaders, plus a manual run on the iPad with Wi-Fi off. |
| P2 | Where the Fire Truck bounce lives in Rive mode | **The Rive file owns it.** In Rive mode the slot only fires the `bounce` trigger, and the file animates the whole squash. In fallback mode, `FireTruckComponent.playBounce()` keeps its Flame `ScaleEffect`. This **overrides the recommendation** to keep the Flame squash on the slot in both modes. **Accepted risk:** the bounce looks different between the two modes, and only the iPad check covers the file's squash. |

## Problem Statement / Motivation

Phase 3 wants richer hero animation than PNG sprites can give, without making the app depend on files that may not exist yet. Today each game builds its Actor component directly, for example `FireStationGame` at `lib/flame/fire_station_game.dart:71`, so there is no seam where a Rive file could plug in.

Tickets 04 and 05 need one shared rule for the five remaining Actors: use the file if it is present and valid, otherwise the current component. Without it, each game would grow its own loading and fallback code.

## Proposed Solution

### Architecture

```text
main.dart ── BundledRiveActorPort.create()      (the only code that touches rive)
   │            └─ RiveNative.init() false or throws → NoRiveActorPort
   ▼
PlayboxApp(riveActors:) → WorldStageView → WorldStageRouter → FireStationStage → FireStationGame
                                                                   │
                                              RiveActorSlot<FireTruckComponent>
                                              ├─ fallback: FireTruckComponent (shown first)
                                              └─ after load: port's PositionComponent + RiveActorBinding
```

**Rule 1: `rive` stays out of everything except one file.** `lib/ports/bundled_rive_actor_port.dart` is the only file that imports `package:rive` or `package:flame_rive`. The port returns plain Flame and Dart types. So the slot, the games, `PlayboxApp` and every unit or widget test never import `rive`. That resolves brainstorm Open Question 3 for `flutter test` by construction. `integration_test/ipad_walkthrough_test.dart` imports `lib/main.dart`, so it does compile `rive`. Task 0 checks it.

**Rule 2: the default is "absent".** `PlayboxApp`, `WorldStageView`, `WorldStageRouter`, `FireStationStage` and `FireStationGame` each take an optional `RiveActorPort riveActors` that defaults to `const NoRiveActorPort()`. This mirrors `SilentAudioPort` (`lib/ports/audio_port.dart:120`). The 12 existing `PlayboxApp(` call sites in `test/` don't change. The `PlayboxApp` constructor (`playbox_app.dart:22`) gains the optional parameter, `lib/main.dart` passes the real port, and the new Fire Station flow tests pass a fake.

### Brainstorm open questions, resolved

| # | Question | Resolution |
|---|---|---|
| 1 | Compatibility | Task 0 is the gate. It pins `rive: 0.14.11` and `flame_rive: 1.11.2` exactly, then runs `pub get`, analyze, the tests, the walkthrough on the host, and an iOS release build to the iPad. |
| 2 | Build-time network | Task 0 records what `pub get` and the first iOS build download. Building `rive_native` from source (`--build`) is not used, and the prebuilt download is accepted. At runtime only `File.asset` is used. Criterion SC-11 checks this with a grep, and SC-15 with a Wi-Fi-off run. |
| 3 | `flutter test` without the native library | Avoided by Rule 1. Task 0 still runs the whole suite after adding the dependency, because a package build hook could fail even if nothing imports `rive`. |
| 4 | `RiveNative.init()` | It is called once, in `BundledRiveActorPort.create()` from `main` before `runApp`. The Rive docs say it returns a `bool` on 0.14.x (Context7 `/rive-app/rive-docs`, `runtimes/flutter/flutter.mdx`: "In `0.14.x`, `RiveNative.init()` returns a `bool`"). `false` or a throw returns `NoRiveActorPort`, so every slot falls back. Task 0 confirms the 0.14.11 signature from the package source. |
| 5 | Presence detection | `File.asset` in a try/catch. A missing asset throws or returns `null`, and either one gives `null` from `load`. No `AssetManifest` check is needed. After loading, `load` checks the artboard, state machine, view model and every required property. Any miss disposes what was loaded and returns `null`. |
| 6 | What shows during load | The fallback is added in the slot's constructor, so it shows from the first frame. It is swapped out only after `load` returns a handle. |
| 7 | Wind-Down look | The file owns it. `isSleeping` drives the dimming and the sleep cue. The slot applies no paint in Rive mode. |
| 8 | Hit-testing and size | Taps go through `controller.isTruckHit` (`fire_station_game.dart:107`), not through the component tree, so the slot cannot change the tap area. The slot takes the truck's world position, size (260×154) and `Anchor.center`. The walkthrough's Fire Station taps stay as they are. |
| 9 | OpenRive output in rive 0.14.11 | Task 0 step 4 builds a minimal OpenRive file and loads it on the iPad before any slot code is written. |
| 10 | Ticket and spec wording | Task 4. |

### Task 0: Compatibility gate (main session, before any slot code)

This task needs the iPad, the OpenRive tools and judgment, so it stays in the main session. Spike code in `lib/main.dart` is reverted at the end. Only the pinned dependencies, the lockfile and the asset entry are kept.

1. **Add the pins.** Add `rive: 0.14.11` and `flame_rive: 1.11.2` to `pubspec.yaml` `dependencies`, with no carets. `rive` is listed directly because the bundled port imports it. Run `fvm flutter pub get`, and record whether it downloaded native libraries. Check `rive_native`'s iOS minimum (its podspec) against the project's 15.0 target (`ios/Runner.xcodeproj/project.pbxproj:461`).
2. **Host suite.** Run `bash tool/verify.sh` before and after adding the pins, and record both pass counts. The counts must match, with analyze clean.
3. **Host walkthrough with init.** Temporarily make `main` call `RiveNative.init()` inside a try/catch and `debugPrint` the result. Then run `fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart`. Record whether init returns `true`, returns `false` or throws on the host. The walkthrough must pass either way. If it needs `dart run rive_native:setup --platform macos`, record that and add it to the verification command.
4. **OpenRive smoke file.** With the OpenRive tools, create a project with:
   - one artboard `FireTruck` at 260×154
   - one state machine `FireTruckMachine`
   - a view model with one boolean, `isSleeping` (OpenRive names it `FireTruck Data`; see Gate results)

   Export it with `export_riv` to `assets/rive/fire_truck.riv`, then add `assets/rive/` to the `pubspec.yaml` `assets` list. The file must exist first, because Flutter errors when a listed asset directory is missing. Spike code in `main` loads the file with `File.asset(..., riveFactory: Factory.flutter)`, binds the view model, toggles `isSleeping` and prints each step. It also loads a missing path, `assets/rive/missing.riv`, and records whether `File.asset` throws or returns `null`. The adversary could not confirm which one happens. The port handles both, but the result goes into Gate results.
5. **Confirm the Dart API names.** Use `read_package_uris` on `package:rive` to confirm the Dart names of:
   - the view-model property accessors (boolean, number, enum, trigger)
   - the artboard-by-name and state-machine-by-name lookups, and `StateMachine.advanceAndApply` (which `binding.apply()` uses)
   - `viewModelByName`
   - `createDefaultInstance`
   - `bindViewModelInstance`
   - the dispose methods

   The Context7 list was for the web runtime, so it doesn't count.
6. **iPad.** Run `fvm flutter build ios --release --no-codesign` once to prove the pods integrate. Then, over USB, run `fvm flutter run --profile -d 00008120-0014750E023B601E` and check the printed load, bind and toggle results. Review the `ios/Podfile.lock` change. It is committed with the pins.
7. **Record and decide.** Append a `## Gate results` section to this plan with each result.
   - **Go:** every step passed.
   - **No-go:** `pub get`, the host suite, the walkthrough, the iOS build or the OpenRive load fails and cannot be fixed within the gate. Stop and report to the user. The fallback offer is the original recommendation: ship the slot, the port, `NoRiveActorPort` and the contracts without the `rive` dependency, and defer the proof file.
8. **Revert the spike.** Run `git checkout -- lib/main.dart`. The smoke `.riv` is the starting point that Task 3 builds on.
   - **If Task 0 stalls partway**, return the branch to clean with `git checkout -- lib/main.dart pubspec.yaml pubspec.lock ios/Podfile.lock` and remove `assets/rive/`. Nothing else has changed by then.

### Task 1: Port and slot (`builder`, main worktree)

**Files:**
- `lib/ports/rive_actor_port.dart` (new, rive-free)
- `lib/flame/rive_actor_slot.dart` (new, rive-free)
- `test/flame/rive_actor_slot_test.dart` (new)

**`lib/ports/rive_actor_port.dart`:**

```dart
enum RivePropertyType { boolean, number, string, trigger }

/// One view-model property the file must expose.
class RivePropertySpec { const RivePropertySpec(this.name, this.type); final String name; final RivePropertyType type; }

/// What an Actor's .riv must contain; mirrors docs/rive-contracts.md.
class RiveActorContract {
  const RiveActorContract({required this.assetPath, required this.artboard,
    required this.artboardSize, required this.stateMachine, required this.viewModel,
    required this.properties});
  // fields…
  static const fireTruck = RiveActorContract(
    assetPath: 'assets/rive/fire_truck.riv', artboard: 'FireTruck',
    artboardSize: Size(260, 154), stateMachine: 'FireTruckMachine', viewModel: 'FireTruck Data',
    properties: [RivePropertySpec('isSleeping', RivePropertyType.boolean), RivePropertySpec('isReacting', RivePropertyType.boolean),
                 RivePropertySpec('bounce', RivePropertyType.trigger)]);
}

abstract interface class RiveActorBinding {
  void setBool(String name, bool value);
  void setNumber(String name, double value);
  void setString(String name, String value);
  void fire(String trigger);
  /// Applies pushed values now (the real port runs advanceAndApply(0)).
  void apply();
  void dispose();
}

class LoadedRiveActor { const LoadedRiveActor(this.component, this.binding);
  final PositionComponent component; final RiveActorBinding binding; }

abstract interface class RiveActorPort {
  /// Returns null when the file is absent, fails to load, or breaks [contract].
  Future<LoadedRiveActor?> load(RiveActorContract contract);
}

class NoRiveActorPort implements RiveActorPort { const NoRiveActorPort();
  @override Future<LoadedRiveActor?> load(RiveActorContract contract) async => null; }
```

Only the Fire Truck contract is in code. The other five are in `docs/rive-contracts.md`, and tickets 04 and 05 add them to the code when they wire those slots.

**`lib/flame/rive_actor_slot.dart`:**

```dart
/// A state value pushed to the bound view model every update.
sealed class RiveSync { … }
class RiveBoolSync   extends RiveSync { RiveBoolSync(this.name, this.read); final bool Function() read; }
class RiveNumberSync extends RiveSync { … double Function() read; }
/// Pushes a Dart enum as its `.name` into a string property (OpenRive has no enum properties).
class RiveEnumSync<E extends Enum> extends RiveSync { … E Function() read; }
/// Fires [name] once on each false→true change of [read].
class RiveRisingTriggerSync extends RiveSync { … bool Function() read; }

class RiveActorSlot<T extends PositionComponent> extends PositionComponent {
  RiveActorSlot({required RiveActorPort port, required RiveActorContract contract,
    required this.fallback, required List<RiveSync> syncs,
    required super.position, required super.size})
    : super(anchor: Anchor.center) {
    fallback..anchor = Anchor.center..position = size / 2;
    add(fallback);                       // in the constructor, so it shows on frame one
  }
  final T fallback;
  bool get isShowingRive;
  /// In Rive mode fires [trigger]; in fallback mode calls [orElse] with [fallback].
  void fireTrigger(String trigger, {void Function(T fallback)? orElse});
  // onLoad: unawaited load and, in parallel, the fallback's sprite load when
  //   it has one (BundledSprite drops a sprite that decodes after removal,
  //   padded_hitbox.dart:45, so the swap waits for it). The slot takes an
  //   optional `Future<void> Function()? prepareFallback` for that, and Fire
  //   Station passes `fallback.ensureSpriteLoaded`.
  //   On handle → if _disposed, dispose the handle; else remove fallback,
  //   push every sync once, seed each rising trigger's previous value from the
  //   current state, call binding.apply() (the real port runs
  //   stateMachine.advanceAndApply(0), since Rive applies values only when it
  //   advances), THEN add handle.component (size = this.size, local origin).
  //   So the first Rive frame already shows sleep/reacting state.
  // A throw from port.load counts as null.
  // update: if Rive, push each sync only when its value changed since the last
  //   push; rising triggers keep the previous value.
  //   Every binding call is wrapped. A throw stops all further binding calls,
  //   removes handle.component and re-adds the fallback, and stays in fallback
  //   mode for the rest of the slot's life. binding.dispose() runs only in a
  //   later update, once handle.component is no longer mounted, so the native
  //   artboard is never freed while it can still render.
  /// Releases native resources; idempotent. Sets _disposed so a late load is
  /// disposed on arrival. Games must call it from their own onRemove, because
  /// Flame does not call onRemove on a game's descendants when its GameWidget
  /// is disposed (see Technical Considerations: Lifecycle).
  void dispose();
  // onRemove: dispose().
}
```

The fallback stays anchored at its center inside the slot, so its own `playBounce()` `ScaleEffect` still squashes around the center (decision P2).

**Tests** (`test/flame/rive_actor_slot_test.dart`). They use `_FakeRiveActorPort` (a `Completer`, a null result or a throw) and `_FakeRiveActorBinding` (records calls), mounted in a plain `FlameGame` the way `test/flame/world_stage_primitives_test.dart` does it:
- `'shows the fallback when the port has no file'`
- `'shows the fallback when the port throws'`
- `'shows the fallback until the load completes, then swaps to the Rive component'`
- `'Rive component fills the slot at the same size'`
- `'pushes bool, number and enum syncs to the binding only when they change'`
- `'rising trigger fires once per false-to-true change and not on the first frame'`
- `'fireTrigger uses the binding in Rive mode and orElse in fallback mode'`
- `'disposes a load that finishes after the slot was disposed'`
- `'disposes the binding when the slot is removed'`
- `'pushes and applies the current state before adding the Rive component'`
- `'reverts to the fallback when the binding throws'`: the Rive component is unmounted before `dispose` is called, and the re-added fallback `hasSprite`.

**Verify:** `bash tool/verify.sh`.

### Task 2: Fire Station wiring and the real port (`builder`, main worktree, after Task 1)

**Files:**
- `lib/flame/fire_station_game.dart`
- `lib/ui/fire_station_stage.dart`
- `lib/ui/world_stage_view.dart`
- `lib/ui/playbox_app.dart`
- `lib/main.dart`
- `lib/ports/bundled_rive_actor_port.dart` (new; the only `rive` importer)
- `test/ui/fire_station_flow_test.dart`
- `test/ui/world_stage_view_test.dart`
- `test/ui/sprite_assets_test.dart`
- `ios/Podfile.lock` (already changed in Task 0, reviewed there)

**Steps:**

1. **`FireTruckComponent`** (`fire_station_game.dart:244`). The constructor stops setting a world position. It keeps `Anchor.center` and the size from `controller.truckSize`, and the slot places it. Rendering, the beacon flash, the sleep cue and `playBounce()` are unchanged.
2. **`FireStationGame`.** Add `RiveActorPort riveActors = const NoRiveActorPort()`.
   - Build `_truckSlot = RiveActorSlot<FireTruckComponent>(...)` with:
     - `position: controller.truckPosition.toVector2()` (an `Offset` to a `Vector2`)
     - `size: controller.truckSize.toVector2()` (a `Size` to a `Vector2`)
     - `contract: RiveActorContract.fireTruck`
     - syncs `RiveBoolSync('isSleeping', () => controller.isSleeping)` and `RiveBoolSync('isReacting', () => controller.isTruckReacting)`
   - Add `_truckSlot` to `world` where `_truckComponent` is added today (`:86`). `preloadSprites()` keeps calling `_truckSlot.fallback.ensureSpriteLoaded()`.
   - `fireTruckBounce` (`:188-189`) becomes `_truckSlot.fireTrigger('bounce', orElse: (truck) => truck.playBounce())`.
   - Expose `@visibleForTesting RiveActorSlot<FireTruckComponent> get truckSlot`.
   - `FireStationGame.onRemove` (`:236-240`) calls `_truckSlot?.dispose()`. Declare `_truckSlot` as nullable, not `late`, so `onRemove` stays null-safe like `_effectsSubscription?.cancel()` if the game is removed before `onLoad` ran. Flame runs the game's own `onRemove` when the `GameWidget` is disposed, but not its descendants' (see Lifecycle).
3. **Plumbing.** Add an optional `riveActors` parameter, defaulting to `const NoRiveActorPort()`, to `FireStationStage`, `WorldStageRouter` (`world_stage_view.dart:70`, which builds `FireStationStage` at `:95`), `WorldStageView` and `PlayboxApp`, and pass it down through every hop. A missed hop would quietly default to absent. The `PlayboxApp`-level fake test catches that. Add it to `FireStationStage.didUpdateWidget`'s rebuild check (`fire_station_stage.dart:56-60`). `PlayboxApp.didUpdateWidget` (`playbox_app.dart:131`) needs no change, since it only passes the port down and the stage owns the rebuild.
   - `isReacting` stays a plain `RiveBoolSync`, never a rising trigger. `bounce` fires only from the `fireTruckBounce` event, so one truck tap gives exactly one bounce (the tap raises both, at `fire_station_controller.dart:384-395`).
4. **`lib/ports/bundled_rive_actor_port.dart`.**
   - `static Future<RiveActorPort> create()` wraps `RiveNative.init()` in a try/catch with a 3-second `timeout`. A `false` result, a throw or a timeout returns `const NoRiveActorPort()`, so a hung init can never block `runApp`. Inside the same try, after `init` returns `true`, it reads `Factory.flutter` once as a probe, because the gate showed `init()` returns `true` even when the native library is missing. This is a secondary guard. It cannot catch the asynchronous `Font.initialize` error on a host without the library (see Gate results).
   - Every fallback path `debugPrint`s its reason (init failed, asset missing, artboard, state machine, view model or property missing or of the wrong type), so a silent fallback on the iPad shows in the `flutter run` log.
   - `load` steps:
     1. `File.asset(contract.assetPath, riveFactory: Factory.flutter)`
     2. the artboard by name, the state machine by name and `viewModelByName`
     3. `createDefaultInstance`
     4. check every `RivePropertySpec` exists with its type
     5. `bindViewModelInstance`
     6. return `LoadedRiveActor(RiveComponent(artboard:, stateMachine:, size: contract.artboardSize.toVector2()), binding)`. `RiveComponent.size` takes a `Vector2`, while the contract stores a `dart:ui` `Size`.

     Any throw or miss disposes the loaded objects and returns `null`. Use the API names confirmed in Task 0 step 5.
   - The binding adapter maps `setBool`, `setNumber`, `setString` and `fire` onto the `boolean`, `number`, `string` and `trigger` property objects. `dispose` disposes the instance, the state machine, the artboard and the file.
   - Doc comments on every public member. The real port is not unit-tested (accepted risk), and Task 5 checks it on the iPad.
5. **`main.dart`.** `final riveActors = await BundledRiveActorPort.create();` runs before `runApp`, and its result is passed to `PlayboxApp`.
6. **Tests.**
   - `test/ui/sprite_assets_test.dart:130-136`: the truck lookup goes through the `RiveActorSlot` in `world.children`, then its `fallback`. The `hasSprite` assertion stays.
   - `test/ui/world_stage_view_test.dart:117`: expect one `RiveActorSlot<FireTruckComponent>` in `world.children` whose `fallback` is a `FireTruckComponent`.
   - `test/ui/fire_station_flow_test.dart`: the lookups at `:112`, `:124`, `:168` and `:222` go through `game.truckSlot.fallback`. Their assertions don't change.
   - New tests in `fire_station_flow_test.dart` use a `_FakeRiveActorPort` that is passed through `PlayboxApp(riveActors:)`, so the plumbing is tested too:
     - `'fire truck uses the sprite fallback when no Rive file is present'`: this includes `truckSlot.fallback.absoluteCenter` equals `controller.truckPosition`, so the wrap causes no double offset
     - `'Rive fire truck receives isSleeping and isReacting'`: this includes Wind-Down turning on while the truck reacts, so `isSleeping` turns on and `isReacting` turns off in the same notification (`fire_station_controller.dart:419-432`), and both reach the binding in the same frame.
     - `'Rive fire truck bounce fires the trigger once without a Flame squash'`: one tap gives exactly one `fire('bounce')` on the fake binding, and no `ScaleEffect` on the slot or the fallback.
     - `'leaving and re-entering Fire Station disposes and reloads the Rive truck'`: after Go Home and the fade, the first fake binding's `dispose` has been called. Re-entry loads a second binding.

**Verify:** `bash tool/verify.sh`, then `fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart`.

### Task 3: Proof file `assets/rive/fire_truck.riv` (main session, OpenRive tools)

**Time-box: about 2 hours.** This is a proof file. It uses flat shapes, and ticket 04 decides whether Rive beats the gouache sprite. If the box runs out, ship what renders all four states, even plainly, and note it in ticket 04.

1. Build on the Task 0 project to the full Fire Truck contract:
   - artboard `FireTruck`, 260×154
   - state machine `FireTruckMachine`
   - view model `FireTruck Data` with these properties:
     - `isSleeping` (boolean)
     - `isReacting` (boolean)
     - `bounce` (trigger)
2. Art:
   - a red truck body and cab, black wheels with grey hubs, a ladder, a front-right beacon, and a soft ground shadow
   - colors close to `assets/images/fire_truck.png`
   - no feathering and no layer masks
   - no text, images or fonts, so the file has no referenced or CDN-loaded assets, which keeps it offline
3. State machine:
   - **idle:** a gentle idle bob
   - **`isReacting`:** the beacon flashes yellow at about 4 Hz
   - **`isSleeping`:** the truck dims toward `#7B8CA8` (the sprite dim, `world_assets.dart:104-112`), the beacon goes off, and the lights close like eyes
   - **`bounce`:** a whole-truck squash-and-stretch of about 0.3 s, like `stage.playBounceEffect`'s 1.14×0.88 (decision P2)
4. Run `diagnose_project` and `render_preview` for each state. Export with `export_riv` over `assets/rive/fire_truck.riv`.
5. Run `inspect_riv` on the exported file. The artboard, state-machine, view-model and property names must match `RiveActorContract.fireTruck` and `docs/rive-contracts.md` exactly.

### Task 4: Docs (main session or `scoped-edit`)

1. **`docs/rive-contracts.md`.** Write the shared rules first:
   - the naming rule: the artboard is the PascalCase Actor name, the state machine is `<Artboard>Machine`, and the view model is `<Artboard> Data` (OpenRive's fixed default; see Gate results)
   - `Factory.flutter` only, so no feathering and no layer masks
   - files are bundled and loaded with `File.asset` only
   - the file owns its whole look, which in Rive mode replaces the sprite's beacon flash, sleep cue and Wind-Down dimming: `isReacting` drives the beacon, and `isSleeping` drives the dimming and the sleep cue
   - Quiet Mode has no property. Quiet Mode does not change the truck's bounce or its particles today, because `fireTruckBounce` is never sent subdued (`fire_station_controller.dart:390-394`), so the file needs no quiet variant
   - the artboard is drawn at the slot's size with contain fit, so the artboard must keep the listed size and aspect
   - triggers fire on the rising edge
   - a file that misses any property falls back as a whole

   Then add one section per Actor with the asset path, the artboard name and size, the state machine, the view model, and each property with its type and controller source:

   | Actor | Asset | Artboard (size) | Properties |
   |---|---|---|---|
   | Fire Truck | `fire_truck.riv` | `FireTruck` (260×154) | `isSleeping`, `isReacting` (from `FireStationController.isTruckReacting`), `bounce` trigger (from `fireTruckBounce`, owns the whole squash) |
   | Excavator | `excavator.riv` | `Excavator` (220×150) | `isSleeping`, `facingRight`, `isDriving`, `bounce`, `scoop` trigger (from `ConstructionEffectType.excavatorScoop`) |
   | Dump Truck | `dump_truck.riv` | `DumpTruck` (230×146) | `isSleeping`, `facingRight`, `isDriving`, `isLoaded`, `isTipping`, `bounce` |
   | Crane | `crane.riv` | `Crane` (196×276) | `isSleeping`, `facingRight`, `isDriving`, `stackHeight` (number), `isReacting` (from the shared `ConstructionController.isReacting`, only while the Crane is active), `bounce` |
   | Airplane | `airplane.riv` | `Airplane` (216×128) | `isSleeping`, `pitch` (number, radians, from `airplanePitchRadians`), `barrelRoll` trigger (from `AirplaneSkyEffectType.barrelRoll`), `isCelebrating`, `bounce` |
   | Move & Go runner | `move_runner.riv` | `MoveRunner` (220×260) | `isSleeping`, `pose` (string, one of the 13 `RunnerPose` value names, written by `RiveEnumSync`), `reactionProgress` (number 0-1), `bounce` |

   Write sizes with `×` (U+00D7), for example `260×154`, because SC-7 greps for it. Sizes come from `fire_station_controller.dart:86`, `construction_game.dart:464-466`, `airplane_sky_controller.dart:137` and `move_and_go_game.dart:1842`. Name the three vehicle files as one-per-vehicle slots inside `ConstructionVehicleComponent` (`construction_game.dart:438`). Mark which controller getters exist today, and that tickets 04 and 05 may add properties.
2. **`GLOSSARY.md`.** Add an **Actor** entry after **Toy**: "Any animated hero figure that can have a Rive slot: the World Toys plus the Move & Go runner." Its _Avoid_ line lists character, sprite and hero.
3. **Ticket 03.**
   - Replace "boolean/trigger inputs" with "view-model boolean, number, string and trigger properties (data binding)".
   - Add "Wire the Fire Truck slot and ship one proof file (`fire_truck.riv`); tickets 04 and 05 wire the other five."
   - Set `Status: resolved` after Task 5.
4. **Tickets 04 and 05.** Add one line to each: "Wire this ticket's Actors through `RiveActorSlot` (`lib/flame/rive_actor_slot.dart`), following `docs/rive-contracts.md`. Ship a `.riv` only where it beats the sprite."
5. **`.scratch/playbox-phase-3-polish/spec.md:39`.** Replace "boolean/trigger inputs (`isSleeping`, action triggers, pose states)" with "view-model properties (`isSleeping`, action triggers, a `pose` string) bound through Rive data binding".

### Task 5: Verify (`test-runner` for the commands; the user for the iPad)

Run the verification command below. Then do the manual criteria SC-14 and SC-15 on the iPad.

## Technical Considerations

- **Layering.** The port is in `lib/ports/` next to `AudioPort`. The slot is in `lib/flame/`. Controllers are unchanged, and the slot reads the same getters as today's component.
- **Performance.** One `RiveComponent` advances its state machine each frame. `Factory.flutter` draws through the Flutter canvas. Six slot syncs per frame is trivial. Task 5 checks the frame rate on the iPad by eye, since there is no profiler gate.
- **Lifecycle.** `FireStationStage` rebuilds the game when its inputs change, and World exits dispose its `GameWidget`.
  - In Flame 1.38.2, disposing a `GameWidget` runs only `finalizeRemoval()` on the game (`game_widget.dart:290-298`). That calls the game's own `onRemove`, but descendants never get `onRemove`. Only `FlameGame.dispose()` calls `removeAll(children)` (`flame_game.dart:370-375`), and nothing calls it.
  - So `FireStationGame.onRemove` calls `_truckSlot.dispose()` explicitly. `RiveActorSlot.dispose()` is idempotent, sets `_disposed`, and disposes the binding and its native objects. A load that finishes after that is disposed on arrival. The slot's own `onRemove` also calls `dispose()` for the in-tree removal path.
  - This matters for repeated entries and exits. The re-entry flow test asserts the dispose.
- **Security and privacy.** There is no network, no new permissions and no personal data. `File.asset` reads only the app bundle.

## Success Criteria

```success-criteria
GOAL: The Fire Truck renders from assets/rive/fire_truck.riv through a reusable RiveActorSlot when the file loads and binds, falls back to today's sprite component otherwise, and all six Actor contracts are documented.

SUCCESS CRITERIA:
- SC-1 rive and flame_rive are pinned to the gated stable versions | verify: grep -qE '^  rive: 0\.14\.11$' pubspec.yaml && grep -qE '^  flame_rive: 1\.11\.2$' pubspec.yaml
- SC-2 Only the bundled port imports rive or flame_rive | verify: test "$(grep -rlE "package:(rive|flame_rive)/" lib test)" = "lib/ports/bundled_rive_actor_port.dart"
- SC-3 The proof file is bundled | verify: test -s assets/rive/fire_truck.riv && grep -qE '^    - assets/rive/$' pubspec.yaml
- SC-4 The code contract names match the doc | verify: grep -q "'FireTruckMachine'" lib/ports/rive_actor_port.dart && grep -q "FireTruckMachine" docs/rive-contracts.md
- SC-5 The slot's fallback, swap, sync, trigger and dispose behaviour is tested | verify: grep -q "'shows the fallback when the port has no file'" test/flame/rive_actor_slot_test.dart && grep -q "'shows the fallback when the port throws'" test/flame/rive_actor_slot_test.dart && grep -q "'shows the fallback until the load completes, then swaps to the Rive component'" test/flame/rive_actor_slot_test.dart && grep -q "'Rive component fills the slot at the same size'" test/flame/rive_actor_slot_test.dart && grep -q "'pushes bool, number and enum syncs to the binding only when they change'" test/flame/rive_actor_slot_test.dart && grep -q "'rising trigger fires once per false-to-true change and not on the first frame'" test/flame/rive_actor_slot_test.dart && grep -q "'fireTrigger uses the binding in Rive mode and orElse in fallback mode'" test/flame/rive_actor_slot_test.dart && grep -q "'disposes a load that finishes after the slot was disposed'" test/flame/rive_actor_slot_test.dart && grep -q "'disposes the binding when the slot is removed'" test/flame/rive_actor_slot_test.dart && grep -q "'pushes and applies the current state before adding the Rive component'" test/flame/rive_actor_slot_test.dart && grep -q "'reverts to the fallback when the binding throws'" test/flame/rive_actor_slot_test.dart
- SC-6 The Fire Station wiring is tested through PlayboxApp | verify: grep -q "'fire truck uses the sprite fallback when no Rive file is present'" test/ui/fire_station_flow_test.dart && grep -q "'Rive fire truck receives isSleeping and isReacting'" test/ui/fire_station_flow_test.dart && grep -q "'Rive fire truck bounce fires the trigger once without a Flame squash'" test/ui/fire_station_flow_test.dart && grep -q "'leaving and re-entering Fire Station disposes and reloads the Rive truck'" test/ui/fire_station_flow_test.dart
- SC-7 Contracts cover all six Actors (paths, state machines, sizes) and the renderer limits | verify: bash -c 'for f in fire_truck excavator dump_truck crane airplane move_runner; do grep -q "$f.riv" docs/rive-contracts.md || exit 1; done' && bash -c 'for m in FireTruckMachine ExcavatorMachine DumpTruckMachine CraneMachine AirplaneMachine MoveRunnerMachine 260×154 220×150 230×146 196×276 216×128 220×260; do grep -q "$m" docs/rive-contracts.md || exit 1; done' && grep -qi "feather" docs/rive-contracts.md && grep -qi "layer mask" docs/rive-contracts.md
- SC-8 Actor is in the glossary | verify: grep -q '^\*\*Actor\*\*:' GLOSSARY.md
- SC-9 Ticket and spec use data-binding wording | verify: ! grep -n "boolean/trigger inputs" .scratch/playbox-phase-3-polish/spec.md .scratch/playbox-phase-3-polish/issues/03-rive-actor-contracts-and-fallback-architecture.md && grep -q "RiveActorSlot" .scratch/playbox-phase-3-polish/issues/04-worlds-visual-and-animation-rollout.md && grep -q "RiveActorSlot" .scratch/playbox-phase-3-polish/issues/05-activities-visual-and-animation-rollout.md
- SC-10 Analyzer clean and full suite green | verify: bash tool/verify.sh
- SC-11 No runtime network loaders in app code | verify: ! grep -rnE "File\.(url|path)\(|package:http/" lib
- SC-12 The iPad walkthrough on the host stays green with rive compiled in | verify: (test -f build/rive_native/native/build/macosx/bin/debug_shared/librive_native.dylib || fvm dart run rive_native:setup --clean --platform macos) && fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart
- (SC-13, the iOS release build, was cut in the stress test. Task 0 step 6 runs it once.)
- SC-14 The exported file matches the contract | verify: manual 1. Run OpenRive `inspect_riv` on assets/rive/fire_truck.riv. 2. Confirm artboard `FireTruck` 260×154, state machine `FireTruckMachine`, view model `FireTruck Data` with `isSleeping` (boolean), `isReacting` (boolean), `bounce` (trigger). 3. Confirm the file lists no referenced images or fonts. 4. Confirm the same names in RiveActorContract.fireTruck and docs/rive-contracts.md.
- SC-15 The Rive truck works on the iPad, offline | verify: manual 1. Turn Wi-Fi off on the iPad. 2. Over USB (not wireless debugging), run `fvm flutter run --profile -d 00008120-0014750E023B601E`. Profile mode keeps the `debugPrint` fallback reasons in the log, so the log must show no fallback line for the Fire Truck. 3. Open Fire Station: the vector Rive truck shows (not the gouache sprite), the same size and place as before, with an idle bob. 4. Tap the truck: the whole truck squashes once and the beacon flashes while it reacts. 5. Spray fires and keep playing: water arcs start at the nozzle as before. 6. Turn on Wind-Down: the truck dims, the beacon goes off, Zzz particles still appear; turn it off and the truck wakes. 7. Go Home and back to Fire Station five times: the truck shows each time with no stutter.

NON-GOALS:
- Wiring the Excavator, Dump Truck, Crane, Airplane or runner slots (tickets 04 and 05).
- Building any .riv except fire_truck.riv.
- A host test that loads the real .riv (user decision: fakes only).
- Moving to rive 0.15 or flame_rive 2.0 prereleases.
- Changing Fire Station gameplay, hit areas, audio or effects.

VERIFICATION COMMAND: grep -qE '^  rive: 0\.14\.11$' pubspec.yaml && grep -qE '^  flame_rive: 1\.11\.2$' pubspec.yaml && test "$(grep -rlE "package:(rive|flame_rive)/" lib test)" = "lib/ports/bundled_rive_actor_port.dart" && test -s assets/rive/fire_truck.riv && grep -qE '^    - assets/rive/$' pubspec.yaml && grep -q "'FireTruckMachine'" lib/ports/rive_actor_port.dart && grep -q "FireTruckMachine" docs/rive-contracts.md && grep -q "'shows the fallback when the port has no file'" test/flame/rive_actor_slot_test.dart && grep -q "'shows the fallback when the port throws'" test/flame/rive_actor_slot_test.dart && grep -q "'shows the fallback until the load completes, then swaps to the Rive component'" test/flame/rive_actor_slot_test.dart && grep -q "'Rive component fills the slot at the same size'" test/flame/rive_actor_slot_test.dart && grep -q "'pushes bool, number and enum syncs to the binding only when they change'" test/flame/rive_actor_slot_test.dart && grep -q "'rising trigger fires once per false-to-true change and not on the first frame'" test/flame/rive_actor_slot_test.dart && grep -q "'fireTrigger uses the binding in Rive mode and orElse in fallback mode'" test/flame/rive_actor_slot_test.dart && grep -q "'disposes a load that finishes after the slot was disposed'" test/flame/rive_actor_slot_test.dart && grep -q "'disposes the binding when the slot is removed'" test/flame/rive_actor_slot_test.dart && grep -q "'pushes and applies the current state before adding the Rive component'" test/flame/rive_actor_slot_test.dart && grep -q "'reverts to the fallback when the binding throws'" test/flame/rive_actor_slot_test.dart && grep -q "'fire truck uses the sprite fallback when no Rive file is present'" test/ui/fire_station_flow_test.dart && grep -q "'Rive fire truck receives isSleeping and isReacting'" test/ui/fire_station_flow_test.dart && grep -q "'Rive fire truck bounce fires the trigger once without a Flame squash'" test/ui/fire_station_flow_test.dart && grep -q "'leaving and re-entering Fire Station disposes and reloads the Rive truck'" test/ui/fire_station_flow_test.dart && bash -c 'for f in fire_truck excavator dump_truck crane airplane move_runner; do grep -q "$f.riv" docs/rive-contracts.md || exit 1; done' && bash -c 'for m in FireTruckMachine ExcavatorMachine DumpTruckMachine CraneMachine AirplaneMachine MoveRunnerMachine 260×154 220×150 230×146 196×276 216×128 220×260; do grep -q "$m" docs/rive-contracts.md || exit 1; done' && grep -qi "feather" docs/rive-contracts.md && grep -qi "layer mask" docs/rive-contracts.md && grep -q '^\*\*Actor\*\*:' GLOSSARY.md && ! grep -n "boolean/trigger inputs" .scratch/playbox-phase-3-polish/spec.md .scratch/playbox-phase-3-polish/issues/03-rive-actor-contracts-and-fallback-architecture.md && grep -q "RiveActorSlot" .scratch/playbox-phase-3-polish/issues/04-worlds-visual-and-animation-rollout.md && grep -q "RiveActorSlot" .scratch/playbox-phase-3-polish/issues/05-activities-visual-and-animation-rollout.md && bash tool/verify.sh && ! grep -rnE "File\.(url|path)\(|package:http/" lib && (test -f build/rive_native/native/build/macosx/bin/debug_shared/librive_native.dylib || fvm dart run rive_native:setup --clean --platform macos) && fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart
```

## Success Metrics

- With the file present, the Fire Truck shows as Rive on the iPad, offline, in all four looks (idle, reacting, bounce, sleeping).
- With the file absent, Fire Station looks and behaves exactly as on `main`.
- Tickets 04 and 05 can wire an Actor by adding a contract constant and a sync table, with no change to the slot.

## Dependencies & Risks

| Risk | Likelihood | Mitigation |
|---|---|---|
| `rive_native` breaks `pub get`, host tests, the walkthrough or the iOS build | Medium | Task 0 gates the whole plan, and a no-go falls back to the dependency-free slot. |
| `RiveNative.init()` throws or crashes on the host when the walkthrough runs `main` | Medium | A try/catch in `create()`. Task 0 step 3 shows the real behaviour. If it crashes rather than throws, add `rive_native:setup --platform macos` to the verification command and record it. |
| OpenRive export doesn't load in rive 0.14.11 | Unknown | Task 0 step 4 tests a minimal file on the iPad before any slot code is written. |
| File and contract drift (accepted) | Medium | `inspect_riv` name check (SC-14) and iPad checks (SC-15). |
| Bounce differs between Rive and fallback (accepted, P2) | Certain | SC-15 step 4 checks the Rive bounce by eye. The fallback bounce is today's code, and the existing flow tests at `fire_station_flow_test.dart:168` and `:222` keep covering it. |
| OpenRive art looks plainer than the gouache sprite | High | This is a proof file. Ticket 04 decides whether the Fire Truck keeps Rive or the sprite. Removing `fire_truck.riv` falls back with no code change. |
| Wrapping the truck moves its world position (double offset) | Low | `FireTruckComponent` stops setting a world position. The Task 2 fallback test asserts `absoluteCenter`, and SC-15 step 3 checks it by eye. |
| A late load, or the loaded truck itself, leaks native objects after leaving the World | Medium | Flame skips descendant `onRemove` on `GameWidget` disposal, so the game calls `_truckSlot.dispose()` from its `onRemove`. Covered by `'disposes a load that finishes after the slot was disposed'` and the re-entry test's dispose assertion. The 480 ms Storybook fade (`lib/ui/storybook_fade.dart:4`) can briefly keep two games alive on a quick re-entry. Each slot owns and disposes its own load, so that costs one extra decode, not a leak. |
| `RiveNative.init()` hangs before `runApp` | Low | A 3-second timeout in `create()` falls back. |
| A malformed file throws inside the per-frame binding calls and stops the whole game | Low | The slot wraps binding calls and reverts to the fallback (`'reverts to the fallback when the binding throws'`). The port also checks each property's type before binding. |
| A Rive failure on the iPad passes as a working fallback | Medium | `debugPrint` of each fallback reason, read in the profile-mode run (SC-15 step 2), and SC-15 step 3 requires the vector truck, not the sprite. |
| Freeing the native artboard while `RiveComponent` can still render (an FFI use-after-free) | Low | The slot unmounts the component before `dispose`, as in the Task 1 sketch. Fakes can't see a native crash, so SC-15 step 7's repeated re-entry is the device check. |
| One awake frame in Wind-Down because Rive applies values only on advance | Medium | `binding.apply()` runs before the component is added. |
| The build needs network to fetch `rive_native` libraries | Low | It is build-time only, recorded in Task 0. The app ships the library, so the runtime stays offline (SC-15 runs with Wi-Fi off). |

**Order dependencies:**
- Task 0 runs before Task 1, and Task 1 before Task 2.
- Task 3 can run after Task 0, in parallel with Tasks 1 and 2, because it touches only `assets/rive/`.
- Task 4 can run any time after Task 0.
- Task 5 runs last.

## What the stress test changed

**Added** (from the adversary agent, and the user-flow analysis before it):
- `test/ui/sprite_assets_test.dart:130-136` in Task 2. It would have gone red.
- Safe revert ordering in the slot: unmount, then dispose. This prevents freeing native objects mid-render.
- `binding.apply()` before the first render, so Wind-Down never shows one awake frame.
- Change-only property writes.
- The `Size` to `Vector2` note.
- In Task 0: the iOS minimum check, a `Podfile.lock` review, and recording how a missing asset fails.
- Task 3 now forbids referenced assets, to keep it offline.

**Cut** (from the operator agent):
- SC-16, the on-device fallback rerun. The fallback is today's code, and the default port keeps the fallback path running in every existing test.
- SC-13 from the final verification command. Task 0 already builds for iOS, and SC-15 builds to the device.
- The app-size record.
- Task 3 is time-boxed to about 2 hours of flat-shape art.

**Changed:** the iPad runs use `--profile` over USB, so fallback reasons show in the log and Wi-Fi can be off.

**Kept against the operator's advice:** the test-name greps in the verification command. Both earlier Phase 3 plans use this pattern. Without them, `/build` can't tell a skipped test from a passing one. Renaming a test costs one grep edit.

**Accepted:** host behaviour of `rive_native` on flutter-tester, and OpenRive compatibility. Both are unknown, and Task 0 gates them with a no-go fallback.

## References & Research

- Brainstorm: `docs/brainstorm/2026-12-09-rive-actor-slots-brainstorm-doc.md` (`f84db3b`)
- The truck component and its bounce: `lib/flame/fire_station_game.dart:71`, `:86`, `:107`, `:188-189`, `:244-289`
- The sprite mixin and preload: `lib/flame/padded_hitbox.dart:22-49`
- Bounce effect: `lib/flame/world_stage_primitives.dart:285-304`
- Port convention: `lib/ports/audio_port.dart:110-130` (`AudioPort` and `SilentAudioPort`)
- Plumbing: `lib/ui/playbox_app.dart:22-31`, `lib/ui/world_stage_view.dart:95-101`, `lib/ui/fire_station_stage.dart:56-77`
- Tests that change: `test/ui/world_stage_view_test.dart:117`, `test/ui/fire_station_flow_test.dart:112`, `:124`, `:168` and `:222`, `test/ui/sprite_assets_test.dart:130-136`
- Walkthrough runs `main`: `integration_test/ipad_walkthrough_test.dart` (`import 'package:playbox/main.dart' as app;`)
- flame_rive 1.11.2 `RiveComponent` and example: pub.dev archive, `lib/src/rive_component.dart` and `example/lib/main.dart` (`RiveNative.init()` in `main`, `File.asset(..., riveFactory: Factory.flutter)`, `bindViewModelInstance`)
- Rive Flutter docs: https://rive.app/docs/runtimes/flutter/flutter (0.14.x `init()` returns `bool`), https://rive.app/docs/runtimes/flutter/data-binding, https://rive.app/docs/feature-support

## Gate results

Task 0 ran on 2026-12-09. **Decision: Go.**

| Step | Result |
|---|---|
| 1. Pins | `rive 0.14.11`, `flame_rive 1.11.2`; `pub get` resolved `rive_native 0.1.11` and also added `http`, `http_parser`, `typed_data` and `graphs`. `pub get` downloaded no native libraries. `rive_native`'s podspec sets iOS 9.0, below the project's 15.0. |
| 2. Host suite | Before the pins: analyze clean, 203 tests passed. After the pins: analyze clean, 203 tests passed. |
| 3. Host walkthrough with init | Without the host library, `RiveNative.init()` **returned `true`**, but `Font.initialize` raised an uncaught FFI error that failed the walkthrough, and `Factory.flutter` threw `ArgumentError`. After `dart run rive_native:setup --platform macos`, the walkthrough passed (1 test) and init, load, bind, toggle and dispose all worked. The host looks only in `build/rive_native/native/build/macosx/bin/debug_shared/`, which `flutter clean` deletes, so SC-12 and the verification command now restore it first with `setup --clean`. |
| 4. Smoke file and missing asset | An OpenRive project with artboard `FireTruck` 260×154, `FireTruckMachine` and an `isSleeping` boolean, exported to `assets/rive/fire_truck.riv` (345 bytes). `assets/rive/` added to the pubspec. A missing asset **throws** `FlutterError: Unable to load asset`. A missing property returns `null`. |
| 5. API names | Confirmed in the 0.14.11 source: `RiveNative.init()` returns `Future<bool>`; `File.asset(key, riveFactory:)` returns `Future<File?>`; `File.artboard(name)`; `Artboard.stateMachine(name)`; `File.viewModelByName`; `ViewModel.properties` (each with a `DataType`); `ViewModel.createDefaultInstance()`; `ViewModelInstance.boolean/number/enumerator/trigger(path)` with `.value =` and `trigger()`; `StateMachine.bindViewModelInstance`; `StateMachine.advanceAndApply(double)`; `dispose()` on `File`, `Artboard`, `StateMachine`, `ViewModel` and `ViewModelInstance`. |
| 6. iOS | `flutter build ios --release --no-codesign` built (30.8 MB). `Podfile.lock` adds only the local `rive_native` pod. The setup script downloads the iOS libraries at build time from `rive-flutter-artifacts.rive.app` and caches them in the pub cache. The profile run over USB on the iPad (iOS 18.7.8) printed: init `true`, missing asset throws, file loads, artboard 260×154, the state machine, view model `FireTruck Data`, bind, `isSleeping` false→true with `advanceAndApply` `true`, and dispose OK. |

**Deviations this forces:**
- **Enum properties (user decision 2026-12-09).** OpenRive's `add_property` supports only number, boolean, trigger, string and color. Code keeps Dart enums as the domain model; `RiveEnumSync<E extends Enum>` writes `.name` through `setString` to a string property. `RivePropertyType.enumeration` and `setEnum` became `string` and `setString`.
- **View-model name.** OpenRive names an artboard's view model `<Artboard> Data`, and its tools cannot rename it. The contract therefore uses `viewModel: 'FireTruck Data'`, and the naming rule in `docs/rive-contracts.md` is `<Artboard> Data`. The lookup stays strict, by name.
- **Init probe (secondary guard only).** `create()` reads `Factory.flutter` after `init`, so a missing native library returns `NoRiveActorPort` instead of throwing at the first `File.asset`. It does **not** make a missing host library safe: the `Font.initialize` FFI error escapes asynchronously and fails the test whatever the try/catch does. The host library is required for SC-12, which is why SC-12 restores it first.
- **Device-run pitfalls.** Two things caused every failed iPad launch in this build. Rive caused neither.
  - **Incremental device builds** sometimes fail to install (`CoreDeviceError 3002`, "Failed to verify code signature of ... Flutter.framework"). Without `-v`, this looks like "VM Service not discovered". The root cause is unconfirmed. A `fvm flutter clean` before the device build fixed it both times. Afterwards, restore the host library with `fvm dart run rive_native:setup --clean --platform macos`.
  - **A locked iPad** refuses the launch (`FBSOpenApplicationErrorDomain error 7`, `Locked`). Keep it unlocked.
  - **Reliable route:** run `fvm flutter build ios --profile`, then `xcrun devicectl device install app --device <id> build/ios/iphoneos/Runner.app`, then `xcrun devicectl device process launch --device <id> --console com.embercitystudio.playbox`. This launch does not relay Dart `debugPrint` output (only 3 lines arrived), so on this route the visual check is the evidence, not the log.

**SC-15 (2026-12-09):** passed on the iPad (iOS 18.7.8) with Wi-Fi off, using the route above. The user confirmed all five checks: the vector truck at the same place and size with an idle bob; one squash with the beacon flashing; water arcs from the nozzle; Wind-Down dims the truck, turns off the beacon and shows Zzz, then wakes it; five Home and re-entry cycles without a stutter.

**SC-14 (2026-12-09):** OpenRive's `render_preview` failed with an internal error, and `export_riv` returns base64 that transcribes lossily, so `inspect_riv` was not run. Instead:
  - The `.riv` was downloaded byte-exact from the local OpenRive server (`/api/projects/<id>/riv`, 7722 bytes).
  - `diagnose_project` reported `valid` with `assets: 0`.
  - A throwaway host harness rendered each state through rive 0.14.11 with `Factory.flutter`. It resolved artboard `FireTruck` (260×154), `FireTruckMachine` and view model `FireTruck Data`, with `isSleeping` and `isReacting` as booleans and `bounce` as a trigger.
  - OpenRive cannot create extra state-machine layers, so the file uses one layer with `idle`, `reacting`, `sleeping` and `bounce` states. Artboard clipping is off so the squash isn't cut.
