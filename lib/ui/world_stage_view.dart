import 'package:flutter/material.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ui/airplane_sky_stage.dart';
import 'package:playbox/ui/bug_garden_stage.dart';
import 'package:playbox/ui/color_sort_stage.dart';
import 'package:playbox/ui/dig_site_stage.dart';
import 'package:playbox/ui/fire_alarm_stage.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/move_and_go_stage.dart';
import 'package:playbox/ui/ocean_reef_stage.dart';
import 'package:playbox/ui/shape_sorter_stage.dart';
import 'package:playbox/ui/slime_lab_stage.dart';
import 'package:playbox/ui/train_yard_stage.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the active Flame World stage alongside the two-tap Home return button.
class WorldStageView extends StatelessWidget {
  /// Creates a stage view for [world] with shared shell ports and return callback.
  const WorldStageView({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    required this.onReturnHome,
    this.riveActors = const NoRiveActorPort(),
    this.moveAndGoEnvironment = MoveAndGoEnvironment.cityStreet,
    this.onMoveAndGoEnvironmentChanged,
  });

  /// Active World definition determining which stage and palette to render.
  final WorldDefinition world;

  /// Clock used by the Home button countdown and active World stage timers.
  final Clock clock;

  /// App-wide parent settings controlling Quiet Mode and Wind-Down sleep.
  final ParentSettingsController parentSettings;

  /// Routed audio port passed to the active World stage.
  final AudioPort audio;

  /// Called when the child confirms returning home via the two-tap Home button.
  final VoidCallback onReturnHome;

  /// Supplies Rive files for World Actors.
  final RiveActorPort riveActors;

  /// Environment Move & Go opens in, kept by the shell for the app session.
  final MoveAndGoEnvironment moveAndGoEnvironment;

  /// Called when the player picks a Move & Go environment.
  final ValueChanged<MoveAndGoEnvironment>? onMoveAndGoEnvironmentChanged;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: WorldStageRouter(
              world: world,
              clock: clock,
              parentSettings: parentSettings,
              audio: audio,
              riveActors: riveActors,
              moveAndGoEnvironment: moveAndGoEnvironment,
              onMoveAndGoEnvironmentChanged: onMoveAndGoEnvironmentChanged,
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            child: SafeArea(
              child: HomeButton(clock: clock, onReturnHome: onReturnHome),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dispatches each [WorldId] directly to its dedicated World stage widget.
class WorldStageRouter extends StatelessWidget {
  /// Creates a per-[WorldId] stage router for [world].
  const WorldStageRouter({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    this.riveActors = const NoRiveActorPort(),
    this.moveAndGoEnvironment = MoveAndGoEnvironment.cityStreet,
    this.onMoveAndGoEnvironmentChanged,
  });

  /// Active World definition selecting the routed stage widget.
  final WorldDefinition world;

  /// Clock passed to the routed World stage.
  final Clock clock;

  /// App-wide parent settings passed to the routed World stage.
  final ParentSettingsController parentSettings;

  /// Routed audio port passed to the routed World stage.
  final AudioPort audio;

  /// Supplies Rive files for World Actors.
  final RiveActorPort riveActors;

  /// Environment Move & Go opens in.
  final MoveAndGoEnvironment moveAndGoEnvironment;

  /// Called when the player picks a Move & Go environment.
  final ValueChanged<MoveAndGoEnvironment>? onMoveAndGoEnvironmentChanged;

  @override
  Widget build(BuildContext context) {
    return switch (world.id) {
      WorldId.fireStation => FireAlarmStage(
        key: const ValueKey(WorldId.fireStation),
        world: world,
        clock: clock,
        parentSettings: parentSettings,
        audio: audio,
        riveActors: riveActors,
      ),
      WorldId.digSite => DigSiteStage(
        key: const ValueKey(WorldId.digSite),
        world: world,
        clock: clock,
        parentSettings: parentSettings,
        audio: audio,
        riveActors: riveActors,
      ),
      WorldId.airplaneSky => AirplaneSkyStage(
        key: const ValueKey(WorldId.airplaneSky),
        world: world,
        clock: clock,
        parentSettings: parentSettings,
        audio: audio,
        riveActors: riveActors,
      ),
      WorldId.oceanReef => OceanReefStage(
        key: const ValueKey(WorldId.oceanReef),
        world: world,
        clock: clock,
        parentSettings: parentSettings,
        audio: audio,
      ),
      WorldId.slimeLab => SlimeLabStage(
        key: const ValueKey(WorldId.slimeLab),
        world: world,
        clock: clock,
        parentSettings: parentSettings,
        audio: audio,
      ),
      WorldId.trainYard => TrainYardStage(
        key: const ValueKey(WorldId.trainYard),
        world: world,
        clock: clock,
        parentSettings: parentSettings,
        audio: audio,
      ),
      WorldId.bugGarden => BugGardenStage(
        key: const ValueKey(WorldId.bugGarden),
        world: world,
        clock: clock,
        parentSettings: parentSettings,
        audio: audio,
      ),
      WorldId.shapeSorter => ShapeSorterStage(
        key: const ValueKey(WorldId.shapeSorter),
        world: world,
        clock: clock,
        parentSettings: parentSettings,
        audio: audio,
      ),
      WorldId.moveAndGo => MoveAndGoStage(
        key: const ValueKey(WorldId.moveAndGo),
        world: world,
        clock: clock,
        parentSettings: parentSettings,
        audio: audio,
        riveActors: riveActors,
        initialEnvironment: moveAndGoEnvironment,
        onEnvironmentChanged: onMoveAndGoEnvironmentChanged,
      ),
      WorldId.colorSort => ColorSortStage(
        key: const ValueKey(WorldId.colorSort),
        world: world,
        clock: clock,
        parentSettings: parentSettings,
        audio: audio,
      ),
    };
  }
}
