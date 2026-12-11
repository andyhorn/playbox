import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/fire_station_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the simplified Fire Station Flame canvas with raw multi-touch pointer input.
class FireStationStage extends StatefulWidget {
  /// Creates a Fire Station stage widget backed by [world] and shared shell ports.
  const FireStationStage({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    this.random,
    this.riveActors = const NoRiveActorPort(),
  });

  /// Fire Station metadata supplying the daytime sky color.
  final WorldDefinition world;

  /// Clock used for spawn delays, audio throttling, and wave celebration timing.
  final Clock clock;

  /// App-wide parent settings controlling Quiet Mode and Wind-Down sleep.
  final ParentSettingsController parentSettings;

  /// Routed audio port for water spray, siren, celebration, and sleep cues.
  final AudioPort audio;

  /// Optional seeded random generator for deterministic fire-slot selection.
  final math.Random? random;

  /// Supplies Rive files for the Fire Truck Actor.
  final RiveActorPort riveActors;

  @override
  State<FireStationStage> createState() => _FireStationStageState();
}

class _FireStationStageState extends State<FireStationStage> {
  late FireStationController _controller;
  late FireStationGame _game;

  @override
  void initState() {
    super.initState();
    _initGame();
  }

  @override
  void didUpdateWidget(covariant FireStationStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.world.id != widget.world.id ||
        oldWidget.clock != widget.clock ||
        oldWidget.parentSettings != widget.parentSettings ||
        oldWidget.audio != widget.audio ||
        oldWidget.random != widget.random ||
        oldWidget.riveActors != widget.riveActors) {
      _controller.dispose();
      _initGame();
    }
  }

  void _initGame() {
    _controller = FireStationController(
      audio: widget.audio,
      clock: widget.clock,
      parentSettings: widget.parentSettings,
      random: widget.random,
    );
    _game = FireStationGame(
      controller: _controller,
      skyColor: widget.world.skyColor,
      riveActors: widget.riveActors,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) =>
          _game.handlePointerDown(event.pointer, event.localPosition),
      onPointerMove: (event) =>
          _game.handlePointerMove(event.pointer, event.localPosition),
      onPointerUp: (event) =>
          _game.handlePointerUp(event.pointer, event.localPosition),
      onPointerCancel: (event) =>
          _game.handlePointerCancel(event.pointer, event.localPosition),
      child: Stack(
        children: [
          Positioned.fill(child: GameWidget<FireStationGame>(game: _game)),
          const Positioned.fill(child: PaperGrainOverlay()),
        ],
      ),
    );
  }
}
