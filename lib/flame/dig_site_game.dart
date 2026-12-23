import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:playbox/controllers/dig_site_controller.dart';
import 'package:playbox/controllers/dig_site_tuning.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/flame/dig_site_components.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/rive_slot_owner.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/worlds/world_assets.dart';

final List<Offset> _nightStarPositions = stage.stageFractions(const [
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
]);

const Offset _nightMoonCenter = Offset(
  1120 / stage.worldStageVirtualWidth,
  105 / stage.worldStageVirtualHeight,
);

/// Flame 2D canvas rendering the Dig Site Dump Truck Load game edge to edge.
class DigSiteGame extends FlameGame with RiveSlotOwner {
  /// Creates a Dig Site canvas driven by [controller].
  DigSiteGame({
    required this.controller,
    this.skyColor = defaultSkyColor,
    this.riveActors = const NoRiveActorPort(),
  }) : _fade = WindDownFade(isSleeping: () => controller.isSleeping),
       super(camera: createCoverStageCamera());

  /// Default Dig Site daytime sky color.
  static const Color defaultSkyColor = Color(0xFFB3E5FC);

  /// Night sky background color rendered during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  static const int _effectPriority = 30;
  static const Color _rubbleColor = Color(0xFF9E9890);
  static const Color _darkRubbleColor = Color(0xFF6D665F);
  static const Color _dirtColor = Color(0xFF8D6E63);
  static const Color _dustColor = Color(0xFF90A4AE);
  static const List<Color> _confettiColors = [
    Color(0xFFFFD54F),
    Color(0xFFE57373),
    Color(0xFF64B5F6),
    Color(0xFF81C784),
  ];

  /// Pure-Dart state controller driving this canvas.
  final DigSiteController controller;

  /// Daytime colour behind the painted backdrop until it decodes.
  final Color skyColor;

  /// Supplies Rive files for the Dump Truck Actor.
  final RiveActorPort riveActors;

  final WindDownFade _fade;
  final math.Random _random = math.Random();
  final Map<int, BoulderComponent> _boulderComponents = {};
  StreamSubscription<DigSiteEffectEvent>? _effectsSubscription;

  late final DigSiteBackdrop _backdrop = DigSiteBackdrop(
    size: controller.viewportSize,
    nightness: () => _fade.nightness,
  );
  late final DumpTruckToyComponent _truck = DumpTruckToyComponent(
    controller: controller,
    nightness: () => _fade.nightness,
  );
  RiveActorSlot<DumpTruckToyComponent>? _truckSlot;

  /// The Wind-Down fade driving this World's dimming, for tests.
  @visibleForTesting
  WindDownFade get fade => _fade;

  /// The Dump Truck slot wrapping the sprite fallback, for tests.
  @visibleForTesting
  RiveActorSlot<DumpTruckToyComponent> get truckSlot => _truckSlot!;

  /// Active boulder components on the stage, for tests.
  @visibleForTesting
  List<BoulderComponent> get boulderComponents =>
      _boulderComponents.values.toList();

  /// Bundled sprites of the scene's Toys, without scenery.
  Iterable<BundledSprite> get spriteComponents => [_truck];

  /// Whether every bundled sprite in this scene has finished decoding.
  bool get hasAllSpritesLoaded =>
      _backdrop.hasSprite && spriteComponents.every((s) => s.hasSprite);

  /// Preloads every bundled sprite used by the Dig Site stage.
  Future<void> preloadSprites() async {
    await Future.wait([
      _backdrop.ensureSpriteLoaded(),
      _truck.ensureSpriteLoaded(),
    ]);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    applyCoverStageZoom(camera, size);
  }

  @override
  Color backgroundColor() =>
      controller.isSleeping ? nightSkyColor : skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;

    final nightSky = stage.NightSkyComponent(
      viewportSize: size,
      opacity: () => _fade.nightness,
      starPositions: _nightStarPositions,
      moonCenter: _nightMoonCenter,
    );
    final atmosphere = stage.SleepAtmosphereComponent(
      viewportSize: size,
      nightness: () => _fade.nightness,
      starlightRegion: digSiteOpenSky.deflate(12),
    );
    final clouds = [
      for (final cloud in digSiteCloudLayers)
        stage.AmbientSwayComponent(
          imageFile: WorldAssets.digSiteCloud,
          offset: cloud.offset,
          drawWidth: cloud.width,
          nightness: () => _fade.nightness,
          tint: digSiteNightTint,
          period: cloud.period,
          phase: cloud.phase,
          driftPixels: stage.cloudDriftPixels,
        ),
    ];
    final slot = RiveActorSlot<DumpTruckToyComponent>(
      contract: RiveActorContracts.dumpTruck,
      fallback: _truck,
      port: riveActors,
      syncs: [
        RiveBoolSync('isSleeping', () => controller.isSleeping),
        RiveBoolSync('facingRight', () => true),
        RiveBoolSync(
          'isDriving',
          () => controller.phase == DigLoadPhase.truckSwap,
        ),
        RiveBoolSync('isLoaded', () => controller.rockCount > 0),
        RiveBoolSync('isTipping', () => false),
      ],
      position: _truckCenterPosition(),
      size: DigSiteController.truckSize.toVector2(),
      prepareFallback: _truck.ensureSpriteLoaded,
    )..priority = 10;
    _truckSlot = slot;

