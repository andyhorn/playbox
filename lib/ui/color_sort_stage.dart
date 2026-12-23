import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/controllers/color_sort_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/color_sort_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Color Sort stage: a Flame [ColorSortGame] driven by a
/// [ColorSortController], with raw pointer input translated through the
/// game's camera.
class ColorSortStage extends StatefulWidget {
  /// Creates a Color Sort stage for [world].
  const ColorSortStage({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    this.random,
  });

  /// World being presented.
  final WorldDefinition world;

  /// Clock driving hint and celebration timers.
  final Clock clock;

  /// Parent settings governing Quiet Mode and Wind-Down.
  final ParentSettingsController parentSettings;

  /// Audio port for snap, hint, bounce-back, and praise cues.
  final AudioPort audio;

  /// Optional seeded random generator for deterministic batch deals.
  final math.Random? random;

  @override
  State<ColorSortStage> createState() => _ColorSortStageState();
}

class _ColorSortStageState extends State<ColorSortStage> {
  late ColorSortController _controller;
  late ColorSortGame _game;

  @override
  void initState() {
    super.initState();
    _initGame();
  }

  @override
  void didUpdateWidget(covariant ColorSortStage oldWidget) {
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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _initGame() {
    _controller = ColorSortController(
      audio: widget.audio,
      clock: widget.clock,
      parentSettings: widget.parentSettings,
      random: widget.random,
    );
    _game = ColorSortGame(
      controller: _controller,
      skyColor: widget.world.skyColor,
      boardColor: widget.world.groundColor,
    );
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
          GameWidget<ColorSortGame>(game: _game),
          const Positioned.fill(child: PaperGrainOverlay()),
        ],
      ),
    );
  }
}
