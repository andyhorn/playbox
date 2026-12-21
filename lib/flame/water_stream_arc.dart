import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

/// A brief ribbon of water arcing from the Fire Truck's nozzle to a finger.
class WaterStreamArcComponent extends Component {
  /// Creates an arc that starts at [nozzlePosition] in stage space.
  WaterStreamArcComponent({required this.nozzlePosition});

  /// Where the stream leaves the Fire Truck.
  final Offset nozzlePosition;

  static const double _streamLifespan = 0.26;

  Offset? _target;
  double _streamRemaining = 0;

  /// Whether a stream is still showing.
  bool get isShowing => _streamRemaining > 0 && _target != null;

  /// Starts a stream aimed at [target].
  void showStream(Offset target) {
    _target = target;
    _streamRemaining = _streamLifespan;
  }

  /// Stops any stream at once.
  void clear() {
    _target = null;
    _streamRemaining = 0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_streamRemaining > 0) {
      _streamRemaining = math.max(0, _streamRemaining - dt);
    }
  }

  @override
  void render(Canvas canvas) {
    final target = _target;
    if (_streamRemaining <= 0 || target == null) return;
    final alpha = (_streamRemaining / _streamLifespan).clamp(0.0, 1.0);
    _drawArc(canvas, nozzlePosition, target, alpha: alpha);
  }

  void _drawArc(
    Canvas canvas,
    Offset start,
    Offset end, {
    required double alpha,
  }) {
    final midX = (start.dx + end.dx) / 2;
    final arcLift = math.max(90.0, (end - start).distance * 0.28);
    final control = Offset(midX, math.min(start.dy, end.dy) - arcLift);

    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);

    final haloPaint = Paint()
      ..color = const Color(0xFF9AD4F5).withValues(alpha: 0.28 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 30
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    final ribbonPaint = Paint()
      ..color = const Color(0xFF7CC6EE).withValues(alpha: 0.7 * alpha);
    final highlightPaint = Paint()
      ..color = const Color(0xFFF4FBFF).withValues(alpha: 0.8 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, haloPaint);
    canvas.drawPath(_buildRibbon(start, control, end), ribbonPaint);
    canvas.drawPath(path, highlightPaint);
  }

  Path _buildRibbon(Offset start, Offset control, Offset end) {
    const samples = 24;
    const nozzleHalfWidth = 10.0;
    const targetHalfWidth = 5.0;

    final leftEdge = <Offset>[];
    final rightEdge = <Offset>[];
    var normal = const Offset(1, 0);
    for (var i = 0; i <= samples; i++) {
      final t = i / samples;
      final point = _quadraticPoint(start, control, end, t);
      final tangent = _quadraticTangent(start, control, end, t);
      if (tangent.distance > 1e-6) {
        normal = Offset(-tangent.dy, tangent.dx) / tangent.distance;
      }
      final halfWidth =
          nozzleHalfWidth + (targetHalfWidth - nozzleHalfWidth) * t;
      leftEdge.add(point + normal * halfWidth);
      rightEdge.add(point - normal * halfWidth);
    }

    final outline = [...leftEdge, ...rightEdge.reversed];
    return Path()..addPolygon(outline, true);
  }

  Offset _quadraticPoint(Offset p0, Offset p1, Offset p2, double t) {
    final inverse = 1 - t;
    return p0 * (inverse * inverse) + p1 * (2 * inverse * t) + p2 * (t * t);
  }

  Offset _quadraticTangent(Offset p0, Offset p1, Offset p2, double t) {
    final inverse = 1 - t;
    return (p1 - p0) * (2 * inverse) + (p2 - p1) * (2 * t);
  }
}
