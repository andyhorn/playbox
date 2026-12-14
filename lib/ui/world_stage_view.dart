import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ui/airplane_sky_stage.dart';
import 'package:playbox/ui/dig_site_stage.dart';
import 'package:playbox/ui/fire_station_stage.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/move_and_go_stage.dart';
import 'package:playbox/ui/shape_sorter_stage.dart';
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
    this.fireStationRandom,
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

  /// Optional seeded random for the Fire Station's choices.
  final math.Random? fireStationRandom;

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
              fireStationRandom: fireStationRandom,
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
    this.fireStationRandom,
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

  /// Optional seeded random for the Fire Station's choices.
  final math.Random? fireStationRandom;

  /// Environment Move & Go opens in.
  final MoveAndGoEnvironment moveAndGoEnvironment;

  /// Called when the player picks a Move & Go environment.
  final ValueChanged<MoveAndGoEnvironment>? onMoveAndGoEnvironmentChanged;

  @override
  Widget build(BuildContext context) {
    return switch (world.id) {
      WorldId.fireStation => FireStationStage(
        key: const ValueKey(WorldId.fireStation),
        world: world,
        clock: clock,
        parentSettings: parentSettings,
        audio: audio,
        riveActors: riveActors,
        random: fireStationRandom,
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
    };
  }
}
