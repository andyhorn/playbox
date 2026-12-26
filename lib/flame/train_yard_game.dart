import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:playbox/controllers/train_yard_controller.dart';
import 'package:playbox/controllers/train_yard_tuning.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/train_yard_backdrop.dart';
import 'package:playbox/flame/train_yard_components.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

final List<Offset> _nightStarPositions = stage.stageFractions(const [
  (195.0, 72.0),
  (320.0, 140.0),
  (455.0, 60.0),
  (590.0, 155.0),
  (725.0, 78.0),
  (860.0, 148.0),
  (995.0, 62.0),
  (1110.0, 132.0),
  (1190.0, 185.0),
]);

const Offset _nightMoonCenter = Offset(
  1125 / stage.worldStageVirtualWidth,
  102 / stage.worldStageVirtualHeight,
);

/// Flame 2D canvas rendering the Train Yard looping train & peek-a-boo World.
class TrainYardGame extends FlameGame {
  /// Creates a Train Yard canvas driven by [controller].
  TrainYardGame({
    required this.controller,
    this.skyColor = defaultSkyColor,
  }) : _fade = WindDownFade(isSleeping: () => controller.isSleeping),
       super(camera: createCoverStageCamera());

  /// Default Train Yard daytime sky fallback color.
  static const Color defaultSkyColor = Color(0xFFB3E5FC);

  /// Night sky background color rendered during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  static const int _effectPriority = 35;
  static const Color _steamSparkleColor = Color(0xFFFFF8DC);
  static const Color _hopSparkleColor = Color(0xFFFFE082);
  static const Color _rustleLeafColor = Color(0xFFC5E1A5);

  /// Pure-Dart state controller driving this canvas.
  final TrainYardController controller;

  /// Daytime fallback colour behind the painted backdrop until it decodes.
  final Color skyColor;

  final WindDownFade _fade;
  final math.Random _random = math.Random();

  final Map<TrainAnimalKind, Sprite> _animalSprites = {};
  Sprite? _carSprite;
  final List<TrainSidingComponent> _sidingComponents = [];
  final List<TrainSwitchLeverComponent> _switchLeverComponents = [];
  final Map<int, CoupledTrainCarComponent> _carComponents = {};
  final Map<int, TrainSteamPuffComponent> _puffComponents = {};
  StreamSubscription<TrainYardEffectEvent>? _effectsSubscription;

  late final TrainYardBackdrop _backdrop = TrainYardBackdrop(
    size: controller.viewportSize,
    nightness: () => _fade.nightness,
  );
  late final TrainTrackComponent _track = TrainTrackComponent(
    nightness: () => _fade.nightness,
  );
  late final TrainEngineComponent _engine = TrainEngineComponent(
    controller: controller,
    nightness: () => _fade.nightness,
  );

  /// The Wind-Down fade driving this World's dimming, for tests.
  @visibleForTesting
  WindDownFade get fade => _fade;

  /// Siding components currently mounted on stage, for tests.
  @visibleForTesting
  List<TrainSidingComponent> get sidingComponents =>
      List.unmodifiable(_sidingComponents);

  /// Coupled passenger car components currently mounted on stage, for tests.
  @visibleForTesting
  List<CoupledTrainCarComponent> get carComponents =>
      _carComponents.values.toList();

  /// Switch lever components currently mounted on stage, for tests.
  @visibleForTesting
  List<TrainSwitchLeverComponent> get switchLeverComponents =>
      List.unmodifiable(_switchLeverComponents);

  /// Active drifting steam/meadow puff components on stage, for tests.
  @visibleForTesting
  List<TrainSteamPuffComponent> get puffComponents =>
      _puffComponents.values.toList();

  /// The steam engine component mounted on stage, for tests.
  @visibleForTesting
  TrainEngineComponent get engineComponent => _engine;

  /// Bundled sprites of the scene's props & Engine Toy, without backdrop.
  Iterable<BundledSprite> get spriteComponents => [..._sidingComponents, _engine];

