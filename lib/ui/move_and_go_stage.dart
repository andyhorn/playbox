import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/move_and_go_game.dart';
import 'package:playbox/flame/world_stage_primitives.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/ui/storybook_palette.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the Move & Go Flame canvas and the oversized arrow for the active prompt, placed around the runner.
class MoveAndGoStage extends StatefulWidget {
  /// Creates a Move & Go stage widget for [world] and shared shell ports.
  const MoveAndGoStage({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    this.initialEnvironment = MoveAndGoEnvironment.cityStreet,
    this.onEnvironmentChanged,
    this.random,
    this.riveActors = const NoRiveActorPort(),
  });

  /// Move & Go metadata supplying virtual canvas dimensions and daytime colors.
  final WorldDefinition world;

  /// Clock used for Prompt timing, idle nudges, and celebration pacing.
  final Clock clock;

  /// App-wide parent settings controlling Quiet Mode and Wind-Down sleep.
  final ParentSettingsController parentSettings;

  /// Routed audio port for spoken Prompts, rewards, celebration, and sleep cues.
  final AudioPort audio;

  /// Scenic course environment the runner starts in; read once when the stage opens.
  final MoveAndGoEnvironment initialEnvironment;

  /// Called when the player picks a different environment, so the choice can outlive this stage.
  final ValueChanged<MoveAndGoEnvironment>? onEnvironmentChanged;

  /// Optional seeded random generator for deterministic Prompt sequences.
  final math.Random? random;

  /// Supplies Rive files for Actors; defaults to showing the Flame fallback.
  final RiveActorPort riveActors;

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
        oldWidget.random != widget.random ||
        oldWidget.riveActors != widget.riveActors) {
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
      riveActors: widget.riveActors,
    );
  }

  void _selectEnvironment(MoveAndGoEnvironment environment) {
    _controller.selectEnvironment(environment);
    widget.onEnvironmentChanged?.call(environment);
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
        final activePrompt = _controller.isPrompting
            ? _controller.currentDirection
            : null;

        return LayoutBuilder(
          builder: (context, constraints) {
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
                const Positioned.fill(child: PaperGrainOverlay()),
                if (!_controller.isSleeping)
                  Positioned.fill(
                    child: _RunnerArrows(
                      stageSize: constraints.biggest,
                      virtualSize: _controller.viewportSize,
                      compact: compact,
                      activePrompt: activePrompt,
                      pulseVersion: _controller.promptPulseVersion,
                      onPressed: _controller.pressDirection,
                    ),
                  ),
                if (!_controller.isSleeping)
                  _EnvironmentPicker(
                    selected: _controller.environment,
                    compact: compact,
                    onSelected: _selectEnvironment,
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _EnvironmentOption {
  const _EnvironmentOption({
    required this.environment,
    required this.icon,
    required this.semanticsLabel,
  });

  final MoveAndGoEnvironment environment;
  final IconData icon;
  final String semanticsLabel;
}

const List<_EnvironmentOption> _environmentOptions = [
  _EnvironmentOption(
    environment: MoveAndGoEnvironment.cityStreet,
    icon: Icons.location_city_rounded,
    semanticsLabel: 'City Street',
  ),
  _EnvironmentOption(
    environment: MoveAndGoEnvironment.forestTrail,
    icon: Icons.park_rounded,
    semanticsLabel: 'Forest Trail',
  ),
];

const double _parentGateInset = 16.0;
const double _pickerGap = 16.0;

// The shell's Parent Gate button draws a hold ring this much wider than its face.
const double _parentGateRingAllowance = 24.0;

/// Icon-only environment picker stacked under the shell's top-right Parent Gate button.
class _EnvironmentPicker extends StatelessWidget {
  const _EnvironmentPicker({
    required this.selected,
    required this.compact,
    required this.onSelected,
  });

  final MoveAndGoEnvironment selected;
  final bool compact;
  final ValueChanged<MoveAndGoEnvironment> onSelected;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final gateFace = compact ? 32.0 : 76.0;
    final gateOuter = gateFace + _parentGateRingAllowance;
    final top = padding.top + _parentGateInset + gateOuter + _pickerGap;

    return Positioned(
      top: top,
      right: padding.right + _parentGateInset,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: _pickerGap,
        children: [
          for (final option in _environmentOptions)
            _EnvironmentButton(
              option: option,
              compact: compact,
              isSelected: option.environment == selected,
              onTap: () => onSelected(option.environment),
            ),
        ],
      ),
    );
  }
}

/// One big icon-only environment choice with a marigold ring when active.
class _EnvironmentButton extends StatelessWidget {
  const _EnvironmentButton({
    required this.option,
    required this.compact,
    required this.isSelected,
    required this.onTap,
  });

  final _EnvironmentOption option;
  final bool compact;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 56.0 : 96.0;
    final iconSize = compact ? 32.0 : 56.0;

    return Semantics(
      button: true,
      selected: isSelected,
      label: option.semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isSelected
                ? StorybookPalette.paperCream
                : StorybookPalette.birchWood,
            shape: BoxShape.circle,
            border: Border.all(
              color: isSelected
                  ? StorybookPalette.marigoldOchre
                  : StorybookPalette.deepWalnut,
              width: isSelected ? 5 : 2.5,
            ),
            boxShadow: const [
              BoxShadow(
                color: StorybookPalette.birchLedge,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              option.icon,
              size: iconSize,
              color: StorybookPalette.deepWalnut,
            ),
          ),
        ),
      ),
    );
  }
}

