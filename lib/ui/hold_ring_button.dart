import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:playbox/controllers/hold_controller.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/storybook_palette.dart';

/// Circular icon button requiring a continuous press-and-hold of [duration].
class HoldRingButton extends StatefulWidget {
  const HoldRingButton({
    super.key,
    required this.clock,
    required this.duration,
    required this.semanticsLabel,
    required this.icon,
    required this.onCompleted,
    this.size = 88,
    this.iconSize = 42,
    this.backgroundColor,
    this.iconColor = StorybookPalette.deepWalnut,
    this.ringColor = StorybookPalette.terracottaRed,
    this.ringTrackColor,
    this.borderColor = StorybookPalette.deepWalnut,
    this.ledgeColor = StorybookPalette.birchLedge,
    this.showShadow = true,
  });

  final Clock clock;
  final Duration duration;
  final String semanticsLabel;
  final IconData icon;
  final VoidCallback onCompleted;

  /// Diameter of the button face, excluding the surrounding progress ring.
  final double size;
  final double iconSize;

  /// Face fill; defaults to paper cream at 92% opacity.
  final Color? backgroundColor;
  final Color iconColor;
  final Color ringColor;

  /// Unfilled ring track; defaults to deep walnut at 10% opacity.
  final Color? ringTrackColor;

  /// Edge drawn around the face.
  final Color borderColor;

  /// Hard ledge drawn beneath the face when [showShadow] is true.
  final Color ledgeColor;

  /// Whether to draw the [ledgeColor] ledge beneath the face; the edge is
  /// always drawn.
  final bool showShadow;

  @override
  State<HoldRingButton> createState() => _HoldRingButtonState();
}

const double _faceOpacity = 0xEB / 0xFF;
const double _trackOpacity = 0x1A / 0xFF;
const double _ringGap = 4;
const double _ringStroke = 8;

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
    final outerSize = widget.size + 2 * (_ringGap + _ringStroke);
    final faceColor =
        widget.backgroundColor ??
        StorybookPalette.paperCream.withValues(alpha: _faceOpacity);
    final trackColor =
        widget.ringTrackColor ??
        StorybookPalette.deepWalnut.withValues(alpha: _trackOpacity);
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
              width: outerSize,
              height: outerSize,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: faceColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: widget.borderColor, width: 2.5),
                      boxShadow: widget.showShadow
                          ? [
                              BoxShadow(
                                color: widget.ledgeColor,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: SizedBox(width: widget.size, height: widget.size),
                  ),
                  SizedBox(
                    width: outerSize,
                    height: outerSize,
                    child: CircularProgressIndicator(
                      value: _holdController.progress,
                      strokeWidth: _ringStroke,
                      strokeAlign: CircularProgressIndicator.strokeAlignInside,
                      backgroundColor: trackColor,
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
