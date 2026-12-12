# Rive Actor contracts

An **Actor** is any animated figure that can have a Rive slot: the World Toys plus the Move & Go runner. Each Actor is drawn by a `RiveActorSlot` (`lib/flame/rive_actor_slot.dart`).

- When `assets/rive/<actor>.riv` loads and matches its contract, the slot shows the Rive file.
- Otherwise the slot shows the Actor's existing Flame component: a PNG sprite for the vehicles, and procedural drawing for the runner.
- The Fire Truck and the rescuees are the exception. They are Rive-only, so their fallback is an empty placeholder and a broken file shows nothing. Their `.riv` contract tests run in `tool/verify.sh` to catch that.

This document is the authoring contract for those files. The code mirrors it in the `RiveActorContract` type (`lib/ports/rive_actor_port.dart`) and the `RiveActorContracts` catalog (`lib/ports/rive_actor_contracts.dart`).

Every game that hosts a `RiveActorSlot` must mix in `RiveSlotOwner` (`lib/flame/rive_slot_owner.dart`). Flame does not call `onRemove` on a game's descendants when its `GameWidget` is disposed, so without the mixin a slot's native Rive objects are never released.

## Rules for every Actor

- **Names.**
  - The artboard is the PascalCase Actor name, such as `FireTruck`.
  - The state machine is `<Artboard>Machine`, such as `FireTruckMachine`.
  - The view model is `<Artboard> Data`, such as `FireTruck Data`. OpenRive gives an artboard's view model this name and cannot rename it.
  - Names are matched exactly, including case and spaces.
- **Data binding, not inputs.** State comes in through view-model properties bound with `bindViewModelInstance`. Don't use state-machine inputs; Rive has deprecated them.
- **Property types.**
  - The available types are boolean, number, string and trigger.
  - Rive's enum properties are not used, because OpenRive cannot author them.
  - A value that is a Dart enum in code, such as `RunnerPose`, is sent as a **string** holding the enum value's name (`RiveEnumSync`). The file's transitions compare against those names.
- **Renderer limits.**
  - Files load with `Factory.flutter`, which draws through Flutter's canvas.
  - Don't use **vector feathering** or **layer masks**. Both need the Rive renderer and are not available with `Factory.flutter` (https://rive.app/docs/feature-support).
- **Offline only.**
  - Files are bundled under `assets/rive/` and loaded with `File.asset`.
  - Don't reference images, fonts or any other external asset.
  - The app makes no network requests at runtime.
- **Size and fit.**
  - The slot draws the artboard at the listed size with contain fit, in the Actor's existing position and size.
  - Keep the artboard at exactly the listed size, so it has the same aspect ratio as the sprite.
  - Animations may draw outside the artboard, for example a squash. Turn off artboard clipping so they are not cut off.
- **Transparent background.** Set the artboard fill to fully transparent.
- **The file owns its whole look.** In Rive mode the sprite is not drawn, and neither is anything the Flame component adds to it:
  - Its sleep dimming, Zzz cue and per-Actor effects, such as the fire truck's beacon flash, must come from the file.
  - `isSleeping` drives the Wind-Down look. The sprite version dims with a `#7B8CA8` modulate, and the file should match it.
  - World-level effects such as water arcs, particles and dust stay in Flame and are unchanged.
- **Triggers fire once.**
  - A trigger fires on a controller event, or on a false-to-true change of controller state.
  - It is never re-fired every frame.
- **Quiet Mode has no property.** Quiet Mode changes sound, not Actor motion. For example, `fireTruckHonk` is never sent subdued, so files need no quiet variant.
- **All or nothing.** A file that misses any listed artboard, state machine, view model or property, has a property of the wrong type, or has an artboard that isn't exactly the listed size, is rejected as a whole, and the slot shows the fallback. The reason is printed with `debugPrint` as a `[rive]` line in the `flutter run` log. A successful load prints `[rive] <asset>: showing Rive.`

## Actors

Sizes are in logical pixels. They come from the code that sizes each Actor's component today.

- **Wired:** the Actor's slot is wired in code today.
- **Wired, no file yet:** the slot is wired and shows the sprite. The Dig Site's files wait for its redesign (`.scratch/playbox-backlog/issues/04-dig-site-redesign.md`), which may change their contracts. No file is planned for the Airplane.
- **Ticket 05:** that ticket wires the slot and may add properties.
- **Getter:** the controller getter or effect event that will drive the property. All listed getters and events exist today.

### Fire Truck: wired, Rive-only

