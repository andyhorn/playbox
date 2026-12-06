import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:playbox/controllers/hold_controller.dart';
import 'package:playbox/ports/clock.dart';

/// Circular icon button requiring a continuous press-and-hold of [duration].
class HoldRingButton extends StatefulWidget {
  const HoldRingButton({
    super.key,
    required this.clock,
    required this.duration,
    required this.semanticsLabel,
    required this.icon,
    required this.onCompleted,
    this.size = 68,
    this.iconSize = 32,
    this.backgroundColor = const Color(0xD9FFFFFF),
    this.iconColor = const Color(0xFF263238),
    this.ringColor = const Color(0xFF1E88E5),
    this.ringTrackColor = const Color(0x1A000000),
    this.showShadow = true,
  });

  final Clock clock;
  final Duration duration;
  final String semanticsLabel;
  final IconData icon;
  final VoidCallback onCompleted;
  final double size;
  final double iconSize;
  final Color backgroundColor;
  final Color iconColor;
  final Color ringColor;
  final Color ringTrackColor;
  final bool showShadow;

  @override
  State<HoldRingButton> createState() => _HoldRingButtonState();
}

class _HoldRingButtonState extends State<HoldRingButton>
    with SingleTickerProviderStateMixin {
  late final HoldController _holdController;
  late final Ticker _ticker;
  int? _activePointer;

  @override
  void initState() {
    super.initState();
    _holdController = HoldController(
      clock: widget.clock,
      duration: widget.duration,
      onCompleted: _handleCompleted,
    );
    _ticker = createTicker((_) => _holdController.advance());
  }

  void _handleCompleted() {
    _activePointer = null;
    _ticker.stop();
    widget.onCompleted();
    _holdController.cancel();
  }

  void _startHold(PointerDownEvent event) {
    if (!mounted || _activePointer != null) return;
    _activePointer = event.pointer;
    _holdController.beginHold();
    if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  void _cancelHold(PointerEvent event) {
    if (!mounted || event.pointer != _activePointer) return;
    _activePointer = null;
    if (_ticker.isActive) {
      _ticker.stop();
    }
    _holdController.cancel();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _holdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final innerSize = widget.size * 0.85;
    final ringSize = widget.size * 0.94;
    return Semantics(
      button: true,
      label: widget.semanticsLabel,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _startHold,
        onPointerUp: _cancelHold,
        onPointerCancel: _cancelHold,
        child: ListenableBuilder(
          listenable: _holdController,
          builder: (context, _) {
            return SizedBox(
              width: widget.size,
              height: widget.size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: widget.backgroundColor,
                      shape: BoxShape.circle,
                      boxShadow: widget.showShadow
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.14),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: SizedBox(width: innerSize, height: innerSize),
                  ),
                  SizedBox(
                    width: ringSize,
                    height: ringSize,
                    child: CircularProgressIndicator(
                      value: _holdController.progress,
                      strokeWidth: 5,
                      backgroundColor: widget.ringTrackColor,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        widget.ringColor,
                      ),
                    ),
                  ),
                  Icon(
                    widget.icon,
                    size: widget.iconSize,
                    color: widget.iconColor,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
