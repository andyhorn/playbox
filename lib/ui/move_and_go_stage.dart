import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/move_and_go_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the Move & Go Flame canvas and oversized 4-way directional arrow overlay.
class MoveAndGoStage extends StatefulWidget {
  /// Creates a Move & Go stage widget for [world] and shared shell ports.
  const MoveAndGoStage({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    this.initialEnvironment = MoveAndGoEnvironment.forestTrail,
    this.random,
  });

  /// Move & Go metadata supplying virtual canvas dimensions and daytime colors.
  final WorldDefinition world;

  /// Clock used for Prompt timing, idle nudges, and celebration pacing.
  final Clock clock;

  /// App-wide parent settings controlling Quiet Mode and Wind-Down sleep.
  final ParentSettingsController parentSettings;

  /// Routed audio port for spoken Prompts, rewards, celebration, and sleep cues.
  final AudioPort audio;

  /// Starting scenic course environment for the Move & Go runner.
  final MoveAndGoEnvironment initialEnvironment;

  /// Optional seeded random generator for deterministic Prompt sequences.
  final math.Random? random;

  @override
  State<MoveAndGoStage> createState() => _MoveAndGoStageState();
}

class _MoveAndGoStageState extends State<MoveAndGoStage> {
  late MoveAndGoController _controller;
  late MoveAndGoGame _game;

  @override
  void initState() {
    super.initState();
    _initStage();
  }

