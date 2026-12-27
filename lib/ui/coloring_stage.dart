import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/coloring/coloring_pages.dart';
import 'package:playbox/controllers/coloring_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/coloring_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/ui/storybook_palette.dart';
import 'package:playbox/ui/two_tap_confirm_button.dart';

/// Hosts the Coloring Flame canvas alongside icon-only page arrows,
/// a toddler-safe two-tap Clear Page button, and a tactile bottom picker
/// with a Tool row and a Colour row.
class ColoringStage extends StatefulWidget {
  /// Creates a Coloring stage backed by [activity] and shared shell ports.
  const ColoringStage({
    super.key,
    required this.activity,
    required this.clock,
    required this.parentSettings,
    required this.audio,
  });

  /// Coloring destination metadata supplying palette and virtual size.
  final ActivityDefinition activity;

  /// Clock used for stroke cue cooldown, celebration window, and Clear confirm ring.
  final Clock clock;

  /// App-wide parent settings controlling Quiet Mode and Wind-Down sleep.
  final ParentSettingsController parentSettings;

  /// Routed audio port for crayon, page-flip, celebration, and sleep cues.
  final AudioPort audio;

  @override
  State<ColoringStage> createState() => _ColoringStageState();
}

class _ColoringStageState extends State<ColoringStage> {
  late ColoringController _controller;
  late ColoringGame _game;

  @override
  void initState() {
    super.initState();
    _initStage();
  }

