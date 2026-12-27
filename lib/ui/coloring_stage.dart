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

/// Which hidden tray, if any, is expanded above the bottom tray.
///
/// Tray open/closed state is local to [ColoringStage]; Tool and Colour
/// selection itself stays in the controller.
enum ColoringTrayKind {
  /// The Tool tray, expanded above the Tool menu button.
  tools,

  /// The Colour tray, expanded above the Colour menu button.
  colours,
}

/// Hosts the Coloring Flame canvas alongside icon-only page arrows,
/// a toddler-safe two-tap Clear Page button, and a bottom tray with
/// an always-visible Undo button and hidden Tool and Colour trays.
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

  /// The hidden tray currently expanded, or null when both are collapsed.
  /// At most one tray is open at a time.
  ColoringTrayKind? _openTray;

  /// Pointers whose down was already handled by a bottom-tray control, so
  /// the paper Listener beneath the tray does not collapse the tray for
  /// the same tap.
  final Set<int> _suppressPaperCollapsePointerIds = {};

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
    _openTray = null;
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

  void _toggleTray(ColoringTrayKind kind) {
    setState(() => _openTray = _openTray == kind ? null : kind);
  }

  void _selectTool(ColoringTool tool) {
    setState(() => _openTray = null);
    _controller.selectTool(tool);
  }

  void _selectColour(int index) {
    setState(() => _openTray = null);
    _controller.selectColour(index);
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

        // Entering sleep hides the menu buttons and trays, so forget any
        // open tray rather than reopening it on waking. Clearing in a
        // post-frame callback avoids setState during build.
        if (_controller.isSleeping && _openTray != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _controller.isSleeping) {
              setState(() => _openTray = null);
            }
          });
        }

        return Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (event) {
                  // Tapping the paper collapses an open tray without
                  // changing Tool or Colour. Taps already handled by a
                  // bottom-tray control (same pointer, or inside the
                  // bottom chrome zone) belong to that control instead.
                  final chromeTop =
                      MediaQuery.sizeOf(context).height -
                      (compact ? 8 : 16) -
                      (compact ? 52 : 76) * 2 -
                      48;
                  if (_openTray != null &&
                      !_suppressPaperCollapsePointerIds.remove(event.pointer) &&
                      event.localPosition.dy < chromeTop) {
                    setState(() => _openTray = null);
                  }
                  _game.handlePointerDown(event.pointer, event.localPosition);
                },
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
            // The bottom tray holds the always-visible Undo button plus
            // the hidden Tool and Colour trays. Undo stays visible and
            // usable during Wind-Down sleep (#105); the menu buttons and
            // trays hide then, which ColoringBottomTray handles.
            Positioned(
              left: edgePadding,
              right: edgePadding,
              bottom: compact ? 8 : 16,
              child: SafeArea(
                top: false,
                child: ColoringBottomTray(
                  tools: _controller.tools,
                  selectedTool: _controller.selectedTool,
                  colours: _controller.colours,
                  selectedColourIndex: _controller.selectedColourIndex,
                  compact: compact,
                  undoEnabled: _controller.canUndo,
                  onUndo: _controller.undo,
                  openTray: _controller.isSleeping ? null : _openTray,
                  sleeping: _controller.isSleeping,
                  onToggleTray: _toggleTray,
                  onSelectTool: _selectTool,
                  onSelectColour: _selectColour,
                  onChromePointerDown: (pointerId) =>
                      _suppressPaperCollapsePointerIds.add(pointerId),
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
                (false, false) => StorybookPalette.paperCream.withValues(
                  alpha: 0.92,
                ),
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
            Icon(Icons.refresh_rounded, size: iconSize, color: iconColor),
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

/// Bottom tray, left to right: the always-visible Undo button, a Tool
/// menu button showing the current Tool, and a Colour menu button
/// showing the current Colour.
///
/// Tapping a menu button expands only its tray upward from that button;
/// picking an item applies it through the callbacks and the stage
/// collapses the tray. At most one tray is open at a time. During
/// Wind-Down sleep only Undo is shown: the menu buttons and trays hide,
/// but Undo stays visible and usable, as in #105.
class ColoringBottomTray extends StatelessWidget {
  /// Creates a bottom tray for [tools] and [colours].
  const ColoringBottomTray({
    super.key,
    required this.tools,
    required this.selectedTool,
    required this.colours,
    required this.selectedColourIndex,
    required this.compact,
    required this.undoEnabled,
    required this.onUndo,
    required this.openTray,
    required this.sleeping,
    required this.onToggleTray,
    required this.onSelectTool,
    required this.onSelectColour,
    required this.onChromePointerDown,
  });

  /// Tools in the Tool tray, left to right.
  final List<ColoringTool> tools;

  /// Currently selected Tool, shown on the Tool menu button.
  final ColoringTool selectedTool;

  /// Colours in the Colour tray, left to right.
  final List<ColoringColour> colours;

  /// Index of the currently selected Colour in [colours].
  final int selectedColourIndex;

  /// Whether to use compact dimensions on shorter viewports.
  final bool compact;

  /// Whether the current page has undo history.
  final bool undoEnabled;

  /// Called immediately on pointer down when the child taps Undo.
  final VoidCallback onUndo;

  /// Tray currently expanded, or null when both trays are collapsed.
  final ColoringTrayKind? openTray;

  /// Whether Wind-Down sleep is active: show only Undo.
  final bool sleeping;

  /// Called with a tray kind when its menu button is tapped.
  final ValueChanged<ColoringTrayKind> onToggleTray;

  /// Called immediately on pointer down when the child picks a Tool.
  final ValueChanged<ColoringTool> onSelectTool;

  /// Called immediately on pointer down when the child picks a Colour.
  final ValueChanged<int> onSelectColour;

  /// Called with a pointer id on pointer down on any tray control, so
  /// the paper Listener can tell chrome taps from paper taps.
  final ValueChanged<int> onChromePointerDown;

  @override
  Widget build(BuildContext context) {
    final buttonSize = compact ? 52.0 : 76.0;
    final gap = compact ? 8.0 : 16.0;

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

    final bottomRow = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ColoringUndoButton(
          compact: compact,
          enabled: undoEnabled,
          onPressed: onUndo,
        ),
        if (!sleeping) ...[
          SizedBox(width: gap),
          _ToolMenuButton(
            tool: selectedTool,
            isOpen: openTray == ColoringTrayKind.tools,
            compact: compact,
            onChromePointerDown: onChromePointerDown,
            onPressed: () => onToggleTray(ColoringTrayKind.tools),
          ),
          SizedBox(width: gap),
          _ColourMenuButton(
            colour: colours[selectedColourIndex],
            isOpen: openTray == ColoringTrayKind.colours,
            compact: compact,
            onChromePointerDown: onChromePointerDown,
            onPressed: () => onToggleTray(ColoringTrayKind.colours),
          ),
        ],
      ],
    );

    // Normal flow, tray above the bottom row: the outer Positioned anchors
    // the tray to the bottom, so an expanded tray grows upward. (A
    // Stack-positioned tray above the row would fall outside its
    // ancestors' bounds and could never be hit-tested.)
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!sleeping && openTray == ColoringTrayKind.tools) ...[
          Padding(
            padding: EdgeInsets.only(left: buttonSize + gap),
            child: _TrayPanel(
              compact: compact,
              onChromePointerDown: onChromePointerDown,
              child: rowOf([
                for (final tool in tools)
                  _ToolButton(
                    tool: tool,
                    isSelected: tool == selectedTool,
                    compact: compact,
                    onSelected: () => onSelectTool(tool),
                  ),
              ]),
            ),
          ),
          SizedBox(height: gap),
        ],
        if (!sleeping && openTray == ColoringTrayKind.colours) ...[
          Padding(
            padding: EdgeInsets.only(left: buttonSize + gap + buttonSize + gap),
            child: _TrayPanel(
              compact: compact,
              onChromePointerDown: onChromePointerDown,
              child: rowOf([
                for (var i = 0; i < colours.length; i++)
                  _ColourButton(
                    colour: colours[i],
                    isSelected: i == selectedColourIndex,
                    compact: compact,
                    onSelected: () => onSelectColour(i),
                  ),
              ]),
            ),
          ),
          SizedBox(height: gap),
        ],
        bottomRow,
      ],
    );
  }
}

