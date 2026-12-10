# Move & Go Visual & Calm Animation Rollout (05b)

**Goal:** Upgrade Move & Go to the Warm Picture-Book aesthetic and calm Montessori / Pok Pok animation polish while preserving all playtested mechanics (`5.2s` horizon obstacle approach, quadratic depth curve `0.35*p + 0.65*p^2`, priority `10 → 30` pass-over, stumble-and-rub-head recovery, and clear single-arrow prompt layout).

## Architecture & Seams

1. **Rive Actor Contract & Fallback (`lib/ports/rive_actor_contracts.dart`, `lib/flame/move_and_go_game.dart`)**
   - Add `RiveActorContracts.moveRunner` matching `docs/rive-contracts.md`:
     - `assetPath`: `'assets/rive/move_runner.riv'`
     - `artboard`: `'MoveRunner'`, `artboardSize`: `Size(220, 260)`
     - `stateMachine`: `'MoveRunnerMachine'`
     - `viewModel`: `'MoveRunner Data'`
     - `properties`: `isSleeping` (boolean), `pose` (string), `reactionProgress` (number), `bounce` (trigger)
   - Mix `RiveSlotOwner` into `MoveAndGoGame` and wrap `TrailRunnerComponent` in `RiveActorSlot<TrailRunnerComponent>` synced via `RiveBoolSync`, `RiveEnumSync<RunnerPose>`, `RiveNumberSync`, and `RiveRisingTriggerSync`.
   - Upgrade `TrailRunnerComponent` to the Warm Picture-Book palette (`#5A4032` Deep Walnut outlines, warm linen/terracotta/sage clothing, soft glow halo on `celebrateDance` instead of harsh neon rainbow rings).
   - Note: `assets/rive/move_runner.riv` authoring is tracked as a follow-up in an OpenRive-enabled session because OpenRive MCP tools are unavailable here; `RiveActorSlot` falls back cleanly to `TrailRunnerComponent` when `move_runner.riv` is absent.

2. **World Assets & Preloading (`lib/worlds/world_assets.dart`, `lib/flame/move_and_go_game.dart`)**
   - Register 13 Move & Go PNGs in `WorldAssets`:
     - Backdrops (`1366×1024`): `move_forest_backdrop.png`, `move_city_backdrop.png`
     - Roadside props (transparent PNG): `move_forest_pine.png`, `move_city_shop.png`
     - 9 obstacle sprites (transparent PNG): `move_obstacle_boulder.png`, `move_obstacle_log.png`, `move_obstacle_branch.png`, `move_obstacle_log_arch.png`, `move_obstacle_car.png`, `move_obstacle_person.png`, `move_obstacle_pet.png`, `move_obstacle_awning.png`, `move_obstacle_traffic_light.png`
   - Expose `WorldAssets.moveAndGoImageAssetPaths` and include them in `WorldAssets.activeImageAssetPaths`.
   - Preload in `MoveAndGoGame.onLoad()` with graceful fallback to procedural Warm Picture-Book rendering when sprites are not loaded (e.g. headless widget tests).

3. **Backdrops, Obstacles, Calm Celebration & Wind-Down (`lib/flame/move_and_go_game.dart`, `lib/ui/move_and_go_stage.dart`)**
   - `AdventurePathBackdrop`: Draw `move_forest_backdrop.png` / `move_city_backdrop.png` tinted by `WindDownFade.nightness`, keep the procedural perspective dirt path / town street and continuous scroll motion, and render `move_forest_pine.png` / `move_city_shop.png` along the scrolling perspective pairs when loaded.
   - `MoveAndGoObstacleComponent`: Render the loaded obstacle sprite with `nightTintPaint` and subtle Flame sway/bob, keeping `horizonObstacleY = 382.0`, `runnerContactY = 646.0`, `horizonScale = 0.22`, `arrivalScale = 1.05`, and priority `10 → 30` pass-over unchanged.
   - Celebration & Particles: Replace the 5 rainbow burst columns in `MoveAndGoGame._handleEffect(MoveAndGoEffectType.rainbowCelebration)` with calm `createFloatingStarParticles` (halved in Quiet Mode) + soft warm glow; soften step-reward and bounce particles.
   - Wind-Down & Paper Grain: Wire `WindDownFade` (`MoveAndGoGame.fade`), `SleepAtmosphereComponent`, and `NightSkyComponent(opacity: () => _fade.nightness)` in `MoveAndGoGame`, and layer `PaperGrainOverlay` in `MoveAndGoStage` without intercepting pointer events.

4. **Verification**
   - TDD vertical slices across the 3 confirmed seams in `test/ui/move_and_go_flow_test.dart` and `test/ui/sprite_assets_test.dart`.
   - `fvm flutter analyze` and `fvm flutter test`.
