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

const Map<WorldEffectType, ({Color color, int count, Offset offset, bool preferTarget})>
    _burstSpecs = {
  WorldEffectType.fireTruckLights: (
    color: Color(0xFFFFEB3B),
    count: 10,
    offset: Offset.zero,
    preferTarget: false,
  ),
  WorldEffectType.flamesExtinguished: (
    color: Color(0xFFE1F5FE),
    count: 16,
    offset: Offset.zero,
    preferTarget: true,
  ),
  WorldEffectType.hydrantSplash: (
    color: Color(0xFF4FC3F7),
    count: 18,
    offset: Offset(0, -48),
    preferTarget: false,
  ),
  WorldEffectType.dirtPuff: (
    color: Color(0xFF8D6E63),
    count: 16,
    offset: Offset.zero,
    preferTarget: true,
  ),
  WorldEffectType.dumpTruckLoad: (
    color: Color(0xFFFFD54F),
    count: 10,
    offset: Offset.zero,
    preferTarget: true,
  ),
  WorldEffectType.dumpTruckTip: (
    color: Color(0xFF8D6E63),
    count: 18,
    offset: Offset(-40, -10),
    preferTarget: false,
  ),
  WorldEffectType.blockStacked: (
    color: Color(0xFFFFC107),
    count: 12,
    offset: Offset.zero,
    preferTarget: true,
  ),
  WorldEffectType.blocksKnocked: (
    color: Color(0xFFFF7043),
    count: 18,
    offset: Offset.zero,
    preferTarget: true,
  ),
  WorldEffectType.coneWobble: (
    color: Color(0xFFFFAB40),
    count: 10,
    offset: Offset(0, -35),
    preferTarget: false,
  ),
};

/// Spawns visual particle and tween effects in [world] for [event].
void spawnWorldEffect(
  World world,
  WorldEffectEvent event,
  WorldController controller,
) {
  final burst = _burstSpecs[event.type];
  if (burst != null) {
    final anchor = burst.preferTarget
        ? (event.targetPosition ?? event.position)
        : event.position;
    world.add(_burstParticles(anchor + burst.offset, burst.color, burst.count));
    return;
  }

  switch (event.type) {
    case WorldEffectType.waterSpray:
      final target =
          event.targetPosition ?? event.position.translate(120, -40);
      world.add(_streamParticles(event.position, target, const Color(0xFF29B6F6)));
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
    case WorldEffectType.fireTruckLights:
    case WorldEffectType.flamesExtinguished:
    case WorldEffectType.hydrantSplash:
    case WorldEffectType.dirtPuff:
    case WorldEffectType.dumpTruckLoad:
    case WorldEffectType.dumpTruckTip:
    case WorldEffectType.blockStacked:
    case WorldEffectType.blocksKnocked:
    case WorldEffectType.coneWobble:
      return;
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
