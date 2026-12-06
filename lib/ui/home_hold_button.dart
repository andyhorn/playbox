import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:playbox/controllers/hold_controller.dart';
import 'package:playbox/ports/clock.dart';

/// Top-left Home return button requiring a continuous 0.8s press-and-hold.
class HomeHoldButton extends StatefulWidget {
  const HomeHoldButton({
    super.key,
    required this.clock,
    required this.onReturnHome,
  });

  final Clock clock;
  final VoidCallback onReturnHome;

  @override
  State<HomeHoldButton> createState() => _HomeHoldButtonState();
}

class _HomeHoldButtonState extends State<HomeHoldButton>
    with SingleTickerProviderStateMixin {
  late final HoldController _holdController;
  late final Ticker _ticker;
  int? _activePointer;

  @override
  void initState() {
    super.initState();
    _holdController = HoldController(
      clock: widget.clock,
      duration: const Duration(milliseconds: 800),
      onCompleted: _handleCompleted,
    );
    _ticker = createTicker((_) => _holdController.advance());
  }

  void _handleCompleted() {
    _activePointer = null;
    _ticker.stop();
    widget.onReturnHome();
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
    return Semantics(
      button: true,
      label: 'Home',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _startHold,
        onPointerUp: _cancelHold,
        onPointerCancel: _cancelHold,
        child: ListenableBuilder(
          listenable: _holdController,
          builder: (context, _) {
            return SizedBox(
              width: 68,
              height: 68,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const SizedBox(width: 58, height: 58),
                  ),
                  SizedBox(
                    width: 64,
                    height: 64,
                    child: CircularProgressIndicator(
                      value: _holdController.progress,
                      strokeWidth: 5,
                      backgroundColor: Colors.black.withValues(alpha: 0.1),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF1E88E5),
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.home_rounded,
                    size: 32,
                    color: Color(0xFF263238),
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
