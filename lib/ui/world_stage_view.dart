import 'package:flutter/material.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/dig_site_stage.dart';
import 'package:playbox/ui/fire_station_stage.dart';
import 'package:playbox/ui/home_hold_button.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the active Flame World stage alongside the 0.8s Home return button.
class WorldStageView extends StatelessWidget {
  /// Creates a stage view for [world] with shared shell ports and return callback.
  const WorldStageView({
    super.key,
    required this.world,
    required this.clock,
    required this.settings,
    required this.parentSettings,
    required this.audio,
    required this.onReturnHome,
  });

  final WorldDefinition world;
  final Clock clock;
  final SettingsStore settings;
  final ParentSettingsController parentSettings;
  final AudioPort audio;
  final VoidCallback onReturnHome;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: WorldStageRouter(
              world: world,
              clock: clock,
              settings: settings,
              parentSettings: parentSettings,
              audio: audio,
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            child: SafeArea(
              child: HomeHoldButton(
                clock: clock,
                onReturnHome: onReturnHome,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dispatches each [WorldId] to its dedicated World stage host widget.
class WorldStageRouter extends StatelessWidget {
  /// Creates a per-[WorldId] stage router for [world].
  const WorldStageRouter({
    super.key,
    required this.world,
    required this.clock,
    required this.settings,
    required this.parentSettings,
    required this.audio,
  });

  final WorldDefinition world;
  final Clock clock;
  final SettingsStore settings;
  final ParentSettingsController parentSettings;
  final AudioPort audio;

  @override
  Widget build(BuildContext context) {
    return switch (world.id) {
      WorldId.fireStation => FireStationStageHost(
        key: const ValueKey(WorldId.fireStation),
        world: world,
        clock: clock,
        settings: settings,
        parentSettings: parentSettings,
        audio: audio,
      ),
      WorldId.digSite => DigSiteStageHost(
        key: const ValueKey(WorldId.digSite),
        world: world,
        clock: clock,
        settings: settings,
        parentSettings: parentSettings,
        audio: audio,
      ),
    };
  }
}

/// Stage host slot for the Fire Station World.
class FireStationStageHost extends StatelessWidget {
  /// Creates the Fire Station World stage host.
  const FireStationStageHost({
    super.key,
    required this.world,
    required this.clock,
    required this.settings,
    required this.parentSettings,
    required this.audio,
  });

  final WorldDefinition world;
  final Clock clock;
  final SettingsStore settings;
  final ParentSettingsController parentSettings;
  final AudioPort audio;

  @override
  Widget build(BuildContext context) {
    return FireStationStage(
      world: world,
      clock: clock,
      parentSettings: parentSettings,
      audio: audio,
    );
  }
}

/// Stage host slot for the Dig Site World.
class DigSiteStageHost extends StatelessWidget {
  /// Creates the Dig Site World stage host.
  const DigSiteStageHost({
    super.key,
    required this.world,
    required this.clock,
    required this.settings,
    required this.parentSettings,
    required this.audio,
  });

  final WorldDefinition world;
  final Clock clock;
  final SettingsStore settings;
  final ParentSettingsController parentSettings;
  final AudioPort audio;

  @override
  Widget build(BuildContext context) {
    return DigSiteStage(
      world: world,
      clock: clock,
      parentSettings: parentSettings,
      audio: audio,
    );
  }
}
