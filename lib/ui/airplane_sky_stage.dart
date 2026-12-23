import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/airplane_sky_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the Airplane Sky Flame canvas, flown by dragging a finger anywhere in the sky.
class AirplaneSkyStage extends StatefulWidget {
  /// Creates an Airplane Sky stage widget for [world] and shared shell ports.
  const AirplaneSkyStage({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    this.random,
    this.riveActors = const NoRiveActorPort(),
  });

  /// Airplane Sky metadata supplying daytime sky and horizon colors.
  final WorldDefinition world;

  /// Clock used for celebration and World stage timing.
  final Clock clock;

  /// App-wide parent settings controlling Quiet Mode and Wind-Down sleep.
  final ParentSettingsController parentSettings;

  /// Routed audio port for flight, collection, celebration, and sleep cues.
  final AudioPort audio;

  /// Optional seeded random generator for deterministic sky target spawns.
  final math.Random? random;

  /// Supplies Rive files for the Airplane Actor.
  final RiveActorPort riveActors;

  @override
  State<AirplaneSkyStage> createState() => _AirplaneSkyStageState();
}

class _AirplaneSkyStageState extends State<AirplaneSkyStage> {
  late AirplaneSkyController _controller;
  late AirplaneSkyGame _game;
  bool _lastIsSleeping = false;

  @override
  void initState() {
    super.initState();
    _initGame();
  }

  @override
  void didUpdateWidget(covariant AirplaneSkyStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.world.id != widget.world.id ||
        oldWidget.clock != widget.clock ||
        oldWidget.parentSettings != widget.parentSettings ||
        oldWidget.audio != widget.audio ||
        oldWidget.random != widget.random ||
        oldWidget.riveActors != widget.riveActors) {
      _controller.removeListener(_onControllerChanged);
      _controller.dispose();
      _initGame();
    }
  }

  void _initGame() {
    _controller = AirplaneSkyController(
      audio: widget.audio,
      clock: widget.clock,
      parentSettings: widget.parentSettings,
      random: widget.random,
    );
    _lastIsSleeping = _controller.isSleeping;
    _controller.addListener(_onControllerChanged);
    _game = AirplaneSkyGame(
      controller: _controller,
      skyColor: widget.world.skyColor,
      riveActors: widget.riveActors,
    );
  }

  // Rebuild when sleep flips so GameWidget re-reads backgroundColor() for the
  // letterbox strips around the fixed-resolution canvas.
  void _onControllerChanged() {
    final sleeping = _controller.isSleeping;
    if (sleeping == _lastIsSleeping) return;
    _lastIsSleeping = sleeping;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Fly the Plane',
      container: true,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) =>
            _game.handlePointerDown(event.pointer, event.localPosition),
        onPointerMove: (event) =>
            _game.handlePointerMove(event.pointer, event.localPosition),
        onPointerUp: (event) =>
            _game.handlePointerUp(event.pointer, event.localPosition),
        onPointerCancel: (event) => _game.handlePointerCancel(event.pointer),
        child: Stack(
          children: [
            Positioned.fill(
              child: GameWidget<AirplaneSkyGame>(game: _game),
            ),
            const Positioned.fill(child: PaperGrainOverlay()),
          ],
        ),
      ),
    );
  }
}