/// Rounded panel holding one expanded tray's items.
class _TrayPanel extends StatelessWidget {
  const _TrayPanel({
    required this.compact,
    required this.onChromePointerDown,
    required this.child,
  });

  final bool compact;
  final ValueChanged<int> onChromePointerDown;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) => onChromePointerDown(event.pointer),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: StorybookPalette.warmParchment.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(compact ? 22 : 30),
          border: Border.all(
            color: StorybookPalette.deepWalnut,
            width: compact ? 2.5 : 3.5,
          ),
          boxShadow: const [
            BoxShadow(color: StorybookPalette.birchLedge, offset: Offset(0, 5)),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12.0 : 20.0,
            vertical: compact ? 6.0 : 10.0,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Oversized icon-only menu button showing the current Tool's icon.
class _ToolMenuButton extends StatelessWidget {
  const _ToolMenuButton({
    required this.tool,
    required this.isOpen,
    required this.compact,
    required this.onChromePointerDown,
    required this.onPressed,
  });

  final ColoringTool tool;
  final bool isOpen;
  final bool compact;
  final ValueChanged<int> onChromePointerDown;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 52.0 : 76.0;
    final iconSize = compact ? 32.0 : 46.0;

    return Semantics(
      key: const ValueKey('coloring-tool-menu'),
      button: true,
      label: 'Tool: ${tool.accessibilityLabel}',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          onChromePointerDown(event.pointer);
          onPressed();
        },
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isOpen
                ? StorybookPalette.marigoldOchre.withValues(alpha: 0.55)
                : StorybookPalette.paperCream.withValues(alpha: 0.94),
            shape: BoxShape.circle,
            border: Border.all(
              color: StorybookPalette.deepWalnut,
              width: compact ? 2.5 : 3.5,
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
              _toolIconFor(tool),
              size: iconSize,
              color: StorybookPalette.deepWalnut,
            ),
          ),
        ),
      ),
    );
  }
}