  /// Whether every bundled sprite in this scene has finished decoding.
  bool get hasAllSpritesLoaded =>
      _backdrop.hasSprite &&
      _engine.hasSprite &&
      _carSprite != null &&
      _sidingComponents.every((s) => s.hasSprite) &&
      _animalSprites.length == TrainAnimalKind.values.length;

  /// Preloads every bundled sprite used by the Train Yard stage, falling back
  /// gracefully when any PNG is not yet available.
  Future<void> preloadSprites() async {
    await Future.wait([
      _backdrop.ensureSpriteLoaded(),
      _engine.ensureSpriteLoaded(),
      _loadCarSprite(),
      for (final siding in _sidingComponents) siding.ensureSpriteLoaded(),
      for (final kind in TrainAnimalKind.values) _loadAnimalSprite(kind),
    ]);
  }

  Future<void> _loadCarSprite() async {
    if (_carSprite != null) return;
    try {
      await images.bundle.load('${images.prefix}${WorldAssets.trainCar}');
      final image = await images.load(WorldAssets.trainCar);
      _carSprite = Sprite(image);
    } on Object {
      // Allow tests and concurrent artwork generation to fall back cleanly.
    }
  }

  Future<void> _loadAnimalSprite(TrainAnimalKind kind) async {
    if (_animalSprites.containsKey(kind)) return;
    final file = trainAnimalSpriteFile(kind);
    try {
      await images.bundle.load('${images.prefix}$file');
      final image = await images.load(file);
      _animalSprites[kind] = Sprite(image);
    } on Object {
      // Allow tests and concurrent artwork generation to fall back cleanly.
    }
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    applyCoverStageZoom(camera, size);
  }

  @override
  Color backgroundColor() => controller.isSleeping ? nightSkyColor : skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;

    final pollen = stage.AmbientDustComponent(
      region: trainYardPollenRegion,
      nightness: () => _fade.nightness,
      random: math.Random(29),
    )..priority = 4;

    final nightSky = stage.NightSkyComponent(
      viewportSize: size,
      opacity: () => _fade.nightness,
      starPositions: _nightStarPositions,
      moonCenter: _nightMoonCenter,
    )..priority = 5;

    final atmosphere = stage.SleepAtmosphereComponent(
      viewportSize: size,
      nightness: () => _fade.nightness,
      starlightRegion: trainYardOpenSky.deflate(12),
    )..priority = 6;

    _sidingComponents.clear();
    for (final siding in controller.sidings) {
      _sidingComponents.add(
        TrainSidingComponent(
          siding: siding,
          nightness: () => _fade.nightness,
          animalSpriteFor: (kind) => _animalSprites[kind],
        ),
      );
    }

    _switchLeverComponents.clear();
    for (final siding in TrainSiding.values) {
      _switchLeverComponents.add(
        TrainSwitchLeverComponent(
          controller: controller,
          siding: siding,
          nightness: () => _fade.nightness,
        ),
      );
    }

    world.add(_backdrop);
    world.add(pollen);
    world.add(nightSky);
    world.add(atmosphere);
    world.add(_track);
    world.addAll(_switchLeverComponents);
    world.addAll(_sidingComponents);
    world.add(_engine);

    await preloadSprites();

