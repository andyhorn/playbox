import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/particles.dart';

/// Shared throwaway Flame visual helpers for Ticket 11 feel-test prototypes.
const Size prototypeViewport = Size(1366, 1024);
const Color prototypeNightSkyColor = Color(0xFF0D1B2A);

final math.Random _prototypeRandom = math.Random();

class PrototypeNightSkyComponent extends Component {
  PrototypeNightSkyComponent({required this.isVisible});

  final bool Function() isVisible;

  static const List<Offset> _stars = [
    Offset(0.11, 0.14),
    Offset(0.23, 0.27),
    Offset(0.36, 0.12),
    Offset(0.49, 0.21),
    Offset(0.62, 0.14),
    Offset(0.75, 0.25),
    Offset(0.87, 0.17),
    Offset(0.18, 0.42),
    Offset(0.55, 0.39),
    Offset(0.79, 0.44),
  ];

  final Paint _starPaint = Paint()..color = const Color(0xFFFFF59D);
  final Paint _moonPaint = Paint()..color = const Color(0xFFFFE082);
  final Paint _cutoutPaint = Paint()..color = prototypeNightSkyColor;

  @override
  void render(Canvas canvas) {
    if (!isVisible()) return;
    for (var i = 0; i < _stars.length; i++) {
      final point = _stars[i];
      canvas.drawCircle(
        Offset(
          prototypeViewport.width * point.dx,
          prototypeViewport.height * point.dy,
        ),
        i.isEven ? 4.5 : 3.0,
        _starPaint,
      );
    }

    final moonCenter = Offset(
      prototypeViewport.width * 0.84,
      prototypeViewport.height * 0.21,
    );
    canvas.drawCircle(moonCenter, 38, _moonPaint);
    canvas.drawCircle(moonCenter.translate(14, -8), 32, _cutoutPaint);
  }
}

ParticleSystemComponent spawnPrototypeSparkles(
  Vector2 origin, {
  required bool quietMode,
  int baseCount = 18,
  Color primaryColor = const Color(0xFFFFD54F),
  Color secondaryColor = const Color(0xFFFFF59D),
}) {
  final count = quietMode ? math.max(6, baseCount ~/ 2) : baseCount;
  return ParticleSystemComponent(
    position: origin.clone(),
    priority: 60,
    particle: Particle.generate(
      count: count,
      lifespan: 0.72,
      generator: (i) {
        final angle = _prototypeRandom.nextDouble() * math.pi * 2;
        final speed = 90 + _prototypeRandom.nextDouble() * 190;
        final color = i.isEven ? primaryColor : secondaryColor;
        return AcceleratedParticle(
          speed: Vector2(math.cos(angle) * speed, math.sin(angle) * speed - 90),
          acceleration: Vector2(0, 300),
          child: CircleParticle(
            radius: 5 + _prototypeRandom.nextDouble() * 5,
            paint: Paint()..color = color,
          ),
        );
      },
    ),
  );
}

ParticleSystemComponent spawnPrototypeRoundFinaleShower({
  required bool quietMode,
}) {
  final count = quietMode ? 18 : 42;
  const palette = [
    Color(0xFFFFD54F),
    Color(0xFFFFAB40),
    Color(0xFF81C784),
    Color(0xFF64B5F6),
    Color(0xFFF48FB1),
  ];
  return ParticleSystemComponent(
    position: Vector2.zero(),
    priority: 65,
    particle: Particle.generate(
      count: count,
      lifespan: 1.55,
      generator: (i) {
        final startX = 120 + _prototypeRandom.nextDouble() * 1126;
        final startY = 80 + _prototypeRandom.nextDouble() * 140;
        final driftX = (_prototypeRandom.nextDouble() - 0.5) * 140;
        final speedY = 140 + _prototypeRandom.nextDouble() * 160;
        return AcceleratedParticle(
          position: Vector2(startX, startY),
          speed: Vector2(driftX, speedY),
          acceleration: Vector2(0, 220),
          child: CircleParticle(
            radius: 7 + _prototypeRandom.nextDouble() * 6,
            paint: Paint()..color = palette[i % palette.length],
          ),
        );
      },
    ),
  );
}

ParticleSystemComponent spawnPrototypeSleepyZzz(Vector2 origin) {
  return ParticleSystemComponent(
    position: origin.clone(),
    priority: 60,
    particle: Particle.generate(
      count: 6,
      lifespan: 1.0,
      generator: (i) => AcceleratedParticle(
        position: Vector2((i - 3) * 18, 0),
        speed: Vector2(12, -62),
        child: CircleParticle(
          radius: 5.5,
          paint: Paint()..color = const Color(0xFFFFF59D),
        ),
      ),
    ),
  );
}

void drawDashedRRect(
  Canvas canvas,
  RRect rrect,
  Paint paint, {
  double dashLength = 12,
  double gapLength = 8,
}) {
  final path = Path()..addRRect(rrect);
  for (final metric in path.computeMetrics()) {
    var distance = 0.0;
    while (distance < metric.length) {
      final end = math.min(distance + dashLength, metric.length);
      canvas.drawPath(metric.extractPath(distance, end), paint);
      distance += dashLength + gapLength;
    }
  }
}