The truck of the Fire Station Rescue loop (#47). It has no PNG fallback. The source is the OpenRive project `playbox-fire-truck`.

| Item | Value |
|---|---|
| Asset | `assets/rive/fire_truck.riv` |
| Artboard | `FireTruck`, 260×154 |
| State machine | `FireTruckMachine` |
| View model | `FireTruck Data` |

| Property | Type | Source |
|---|---|---|
| `isSleeping` | boolean | `FireStationController.isSleeping`. The Wind-Down look, with a Zzz. The cab riders sleep with it. |
| `isSirenOn` | boolean | `FireStationController.isSirenOn`. The looping beacon lights. |
| `honk` | trigger | `FireStationEffectType.fireTruckHonk`. A squash, the honk puffs and a headlight flash. |
| `isDriving` | boolean | `FireStationController.isTruckDriving`. Spinning wheel spokes. |
| `facingRight` | boolean | `FireStationController.isTruckFacingRight`. The file flips itself to face left. |
| `ladderLift` | number, 0–1 | `FireStationController.ladderLift`. 0 is down, 1 is fully raised. |
| `dirt` | number, 0–1 | `FireStationController.truckDirt`. 1 is dusty, 0 is clean. |
| `rider` | string | `FireStationController.truckRider`, sent as its name: `none`, `kitten` or `bearCub`. |

How the file reads the numbers:
- `ladderLift` picks one of seven ladder poses, at steps of 1/6, so a third of the lift is exactly two poses. Each pose eases into the next over 200 ms, so a jump of several poses plays as one smooth rise.
  - At the cat tree each tap raises the lift one step of 1/3 (`FireStationController.ladderSteps`), so the three taps land on poses 2, 4 and 6.
  - The controller mirrors the rig to find the ladder's tip: the `Ladder` node pivots at (30, 28) in the artboard, its rails reach 130 px, and `ladder6` turns it by 0.4538 rad. The cat tree's branch sits where the tip is at full lift.
- `dirt` picks one of five dust levels (0, 0.25, 0.5, 0.75 and 1), and each level fades into the next over 250 ms.
- `RiderBearCub` holds a head-and-shoulders copy of the bear cub in the cab window. Its fills are keyed in `idle` and `sleeping`, so it dims and closes its eyes with the truck's `isSleeping`.
- `RiderKitten` holds a head-and-shoulders copy of the kitten, built the same way as `RiderBearCub`: its fills and eyes are keyed in `idle` and `sleeping`.

### Rescuees: wired, Rive-only

The characters a Rescue saves (#47): the bear cub at the house fire, and the kitten at the cat tree. Like the Fire Truck they have no fallback: the slot's fallback is an empty placeholder, and each file's `.riv` contract test runs in `tool/verify.sh`.

Every rescuee shares one contract. Only the names change, and they follow the naming rules above.

| Item | Value |
|---|---|
| Artboard | `<Rescuee>`, 150×190, the same for every rescuee (`RiveActorContracts.rescueeArtboardSize`). The World draws it at that size. |
| State machine | `<Rescuee>Machine` |
| View model | `<Rescuee> Data` |

| Property | Type | Source |
|---|---|---|
| `isSleeping` | boolean | `FireStationController.isSleeping`. The Wind-Down look. |
| `pose` | string | `FireStationController.rescuee.pose`, sent as its `RescueePose` name. It is one of: `waiting`, `cheer`, `wave`, `walk`, `sleeping`. |

The shared property list is `RiveActorContracts.rescueeProperties`.

| Rescuee | Asset | Artboard | State machine | View model | Source project |
|---|---|---|---|---|---|
| Bear cub | `assets/rive/bear_cub.riv` | `BearCub` | `BearCubMachine` | `BearCub Data` | OpenRive `playbox-bear-cub` |
| Kitten | `assets/rive/kitten.riv` | `Kitten` | `KittenMachine` | `Kitten Data` | OpenRive `playbox-kitten` |

How the poses play:
- `waiting`: calls for help with one arm waving overhead.
- `cheer`: jumps with both arms up.
- `wave`: waves goodbye, smiling.
- `walk`: walks on the spot; the controller moves it across the World.
- `sleeping`: eyes closed, head nodding, with a Zzz.

How the rescuee files are laid out (the kitten was built from a copy of the bear cub, so both share this layout):
- The `Pose` layer goes from Any State to each pose's looping timeline when `pose` equals that pose's name. A transition to the state that is already playing does not restart it.
- The `Sleep` layer switches between `awake` and `asleep`, which key every fill (and the kitten's tail strokes), on `isSleeping`. `asleep` dims each fill by the `#7B8CA8` modulate.
- During Wind-Down the controller sends both `pose` `sleeping` and `isSleeping` `true`.
- Each rescuee is front-facing, so it needs no `facingRight`.
- At the cat tree the kitten slides down the ladder in its `walk` pose; the controller moves it.

### Excavator: wired, no file yet

The Excavator, Dump Truck and Crane are one slot per vehicle inside `ConstructionVehicleComponent` (`construction_vehicles.dart`), which shows only the active vehicle's slot.

| Item | Value |
|---|---|
| Asset | `assets/rive/excavator.riv` |
| Artboard | `Excavator`, 220×150 (`rive_actor_contracts.dart`) |
| State machine | `ExcavatorMachine` |
| View model | `Excavator Data` |

| Property | Type | Source |
|---|---|---|
| `isSleeping` | boolean | `ConstructionController.isSleeping` |
| `facingRight` | boolean | `ConstructionController.facingRight` |
| `isDriving` | boolean | `ConstructionController.isDriving` |
| `bounce` | trigger | Tap bounce, as for the Fire Truck |
| `scoop` | trigger | `ConstructionEffectType.excavatorScoop`, or `excavatorMoundBurst` when the scoop hits a mound |

### Dump Truck: wired, no file yet

| Item | Value |
|---|---|
| Asset | `assets/rive/dump_truck.riv` |
| Artboard | `DumpTruck`, 230×146 (`rive_actor_contracts.dart`) |
| State machine | `DumpTruckMachine` |
| View model | `DumpTruck Data` |

| Property | Type | Source |
|---|---|---|
| `isSleeping` | boolean | `ConstructionController.isSleeping` |
| `facingRight` | boolean | `ConstructionController.facingRight` |
| `isDriving` | boolean | `ConstructionController.isDriving` |
| `isLoaded` | boolean | `ConstructionController.isDumpTruckLoaded` |
| `isTipping` | boolean | `ConstructionController.isDumpTruckTipping` |
| `bounce` | trigger | Tap bounce |

### Crane: wired, no file yet

| Item | Value |
|---|---|
| Asset | `assets/rive/crane.riv` |
| Artboard | `Crane`, 196×276 (`rive_actor_contracts.dart`) |
| State machine | `CraneMachine` |
| View model | `Crane Data` |

| Property | Type | Source |
|---|---|---|
| `isSleeping` | boolean | `ConstructionController.isSleeping` |
| `facingRight` | boolean | `ConstructionController.facingRight` |
| `isDriving` | boolean | `ConstructionController.isDriving` |
| `stackHeight` | number | `ConstructionController.craneStackHeight` |
| `isReacting` | boolean | The shared `ConstructionController.isReacting`, true only while the Crane is the active vehicle |
| `bounce` | trigger | Tap bounce |

### Airplane: wired, no file yet

No file is planned (user decision, 2026-12-10): the sprite's propeller spins in Flame. The sprite tilts and rolls itself; a file does both from `pitch` and `barrelRoll`.

| Item | Value |
|---|---|
| Asset | `assets/rive/airplane.riv` |
| Artboard | `Airplane`, 216×128 (`rive_actor_contracts.dart`) |
| State machine | `AirplaneMachine` |
| View model | `Airplane Data` |

| Property | Type | Source |
|---|---|---|
| `isSleeping` | boolean | `AirplaneSkyController.isSleeping` |
| `pitch` | number (radians) | `AirplaneSkyController.airplanePitchRadians` |
| `barrelRoll` | trigger | `AirplaneSkyEffectType.barrelRoll` |
| `isCelebrating` | boolean | `AirplaneSkyController.isCelebrating` |
| `bounce` | trigger | Tap bounce |

A file can stop its own propeller from `isSleeping`, so there is no propeller property.

### Move & Go runner: ticket 05

| Item | Value |
|---|---|
| Asset | `assets/rive/move_runner.riv` |
| Artboard | `MoveRunner`, 220×260 (`move_and_go_game.dart:1842`) |
| State machine | `MoveRunnerMachine` |
| View model | `MoveRunner Data` |

| Property | Type | Source |
|---|---|---|
| `isSleeping` | boolean | `MoveAndGoController.isSleeping` |
| `pose` | string | `MoveAndGoController.runnerPose`, sent as its name. It is one of: `jogging`, `dodgeLeft`, `dodgeRight`, `jumpUp`, `duckDown`, `wiggleLeft`, `wiggleRight`, `wiggleUp`, `wiggleDown`, `fallenRubbingHead`, `jumpingBackUp`, `celebrateDance`, `sleeping`. |
| `reactionProgress` | number, 0-1 | `MoveAndGoController.reactionProgress` |
| `bounce` | trigger | Tap bounce |

## Checking a file

1. **Get the exact bytes.**
   - Download the export from the local OpenRive server: `curl -o assets/rive/<actor>.riv http://127.0.0.1:<port>/api/projects/<id>/riv`.
   - Don't copy the base64 that `export_riv` returns by hand. It is easy to truncate.
   - The file size must match the size `export_riv` reports.
2. **Run OpenRive `diagnose_project`.** It must report `valid` with `assets: 0`.
3. **Check the names and the look in the real runtime.**
   - Load the file on the host with rive 0.14.11 and `Factory.flutter`.
   - Resolve the artboard, state machine, view model and every property by name and type.
   - Render each state to a PNG and look at it.
   - The host needs `fvm dart run rive_native:setup --clean --platform macos` after any `flutter clean`.
4. **Check on the iPad, unlocked, over USB.**
   - Run `fvm flutter clean` first: incremental device builds have failed to install with a `Flutter.framework` signature error.
   - Then run:
     - `fvm flutter build ios --profile`
     - `xcrun devicectl device install app --device <id> build/ios/iphoneos/Runner.app`
     - `xcrun devicectl device process launch --device <id> --console com.embercitystudio.playbox`
   - This route does not relay `debugPrint`, so the check is visual. The Actor must show the Rive art, not the sprite, and must look right in every state.
   - To read the `[rive]` fallback lines, use `fvm flutter run --profile` instead, when it can attach.

To remove a Rive Actor, delete its `.riv`. The slot falls back to the Flame component with no code change. This does not apply to the Fire Truck, which has no fallback.
