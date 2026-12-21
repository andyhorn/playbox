import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:playbox/controllers/fire_map_flow.dart';
import 'package:playbox/flame/night_tint.dart';

/// Placeholder pin art: a round marker with a flame glyph, sized by severity.
///
/// Drawn in code until painted pin art replaces it; nothing else depends on how
/// it looks.
class FirePinComponent extends PositionComponent {
  /// Creates the marker for [pin], drawn while [isShown] returns true and
  /// dimmed by [nightness].
  FirePinComponent({
    required this.pin,
    required this.isShown,
    required this.nightness,
  }) : super(
         position: Vector2(pin.position.dx, pin.position.dy),
         size: Vector2.all(radiusFor(pin.severity) * 2),
         anchor: Anchor.center,
       );

  /// The pin this marker shows.
  final FirePin pin;

  /// Returns whether the map is showing.
  final bool Function() isShown;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  double _elapsed = 0;

  /// Drawn radius of a pin of [severity], in stage units.
  static double radiusFor(FireSeverity severity) => switch (severity) {
    FireSeverity.small => 40,
    FireSeverity.medium => 56,
    FireSeverity.big => 78,
  };

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    if (!isShown()) return;
    final dim = nightness();
    final radius = radiusFor(pin.severity);
    final pulse = 1.0 + math.sin(_elapsed * 5 + pin.spot) * 0.06;
    final center = Offset(size.x / 2, size.y / 2);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(pulse);
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()..color = nightTintColor(const Color(0xFFFF9800), dim),
    );
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..color = nightTintColor(const Color(0xFFFFFFFF), dim)
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.1,
    );
    canvas.drawPath(
      _flamePath(radius * 0.62),
      Paint()..color = nightTintColor(const Color(0xFFD32F2F), dim),
    );
    canvas.drawPath(
      _flamePath(radius * 0.32).shift(Offset(0, radius * 0.14)),
      Paint()..color = nightTintColor(const Color(0xFFFFEB3B), dim),
    );
    canvas.restore();
  }

  Path _flamePath(double height) {
    final half = height / 2;
    return Path()
      ..moveTo(0, -half)
      ..cubicTo(half * 0.2, -half * 0.5, half * 0.95, -half * 0.1, half * 0.7, half * 0.5)
      ..cubicTo(half * 0.5, half * 0.95, -half * 0.5, half * 0.95, -half * 0.7, half * 0.5)
      ..cubicTo(-half * 0.95, -half * 0.1, -half * 0.2, -half * 0.5, 0, -half)
      ..close();
  }
}