  @override
  void didUpdateWidget(covariant MoveAndGoStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.world.id != widget.world.id ||
        oldWidget.clock != widget.clock ||
        oldWidget.parentSettings != widget.parentSettings ||
        oldWidget.audio != widget.audio ||
        oldWidget.initialEnvironment != widget.initialEnvironment ||
        oldWidget.random != widget.random) {
      _controller.dispose();
      _initStage();
    }
  }

  void _initStage() {
    _controller = MoveAndGoController(
      audio: widget.audio,
      clock: widget.clock,
      parentSettings: widget.parentSettings,
      viewportSize: Size(widget.world.virtualWidth, widget.world.virtualHeight),
      initialEnvironment: widget.initialEnvironment,
      random: widget.random,
    );
    _game = MoveAndGoGame(
      controller: _controller,
      skyColor: widget.world.skyColor,
      groundColor: widget.world.groundColor,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final compact = MediaQuery.sizeOf(context).height < 500;
        final edgePadding = compact ? 16.0 : 28.0;
        final gap = compact ? 14.0 : 20.0;
        final activePrompt = _controller.isPrompting
            ? _controller.currentDirection
            : null;
        final pulseVersion = _controller.promptPulseVersion;

        return Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (event) =>
                    _game.handlePointerDown(event.localPosition),
                child: GameWidget<MoveAndGoGame>(game: _game),
              ),
            ),
            if (!_controller.isSleeping) ...[
              Positioned(
                left: edgePadding,
                bottom: edgePadding,
                child: SafeArea(
                  top: false,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DirectionalArrowButton(
                        direction: MoveDirection.left,
                        icon: Icons.arrow_back_rounded,
                        semanticsLabel: 'Go Left',
                        isPrompted: activePrompt == MoveDirection.left,
                        pulseVersion: pulseVersion,
                        compact: compact,
                        onPressed: () =>
                            _controller.pressDirection(MoveDirection.left),
                      ),
                      SizedBox(width: gap),
                      DirectionalArrowButton(
                        direction: MoveDirection.right,
                        icon: Icons.arrow_forward_rounded,
                        semanticsLabel: 'Go Right',
                        isPrompted: activePrompt == MoveDirection.right,
                        pulseVersion: pulseVersion,
                        compact: compact,
                        onPressed: () =>
                            _controller.pressDirection(MoveDirection.right),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: edgePadding,
                bottom: edgePadding,
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DirectionalArrowButton(
                        direction: MoveDirection.up,
                        icon: Icons.arrow_upward_rounded,
                        semanticsLabel: 'Jump Up',
                        isPrompted: activePrompt == MoveDirection.up,
                        pulseVersion: pulseVersion,
                        compact: compact,
                        onPressed: () =>
                            _controller.pressDirection(MoveDirection.up),
                      ),
                      SizedBox(height: gap),
                      DirectionalArrowButton(
                        direction: MoveDirection.down,
                        icon: Icons.arrow_downward_rounded,
                        semanticsLabel: 'Duck Down',
                        isPrompted: activePrompt == MoveDirection.down,
                        pulseVersion: pulseVersion,
                        compact: compact,
                        onPressed: () =>
                            _controller.pressDirection(MoveDirection.down),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Oversized, icon-only directional arrow button with raw-pointer multi-touch and glow pulse.
class DirectionalArrowButton extends StatefulWidget {
  /// Creates an icon-only Move & Go arrow button for [direction].
  const DirectionalArrowButton({
    super.key,
    required this.direction,
    required this.icon,
    required this.semanticsLabel,
    required this.isPrompted,
    required this.pulseVersion,
    required this.compact,
    required this.onPressed,
  });

  /// Canonical Move & Go direction represented by this control.
  final MoveDirection direction;

  /// Bold arrow icon drawn on the button with zero text labels.
  final IconData icon;

  /// Screen-reader and test-harness accessibility label for this control.
  final String semanticsLabel;

  /// Whether this button matches the currently active Move & Go Prompt.
  final bool isPrompted;

  /// Monotonic counter incremented to re-pulse the glowing target button.
  final int pulseVersion;

  /// Whether to use compact dimensions on shorter landscape viewports.
  final bool compact;

  /// Called immediately on raw pointer down so resting palms never block taps.
  final VoidCallback onPressed;

  @override
  State<DirectionalArrowButton> createState() => _DirectionalArrowButtonState();
}

class _DirectionalArrowButtonState extends State<DirectionalArrowButton>
    with SingleTickerProviderStateMixin {
  final Set<int> _activePointers = {};
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    if (widget.isPrompted) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant DirectionalArrowButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPrompted && !oldWidget.isPrompted) {
      _pulseController.repeat(reverse: true);
    } else if (!widget.isPrompted && oldWidget.isPrompted) {
      _pulseController.stop();
      _pulseController.value = 0;
    } else if (widget.isPrompted &&
        widget.pulseVersion != oldWidget.pulseVersion) {
      _pulseController.forward(from: 0).then((_) {
        if (mounted && widget.isPrompted) {
          _pulseController.repeat(reverse: true);
        }
      });
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    final wasEmpty = _activePointers.isEmpty;
    _activePointers.add(event.pointer);
    if (wasEmpty) {
      setState(() {});
      widget.onPressed();
    }
  }

  void _handlePointerRelease(PointerEvent event) {
    if (!_activePointers.remove(event.pointer)) return;
    if (mounted && _activePointers.isEmpty) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pressed = _activePointers.isNotEmpty;
    final buttonSize = widget.compact ? 76.0 : 124.0;
    final iconSize = widget.compact ? 44.0 : 68.0;
    final baseColor = moveDirectionAccentColor(widget.direction);

    return Semantics(
      button: true,
      selected: widget.isPrompted,
      label: widget.semanticsLabel,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handlePointerDown,
        onPointerUp: _handlePointerRelease,
        onPointerCancel: _handlePointerRelease,
        child: AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            final pulseValue = widget.isPrompted ? _pulseController.value : 0.0;
            final scale = pressed
                ? 0.92
                : widget.isPrompted
                    ? 1.0 + pulseValue * 0.08
                    : 0.96;
            final fillColor = widget.isPrompted
                ? baseColor
                : baseColor.withValues(alpha: 0.78);
            final borderColor = widget.isPrompted
                ? const Color(0xFFFFEE58)
                : const Color(0xE6FFFFFF);

            return Transform.scale(
              scale: scale,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fillColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: borderColor,
                    width: widget.isPrompted ? 7 : 4,
                  ),
                  boxShadow: [
                    if (widget.isPrompted)
                      BoxShadow(
                        color: const Color(0xFFFFEE58).withValues(
                          alpha: 0.55 + pulseValue * 0.35,
                        ),
                        blurRadius: 18 + pulseValue * 16,
                        spreadRadius: 4 + pulseValue * 5,
                      ),
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: pressed ? 0.14 : 0.24,
                      ),
                      blurRadius: pressed ? 4 : 12,
                      offset: Offset(0, pressed ? 2 : 6),
                    ),
                  ],
                ),
                child: child,
              ),
            );
          },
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
    );
  }
}
