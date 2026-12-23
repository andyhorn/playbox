import 'dart:math' as math;

import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:playbox/coloring/coloring_pages.dart';
import 'package:playbox/controllers/coloring_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/tap_confirm_controller.dart';
import 'package:playbox/flame/coloring_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/ui/storybook_palette.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the Coloring Flame canvas alongside icon-only page arrows,
/// a toddler-safe two-tap Clear Page button, and a tactile bottom crayon tray.
class ColoringStage extends StatefulWidget {
  /// Creates a Coloring stage backed by [world] and shared shell ports.
  const ColoringStage({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
  });

  /// Coloring destination metadata supplying palette and virtual size.
  final WorldDefinition world;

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
    if (oldWidget.world.id != widget.world.id ||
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
                enabled: _controller.hasAnyStrokesOnCurrentPage,
                onConfirmedClear: _controller.clearCurrentPage,
              ),
              // Bottom center: tactile Crayon Tray
              Positioned(
                left: 0,
                right: 0,
                bottom: compact ? 8 : 16,
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: CrayonPaletteBar(
                      palette: _controller.palette,
                      selectedIndex: _controller.selectedSwatchIndex,
                      compact: compact,
                      onSelectSwatch: _controller.selectSwatch,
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
class _ClearPageConfirmButton extends StatefulWidget {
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
  State<_ClearPageConfirmButton> createState() =>
      _ClearPageConfirmButtonState();
}

class _ClearPageConfirmButtonState extends State<_ClearPageConfirmButton>
    with SingleTickerProviderStateMixin {
  late TapConfirmController _confirm;
  late final Ticker _ticker;
  int? _activePointer;
  bool _pressed = false;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) => _confirm.advance());
    _initConfirm();
  }

  void _initConfirm() {
    _confirm = TapConfirmController(
      clock: widget.clock,
      armDuration: const Duration(seconds: 3),
      onConfirmed: () {
        _activePointer = null;
        if (_pressed && mounted) {
          setState(() => _pressed = false);
        }
        widget.onConfirmed();
      },
    );
    _confirm.addListener(_syncTicker);
  }

