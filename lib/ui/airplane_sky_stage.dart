import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/airplane_sky_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the Airplane Sky Flame canvas alongside oversized Up and Down hold controls.
class AirplaneSkyStage extends StatefulWidget {
  /// Creates an Airplane Sky stage widget for [world] and shared shell ports.
  const AirplaneSkyStage({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    this.random,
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

  @override
  State<AirplaneSkyStage> createState() => _AirplaneSkyStageState();
}

class _AirplaneSkyStageState extends State<AirplaneSkyStage> {
  late AirplaneSkyController _controller;
  late AirplaneSkyGame _game;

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
        oldWidget.random != widget.random) {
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
    _game = AirplaneSkyGame(
      controller: _controller,
      skyColor: widget.world.skyColor,
      horizonColor: widget.world.groundColor,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 500;
        final edgePadding = compact ? 16.0 : 24.0;
        final gap = compact ? 14.0 : 20.0;

        return ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            return Stack(
              children: [
                Positioned.fill(
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (event) =>
                        _game.handlePointerDown(event.localPosition),
                    child: GameWidget<AirplaneSkyGame>(game: _game),
                  ),
                ),
                if (!_controller.isSleeping)
                  Positioned(
                    right: edgePadding,
                    bottom: edgePadding,
                    child: SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AltitudeHoldButton(
                            icon: Icons.arrow_upward_rounded,
                            semanticsLabel: 'Fly Up',
                            color: const Color(0xFFFFA726),
                            pressedColor: const Color(0xFFFB8C00),
                            compact: compact,
                            onActiveChanged: _controller.setHoldingUp,
                          ),
                          SizedBox(height: gap),
                          AltitudeHoldButton(
                            icon: Icons.arrow_downward_rounded,
                            semanticsLabel: 'Fly Down',
                            color: const Color(0xFF26A69A),
                            pressedColor: const Color(0xFF00897B),
                            compact: compact,
                            onActiveChanged: _controller.setHoldingDown,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Oversized, icon-only circular hold button for vertical Airplane flight.
class AltitudeHoldButton extends StatefulWidget {
  /// Creates a press-and-hold vertical flight button with [icon] and [semanticsLabel].
  const AltitudeHoldButton({
    super.key,
    required this.icon,
    required this.semanticsLabel,
    required this.color,
    required this.pressedColor,
    required this.compact,
    required this.onActiveChanged,
  });

  /// Bold arrow icon indicating upward or downward flight with zero text labels.
  final IconData icon;

  /// Screen-reader and test-harness accessibility label for this control.
  final String semanticsLabel;

  /// Cheerful idle fill color for this altitude button.
  final Color color;

  /// Tactile pressed fill color while at least one pointer holds this button.
  final Color pressedColor;

  /// Whether to use compact dimensions on shorter landscape viewports.
  final bool compact;

  /// Called with `true` while at least one pointer holds the button, else `false`.
  final ValueChanged<bool> onActiveChanged;

  @override
  State<AltitudeHoldButton> createState() => _AltitudeHoldButtonState();
}

class _AltitudeHoldButtonState extends State<AltitudeHoldButton> {
  final Set<int> _activePointers = {};

  void _handlePointerDown(PointerDownEvent event) {
    final wasEmpty = _activePointers.isEmpty;
    _activePointers.add(event.pointer);
    if (wasEmpty) {
      setState(() {});
      widget.onActiveChanged(true);
    }
  }

  void _handlePointerRelease(PointerEvent event) {
    if (!_activePointers.remove(event.pointer)) return;
    if (_activePointers.isEmpty) {
      if (mounted) {
        setState(() {});
      }
      widget.onActiveChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pressed = _activePointers.isNotEmpty;
    final buttonSize = widget.compact ? 78.0 : 124.0;
    final iconSize = widget.compact ? 44.0 : 68.0;

    return Semantics(
      button: true,
      label: widget.semanticsLabel,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handlePointerDown,
        onPointerUp: _handlePointerRelease,
        onPointerCancel: _handlePointerRelease,
        child: AnimatedScale(
          scale: pressed ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 80),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: pressed ? widget.pressedColor : widget.color,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white,
                width: widget.compact ? 4 : 5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: pressed ? 0.14 : 0.24),
                  blurRadius: pressed ? 4 : 12,
                  offset: Offset(0, pressed ? 2 : 6),
                ),
              ],
            ),
            child: SizedBox(
              width: buttonSize,
              height: buttonSize,
              child: Icon(
                widget.icon,
                size: iconSize,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