/// Oversized menu button showing the current Colour as a solid disc.
class _ColourMenuButton extends StatelessWidget {
  const _ColourMenuButton({
    required this.colour,
    required this.isOpen,
    required this.compact,
    required this.onChromePointerDown,
    required this.onPressed,
  });

  final ColoringColour colour;
  final bool isOpen;
  final bool compact;
  final ValueChanged<int> onChromePointerDown;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 52.0 : 76.0;

    return Semantics(
      key: const ValueKey('coloring-colour-menu'),
      button: true,
      label: 'Colour: ${colour.accessibilityLabel}',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          onChromePointerDown(event.pointer);
          onPressed();
        },
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colour.color,
            shape: BoxShape.circle,
            border: Border.all(
              color: isOpen ? StorybookPalette.deepWalnut : colour.darkColor,
              width: isOpen ? (compact ? 3.5 : 5.0) : 2.5,
            ),
            boxShadow: const [
              BoxShadow(
                color: StorybookPalette.birchLedge,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: SizedBox(width: size, height: size),
        ),
      ),
    );
  }
}

IconData _toolIconFor(ColoringTool tool) => switch (tool) {
  ColoringTool.crayon => Icons.draw,
  ColoringTool.pencil => Icons.edit,
  ColoringTool.marker => Icons.brush,
  ColoringTool.bucket => Icons.format_paint,
  ColoringTool.eraser => Icons.backspace_outlined,
};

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
              _toolIconFor(tool),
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
