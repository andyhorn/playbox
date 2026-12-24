import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/train_yard_controller.dart';
import 'package:playbox/flame/train_yard_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the Train Yard looping train Flame canvas with raw multi-touch input.
class TrainYardStage extends StatefulWidget {
  /// Creates a Train Yard stage for [world] with shared shell ports.
  const TrainYardStage({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    this.random,
  });

  /// Train Yard metadata supplying virtual stage size and daytime fallback color.
  final WorldDefinition world;

  /// Clock used for open-meadow chug sound cooldowns.
  final Clock clock;

  /// App-wide parent settings controlling Quiet Mode and Wind-Down sleep.
  final ParentSettingsController parentSettings;

  /// Routed audio port for whistle, bell, chug, hop, fanfare, and sleep cues.
  final AudioPort audio;

  /// Optional seeded random generator for deterministic hiding spots and rounds.
  final math.Random? random;

  @override
  State<TrainYardStage> createState() => _TrainYardStageState();
}

class _TrainYardStageState extends State<TrainYardStage> {
  late TrainYardController _controller;
  late TrainYardGame _game;

  @override
  void initState() {
    super.initState();
    _initStage();
  }

  @override
  void didUpdateWidget(covariant TrainYardStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.world.id != widget.world.id ||
        oldWidget.clock != widget.clock ||
        oldWidget.parentSettings != widget.parentSettings ||
        oldWidget.audio != widget.audio ||
        oldWidget.random != widget.random) {
      _controller.dispose();
      _initStage();
    }
  }

  void _initStage() {
    _controller = TrainYardController(
      audio: widget.audio,
      clock: widget.clock,
      parentSettings: widget.parentSettings,
      random: widget.random,
      viewportSize: Size(widget.world.virtualWidth, widget.world.virtualHeight),
    );
    _game = TrainYardGame(
      controller: _controller,
      skyColor: widget.world.skyColor,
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
      onPointerUp: (event) => _game.handlePointerEnd(event.pointer),
      onPointerCancel: (event) => _game.handlePointerEnd(event.pointer),
      child: Stack(
        children: [
          Positioned.fill(child: GameWidget<TrainYardGame>(game: _game)),
          const Positioned.fill(child: PaperGrainOverlay()),
        ],
      ),
    );
  }
}
