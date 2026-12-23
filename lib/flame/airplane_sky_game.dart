import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/flame/airplane_sky_backdrop.dart';
import 'package:playbox/flame/airplane_toy.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/rive_slot_owner.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/worlds/world_assets.dart';

const Color _cloudPuffColor = Color(0xFFFFF8EA);
const Color _cloudPuffShadeColor = Color(0xFFDCE9F0);
const Color _starBurstColor = Color(0xFFE9B44C);
const Color _starBurstGlowColor = Color(0xFFFFF3C4);

const List<Color> _ribbonSparkleColors = [
  Color(0xFFF4B6C2),
  Color(0xFFF7C6A3),
  Color(0xFFF6E3A1),
  Color(0xFFB9DFC0),
  Color(0xFFB5D3EA),
];

const List<Offset> _skyCelebrationOrigins = [
  Offset(360, 290),
  Offset(683, 240),
  Offset(1010, 300),
  Offset(510, 560),
  Offset(870, 540),
];

/// Flame 2D canvas rendering the Airplane Sky World.
class AirplaneSkyGame extends FlameGame with RiveSlotOwner {
  /// Creates an Airplane Sky canvas driven by [controller] at fixed virtual resolution.
  AirplaneSkyGame({
    required this.controller,
    this.skyColor = const Color(0xFF81D4FA),
    this.riveActors = const NoRiveActorPort(),
  }) : _fade = WindDownFade(isSleeping: () => controller.isSleeping),
       super(
          camera: createCoverStageCamera(
            virtualSize: controller.viewportSize,
          ),
        );

  /// Night sky background color used during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  /// Pure-Dart Airplane Sky simulation controller.
  final AirplaneSkyController controller;

  /// Daytime colour behind the painted sky until the sky decodes.
  final Color skyColor;

  /// Supplies Rive files for the Airplane Actor; the default shows the sprite.
  final RiveActorPort riveActors;

  StreamSubscription<AirplaneSkyEffectEvent>? _effectsSubscription;
  final WindDownFade _fade;

  late final AirplaneSkyBackdrop _backdrop = AirplaneSkyBackdrop(
    size: controller.viewportSize,
    nightness: () => _fade.nightness,
  );
  late final SkySunComponent _sun = SkySunComponent(
    nightness: () => _fade.nightness,
  );
  late final ScrollingHillsComponent _farHills = _createHills(
    imageFile: WorldAssets.airplaneSkyHillsFar,
    top: airplaneSkyFarHillsTop,
    factor: airplaneSkyFarHillsFactor,
  );
  late final ScrollingHillsComponent _nearHills = _createHills(
    imageFile: WorldAssets.airplaneSkyHillsNear,
    top: airplaneSkyNearHillsTop,
    factor: airplaneSkyNearHillsFactor,
  );
  late final List<SpriteLoader> _scenery = [
    _backdrop,
    _sun,
    _farHills,
    _nearHills,
  ];
  late final SkyTargetsLayer _targetsLayer = SkyTargetsLayer(
    controller: controller,
    nightness: () => _fade.nightness,
  );

  /// The slot wrapping the Airplane Toy, for tests.
  @visibleForTesting
  late final RiveActorSlot<AirplaneToyComponent> airplaneSlot =
      _createAirplaneSlot();

  /// The Wind-Down fade driving this World's dimming, for tests.
  @visibleForTesting
  WindDownFade get fade => _fade;

  /// Whether every bundled 2D sprite in Airplane Sky has finished decoding.
  bool get hasAllSpritesLoaded {
    final toy = airplaneSlot.fallback;
    return isLoaded &&
        toy.hasSprite &&
        toy.propeller.hasSprite &&
        _scenery.every((layer) => layer.hasSprite) &&
        _targetsLayer.hasAllSprites;
  }


  @override
  Color backgroundColor() => controller.isSleeping ? nightSkyColor : skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;

    final nightSky = stage.NightSkyComponent(
      viewportSize: size,
      opacity: () => _fade.nightness,
    );
    final atmosphere = stage.SleepAtmosphereComponent(
      viewportSize: size,
      nightness: () => _fade.nightness,
      starlightRegion: airplaneSkyOpenSky,
    );

    world.add(_backdrop);
    world.add(_sun);
    world.add(_farHills);
    world.add(_nearHills);
    world.add(nightSky);
    world.add(atmosphere);
    world.add(_targetsLayer);
    world.add(airplaneSlot);

