import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/particles.dart';
import 'package:flutter/animation.dart';
import 'package:playbox/controllers/world_controller.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/worlds/sandbox_definition.dart';

final math.Random _effectRandom = math.Random();

/// Spawns visual particle and tween effects in [world] for [event].
void spawnWorldEffect(
  World world,
  WorldEffectEvent event,
  WorldController controller,
) {
  switch (event.type) {
    case WorldEffectType.fireTruckLights:
      world.add(_burstParticles(event.position, const Color(0xFFFFEB3B), 10));
    case WorldEffectType.waterSpray:
      final target =
          event.targetPosition ?? event.position.translate(120, -40);
      world.add(_streamParticles(event.position, target, const Color(0xFF29B6F6)));
    case WorldEffectType.flamesExtinguished:
      world.add(
        _burstParticles(
          event.targetPosition ?? event.position,
          const Color(0xFFE1F5FE),
          16,
        ),
      );
    case WorldEffectType.hydrantSplash:
      world.add(
        _burstParticles(event.position.translate(0, -48), const Color(0xFF4FC3F7), 18),
      );
    case WorldEffectType.catRescue:
      world.add(
        _CatRescueTweenComponent(
          start: event.targetPosition ?? event.position,
          controller: controller,
        ),
      );
    case WorldEffectType.sleepyZzz:
      world.add(
        _risingParticles(event.position.translate(0, -40), const Color(0xFFFFF59D), 6),
      );
  }
}

ParticleSystemComponent _burstParticles(
  Offset origin,
  Color color,
  int count,
) {
  return ParticleSystemComponent(
    position: Vector2(origin.dx, origin.dy),
    particle: Particle.generate(
      count: count,
      lifespan: 0.65,
      generator: (_) {
        final angle = _effectRandom.nextDouble() * math.pi * 2;
        final speed = 70 + _effectRandom.nextDouble() * 140;
        return AcceleratedParticle(
          speed: Vector2(math.cos(angle) * speed, math.sin(angle) * speed - 60),
          acceleration: Vector2(0, 260),
          child: CircleParticle(
            radius: 5 + _effectRandom.nextDouble() * 4,
            paint: Paint()..color = color,
          ),
        );
      },
    ),
  );
}

ParticleSystemComponent _streamParticles(
  Offset origin,
  Offset target,
  Color color,
) {
  final dir = Offset(target.dx - origin.dx, target.dy - origin.dy);
  return ParticleSystemComponent(
    position: Vector2(origin.dx, origin.dy),
    particle: Particle.generate(
      count: 16,
      lifespan: 0.55,
      generator: (_) {
        final spreadX = (_effectRandom.nextDouble() - 0.5) * 80;
        final spreadY = (_effectRandom.nextDouble() - 0.5) * 80;
        return AcceleratedParticle(
          speed: Vector2(dir.dx * 1.4 + spreadX, dir.dy * 1.4 + spreadY),
          acceleration: Vector2(0, 180),
          child: CircleParticle(
            radius: 6,
            paint: Paint()..color = color,
          ),
        );
      },
    ),
  );
}

ParticleSystemComponent _risingParticles(
  Offset origin,
  Color color,
  int count,
) {
  return ParticleSystemComponent(
    position: Vector2(origin.dx, origin.dy),
    particle: Particle.generate(
      count: count,
      lifespan: 1.0,
      generator: (index) => AcceleratedParticle(
        position: Vector2((index - count / 2) * 16, 0),
        speed: Vector2(10, -55),
        child: CircleParticle(
          radius: 5,
          paint: Paint()..color = color,
        ),
      ),
    ),
  );
}

class _CatRescueTweenComponent extends PositionComponent {
  _CatRescueTweenComponent({
    required Offset start,
    required this.controller,
  }) : super(
          position: Vector2(start.dx, start.dy),
          size: Vector2(96, 120),
          anchor: Anchor.center,
        );

  final WorldController controller;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    add(
      MoveByEffect(
        Vector2(-50, 270),
        EffectController(duration: 0.7, curve: Curves.easeOut),
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (controller.hotspot(HotspotId.catInTree).isActive) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    drawTabbyCat(
      canvas,
      Offset(size.x / 2, size.y / 2),
      sleeping: controller.isSleeping,
    );
  }
}
