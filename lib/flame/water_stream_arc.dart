import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

/// A flowing jet of water droplets arcing from the Fire Truck's nozzle to a
/// finger, with a splash where it lands.
class WaterStreamArcComponent extends Component {
  /// Creates an arc that starts at [nozzlePosition] in stage space.
  WaterStreamArcComponent({required this.nozzlePosition});

  /// Where the stream leaves the Fire Truck.
  final Offset nozzlePosition;

  static const double _streamLifespan = 0.22;
  static const int _beadCount = 22;
  static const double _flowPerSecond = 1.6;
  static const int _splashDropCount = 7;
  static const double _splashCycleSeconds = 0.5;

  Offset? _target;
  double _streamRemaining = 0;
  double _clock = 0;

  /// Whether a stream is still showing.
  bool get isShowing => _streamRemaining > 0 && _target != null;

  /// Starts, or keeps flowing, a stream aimed at [target].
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
    _clock += dt;
    if (_streamRemaining > 0) {
      _streamRemaining = math.max(0, _streamRemaining - dt);
    }
  }

  @override
  void render(Canvas canvas) {
    final target = _target;
    if (_streamRemaining <= 0 || target == null) return;
    final alpha = (_streamRemaining / _streamLifespan).clamp(0.0, 1.0);
    final control = _controlPoint(nozzlePosition, target);
    _drawCore(canvas, nozzlePosition, control, target, alpha);
    _drawBeads(canvas, nozzlePosition, control, target, alpha);
    _drawSplash(canvas, target, alpha);
  }

  Offset _controlPoint(Offset start, Offset end) {
    final midX = (start.dx + end.dx) / 2;
    final arcLift = math.max(90.0, (end - start).distance * 0.28);
    return Offset(midX, math.min(start.dy, end.dy) - arcLift);
  }

  void _drawCore(
    Canvas canvas,
    Offset start,
    Offset control,
    Offset end,
    double alpha,
  ) {
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
    final mist = Paint()
      ..color = const Color(0xFFB3E5FC).withValues(alpha: 0.22 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 26
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
    final core = Paint()
      ..color = const Color(0xFF5BB8EC).withValues(alpha: 0.42 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, mist);
    canvas.drawPath(path, core);
  }

  void _drawBeads(
    Canvas canvas,
    Offset start,
    Offset control,
    Offset end,
    double alpha,
  ) {
    final body = Paint();
    final shine = Paint();
    final flow = _clock * _flowPerSecond;
    for (var i = 0; i < _beadCount; i++) {
      final t = (flow + i / _beadCount) % 1.0;
      final wobble = math.sin((_clock * 11) + i * 2.3) * 7 * t;
      final point = _quadraticPoint(start, control, end, t);
      final tangent = _quadraticTangent(start, control, end, t);
      final normal = tangent.distance > 1e-6
          ? Offset(-tangent.dy, tangent.dx) / tangent.distance
          : const Offset(1, 0);
      final center = point + normal * wobble;
      final radius = 11 - 5 * t + (i.isEven ? 1.5 : -1);
      final fade = math.min(1.0, t * 6) * alpha;
      body.color = const Color(0xFF6CC4F2).withValues(alpha: 0.85 * fade);
      canvas.drawCircle(center, radius, body);
      shine.color = const Color(0xFFFFFFFF).withValues(alpha: 0.9 * fade);
      canvas.drawCircle(
        center + Offset(-radius * 0.3, -radius * 0.35),
        radius * 0.32,
        shine,
      );
    }
  }

  void _drawSplash(Canvas canvas, Offset target, double alpha) {
    final cycle = (_clock % _splashCycleSeconds) / _splashCycleSeconds;
    final ring = Paint()
      ..color = const Color(0xFF6CC4F2)
          .withValues(alpha: 0.85 * (1 - cycle) * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    canvas.drawOval(
      Rect.fromCenter(
        center: target,
        width: 30 + 90 * cycle,
        height: 12 + 36 * cycle,
      ),
      ring,
    );

    final drop = Paint();
    for (var i = 0; i < _splashDropCount; i++) {
      final phase = (cycle + i / _splashDropCount) % 1.0;
      final direction = (i / (_splashDropCount - 1)) * 2 - 1;
      final dx = direction * (30 + 50 * phase);
      final dy = -170 * phase + 260 * phase * phase;
      final radius = 6.5 * (1 - phase * 0.55);
      drop.color = const Color(0xFF7FCBF4)
          .withValues(alpha: 0.9 * (1 - phase) * alpha);
      canvas.drawCircle(target + Offset(dx, dy * 0.5), radius, drop);
    }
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
