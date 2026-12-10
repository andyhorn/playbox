import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/shape_sorter_controller.dart';
import 'package:playbox/flame/shape_sorter_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the Shape Sorter Activity Flame canvas with raw multi-touch pointer input.
class ShapeSorterStage extends StatefulWidget {
  /// Creates a Shape Sorter stage widget backed by [world] and shared shell ports.
  const ShapeSorterStage({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    this.random,
  });

  /// Shape Sorter metadata supplying daytime backdrop and wooden board colors.
  final WorldDefinition world;

  /// Clock used for hint pulse and 3-of-3 board celebration timers.
  final Clock clock;

  /// App-wide parent settings controlling Quiet Mode and Wind-Down sleep.
  final ParentSettingsController parentSettings;

  /// Routed audio port for snap, hint, bounce-back, celebration, and sleep cues.
  final AudioPort audio;

  /// Optional seeded random generator for deterministic board deals.
  final math.Random? random;

  @override
  State<ShapeSorterStage> createState() => _ShapeSorterStageState();
}

class _ShapeSorterStageState extends State<ShapeSorterStage> {
  late ShapeSorterController _controller;
  late ShapeSorterGame _game;

  @override
  void initState() {
    super.initState();
    _initGame();
  }

  @override
  void didUpdateWidget(covariant ShapeSorterStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.world.id != widget.world.id ||
        oldWidget.clock != widget.clock ||
        oldWidget.parentSettings != widget.parentSettings ||
        oldWidget.audio != widget.audio ||
        oldWidget.random != widget.random) {
      _controller.dispose();
      _initGame();
    }
  }

  void _initGame() {
    _controller = ShapeSorterController(
      audio: widget.audio,
      clock: widget.clock,
      parentSettings: widget.parentSettings,
      random: widget.random,
    );
    _game = ShapeSorterGame(
      controller: _controller,
      skyColor: widget.world.skyColor,
      boardColor: widget.world.groundColor,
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
      onPointerCancel: (event) => _game.handlePointerCancel(event.pointer),
      child: Stack(
        fit: StackFit.expand,
        children: [
          GameWidget<ShapeSorterGame>(game: _game),
          const Positioned.fill(child: PaperGrainOverlay()),
        ],
      ),
    );
  }
}
