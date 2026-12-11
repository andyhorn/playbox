# 05 — Activities Visual & Calm Animation Rollout (Shape Sorter, Move & Go)

Status: resolved
Blocked by: 01, 03

## Goal
Upgrade Shape Sorter and Move & Go to the cohesive Warm Picture-Book aesthetic and calm Montessori / Pok Pok animation polish while preserving all playtested mechanics (`52.5px` snap radius, 12 shapes, `5.2s` horizon obstacle approach, stumble-and-rub-head recovery).

## Scope
- **Shape Sorter:** Warm birch/beech wooden puzzle board resting on a soft linen playmat, hand-painted tactile wooden shape blocks with soft bevels & warm-brown edges, calm glowing snap feedback, and gentle floating paper-star + warm sunburst 3-of-3 celebration.
- **Move & Go:** Warm picture-book Forest Trail (painted pines, sunbeams, mossy logs, woodland archway) and Storybook Town Street (watercolor cottages/shops, painted cars, friendly pedestrians/pets, striped awnings), rear-facing storybook explorer (Rive slot + articulated Warm Picture-Book Flame fallback), and calm floating-star celebration.
- Smooth Wind-Down twilight & paper-grain overlay matching the Worlds.
- Wire this ticket's Actors through `RiveActorSlot` (`lib/flame/rive_actor_slot.dart`), following `docs/rive-contracts.md`. Ship a `.riv` only where it beats the sprite.

## Stages

The ticket ships in two stages, each with its own plan, build, and merge:

- **05a: Shape Sorter.** **Done** (user approved on 2026-12-10). Plan: `docs/plan/2026-12-10-feat-shape-sorter-visual-rollout-plan.md`.
  - Generated `1366×1024` Warm Picture-Book **soft linen playmat** PNG (`assets/images/shape_sorter_playmat.png`), plus `PaperGrainOverlay` in `ShapeSorterStage`.
  - Procedurally painted birch/beech wooden puzzle board (centered inside the linen playmat), 3 cutouts, and 12 beveled wooden shape blocks with `#5A4032` Deep Walnut edges (preserving the `52.5px` snap radius and 12 shapes).
  - Calm celebration: soft slower warm sunburst + `createFloatingStarParticles` (halved in Quiet Mode), removing falling confetti and rainbow arch; softened warm-gold snap glow + rising stars.
  - Smooth `WindDownFade` + `SleepAtmosphereComponent` twilight dimming.
- **05b: Move & Go.** **Done** (2026-12-11). Plan: `docs/plan/2026-12-10-feat-move-and-go-visual-rollout-plan.md`.
  - Wired `RiveActorContracts.moveRunner`, `RiveActorSlot<TrailRunnerComponent>`, and `RiveSlotOwner` in `MoveAndGoGame`, with `TrailRunnerComponent` upgraded to Warm Picture-Book `#5A4032` Deep Walnut outlines and soft warm celebration glow as fallback. Authored and exported `assets/rive/move_runner.riv` (`MoveRunner` 220×260, `MoveRunnerMachine`, `MoveRunner Data`, 13 `RunnerPose` states + `bounce` + `isSleeping`, verified with `diagnose_project` and `Factory.flutter` host test `test/ports/move_runner_riv_test.dart`).
  - Generated, approved, and wired `assets/images/move_forest_backdrop.png`, `assets/images/move_city_backdrop.png` (`1366×1024`), `assets/images/move_forest_pine.png`, `assets/images/move_city_shop.png`, and all 9 transparent obstacle PNGs (`move_obstacle_boulder.png`, `move_obstacle_log.png`, `move_obstacle_branch.png`, `move_obstacle_log_arch.png`, `move_obstacle_car.png`, `move_obstacle_pet.png`, `move_obstacle_awning.png`, `move_obstacle_traffic_light.png`, `move_obstacle_person.png`) with `WorldAssets.spritePaint` twilight dimming and subtle obstacle bob (`1.8px`).
  - Calm celebration: kept `celebrateDance` + replaced burst columns / bright rings with `createFloatingStarParticles` (halved in Quiet Mode) + soft warm glow.
  - Smooth `WindDownFade` + `SleepAtmosphereComponent` + `NightSkyComponent` + `PaperGrainOverlay` in `MoveAndGoStage`.
