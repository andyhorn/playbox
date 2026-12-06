import 'dart:async';
import 'dart:ui';

import 'package:flame/camera.dart';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart' show HSLColor;
import 'package:playbox/controllers/world_controller.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';
import 'package:playbox/flame/hotspot_component.dart';
import 'package:playbox/flame/toy_component.dart';
import 'package:playbox/flame/world_effects.dart';
import 'package:playbox/worlds/sandbox_definition.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Flame 2D canvas rendering an active Playbox World at a fixed virtual resolution.
class PlayboxWorldGame extends FlameGame with TapCallbacks {
  PlayboxWorldGame({required this.controller})
      : super(
          camera: CameraComponent.withFixedResolution(
            width: controller.viewportSize.width,
            height: controller.viewportSize.height,
            viewfinder: Viewfinder()..anchor = Anchor.topLeft,
          ),
        );

  static const Color nightSkyColor = Color(0xFF0D1B2A);

  final WorldController controller;
  StreamSubscription<WorldEffectEvent>? _effectsSubscription;
  late RectangleComponent _ground;
  late _NightSkyComponent _nightSky;

  @override
  Color backgroundColor() =>
      controller.isSleeping ? nightSkyColor : controller.definition.skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;
    final groundHeight = size.height * 0.30;

    _nightSky = _NightSkyComponent(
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
    final hsl = HSLColor.fromColor(base);
    return hsl
        .withLightness((hsl.lightness * 0.35).clamp(0.08, 0.35))
        .toColor();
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

class _NightSkyComponent extends Component {
  _NightSkyComponent({
    required this.viewportSize,
    required this.isVisible,
  });

  final Size viewportSize;
  final bool Function() isVisible;

  static const List<Offset> _starPositions = [
    Offset(0.12, 0.14),
    Offset(0.24, 0.28),
    Offset(0.37, 0.11),
    Offset(0.49, 0.22),
    Offset(0.62, 0.13),
    Offset(0.75, 0.26),
    Offset(0.86, 0.17),
    Offset(0.18, 0.42),
    Offset(0.55, 0.39),
    Offset(0.79, 0.44),
  ];

  final Paint _starPaint = Paint()..color = const Color(0xFFFFF59D);
  final Paint _moonPaint = Paint()..color = const Color(0xFFFFE082);
  final Paint _moonCutoutPaint =
      Paint()..color = PlayboxWorldGame.nightSkyColor;

  @override
  void render(Canvas canvas) {
    if (!isVisible()) return;
    for (var i = 0; i < _starPositions.length; i++) {
      final norm = _starPositions[i];
      final radius = i.isEven ? 4.5 : 3.0;
      canvas.drawCircle(
        Offset(
          viewportSize.width * norm.dx,
          viewportSize.height * norm.dy,
        ),
        radius,
        _starPaint,
      );
    }

    final moonCenter = Offset(viewportSize.width * 0.82, viewportSize.height * 0.22);
    canvas.drawCircle(moonCenter, 38, _moonPaint);
    canvas.drawCircle(moonCenter.translate(14, -8), 32, _moonCutoutPaint);
  }
}