class _ArrowSpec {
  const _ArrowSpec({
    required this.direction,
    required this.icon,
    required this.semanticsLabel,
    required this.offset,
  });

  final MoveDirection direction;
  final IconData icon;
  final String semanticsLabel;
  final Offset offset;
}

const double _arrowEdgeInset = 8.0;

const List<_ArrowSpec> _arrowSpecs = [
  _ArrowSpec(
    direction: MoveDirection.up,
    icon: Icons.arrow_upward_rounded,
    semanticsLabel: 'Jump Up',
    offset: Offset(0, -420),
  ),
  _ArrowSpec(
    direction: MoveDirection.down,
    icon: Icons.arrow_downward_rounded,
    semanticsLabel: 'Duck Down',
    offset: Offset(0, 260),
  ),
  _ArrowSpec(
    direction: MoveDirection.left,
    icon: Icons.arrow_back_rounded,
    semanticsLabel: 'Go Left',
    offset: Offset(-340, 0),
  ),
  _ArrowSpec(
    direction: MoveDirection.right,
    icon: Icons.arrow_forward_rounded,
    semanticsLabel: 'Go Right',
    offset: Offset(340, 0),
  ),
];

/// The single arrow for the active prompt, placed in its true direction.
class _RunnerArrows extends StatelessWidget {
  const _RunnerArrows({
    required this.stageSize,
    required this.virtualSize,
    required this.compact,
    required this.activePrompt,
    required this.pulseVersion,
    required this.onPressed,
  });

  final Size stageSize;
  final Size virtualSize;
  final bool compact;
  final MoveDirection? activePrompt;
  final int pulseVersion;
  final ValueChanged<MoveDirection> onPressed;

  @override
  Widget build(BuildContext context) {
    final prompt = activePrompt;
    if (prompt == null) return const SizedBox.shrink();
    final spec = _arrowSpecs.firstWhere((spec) => spec.direction == prompt);

    final padding = MediaQuery.paddingOf(context);
    final buttonSize = compact ? 76.0 : 124.0;
    final minLeft = padding.left + _arrowEdgeInset;
    final maxLeft = math.max(
      minLeft,
      stageSize.width - padding.right - _arrowEdgeInset - buttonSize,
    );
    final minTop = padding.top + _arrowEdgeInset;
    final maxTop = math.max(
      minTop,
      stageSize.height - padding.bottom - _arrowEdgeInset - buttonSize,
    );

    return Stack(
      children: [
        _RunnerArrow(
          key: ValueKey(spec.direction),
          spec: spec,
          stageSize: stageSize,
          virtualSize: virtualSize,
          buttonSize: buttonSize,
          minLeft: minLeft,
          maxLeft: maxLeft,
          minTop: minTop,
          maxTop: maxTop,
          compact: compact,
          pulseVersion: pulseVersion,
          onPressed: onPressed,
        ),
      ],
    );
  }
}

/// One arrow button positioned around the runner and clamped inside the safe area.
class _RunnerArrow extends StatelessWidget {
  const _RunnerArrow({
    super.key,
    required this.spec,
    required this.stageSize,
    required this.virtualSize,
    required this.buttonSize,
    required this.minLeft,
    required this.maxLeft,
    required this.minTop,
    required this.maxTop,
    required this.compact,
    required this.pulseVersion,
    required this.onPressed,
  });

  final _ArrowSpec spec;
  final Size stageSize;
  final Size virtualSize;
  final double buttonSize;
  final double minLeft;
  final double maxLeft;
  final double minTop;
  final double maxTop;
  final bool compact;
  final int pulseVersion;
  final ValueChanged<MoveDirection> onPressed;

  @override
  Widget build(BuildContext context) {
    final center = fromWorldStageOffset(
      stageSize,
      MoveAndGoController.defaultRunnerPosition + spec.offset,
      virtualSize: virtualSize,
    );

    return Positioned(
      left: (center.dx - buttonSize / 2).clamp(minLeft, maxLeft),
      top: (center.dy - buttonSize / 2).clamp(minTop, maxTop),
      child: DirectionalArrowButton(
        direction: spec.direction,
        icon: spec.icon,
        semanticsLabel: spec.semanticsLabel,
        isPrompted: true,
        pulseVersion: pulseVersion,
        compact: compact,
        onPressed: () => onPressed(spec.direction),
      ),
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

  /// Whether this button glows as the active Move & Go Prompt; the stage only builds the prompted arrow.
  final bool isPrompted;

  /// Monotonic counter incremented to re-pulse the glowing target button.
  final int pulseVersion;

  /// Whether to use compact dimensions on shorter landscape viewports.
  final bool compact;

  /// Called on every new raw pointer down, even beside a resting palm, so taps are never swallowed.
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
    }
    widget.onPressed();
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
            final fillColor = pressed
                ? StorybookPalette.birchWood
                : StorybookPalette.paperCream;

            return Transform.scale(
              scale: scale,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fillColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: StorybookPalette.deepWalnut,
                    width: 2.5,
                  ),
                  boxShadow: [
                    if (widget.isPrompted)
                      BoxShadow(
                        color: StorybookPalette.marigoldOchre.withValues(
                          alpha: 0.55 + pulseValue * 0.35,
                        ),
                        blurRadius: 18 + pulseValue * 16,
                        spreadRadius: 4 + pulseValue * 5,
                      ),
                    BoxShadow(
                      color: StorybookPalette.birchLedge,
                      offset: Offset(0, pressed ? 2 : 4),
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
            child: Icon(widget.icon, size: iconSize, color: baseColor),
          ),
        ),
      ),
    );
  }
}
