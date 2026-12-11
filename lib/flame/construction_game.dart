import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:playbox/controllers/construction_controller.dart';
import 'package:playbox/flame/construction_vehicles.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/rive_slot_owner.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/worlds/world_assets.dart';

final List<Offset> _nightStarPositions = [
  for (final (x, y) in const [
    (190.0, 80.0),
    (290.0, 165.0),
    (400.0, 60.0),
    (500.0, 200.0),
    (610.0, 95.0),
    (720.0, 175.0),
    (830.0, 60.0),
    (930.0, 150.0),
    (1030.0, 205.0),
    (1180.0, 195.0),
  ])
    Offset(x / stage.worldStageVirtualWidth, y / stage.worldStageVirtualHeight),
];

const Offset _nightMoonCenter = Offset(
  1120 / stage.worldStageVirtualWidth,
  105 / stage.worldStageVirtualHeight,
);

const double _treeSwayRadians = 0.6 * math.pi / 180;
const double _treeSwayPeriod = 7;
const double _cloudDriftPixels = 12;

const Color _dirtColor = Color(0xFF9C7656);
const Color _pebbleColor = Color(0xFF8F6F55);

/// Flame 2D canvas rendering the simplified single-vehicle Dig Site World.
class ConstructionGame extends FlameGame with TapCallbacks, RiveSlotOwner {
  /// Creates a Dig Site Flame game bound to [controller].
  ConstructionGame({
    required this.controller,
    this.skyColor = defaultSkyColor,
    this.riveActors = const NoRiveActorPort(),
  }) : _fade = WindDownFade(isSleeping: () => controller.isSleeping),
       super(
          camera: stage.createWorldStageCamera(
            viewportSize: controller.viewportSize,
          ),
        );

  /// Default Dig Site daytime sky color.
  static const Color defaultSkyColor = Color(0xFFB3E5FC);

  /// Night sky background color rendered during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  /// Pure-Dart Dig Site state controller.
  final ConstructionController controller;

  /// Daytime colour behind the painted backdrop: the letterbox fill, and the
  /// stage fill until the backdrop decodes.
  final Color skyColor;

  /// Supplies Rive files for the vehicle Actors; the default shows every
  /// sprite fallback.
  final RiveActorPort riveActors;

  StreamSubscription<ConstructionEffectEvent>? _effectsSubscription;
  final WindDownFade _fade;
  late final DigSiteBackdrop _backdrop = DigSiteBackdrop(
    size: controller.viewportSize,
    nightness: () => _fade.nightness,
  );
  late final List<stage.AmbientSwayComponent> _swayLayers = [
    for (final cloud in digSiteCloudLayers)
      stage.AmbientSwayComponent(
        imageFile: WorldAssets.digSiteCloud,
        offset: cloud.offset,
        drawWidth: cloud.width,
        nightness: () => _fade.nightness,
        tint: digSiteNightTint,
        period: cloud.period,
        phase: cloud.phase,
        driftPixels: _cloudDriftPixels,
      ),
    stage.AmbientSwayComponent(
      imageFile: WorldAssets.digSiteTree,
      offset: digSiteTreeOffset,
      drawWidth: digSiteTreeWidth,
      nightness: () => _fade.nightness,
      tint: digSiteNightTint,
      period: _treeSwayPeriod,
      swayRadians: _treeSwayRadians,
      pivot: digSiteTreePivot,
    ),
  ];
  late ConstructionVehicleComponent _vehicleComponent;
  late CraneBlockStackComponent _blockStackComponent;
  final List<DirtMoundComponent> _moundComponents = [];

  /// Active vehicle Flame component on the Dig Site stage.
  ConstructionVehicleComponent get vehicleComponent => _vehicleComponent;

  /// Crane block stack Flame component on the Dig Site stage.
  CraneBlockStackComponent get blockStackComponent => _blockStackComponent;

  /// The Wind-Down fade driving this World's dimming, for tests.
  @visibleForTesting
  WindDownFade get fade => _fade;

  /// The bundled sprites of this scene's Toys and Hotspots, without its scenery.
  Iterable<BundledSprite> get spriteComponents => [
        ..._moundComponents,
        _blockStackComponent,
        ..._vehicleComponent.spriteLayers,
      ];

  /// Whether every sprite in [spriteComponents] has finished decoding.
  bool get hasAllSpritesLoaded =>
      spriteComponents.every((sprite) => sprite.hasSprite);

