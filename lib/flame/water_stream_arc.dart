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

  final Path _corePath = Path();
  final Paint _mistPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 30
    ..strokeCap = StrokeCap.round;
  final Paint _outerGlowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 18
    ..strokeCap = StrokeCap.round;
  final Paint _corePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 9
    ..strokeCap = StrokeCap.round;
  final Paint _beadBodyPaint = Paint();
  final Paint _beadShinePaint = Paint();
  final Paint _splashRingPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5;
  final Paint _splashDropPaint = Paint();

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
    _corePath
      ..reset()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
    // Layered translucent strokes avoid an expensive per-frame Gaussian blur
    // pass on the quadratic arc while keeping a soft mist halo.
    _mistPaint.color = const Color(0xFFB3E5FC).withValues(alpha: 0.14 * alpha);
    _outerGlowPaint.color =
        const Color(0xFFB3E5FC).withValues(alpha: 0.24 * alpha);
    _corePaint.color = const Color(0xFF5BB8EC).withValues(alpha: 0.42 * alpha);
    canvas.drawPath(_corePath, _mistPaint);
    canvas.drawPath(_corePath, _outerGlowPaint);
    canvas.drawPath(_corePath, _corePaint);
  }

  void _drawBeads(
    Canvas canvas,
    Offset start,
    Offset control,
    Offset end,
    double alpha,
  ) {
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
      _beadBodyPaint.color =
          const Color(0xFF6CC4F2).withValues(alpha: 0.85 * fade);
      canvas.drawCircle(center, radius, _beadBodyPaint);
      _beadShinePaint.color =
          const Color(0xFFFFFFFF).withValues(alpha: 0.9 * fade);
      canvas.drawCircle(
        center + Offset(-radius * 0.3, -radius * 0.35),
        radius * 0.32,
        _beadShinePaint,
      );
    }
  }

  void _drawSplash(Canvas canvas, Offset target, double alpha) {
    final cycle = (_clock % _splashCycleSeconds) / _splashCycleSeconds;
    _splashRingPaint.color = const Color(0xFF6CC4F2)
        .withValues(alpha: 0.85 * (1 - cycle) * alpha);
    canvas.drawOval(
      Rect.fromCenter(
        center: target,
        width: 30 + 90 * cycle,
        height: 12 + 36 * cycle,
      ),
      _splashRingPaint,
    );

    for (var i = 0; i < _splashDropCount; i++) {
      final phase = (cycle + i / _splashDropCount) % 1.0;
      final direction = (i / (_splashDropCount - 1)) * 2 - 1;
      final dx = direction * (30 + 50 * phase);
      final dy = -170 * phase + 260 * phase * phase;
      final radius = 6.5 * (1 - phase * 0.55);
      _splashDropPaint.color = const Color(0xFF7FCBF4)
          .withValues(alpha: 0.9 * (1 - phase) * alpha);
      canvas.drawCircle(target + Offset(dx, dy * 0.5), radius, _splashDropPaint);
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
