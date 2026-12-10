import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:playbox/controllers/tap_confirm_controller.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/storybook_palette.dart';

/// Top-left toddler-friendly Home button using tap-to-arm, tap-again-to-return.
///
/// The first tap lights up the button in warm marigold with a terracotta
/// countdown ring and gentle bounce for [armDuration]. A second tap within that
/// window returns to the Home Hub, while a single accidental touch disarms
/// harmlessly without interrupting play.
class HomeButton extends StatefulWidget {
  /// Creates a two-tap Home return button backed by [clock].
  const HomeButton({
    super.key,
    required this.clock,
    required this.onReturnHome,
    this.armDuration = defaultArmDuration,
  });

  /// Default time window in which a second tap confirms returning home.
  static const Duration defaultArmDuration = Duration(seconds: 3);

  /// Clock driving the armed countdown ring and expiration.
  final Clock clock;

  /// Called when the player confirms returning to the Home Hub.
  final VoidCallback onReturnHome;

  /// How long the button stays armed after the first tap.
  final Duration armDuration;

  @override
  State<HomeButton> createState() => _HomeButtonState();
}

const double _faceOpacity = 0xEB / 0xFF;
const double _trackOpacity = 0x1A / 0xFF;
const double _ringGap = 4;
const double _ringStroke = 8;
const double _releaseSlop = 16;
const double _pulsePeriodSeconds = 0.75;

class _HomeButtonState extends State<HomeButton>
    with SingleTickerProviderStateMixin {
  late TapConfirmController _controller;
  late final Ticker _ticker;
  int? _activePointer;
  bool _isPressed = false;
  bool _disposed = false;
  double _currentOuterSize = 112;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) => _controller.advance());
    _initController();
  }

  void _initController() {
    _controller = TapConfirmController(
      clock: widget.clock,
      armDuration: widget.armDuration,
      onConfirmed: _handleConfirmed,
    );
    _controller.addListener(_syncTicker);
  }

  void _syncTicker() {
    if (_disposed) return;
    if (_controller.isArmed) {
      if (!_ticker.isActive) {
        _ticker.start();
      }
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
  }

  void _handleConfirmed() {
    _activePointer = null;
    if (_isPressed && mounted) {
      setState(() => _isPressed = false);
    }
    widget.onReturnHome();
  }

  Rect _hitBounds() {
    return Rect.fromLTWH(
      -_releaseSlop,
      -_releaseSlop,
      _currentOuterSize + 2 * _releaseSlop,
      _currentOuterSize + 2 * _releaseSlop,
    );
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_disposed || !mounted || _activePointer != null) return;
    _activePointer = event.pointer;
    setState(() => _isPressed = true);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (_disposed || !mounted || event.pointer != _activePointer) return;
    final inside = _hitBounds().contains(event.localPosition);
    if (inside != _isPressed) {
      setState(() => _isPressed = inside);
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (_disposed || !mounted || event.pointer != _activePointer) return;
    final inside = _hitBounds().contains(event.localPosition);
    _activePointer = null;
    if (_isPressed) {
      setState(() => _isPressed = false);
    }
    if (inside) {
      _controller.tap();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (_disposed || !mounted || event.pointer != _activePointer) return;
    _activePointer = null;
    if (_isPressed) {
      setState(() => _isPressed = false);
    }
  }

  @override
  void didUpdateWidget(covariant HomeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clock != widget.clock ||
        oldWidget.armDuration != widget.armDuration) {
      if (_ticker.isActive) {
        _ticker.stop();
      }
      _controller.removeListener(_syncTicker);
      _controller.dispose();
      _initController();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _controller.removeListener(_syncTicker);
    _ticker.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 500;
    final faceSize = compact ? 44.0 : 88.0;
    final iconSize = compact ? 26.0 : 42.0;
    final outerSize = faceSize + 2 * (_ringGap + _ringStroke);
    _currentOuterSize = outerSize;

    final features = View.of(context).platformDispatcher.accessibilityFeatures;
    final reduceMotion = features.reduceMotion || features.disableAnimations;

    final trackColor = StorybookPalette.deepWalnut.withValues(
      alpha: _trackOpacity,
    );

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final armed = _controller.isArmed;
        final faceColor = switch ((armed, _isPressed)) {
          (true, true) => StorybookPalette.terracottaRed,
          (true, false) => StorybookPalette.marigoldOchre,
          (false, true) => StorybookPalette.birchWood,
          (false, false) => StorybookPalette.paperCream.withValues(
            alpha: _faceOpacity,
          ),
        };
        final iconColor = armed && _isPressed
            ? StorybookPalette.paperCream
            : StorybookPalette.deepWalnut;

        final double scale;
        if (armed && !reduceMotion && !_isPressed) {
          final elapsedSeconds =
              _controller.elapsed.inMicroseconds /
              Duration.microsecondsPerSecond;
          scale =
              1.03 +
              0.04 *
                  math.cos(elapsedSeconds * 2 * math.pi / _pulsePeriodSeconds);
        } else {
          scale = 1.0;
        }

        final pressOffsetY = _isPressed ? 2.0 : 0.0;
        final ledgeOffsetY = _isPressed ? 1.0 : 3.0;

        return Semantics(
          button: true,
          label: 'Home',
          hint: armed ? 'Tap again to return home' : 'Tap twice to return home',
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _handlePointerDown,
            onPointerMove: _handlePointerMove,
            onPointerUp: _handlePointerUp,
            onPointerCancel: _handlePointerCancel,
            child: SizedBox(
              width: outerSize,
              height: outerSize,
              child: Transform.scale(
                scale: scale,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.translate(
                      offset: Offset(0, pressOffsetY),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: faceColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: StorybookPalette.deepWalnut,
                            width: 2.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: StorybookPalette.birchLedge,
                              offset: Offset(0, ledgeOffsetY),
                            ),
                            if (armed && !_isPressed)
                              BoxShadow(
                                color: StorybookPalette.marigoldOchre
                                    .withValues(alpha: 0.45),
                                blurRadius: 14,
                                spreadRadius: 2,
                              ),
                          ],
                        ),
                        child: SizedBox(width: faceSize, height: faceSize),
                      ),
                    ),
                    SizedBox(
                      width: outerSize,
                      height: outerSize,
                      child: CircularProgressIndicator(
                        value: _controller.remainingProgress,
                        strokeWidth: _ringStroke,
                        strokeAlign:
                            CircularProgressIndicator.strokeAlignInside,
                        backgroundColor: trackColor,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          StorybookPalette.terracottaRed,
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(0, pressOffsetY),
                      child: Icon(
                        Icons.home_rounded,
                        size: iconSize,
                        color: iconColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