  @override
  void didUpdateWidget(covariant ColoringStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activity.id != widget.activity.id ||
        oldWidget.clock != widget.clock ||
        oldWidget.parentSettings != widget.parentSettings ||
        oldWidget.audio != widget.audio) {
      _controller.dispose();
      _initStage();
    }
  }

  void _initStage() {
    _controller = ColoringController(
      audio: widget.audio,
      clock: widget.clock,
      parentSettings: widget.parentSettings,
    );
    _game = ColoringGame(
      controller: _controller,
      skyColor: widget.activity.backdropColor,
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
        final edgePadding = compact ? 14.0 : 28.0;

        return Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (event) =>
                    _game.handlePointerDown(event.pointer, event.localPosition),
                onPointerMove: (event) =>
                    _game.handlePointerMove(event.pointer, event.localPosition),
                onPointerUp: (event) =>
                    _game.handlePointerUp(event.pointer, event.localPosition),
                onPointerCancel: (event) =>
                    _game.handlePointerCancel(event.pointer),
                child: GameWidget<ColoringGame>(game: _game),
              ),
            ),
            const Positioned.fill(child: PaperGrainOverlay()),
            // Undo stays visible (and usable) even during Wind-Down sleep,
            // unlike the other chrome below.
            Positioned(
              left: edgePadding,
              bottom: compact ? 8 : 16,
              child: SafeArea(
                top: false,
                child: ColoringUndoButton(
                  compact: compact,
                  enabled: _controller.canUndo,
                  onPressed: _controller.undo,
                ),
              ),
            ),
            if (!_controller.isSleeping) ...[
              // Left side: Previous Page arrow
              Positioned(
                left: edgePadding,
                top: 0,
                bottom: compact ? 84 : 156,
                child: SafeArea(
                  right: false,
                  child: Center(
                    child: _PageTurnButton(
                      icon: Icons.chevron_left_rounded,
                      semanticsLabel: 'Previous Page',
                      compact: compact,
                      onPressed: _controller.previousPage,
                    ),
                  ),
                ),
              ),
              // Right side: Next Page arrow
              Positioned(
                right: edgePadding,
                top: 0,
                bottom: compact ? 84 : 156,
                child: SafeArea(
                  left: false,
                  child: Center(
                    child: _PageTurnButton(
                      icon: Icons.chevron_right_rounded,
                      semanticsLabel: 'Next Page',
                      compact: compact,
                      onPressed: _controller.nextPage,
                    ),
                  ),
                ),
              ),
              // Top-right below Parent Gate: two-tap Clear Page button
              _ClearPagePosition(
                compact: compact,
                clock: widget.clock,
                enabled: _controller.hasAnyArtworkOnCurrentPage,
                onConfirmedClear: _controller.clearCurrentPage,
              ),
              // Bottom center: interim visible Tool + Colour picker.
              Positioned(
                left: 0,
                right: 0,
                bottom: compact ? 8 : 16,
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: ColoringPickerBar(
                      tools: _controller.tools,
                      selectedTool: _controller.selectedTool,
                      colours: _controller.colours,
                      selectedColourIndex: _controller.selectedColourIndex,
                      compact: compact,
                      onSelectTool: _controller.selectTool,
                      onSelectColour: _controller.selectColour,
                    ),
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

const double _parentGateInset = 16.0;
const double _parentGateRingAllowance = 24.0;
const double _clearButtonGap = 16.0;

/// Positions the two-tap Clear Page button cleanly beneath the shell's top-right Parent Gate.
class _ClearPagePosition extends StatelessWidget {
  const _ClearPagePosition({
    required this.compact,
    required this.clock,
    required this.enabled,
    required this.onConfirmedClear,
  });

  final bool compact;
  final Clock clock;
  final bool enabled;
  final VoidCallback onConfirmedClear;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final gateFace = compact ? 32.0 : 76.0;
    final gateOuter = gateFace + _parentGateRingAllowance;
    final top = padding.top + _parentGateInset + gateOuter + _clearButtonGap;

    return Positioned(
      top: top,
      right: padding.right + _parentGateInset,
      child: _ClearPageConfirmButton(
        clock: clock,
        compact: compact,
        enabled: enabled,
        onConfirmed: onConfirmedClear,
      ),
    );
  }
}

/// Toddler-safe two-tap Clear Page button (tap once to arm, tap again to clear).
class _ClearPageConfirmButton extends StatelessWidget {
  const _ClearPageConfirmButton({
    required this.clock,
    required this.compact,
    required this.enabled,
    required this.onConfirmed,
  });

  final Clock clock;
  final bool compact;
  final bool enabled;
  final VoidCallback onConfirmed;

  @override
  Widget build(BuildContext context) {
    final faceSize = compact ? 44.0 : 76.0;
    final iconSize = compact ? 24.0 : 40.0;
    const ringGap = 4.0;
    const ringStroke = 7.0;
    final outerSize = faceSize + 2 * (ringGap + ringStroke);

    return TwoTapConfirmButton(
      clock: clock,
      enabled: enabled,
      onConfirmed: onConfirmed,
      hitSize: outerSize,
      semanticsLabel: 'Clear Page',
      armedHint: 'Tap again to clear this picture',
      idleHint: 'Tap twice to clear this picture',
      builder: (context, state) {
        final armed = state.isArmed;
        final pressed = state.isPressed;
        final faceColor = !state.enabled
            ? StorybookPalette.paperCream.withValues(alpha: 0.55)
            : switch ((armed, pressed)) {
                (true, true) => StorybookPalette.terracottaRed,
                (true, false) => StorybookPalette.marigoldOchre,
                (false, true) => StorybookPalette.birchWood,
                (false, false) =>
                  StorybookPalette.paperCream.withValues(alpha: 0.92),
              };
        final iconColor = !state.enabled
            ? StorybookPalette.deepWalnut.withValues(alpha: 0.35)
            : armed && pressed
                ? StorybookPalette.paperCream
                : StorybookPalette.deepWalnut;

        return Stack(
          alignment: Alignment.center,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: faceColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: StorybookPalette.deepWalnut.withValues(
                    alpha: state.enabled ? 1.0 : 0.4,
                  ),
                  width: 2.5,
                ),
                boxShadow: state.enabled
                    ? [
                        BoxShadow(
                          color: StorybookPalette.birchLedge,
                          offset: Offset(0, pressed ? 1 : 3),
                        ),
                      ]
                    : null,
              ),
              child: SizedBox(width: faceSize, height: faceSize),
            ),
            SizedBox(
              width: outerSize,
              height: outerSize,
              child: CircularProgressIndicator(
                value: state.remainingProgress,
                strokeWidth: ringStroke,
                strokeAlign: CircularProgressIndicator.strokeAlignInside,
                backgroundColor: Colors.transparent,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  StorybookPalette.terracottaRed,
                ),
              ),
            ),
            Icon(
              Icons.refresh_rounded,
              size: iconSize,
              color: iconColor,
            ),
          ],
        );
      },
    );
  }
}