    _effectsSubscription = controller.effects.listen(_handleEffect);
    _syncDynamicEntities();
  }

  /// Forwards a pointer down at [widgetPosition] to [controller].
  void handlePointerDown(int pointer, Offset widgetPosition) {
    if (!isLoaded) return;
    controller.handlePointerDown(
      pointer,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Forwards a pointer move at [widgetPosition] to [controller].
  void handlePointerMove(int pointer, Offset widgetPosition) {
    if (!isLoaded) return;
    controller.handlePointerMove(
      pointer,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Forwards a pointer up or cancel for [pointer] to [controller].
  void handlePointerEnd(int pointer) {
    controller.handlePointerEnd(pointer);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _fade.advance(dt);
    controller.tick(dt);
    _syncDynamicEntities();
  }

  void _syncDynamicEntities() {
    // Sync coupled passenger cars.
    final activeCarIds = {for (final c in controller.coupledCars) c.id};
    for (final id in _carComponents.keys.toList()) {
      if (!activeCarIds.contains(id)) {
        _carComponents.remove(id)?.removeFromParent();
      }
    }
    for (final car in controller.coupledCars) {
      if (_carComponents.containsKey(car.id)) continue;
      final component = CoupledTrainCarComponent(
        controller: controller,
        car: car,
        nightness: () => _fade.nightness,
        carSprite: () => _carSprite,
        animalSpriteFor: (kind) => _animalSprites[kind],
      );
      _carComponents[car.id] = component;
      world.add(component);
    }

    // Sync drifting steam and meadow puff clouds.
    final activePuffIds = {for (final p in controller.steamPuffs) p.id};
    for (final id in _puffComponents.keys.toList()) {
      if (!activePuffIds.contains(id)) {
        _puffComponents.remove(id)?.removeFromParent();
      }
    }
    for (final puff in controller.steamPuffs) {
      if (_puffComponents.containsKey(puff.id)) continue;
      final component = TrainSteamPuffComponent(
        puff: puff,
        nightness: () => _fade.nightness,
      );
      _puffComponents[puff.id] = component;
      world.add(component);
    }
  }

  void _handleEffect(TrainYardEffectEvent event) {
    switch (event.type) {
      case TrainYardEffectType.engineWhistle:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _steamSparkleColor,
            count: event.subdued ? 6 : 12,
            lifespan: 0.55,
            random: _random,
          ),
        );
        if (!event.subdued) {
          _addEffect(
            stage.createFloatingStarParticles(
              origin: event.position.translate(0, -16),
              count: 4,
              random: _random,
            ),
          );
        }
      case TrainYardEffectType.animalBoarded:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position.translate(0, -28),
            color: _hopSparkleColor,
            count: event.subdued ? 8 : 14,
            lifespan: 0.6,
            random: _random,
          ),
        );
        if (!event.subdued) {
          _addEffect(
            stage.createFloatingStarParticles(
              origin: event.position.translate(0, -40),
              count: 5,
              random: _random,
            ),
          );
        }
      case TrainYardEffectType.sidingRustle:
      case TrainYardEffectType.sidingBounce:
      case TrainYardEffectType.switchPulled:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _rustleLeafColor,
            count: 9,
            lifespan: 0.5,
            random: _random,
          ),
        );
      case TrainYardEffectType.carHop:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position.translate(0, -24),
            color: _hopSparkleColor,
            count: event.subdued ? 6 : 12,
            lifespan: 0.55,
            random: _random,
          ),
        );
      case TrainYardEffectType.meadowPuff:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _steamSparkleColor,
            count: 7,
            lifespan: 0.45,
            random: _random,
          ),
        );
      case TrainYardEffectType.paradeStart:
        if (event.subdued) {
          _addEffect(
            stage.createFloatingStarParticles(
              origin: event.position,
              count: 4,
              random: _random,
            ),
          );
        } else {
          for (final x in const [320.0, 580.0, 820.0, 1060.0]) {
            _addEffect(
              stage.createFloatingStarParticles(
                origin: Offset(x, 420),
                count: 5,
                random: _random,
              ),
            );
          }
        }
      case TrainYardEffectType.paradeBurst:
        if (!event.subdued) {
          _addEffect(
            stage.createFloatingStarParticles(
              origin: event.position,
              count: 4,
              random: _random,
            ),
          );
        }
      case TrainYardEffectType.sleepyZzz:
        _addEffect(stage.createSleepyZzzParticles(origin: event.position));
    }
  }

  void _addEffect(Component effect) {
    world.add(effect..priority = _effectPriority);
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    super.onRemove();
  }
}