    _effectsSubscription = controller.effects.listen(_handleEffect);
    unawaited(preloadSprites());
  }

  ScrollingHillsComponent _createHills({
    required String imageFile,
    required double top,
    required double factor,
  }) {
    return ScrollingHillsComponent(
      imageFile: imageFile,
      size: controller.viewportSize,
      top: top,
      factor: factor,
      scroll: () => controller.skyScrollOffset,
      nightness: () => _fade.nightness,
    );
  }

  RiveActorSlot<AirplaneToyComponent> _createAirplaneSlot() {
    final toy = AirplaneToyComponent(
      controller: controller,
      nightness: () => _fade.nightness,
    );
    return RiveActorSlot<AirplaneToyComponent>(
      port: riveActors,
      contract: RiveActorContracts.airplane,
      fallback: toy,
      syncs: [
        RiveBoolSync('isSleeping', () => controller.isSleeping),
        RiveNumberSync('pitch', () => controller.airplanePitchRadians),
        RiveBoolSync('isCelebrating', () => controller.isCelebrating),
      ],
      position: controller.airplanePosition.toVector2(),
      size: controller.airplaneSize.toVector2(),
      prepareFallback: toy.ensureSpriteLoaded,
    );
  }

  /// Preloads every bundled 2D sprite used by the Airplane Sky World.
  Future<void> preloadSprites() async {
    await Future.wait([
      airplaneSlot.fallback.ensureSpriteLoaded(),
      for (final layer in _scenery) layer.ensureSpriteLoaded(),
      _targetsLayer.ensureSpritesLoaded(),
    ]);
  }

  /// Handles a raw canvas pointer down in widget-local coordinates.
  void handlePointerDown(int pointer, Offset widgetPosition) {
    controller.handlePointerDown(
      pointer,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Handles a raw canvas pointer move in widget-local coordinates.
  void handlePointerMove(int pointer, Offset widgetPosition) {
    controller.handlePointerMove(
      pointer,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Handles a raw canvas pointer up in widget-local coordinates.
  void handlePointerUp(int pointer, Offset widgetPosition) {
    controller.handlePointerUp(
      pointer,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Handles a cancelled raw canvas pointer.
  void handlePointerCancel(int pointer) {
    controller.handlePointerCancel(pointer);
  }

  void _handleEffect(AirplaneSkyEffectEvent event) {
    switch (event.type) {
      case AirplaneSkyEffectType.cloudPuff:
        stage.addCappedParticle(
          world,
          stage.createBurstParticles(
            origin: event.position,
            color: _cloudPuffColor,
            count: 14,
            lifespan: 0.65,
          ),
        );
        stage.addCappedParticle(
          world,
          stage.createBurstParticles(
            origin: event.position,
            color: _cloudPuffShadeColor,
            count: 8,
            lifespan: 0.55,
          ),
        );
      case AirplaneSkyEffectType.starBurst:
        final count = event.subdued ? 5 : 10;
        stage.addCappedParticle(
          world,
          stage.createBurstParticles(
            origin: event.position,
            color: _starBurstColor,
            count: count,
            lifespan: 0.7,
          ),
        );
        stage.addCappedParticle(
          world,
          stage.createBurstParticles(
            origin: event.position,
            color: _starBurstGlowColor,
            count: event.subdued ? 4 : 8,
            lifespan: 0.6,
          ),
        );
      case AirplaneSkyEffectType.rainbowRingBurst:
        final perColor = event.subdued ? 3 : 6;
        for (final color in _ribbonSparkleColors) {
          stage.addCappedParticle(
            world,
            stage.createBurstParticles(
              origin: event.position,
              color: color,
              count: perColor,
              lifespan: 0.72,
            ),
          );
        }
      case AirplaneSkyEffectType.barrelRoll:
        airplaneSlot.fireTrigger('barrelRoll');
        airplaneSlot.fireTrigger(
          'bounce',
          orElse: (toy) => toy.playBarrelRollBounce(),
        );
        final trailOrigin = event.position.translate(-70, 0);
        stage.addCappedParticle(
          world,
          stage.createBurstParticles(
            origin: trailOrigin,
            color: const Color(0xFFFFEE58),
            count: event.subdued ? 5 : 10,
            lifespan: 0.65,
          ),
        );
        stage.addCappedParticle(
          world,
          stage.createBurstParticles(
            origin: trailOrigin,
            color: const Color(0xFF40C4FF),
            count: event.subdued ? 4 : 8,
            lifespan: 0.6,
          ),
        );
      case AirplaneSkyEffectType.skyCelebration:
        final starsPerOrigin = event.subdued ? 3 : 7;
        for (final origin in _skyCelebrationOrigins) {
          world.add(
            stage.createFloatingStarParticles(
              origin: origin,
              count: starsPerOrigin,
            ),
          );
        }
      case AirplaneSkyEffectType.sleepyZzz:
        stage.addCappedParticle(
          world,
          stage.createSleepyZzzParticles(origin: event.position),
        );
    }
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    applyCoverStageZoom(camera, size, virtualSize: controller.viewportSize);
    final viewportScale = coverStageZoom(
      Size(size.x, size.y),
      virtualSize: controller.viewportSize,
    );
    if (viewportScale > 0) {
      controller.touchSlop =
          AirplaneSkyController.defaultTouchSlop / viewportScale;
    }
  }

  @override
  void update(double dt) {
    _fade.advance(dt);
    super.update(dt);
    controller.update(dt.clamp(0.0, 0.1));
    _targetsLayer.syncTargets();
    airplaneSlot.position.setValues(
      controller.airplanePosition.dx,
      controller.airplanePosition.dy,
    );
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    _farHills.disposeShader();
    _nearHills.disposeShader();
    super.onRemove();
  }
}

/// Draws the painted clouds, stars and ribbons the plane flies through.
///
/// By night they fade out where they were last seen, because the controller
/// removes them at once.
class SkyTargetsLayer extends Component {
  /// Creates a sky Hotspots renderer driven by [controller], dimmed by
  /// [nightness] (0 day, 1 night).
  SkyTargetsLayer({required this.controller, required this.nightness}) {
    addAll(_images);
  }

  /// Airplane Sky controller supplying active drifting sky Hotspots.
  final AirplaneSkyController controller;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  final _TargetImage _cloud1 = _TargetImage(WorldAssets.skyCloud1);
  final _TargetImage _cloud2 = _TargetImage(WorldAssets.skyCloud2);
  final _TargetImage _star = _TargetImage(WorldAssets.skyStar);
  final _TargetImage _ribbon = _TargetImage(WorldAssets.skyRibbon);

  late final List<_TargetImage> _images = [
    _cloud1,
    _cloud2,
    _star,
    _ribbon,
  ];

  List<SkyTarget> _shownTargets = const [];
  double _elapsed = 0.0;

  /// The Hotspot image loaders, for tests.
  @visibleForTesting
  List<SpriteLoader> get spriteImages => _images;

  /// Whether every Hotspot image has finished decoding.
  bool get hasAllSprites => _images.every((image) => image.hasSprite);

  /// Decodes every Hotspot image.
  Future<void> ensureSpritesLoaded() =>
      Future.wait([for (final image in _images) image.ensureSpriteLoaded()]);

  /// Remembers the Hotspots in play, for fading out when Wind-Down starts.
  ///
  /// The game calls it after the controller updates, so a Hotspot collected on
  /// the last frame can't come back.
  void syncTargets() {
    if (!controller.isSleeping) _shownTargets = controller.targets;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    final night = nightness();
    final opacity = controller.isSleeping ? 1 - nightness() : 1.0;
    final paint = nightTintPaint(night, spriteNightTint, opacity: opacity);
    for (final target in _shownTargets) {
      switch (target.kind) {
        case AirplaneSkyTargetKind.cloud:
          final cloud = target.id.isEven ? _cloud1 : _cloud2;
          final box = Size(target.radius * 2.32, target.radius * 1.56);
          cloud.renderIn(
            canvas,
            center: target.position,
            box: box,
            paint: paint,
          );
        case AirplaneSkyTargetKind.star:
          final pulse = 1.0 + math.sin(_elapsed * 5.0 + target.bobPhase) * 0.08;
          final box = Size.square(target.radius * 2 * pulse);
          _star.renderIn(
            canvas,
            center: target.position,
            box: box,
            paint: paint,
          );
        case AirplaneSkyTargetKind.rainbowRing:
          final pulse = 1.0 + math.sin(_elapsed * 4.0 + target.bobPhase) * 0.05;
          final box = Size(
            target.radius * 1.62 * pulse,
            target.radius * 2.51 * pulse,
          );
          _ribbon.renderIn(
            canvas,
            center: target.position,
            box: box,
            paint: paint,
          );
      }
    }
  }
}

class _TargetImage extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader {
  _TargetImage(this.spriteAssetFile);

  @override
  final String spriteAssetFile;

  void renderIn(
    Canvas canvas, {
    required Offset center,
    required Size box,
    required Paint paint,
  }) {
    final image = sprite;
    if (image == null) return;
    final source = image.srcSize;
    final scale = math.min(box.width / source.x, box.height / source.y);
    final drawn = Vector2(source.x * scale, source.y * scale);
    image.render(
      canvas,
      position: Vector2(center.dx, center.dy),
      size: drawn,
      anchor: Anchor.center,
      overridePaint: paint,
    );
  }
}
