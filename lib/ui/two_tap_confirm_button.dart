import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:playbox/controllers/tap_confirm_controller.dart';
import 'package:playbox/ports/clock.dart';

/// Snapshot passed to [TwoTapConfirmButton.builder] on every visual change.
class TwoTapConfirmState {
  /// Creates a visual state snapshot for a two-tap confirm button.
  const TwoTapConfirmState({
    required this.isArmed,
    required this.isPressed,
    required this.enabled,
    required this.elapsed,
    required this.remainingProgress,
  });

  /// Whether the first tap has armed the button and the countdown is active.
  final bool isArmed;

  /// Whether a pointer is currently holding down inside the hit bounds.
  final bool isPressed;

  /// Whether the button currently accepts taps.
  final bool enabled;

  /// Elapsed time since the button became armed.
  final Duration elapsed;

  /// Remaining countdown fraction from `1.0` down to `0.0`.
  final double remainingProgress;
}

/// Reusable toddler-safe tap-to-arm, tap-again-to-confirm button shell.
///
/// Manages [TapConfirmController], its driving [Ticker], single-pointer press
/// tracking with optional release slop, and automatic disarmament when
/// disabled.
class TwoTapConfirmButton extends StatefulWidget {
  /// Creates a two-tap confirmation button backed by [clock].
  const TwoTapConfirmButton({
    super.key,
    required this.clock,
    required this.onConfirmed,
    required this.hitSize,
    required this.builder,
    this.armDuration = const Duration(seconds: 3),
    this.enabled = true,
    this.releaseSlop = 0,
    this.semanticsLabel,
    this.armedHint,
    this.idleHint,
  });

  /// Clock driving the armed countdown and expiration.
  final Clock clock;

  /// Called when the user confirms with a second tap before [armDuration] elapses.
  final VoidCallback onConfirmed;

  /// Square hit-target size in logical pixels.
  final double hitSize;

  /// Builds the visual face for the current [TwoTapConfirmState].
  final Widget Function(BuildContext context, TwoTapConfirmState state) builder;

  /// Duration the button remains armed after the first tap.
  final Duration armDuration;

  /// Whether the button currently responds to taps.
  final bool enabled;

  /// Extra slop outside [hitSize] where releasing still counts as a tap.
  final double releaseSlop;

  /// Accessibility label exposed via [Semantics].
  final String? semanticsLabel;

  /// Accessibility hint shown while armed.
  final String? armedHint;

  /// Accessibility hint shown while idle.
  final String? idleHint;

  @override
  State<TwoTapConfirmButton> createState() => _TwoTapConfirmButtonState();
}

class _TwoTapConfirmButtonState extends State<TwoTapConfirmButton>
    with SingleTickerProviderStateMixin {
  late TapConfirmController _controller;
  late final Ticker _ticker;
  int? _activePointer;
  bool _isPressed = false;
  bool _disposed = false;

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
    widget.onConfirmed();
  }

  Rect _hitBounds() {
    final slop = widget.releaseSlop;
    return Rect.fromLTWH(
      -slop,
      -slop,
      widget.hitSize + 2 * slop,
      widget.hitSize + 2 * slop,
    );
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_disposed || !mounted || !widget.enabled || _activePointer != null) {
      return;
    }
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
    final inside = widget.releaseSlop > 0
        ? _hitBounds().contains(event.localPosition)
        : true;
    _activePointer = null;
    if (_isPressed) {
      setState(() => _isPressed = false);
    }
    if (widget.enabled && inside) {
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
  void didUpdateWidget(covariant TwoTapConfirmButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clock != widget.clock ||
        oldWidget.armDuration != widget.armDuration) {
      if (_ticker.isActive) {
        _ticker.stop();
      }
      _controller.removeListener(_syncTicker);
      _controller.dispose();
      _initController();
    } else if (oldWidget.enabled && !widget.enabled && _controller.isArmed) {
      _controller.reset();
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
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final state = TwoTapConfirmState(
          isArmed: _controller.isArmed,
          isPressed: _isPressed,
          enabled: widget.enabled,
          elapsed: _controller.elapsed,
          remainingProgress: _controller.remainingProgress,
        );
        return Semantics(
          button: true,
          enabled: widget.enabled,
          label: widget.semanticsLabel,
          hint: state.isArmed ? widget.armedHint : widget.idleHint,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _handlePointerDown,
            onPointerMove: widget.releaseSlop > 0 ? _handlePointerMove : null,
            onPointerUp: _handlePointerUp,
            onPointerCancel: _handlePointerCancel,
            child: SizedBox(
              width: widget.hitSize,
              height: widget.hitSize,
              child: widget.builder(context, state),
            ),
          ),
        );
      },
    );
  }
}