/// Oversized circular storybook arrow button for flipping coloring book pages.
class _PageTurnButton extends StatefulWidget {
  const _PageTurnButton({
    required this.icon,
    required this.semanticsLabel,
    required this.compact,
    required this.onPressed,
  });

  final IconData icon;
  final String semanticsLabel;
  final bool compact;
  final VoidCallback onPressed;

  @override
  State<_PageTurnButton> createState() => _PageTurnButtonState();
}

class _PageTurnButtonState extends State<_PageTurnButton> {
  final Set<int> _activePointers = {};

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
    if (_activePointers.isEmpty && mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final pressed = _activePointers.isNotEmpty;
    final buttonSize = widget.compact ? 62.0 : 96.0;
    final iconSize = widget.compact ? 40.0 : 62.0;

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
          duration: const Duration(milliseconds: 90),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: pressed
                  ? StorybookPalette.marigoldOchre
                  : StorybookPalette.paperCream.withValues(alpha: 0.94),
              shape: BoxShape.circle,
              border: Border.all(
                color: StorybookPalette.deepWalnut,
                width: 3.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: StorybookPalette.birchLedge,
                  offset: Offset(0, pressed ? 1 : 4),
                ),
              ],
            ),
            child: SizedBox(
              width: buttonSize,
              height: buttonSize,
              child: Icon(
                widget.icon,
                size: iconSize,
                color: StorybookPalette.deepWalnut,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Always-visible Undo button: dimmed and disabled when the current page
/// has no completed stroke or Fill to undo, enabled after one does.
/// Taps are ignored while disabled.
class ColoringUndoButton extends StatelessWidget {
  /// Creates an Undo button with [enabled] state and [onPressed] action.
  const ColoringUndoButton({
    super.key,
    required this.compact,
    required this.enabled,
    required this.onPressed,
  });

  /// Whether to use compact dimensions on shorter viewports.
  final bool compact;

  /// Whether the current page has undo history.
  final bool enabled;

  /// Called immediately on pointer down when the child taps Undo.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 52.0 : 76.0;
    final iconSize = compact ? 32.0 : 46.0;
    final dim = enabled ? 1.0 : 0.45;

    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Undo',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: enabled ? (_) => onPressed() : null,
        child: Opacity(
          opacity: dim,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: StorybookPalette.paperCream.withValues(alpha: 0.94),
              shape: BoxShape.circle,
              border: Border.all(
                color: StorybookPalette.deepWalnut.withValues(
                  alpha: enabled ? 1.0 : 0.4,
                ),
                width: compact ? 2.5 : 3.5,
              ),
              boxShadow: enabled
                  ? const [
                      BoxShadow(
                        color: StorybookPalette.birchLedge,
                        offset: Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                Icons.undo_rounded,
                size: iconSize,
                color: StorybookPalette.deepWalnut.withValues(
                  alpha: enabled ? 1.0 : 0.35,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom tactile tray with an icon-only Tool row above an oversized Colour
/// row. Interim visible picker; the hidden-tray chrome is a later ticket.
class ColoringPickerBar extends StatelessWidget {
  /// Creates a picker for [tools] and [colours].
  const ColoringPickerBar({
    super.key,
    required this.tools,
    required this.selectedTool,
    required this.colours,
    required this.selectedColourIndex,
    required this.compact,
    required this.onSelectTool,
    required this.onSelectColour,
  });

  /// Tools displayed in the top row, left to right.
  final List<ColoringTool> tools;

  /// Currently selected Tool.
  final ColoringTool selectedTool;

  /// Colours displayed in the bottom row, left to right.
  final List<ColoringColour> colours;

  /// Index of the currently selected Colour in [colours].
  final int selectedColourIndex;

  /// Whether to use compact dimensions on shorter viewports.
  final bool compact;

  /// Called immediately on pointer down when the child picks a Tool.
  final ValueChanged<ColoringTool> onSelectTool;

  /// Called immediately on pointer down when the child picks a Colour.
  final ValueChanged<int> onSelectColour;

  @override
  Widget build(BuildContext context) {
    final gap = compact ? 6.0 : 12.0;
    final horizontalPad = compact ? 12.0 : 20.0;
    final verticalPad = compact ? 6.0 : 10.0;

    Widget rowOf(List<Widget> children) => Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              children[i],
            ],
          ],
        );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: StorybookPalette.warmParchment.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(compact ? 22 : 30),
        border: Border.all(
          color: StorybookPalette.deepWalnut,
          width: compact ? 2.5 : 3.5,
        ),
        boxShadow: const [
          BoxShadow(
            color: StorybookPalette.birchLedge,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPad,
          vertical: verticalPad,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            rowOf([
              for (final tool in tools)
                _ToolButton(
                  tool: tool,
                  isSelected: tool == selectedTool,
                  compact: compact,
                  onSelected: () => onSelectTool(tool),
                ),
            ]),
            SizedBox(height: compact ? 6.0 : 10.0),
            rowOf([
              for (var i = 0; i < colours.length; i++)
                _ColourButton(
                  colour: colours[i],
                  isSelected: i == selectedColourIndex,
                  compact: compact,
                  onSelected: () => onSelectColour(i),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}

/// Oversized icon-only button for one [ColoringTool].
class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.tool,
    required this.isSelected,
    required this.compact,
    required this.onSelected,
  });

  final ColoringTool tool;
  final bool isSelected;
  final bool compact;
  final VoidCallback onSelected;

  static IconData _iconFor(ColoringTool tool) => switch (tool) {
        ColoringTool.crayon => Icons.draw,
        ColoringTool.pencil => Icons.edit,
        ColoringTool.marker => Icons.brush,
        ColoringTool.bucket => Icons.format_paint,
        ColoringTool.eraser => Icons.backspace_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final size = compact ? 52.0 : 76.0;
    final iconSize = compact ? 32.0 : 46.0;
    final lift = isSelected ? (compact ? -6.0 : -10.0) : 0.0;

    return Semantics(
      button: true,
      selected: isSelected,
      label: tool.accessibilityLabel,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => onSelected(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutBack,
          transform: Matrix4.translationValues(0, lift, 0),
          decoration: BoxDecoration(
            color: isSelected
                ? StorybookPalette.marigoldOchre.withValues(alpha: 0.55)
                : StorybookPalette.paperCream.withValues(alpha: 0.95),
            shape: BoxShape.circle,
            border: Border.all(
              color: StorybookPalette.deepWalnut,
              width: compact ? 2.5 : 3.5,
            ),
            boxShadow: isSelected
                ? const [
                    BoxShadow(
                      color: StorybookPalette.birchLedge,
                      offset: Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              _iconFor(tool),
              size: iconSize,
              color: StorybookPalette.deepWalnut,
            ),
          ),
        ),
      ),
    );
  }
}

/// Oversized solid-colour button for one [ColoringColour].
class _ColourButton extends StatelessWidget {
  const _ColourButton({
    required this.colour,
    required this.isSelected,
    required this.compact,
    required this.onSelected,
  });

  final ColoringColour colour;
  final bool isSelected;
  final bool compact;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 48.0 : 68.0;
    final lift = isSelected ? (compact ? -6.0 : -10.0) : 0.0;

    return Semantics(
      button: true,
      selected: isSelected,
      label: colour.accessibilityLabel,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => onSelected(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutBack,
          transform: Matrix4.translationValues(0, lift, 0),
          decoration: BoxDecoration(
            color: colour.color,
            shape: BoxShape.circle,
            border: Border.all(
              color: isSelected
                  ? StorybookPalette.deepWalnut
                  : colour.darkColor,
              width: isSelected ? (compact ? 3.5 : 5.0) : 2.5,
            ),
            boxShadow: isSelected
                ? const [
                    BoxShadow(
                      color: StorybookPalette.birchLedge,
                      offset: Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: SizedBox(width: size, height: size),
        ),
      ),
    );
  }
}