    world.add(_backdrop);
    world.add(nightSky);
    world.add(atmosphere);
    world.addAll(clouds);
    world.add(slot);

    await Future.wait([
      _backdrop.ensureSpriteLoaded(),
      _truck.ensureSpriteLoaded(),
    ]);

    _effectsSubscription = controller.effects.listen(_handleEffect);
    _syncBoulders();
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
    _syncBoulders();
    _syncTruckSlot();
  }

  Vector2 _truckCenterPosition() {
    final ground = controller.truckGroundPoint;
    return Vector2(ground.dx, ground.dy - DigSiteController.truckSize.height / 2);
  }

  void _syncTruckSlot() {
    final slot = _truckSlot;
    if (slot == null) return;
    slot.position.setFrom(_truckCenterPosition());
  }

  void _syncBoulders() {
    final activeIds = {for (final b in controller.boulders) b.id};
    final removed = _boulderComponents.keys
        .where((id) => !activeIds.contains(id))
        .toList();
    for (final id in removed) {
      _boulderComponents.remove(id)?.removeFromParent();
    }
    for (final boulder in controller.boulders) {
      if (_boulderComponents.containsKey(boulder.id)) continue;
      final component = BoulderComponent(
        boulder: boulder,
        nightness: () => _fade.nightness,
      );
      _boulderComponents[boulder.id] = component;
      world.add(component);
    }
  }

  void _handleEffect(DigSiteEffectEvent event) {
    switch (event.type) {
      case DigSiteEffectType.boulderCrack:
        _addParticleEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _rubbleColor,
            count: 8,
          ),
        );
      case DigSiteEffectType.boulderSmash:
        _addParticleEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _rubbleColor,
            count: event.big ? 24 : 18,
          ),
        );
        _addParticleEffect(
          stage.createBurstParticles(
            origin: event.position.translate(0, -12),
            color: _darkRubbleColor,
            count: 10,
          ),
        );
      case DigSiteEffectType.rubbleFlight:
        _addEffect(
          RubbleFlightComponent(
            from: event.position,
            to: event.targetPosition ?? controller.bedMouth,
            durationSeconds:
                DigSiteTuning.rubbleFlightDuration.inMilliseconds / 1000.0,
            random: _random,
            onLanded: () {
              _truckSlot?.fireTrigger(
                'bounce',
                orElse: (truck) =>
                    truck.bounce(targetScale: Vector2(1.05, 0.94)),
              );
              controller.landRubble();
            },
          ),
        );
      case DigSiteEffectType.dirtPuff:
        _addParticleEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _dirtColor,
            count: 16,
          ),
        );
        _addParticleEffect(
          stage.createBurstParticles(
            origin: event.position.translate(0, -10),
            color: _dustColor,
            count: 8,
          ),
        );
      case DigSiteEffectType.truckHonk:
        _truckSlot?.fireTrigger(
          'bounce',
          orElse: (truck) => truck.bounce(),
        );
      case DigSiteEffectType.loadCelebration:
        _playCelebration(kind: event.celebration, subdued: event.subdued);
      case DigSiteEffectType.sleepyZzz:
        _addParticleEffect(stage.createSleepyZzzParticles(origin: event.position));
    }
  }

  void _playCelebration({
    required DigCelebrationKind kind,
    required bool subdued,
  }) {
    final origin = controller.bedMouth;
    if (subdued) {
      _addEffect(
        stage.createFloatingStarParticles(
          origin: origin.translate(0, -20),
          count: 4,
        ),
      );
      return;
    }
    switch (kind) {
      case DigCelebrationKind.confetti:
        _burstConfetti(origin.translate(0, -20));
        for (final dx in const [-220.0, -60.0, 100.0]) {
          _addEffect(
            stage.createFloatingStarParticles(
              origin: origin.translate(dx, -30),
            ),
          );
        }
      case DigCelebrationKind.starShower:
        const starCount = 7;
        final spacing = stage.worldStageVirtualWidth / (starCount + 1);
        for (var i = 1; i <= starCount; i++) {
          _addEffect(
            stage.createFloatingStarParticles(
              origin: Offset(spacing * i, i.isEven ? 620 : 700),
            ),
          );
        }
      case DigCelebrationKind.fountain:
        for (final x in const [300.0, 683.0, 1066.0]) {
          _burstConfetti(Offset(x, 840));
        }
    }
  }

  void _burstConfetti(Offset origin) {
    for (final color in _confettiColors) {
      _addEffect(
        stage.createBurstParticles(
          origin: origin,
          color: color,
          count: 10,
          lifespan: 0.9,
        ),
      );
    }
  }

  void _addEffect(Component effect) {
    world.add(effect..priority = _effectPriority);
  }

  void _addParticleEffect(ParticleSystemComponent effect) {
    stage.addCappedParticle(world, effect..priority = _effectPriority);
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    super.onRemove();
  }
}