  void _syncTicker() {
    if (_disposed) return;
    if (_confirm.isArmed) {
      if (!_ticker.isActive) _ticker.start();
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void didUpdateWidget(covariant _ClearPageConfirmButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clock != widget.clock) {
      if (_ticker.isActive) _ticker.stop();
      _confirm.removeListener(_syncTicker);
      _confirm.dispose();
      _initConfirm();
    } else if (oldWidget.enabled && !widget.enabled && _confirm.isArmed) {
      _confirm.reset();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _confirm.removeListener(_syncTicker);
    _ticker.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!widget.enabled || _activePointer != null) return;
    _activePointer = event.pointer;
    setState(() => _pressed = true);
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    if (_pressed) setState(() => _pressed = false);
    if (widget.enabled) {
      _confirm.tap();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    if (_pressed) setState(() => _pressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final faceSize = widget.compact ? 44.0 : 76.0;
    final iconSize = widget.compact ? 24.0 : 40.0;
    const ringGap = 4.0;
    const ringStroke = 7.0;
    final outerSize = faceSize + 2 * (ringGap + ringStroke);

    return ListenableBuilder(
      listenable: _confirm,
      builder: (context, _) {
        final armed = _confirm.isArmed;
        final faceColor = !widget.enabled
            ? StorybookPalette.paperCream.withValues(alpha: 0.55)
            : switch ((armed, _pressed)) {
                (true, true) => StorybookPalette.terracottaRed,
                (true, false) => StorybookPalette.marigoldOchre,
                (false, true) => StorybookPalette.birchWood,
                (false, false) =>
                  StorybookPalette.paperCream.withValues(alpha: 0.92),
              };
        final iconColor = !widget.enabled
            ? StorybookPalette.deepWalnut.withValues(alpha: 0.35)
            : armed && _pressed
                ? StorybookPalette.paperCream
                : StorybookPalette.deepWalnut;

        return Semantics(
          button: true,
          enabled: widget.enabled,
          label: 'Clear Page',
          hint: armed
              ? 'Tap again to clear this picture'
              : 'Tap twice to clear this picture',
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _handlePointerDown,
            onPointerUp: _handlePointerUp,
            onPointerCancel: _handlePointerCancel,
            child: SizedBox(
              width: outerSize,
              height: outerSize,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: faceColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: StorybookPalette.deepWalnut.withValues(
                          alpha: widget.enabled ? 1.0 : 0.4,
                        ),
                        width: 2.5,
                      ),
                      boxShadow: widget.enabled
                          ? [
                              BoxShadow(
                                color: StorybookPalette.birchLedge,
                                offset: Offset(0, _pressed ? 1 : 3),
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
                      value: _confirm.remainingProgress,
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
              ),
            ),
          ),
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

/// Bottom tactile wooden tray displaying chunky storybook crayons and an eraser.
class CrayonPaletteBar extends StatelessWidget {
  /// Creates a crayon tray for [palette] with [selectedIndex] popped up.
  const CrayonPaletteBar({
    super.key,
    required this.palette,
    required this.selectedIndex,
    required this.compact,
    required this.onSelectSwatch,
  });

  /// Swatches displayed from left to right.
  final List<ColoringSwatch> palette;

  /// Index of the currently selected crayon or eraser.
  final int selectedIndex;

  /// Whether to use compact dimensions on shorter viewports.
  final bool compact;

  /// Called immediately on pointer down when the child picks a swatch.
  final ValueChanged<int> onSelectSwatch;

  @override
  Widget build(BuildContext context) {
    final gap = compact ? 6.0 : 12.0;
    final horizontalPad = compact ? 12.0 : 20.0;
    final verticalPad = compact ? 6.0 : 10.0;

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
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < palette.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              _CrayonSwatchButton(
                swatch: palette[i],
                isSelected: i == selectedIndex,
                compact: compact,
                onSelected: () => onSelectSwatch(i),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CrayonSwatchButton extends StatelessWidget {
  const _CrayonSwatchButton({
    required this.swatch,
    required this.isSelected,
    required this.compact,
    required this.onSelected,
  });

  final ColoringSwatch swatch;
  final bool isSelected;
  final bool compact;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final width = compact ? 44.0 : 72.0;
    final height = compact ? 64.0 : 112.0;
    final lift = isSelected ? (compact ? -8.0 : -16.0) : 0.0;

    return Semantics(
      button: true,
      selected: isSelected,
      label: swatch.accessibilityLabel,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => onSelected(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutBack,
          transform: Matrix4.translationValues(0, lift, 0),
          width: width,
          height: height,
          child: CustomPaint(
            painter: _CrayonPainter(
              swatch: swatch,
              isSelected: isSelected,
            ),
          ),
        ),
      ),
    );
  }
}

class _CrayonPainter extends CustomPainter {
  const _CrayonPainter({
    required this.swatch,
    required this.isSelected,
  });

  final ColoringSwatch swatch;
  final bool isSelected;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final strokeWidth = math.max(2.2, w * 0.065);
    final outline = Paint()
      ..color = StorybookPalette.deepWalnut
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    if (isSelected) {
      final glowRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.04, h * 0.04, w * 0.92, h * 0.92),
        Radius.circular(w * 0.34),
      );
      canvas.drawRRect(
        glowRect,
        Paint()
          ..color = StorybookPalette.marigoldOchre.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }

    if (swatch.isEraser) {
      _paintEraser(canvas, size, outline);
      return;
    }

    final bodyLeft = w * 0.16;
    final bodyRight = w * 0.84;
    final bodyTop = h * 0.34;
    final bodyBottom = h * 0.94;

    // Tapered crayon tip
    final tipPath = Path()
      ..moveTo(bodyLeft, bodyTop)
      ..lineTo(w * 0.42, h * 0.06)
      ..quadraticBezierTo(w * 0.5, h * 0.02, w * 0.58, h * 0.06)
      ..lineTo(bodyRight, bodyTop)
      ..close();

    final waxGrad = LinearGradient(
      colors: [swatch.lightColor, swatch.color, swatch.darkColor],
      stops: const [0.0, 0.55, 1.0],
    ).createShader(Rect.fromLTRB(bodyLeft, 0, bodyRight, bodyBottom));

    canvas.drawPath(tipPath, Paint()..shader = waxGrad);
    canvas.drawPath(tipPath, outline);

    // Chunky barrel
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(bodyLeft, bodyTop, bodyRight, bodyBottom),
      Radius.circular(w * 0.12),
    );
    canvas.drawRRect(bodyRect, Paint()..shader = waxGrad);

    // Paper wrapper band
    final wrapperTop = bodyTop + (bodyBottom - bodyTop) * 0.14;
    final wrapperBottom = bodyBottom - (bodyBottom - bodyTop) * 0.14;
    final wrapperRect = Rect.fromLTRB(
      bodyLeft,
      wrapperTop,
      bodyRight,
      wrapperBottom,
    );
    canvas.drawRect(wrapperRect, Paint()..color = swatch.wrapperColor);
    canvas.drawLine(
      Offset(bodyLeft, wrapperTop),
      Offset(bodyRight, wrapperTop),
      outline,
    );
    canvas.drawLine(
      Offset(bodyLeft, wrapperBottom),
      Offset(bodyRight, wrapperBottom),
      outline,
    );

    // Decorative crayon oval emblem on wrapper
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, (wrapperTop + wrapperBottom) / 2),
        width: (bodyRight - bodyLeft) * 0.42,
        height: (wrapperBottom - wrapperTop) * 0.52,
      ),
      Paint()..color = swatch.darkColor,
    );

    canvas.drawRRect(bodyRect, outline);
  }

  void _paintEraser(Canvas canvas, Size size, Paint outline) {
    final w = size.width;
    final h = size.height;
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.14, h * 0.16, w * 0.86, h * 0.94),
      Radius.circular(w * 0.18),
    );

    // Soft pink rubber top
    canvas.save();
    canvas.clipRRect(bodyRect);
    canvas.drawRect(
      Rect.fromLTRB(w * 0.14, h * 0.16, w * 0.86, h * 0.54),
      Paint()..color = swatch.lightColor,
    );
    // Warm sky paper sleeve bottom
    canvas.drawRect(
      Rect.fromLTRB(w * 0.14, h * 0.54, w * 0.86, h * 0.94),
      Paint()..color = swatch.wrapperColor,
    );
    canvas.drawLine(
      Offset(w * 0.14, h * 0.54),
      Offset(w * 0.86, h * 0.54),
      outline,
    );
    canvas.restore();
    canvas.drawRRect(bodyRect, outline);
  }

  @override
  bool shouldRepaint(covariant _CrayonPainter oldDelegate) =>
      oldDelegate.swatch != swatch || oldDelegate.isSelected != isSelected;
}