  @override
  Color backgroundColor() => controller.isSleeping ? nightSkyColor : skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;

    final dust = stage.AmbientDustComponent(
      region: digSiteDustRegion,
      nightness: () => _fade.nightness,
    );
    final nightSky = stage.NightSkyComponent(
      viewportSize: size,
      opacity: () => _fade.nightness,
      starPositions: _nightStarPositions,
      moonCenter: _nightMoonCenter,
    );
    final atmosphere = stage.SleepAtmosphereComponent(
      viewportSize: size,
      nightness: () => _fade.nightness,
      starlightRegion: digSiteOpenSky,
    );

    world.add(_backdrop);
    world.addAll(_swayLayers);
    world.add(dust);
    world.add(nightSky);
    world.add(atmosphere);

    for (var i = 0; i < controller.dirtMounds.length; i++) {
      final moundComponent = DirtMoundComponent(
        moundIndex: i,
        controller: controller,
        nightness: () => _fade.nightness,
      );
      _moundComponents.add(moundComponent);
      world.add(moundComponent);
    }

    _vehicleComponent = ConstructionVehicleComponent(
      controller: controller,
      riveActors: riveActors,
      nightness: () => _fade.nightness,
    );
    world.add(_vehicleComponent);

    _blockStackComponent = CraneBlockStackComponent(
      controller: controller,
      nightness: () => _fade.nightness,
    );
    world.add(_blockStackComponent);

    _effectsSubscription = controller.effects.listen(_spawnEffect);
  }

  /// Preloads every bundled 2D sprite used by the simplified Dig Site World.
  Future<void> preloadSprites() async {
    final futures = <Future<void>>[
      _backdrop.ensureSpriteLoaded(),
      for (final layer in _swayLayers) layer.ensureSpriteLoaded(),
      for (final sprite in spriteComponents)
        if (sprite.isMounted) sprite.ensureSpriteLoaded(),
    ];
    await Future.wait(futures);
  }

  void _spawnEffect(ConstructionEffectEvent event) {
    if (event.type != ConstructionEffectType.sleepyZzz) {
      _vehicleComponent.playActionFeedback();
    }

    switch (event.type) {
      case ConstructionEffectType.excavatorScoop:
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFF8D6E63),
            count: 16,
          ),
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(0, -10),
            color: const Color(0xFF90A4AE),
            count: 8,
          ),
        );
      case ConstructionEffectType.excavatorMoundBurst:
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFF8D6E63),
            count: 24,
          ),
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(0, -20),
            color: const Color(0xFFFFD54F),
            count: 14,
          ),
        );
      case ConstructionEffectType.dumpTruckLoad:
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFFFD54F),
            count: 14,
          ),
        );
      case ConstructionEffectType.dumpTruckDump:
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFF8D6E63),
            count: 22,
          ),
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(0, -8),
            color: const Color(0xFF78909C),
            count: 14,
          ),
        );
      case ConstructionEffectType.craneStack:
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFFFC107),
            count: 14,
          ),
        );
      case ConstructionEffectType.craneSmash:
        for (final color in craneBlockColors) {
          world.add(
            stage.createBurstParticles(
              origin: event.position,
              color: color,
              count: 8,
            ),
          );
        }
      case ConstructionEffectType.sleepyZzz:
        world.add(stage.createSleepyZzzParticles(origin: event.position));
    }
  }

  @override
  void update(double dt) {
    _fade.advance(dt);
    super.update(dt);
    controller.update(dt);
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (!controller.isSleeping) return;
    final worldPoint = camera.globalToLocal(event.canvasPosition);
    controller.interactDuringSleep(
      position: Offset(worldPoint.x, worldPoint.y),
    );
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    super.onRemove();
  }
}

