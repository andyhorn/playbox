import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/controllers/dig_site_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/dig_site_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the Dig Site Dump Truck Load Flame canvas with raw multi-touch
/// pointer input.
class DigSiteStage extends StatefulWidget {
  /// Creates a Dig Site stage for [world] with shared shell ports.
  const DigSiteStage({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    this.random,
    this.riveActors = const NoRiveActorPort(),
  });

  /// Dig Site metadata supplying virtual stage size and daytime sky colour.
  final WorldDefinition world;

  /// Clock used for audio cooldowns.
  final Clock clock;

  /// App-wide parent settings controlling Quiet Mode and Wind-Down sleep.
  final ParentSettingsController parentSettings;

  /// Routed audio port for smash, rubble, honk, celebration and sleep cues.
  final AudioPort audio;

  /// Optional seeded random generator for deterministic Loads and boulders.
  final math.Random? random;

  /// Supplies Rive files for the Dump Truck Actor.
  final RiveActorPort riveActors;

  @override
  State<DigSiteStage> createState() => _DigSiteStageState();
}

class _DigSiteStageState extends State<DigSiteStage> {
  late DigSiteController _controller;
  late DigSiteGame _game;

  @override
  void initState() {
    super.initState();
    _initStage();
  }

  @override
  void didUpdateWidget(covariant DigSiteStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.world.id != widget.world.id ||
        oldWidget.clock != widget.clock ||
        oldWidget.parentSettings != widget.parentSettings ||
        oldWidget.audio != widget.audio ||
        oldWidget.random != widget.random ||
        oldWidget.riveActors != widget.riveActors) {
      _controller.dispose();
      _initStage();
    }
  }

  void _initStage() {
    _controller = DigSiteController(
      audio: widget.audio,
      clock: widget.clock,
      parentSettings: widget.parentSettings,
      random: widget.random,
      viewportSize: Size(widget.world.virtualWidth, widget.world.virtualHeight),
    );
    _game = DigSiteGame(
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
      onPointerUp: (event) => _game.handlePointerEnd(event.pointer),
      onPointerCancel: (event) => _game.handlePointerEnd(event.pointer),
      child: Stack(
        children: [
          Positioned.fill(child: GameWidget<DigSiteGame>(game: _game)),
          const Positioned.fill(child: PaperGrainOverlay()),
        ],
      ),
    );
  }
}
