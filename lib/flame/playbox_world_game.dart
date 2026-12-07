import 'dart:async';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/world_controller.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';
import 'package:playbox/flame/hotspot_component.dart';
import 'package:playbox/flame/toy_component.dart';
import 'package:playbox/flame/world_effects.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/sandbox_definition.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Flame 2D canvas rendering an active Playbox World at a fixed virtual resolution.
class PlayboxWorldGame extends FlameGame with TapCallbacks {
  PlayboxWorldGame({required this.controller})
      : super(
          camera: stage.createWorldStageCamera(
            viewportSize: controller.viewportSize,
          ),
        );

  static const Color nightSkyColor = stage.nightSkyColor;

  final WorldController controller;
  StreamSubscription<WorldEffectEvent>? _effectsSubscription;
  late RectangleComponent _ground;
  late stage.NightSkyComponent _nightSky;

  @override
  Color backgroundColor() =>
      controller.isSleeping ? nightSkyColor : controller.definition.skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;
    final groundHeight = size.height * stage.worldStageGroundHeightRatio;

    _nightSky = stage.NightSkyComponent(
      viewportSize: size,
      isVisible: () => controller.isSleeping,
    );
    _ground = RectangleComponent(
      position: Vector2(0, size.height - groundHeight),
      size: Vector2(size.width, groundHeight),
      paint: Paint()..color = _currentGroundColor(),
    );

    world.add(_nightSky);
    world.add(_ground);

    if (controller.definition.id == WorldId.fireStation) {
      world.add(FireStationBackdrop(isSleeping: () => controller.isSleeping));
    } else if (controller.definition.id == WorldId.digSite) {
      world.add(DigSiteBackdrop(isSleeping: () => controller.isSleeping));
    }

    for (final hotspot in controller.hotspots) {
      world.add(
        HotspotComponent(
          hotspotId: hotspot.definition.id,
          controller: controller,
        ),
      );
    }

    for (final toy in controller.toys) {
      world.add(
        ToyComponent(
          toyId: toy.definition.id,
          controller: controller,
        ),
      );
    }

    _effectsSubscription = controller.effects.listen(
      (event) => spawnWorldEffect(world, event, controller),
    );
    controller.addListener(_syncSleepState);
    unawaited(preloadSprites());
  }

  /// Preloads every bundled 2D sprite used by the active [WorldDefinition].
  Future<void> preloadSprites() async {
    final futures = <Future<void>>[
      for (final component in world.children)
        if (component is ToyComponent)
          component.ensureSpriteLoaded()
        else if (component is HotspotComponent)
          component.ensureSpriteLoaded(),
    ];
    await Future.wait(futures);
  }

  Color _currentGroundColor() {
    final base = controller.definition.groundColor;
    if (!controller.isSleeping) return base;
    return stage.dimGroundForWindDown(base);
  }

  void _syncSleepState() {
    _ground.paint.color = _currentGroundColor();
  }

  @override
  void update(double dt) {
    super.update(dt);
    controller.tick();
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (controller.isSleeping) {
      controller.interactDuringSleep();
    }
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    controller.removeListener(_syncSleepState);
    super.onRemove();
  }
}