/// Scenic dirt mound Hotspot component that flattens when scooped and regrows.
class DirtMoundComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates a dirt mound Hotspot renderer for [moundIndex].
  DirtMoundComponent({
    required this.moundIndex,
    required this.controller,
    required this.nightness,
  }) : super(anchor: Anchor.center) {
    final mound = controller.dirtMounds[moundIndex];
    position = Vector2(mound.position.dx, mound.position.dy);
    size = Vector2(190, 108);
    _wasActive = mound.isActive;
  }

  /// Index into [ConstructionController.dirtMounds].
  final int moundIndex;

  /// Dig Site controller supplying mound state.
  final ConstructionController controller;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  late bool _wasActive;

  @override
  String get spriteAssetFile => WorldAssets.dirtMoundSprite;

  @override
  void update(double dt) {
    super.update(dt);
    final mound = controller.dirtMounds[moundIndex];
    if (mound.isActive != _wasActive) {
      _wasActive = mound.isActive;
      stage.playBounceEffect(this, targetScale: Vector2(1.12, 0.88));
    }
  }

  @override
  void render(Canvas canvas) {
    final mound = controller.dirtMounds[moundIndex];
    final night = nightness();
    final cx = size.x / 2;
    final bottom = size.y - 12;

    final pitPaint = Paint()..color = nightTintColor(_dirtColor, night);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, bottom), width: 170, height: 26),
      pitPaint,
    );

    if (mound.isActive) {
      renderSpriteOrFallback(
        canvas,
        nightness: night,
        fallbackRadius: 14,
        keepAspect: true,
      );
      return;
    }

    final pebblePaint = Paint()..color = nightTintColor(_pebbleColor, night);
    canvas.drawCircle(Offset(cx - 34, bottom - 4), 8, pebblePaint);
    canvas.drawCircle(Offset(cx + 12, bottom - 2), 6, pebblePaint);
    canvas.drawCircle(Offset(cx + 42, bottom - 6), 7, pebblePaint);
  }
}

/// Interactive vertical stack of colorful Crane blocks that smashes on tap.
class CraneBlockStackComponent extends PositionComponent
    with TapCallbacks, HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates the Crane block stack component bound to [controller].
  CraneBlockStackComponent({required this.controller, required this.nightness})
      : super(anchor: Anchor.center, size: Vector2(104, 170));

  /// Dig Site controller supplying Crane stack height and position.
  final ConstructionController controller;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  int _lastHeight = 0;

  static const double _hitHalfWidth = 47.0;
  static const double _blockHeight = 30.0;

  @override
  String get spriteAssetFile => WorldAssets.blockPadSprite;

  bool get _isVisible =>
      controller.activeVehicle == ConstructionVehicle.crane &&
      controller.craneStackHeight > 0 &&
      controller.craneStackPosition != null;

  @override
  bool containsLocalPoint(Vector2 point) {
    if (!_isVisible) return false;
    final cx = size.x / 2;
    final topY = (size.y - 35 - controller.craneStackHeight * 32.0)
        .clamp(0.0, size.y);
    return point.x >= cx - _hitHalfWidth &&
        point.x <= cx + _hitHalfWidth &&
        point.y >= topY &&
        point.y <= size.y;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final stackPosition = controller.craneStackPosition;
    if (stackPosition != null) {
      position.setValues(stackPosition.dx, stackPosition.dy - 30);
    }

    final height = controller.craneStackHeight;
    if (height > _lastHeight) {
      stage.playBounceEffect(
        this,
        targetScale: Vector2(1.12, 0.9),
        duration: 0.12,
        reverseDuration: 0.14,
      );
    }
    _lastHeight = height;
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (!_isVisible) return;
    controller.tapCraneStack();
  }

  @override
  void render(Canvas canvas) {
    if (!_isVisible) return;
    final night = nightness();
    final cx = size.x / 2;
    final lowestBlockY = size.y - 42;
    final padTop = lowestBlockY + _blockHeight / 2;
    final padBox = Rect.fromLTRB(0, padTop, size.x, size.y);
    final padHeight = fittedSpriteRect(padBox).height;

    renderSpriteOrFallback(
      canvas,
      nightness: night,
      position: Vector2(0, padTop),
      renderSize: Vector2(size.x, padHeight),
      fallbackRadius: 12,
      keepAspect: true,
    );

    final outlinePaint = Paint()
      ..color = nightTintColor(digSiteOutlineColor, night)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    for (var i = 0; i < controller.craneStackHeight; i++) {
      final blockRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, lowestBlockY - i * 32.0),
          width: 82 - i * 5.0,
          height: _blockHeight,
        ),
        const Radius.circular(7),
      );
      final blockColor = craneBlockColors[i % craneBlockColors.length];
      final fillPaint = Paint()..color = nightTintColor(blockColor, night);
      canvas.drawRRect(blockRect, fillPaint);
      canvas.drawRRect(blockRect, outlinePaint);
    }
  }
}
