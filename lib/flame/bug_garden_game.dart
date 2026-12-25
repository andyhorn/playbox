import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:playbox/controllers/bug_garden_controller.dart';
import 'package:playbox/flame/bug_garden_backdrop.dart';
import 'package:playbox/flame/bug_garden_components.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;

final List<Offset> _nightStarPositions = stage.stageFractions(const [
  (185.0, 68.0),
  (320.0, 142.0),
  (455.0, 58.0),
  (590.0, 175.0),
  (725.0, 82.0),
  (860.0, 152.0),
  (995.0, 62.0),
  (1115.0, 138.0),
  (1195.0, 188.0),
]);

const Offset _nightMoonCenter = Offset(
  1120 / stage.worldStageVirtualWidth,
  102 / stage.worldStageVirtualHeight,
);

/// Flame 2D canvas rendering the Bug Garden smash-and-splat World.
class BugGardenGame extends FlameGame {
  /// Creates a Bug Garden canvas driven by [controller].
  BugGardenGame({
    required this.controller,
    this.skyColor = defaultSkyColor,
  }) : _fade = WindDownFade(isSleeping: () => controller.isSleeping),
       super(camera: createCoverStageCamera());

  /// Default Bug Garden daytime fallback background color.
  static const Color defaultSkyColor = Color(0xFFC8E6C9);

  /// Night sky background color rendered during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  static const int _effectPriority = 35;
  static const Color _leafPuffColor = Color(0xFFA5D6A7);
  static const Color _dandelionPuffColor = Color(0xFFFFF8E1);
  static const Color _bonkSparkColor = Color(0xFFFFF59D);

  /// Pure-Dart state controller driving this canvas.
  final BugGardenController controller;

  /// Daytime fallback colour behind the painted backdrop until it decodes.
  final Color skyColor;

  final WindDownFade _fade;
  final math.Random _random = math.Random();

  final Map<GardenBugKind, Sprite> _bugSprites = {};
  final List<BugLeafSpotComponent> _leafComponents = [];
  final Map<int, GardenBugComponent> _bugComponents = {};
  final Map<int, GardenSplatComponent> _splatComponents = {};
  final Map<int, GardenPowerUpComponent> _powerUpComponents = {};
  StreamSubscription<BugGardenEffectEvent>? _effectsSubscription;

  late final BugGardenBackdrop _backdrop = BugGardenBackdrop(
    size: controller.viewportSize,
    nightness: () => _fade.nightness,
  );

  /// The Wind-Down fade driving this World's dimming, for tests.
  @visibleForTesting
  WindDownFade get fade => _fade;

  /// Interactive hiding leaf components currently mounted on stage, for tests.
  @visibleForTesting
  List<BugLeafSpotComponent> get leafComponents =>
      List.unmodifiable(_leafComponents);

  /// Active bug components currently mounted on stage, for tests.
  @visibleForTesting
  List<GardenBugComponent> get bugComponents => _bugComponents.values.toList();

  /// Active floor splat components currently mounted on stage, for tests.
  @visibleForTesting
  List<GardenSplatComponent> get splatComponents =>
      _splatComponents.values.toList();

  /// Active power-up components currently mounted on stage, for tests.
  @visibleForTesting
  List<GardenPowerUpComponent> get powerUpComponents =>
      _powerUpComponents.values.toList();

  /// Bundled sprites of the scene's interactive leaf props, without backdrop.
  Iterable<BundledSprite> get spriteComponents => _leafComponents;

  /// Whether every bundled sprite in this scene has finished decoding.
  bool get hasAllSpritesLoaded =>
      _backdrop.hasSprite &&
      _leafComponents.every((leaf) => leaf.hasSprite) &&
      _bugSprites.length == GardenBugKind.values.length;

  /// Preloads every bundled sprite used by the Bug Garden stage.
  Future<void> preloadSprites() async {
    await Future.wait([
      _backdrop.ensureSpriteLoaded(),
      for (final leaf in _leafComponents) leaf.ensureSpriteLoaded(),
      for (final kind in GardenBugKind.values) _loadBugSprite(kind),
    ]);
  }

  Future<void> _loadBugSprite(GardenBugKind kind) async {
    if (_bugSprites.containsKey(kind)) return;
    final file = bugSpriteFile(kind);
    try {
      await images.bundle.load('${images.prefix}$file');
      final image = await images.load(file);
      _bugSprites[kind] = Sprite(image);
    } on Object {
      // Allow graceful vector fallback when bundled PNGs are not yet present.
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
      region: bugGardenPollenRegion,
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
      starlightRegion: bugGardenOpenSky.deflate(12),
    )..priority = 6;

    _leafComponents.clear();
    for (final leaf in controller.leaves) {
      _leafComponents.add(
        BugLeafSpotComponent(
          leaf: leaf,
          nightness: () => _fade.nightness,
        ),
      );
    }

    world.add(_backdrop);
    world.add(pollen);
    world.add(nightSky);
    world.add(atmosphere);
    world.addAll(_leafComponents);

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
    // Sync floor watercolor splats.
    final activeSplatIds = {for (final s in controller.splats) s.id};
    for (final id in _splatComponents.keys.toList()) {
      if (!activeSplatIds.contains(id)) {
        _splatComponents.remove(id)?.removeFromParent();
      }
    }
    for (final splat in controller.splats) {
      if (_splatComponents.containsKey(splat.id)) continue;
      final component = GardenSplatComponent(
        splat: splat,
        nightness: () => _fade.nightness,
      );
      _splatComponents[splat.id] = component;
      world.add(component);
    }

    // Sync active bugs.
    final activeBugIds = {for (final b in controller.bugs) b.id};
    for (final id in _bugComponents.keys.toList()) {
      if (!activeBugIds.contains(id)) {
        _bugComponents.remove(id)?.removeFromParent();
      }
    }
    for (final bug in controller.bugs) {
      if (_bugComponents.containsKey(bug.id)) continue;
      final component = GardenBugComponent(
        bug: bug,
        nightness: () => _fade.nightness,
        spriteFor: (kind) => _bugSprites[kind],
      );
      _bugComponents[bug.id] = component;
      world.add(component);
    }

    // Sync active surprise power-ups (bombs / hearts).
    final activePowerUpIds = {for (final p in controller.powerUps) p.id};
    for (final id in _powerUpComponents.keys.toList()) {
      if (!activePowerUpIds.contains(id)) {
        _powerUpComponents.remove(id)?.removeFromParent();
      }
    }
    for (final powerUp in controller.powerUps) {
      if (_powerUpComponents.containsKey(powerUp.id)) continue;
      final component = GardenPowerUpComponent(
        powerUp: powerUp,
        nightness: () => _fade.nightness,
      );
      _powerUpComponents[powerUp.id] = component;
      world.add(component);
    }
  }

  void _handleEffect(BugGardenEffectEvent event) {
    switch (event.type) {
      case BugGardenEffectType.bugSplat:
        final color = event.splatColor ?? const Color(0xFFFF6B7A);
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: color,
            count: event.isBig ? 22 : 12,
            lifespan: event.isBig ? 0.78 : 0.55,
            random: _random,
          ),
        );
        if (event.isBig) {
          for (final rainbowColor in bugGardenRainbowColors) {
            _addEffect(
              stage.createBurstParticles(
                origin: event.position,
                color: rainbowColor,
                count: event.subdued ? 4 : 7,
                lifespan: 0.75,
                random: _random,
              ),
            );
          }
          if (!event.subdued) {
            _addEffect(
              stage.createFloatingStarParticles(
                origin: event.position,
                count: 8,
                random: _random,
              ),
            );
          }
        } else if (!event.subdued) {
          _addEffect(
            stage.createFloatingStarParticles(
              origin: event.position,
              count: 4,
              lifespan: 1.2,
              random: _random,
            ),
          );
        }
      case BugGardenEffectType.beetleBonk:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _bonkSparkColor,
            count: 10,
            lifespan: 0.45,
            random: _random,
          ),
        );
      case BugGardenEffectType.butterflyStardust:
        for (final rainbowColor in bugGardenRainbowColors) {
          _addEffect(
            stage.createBurstParticles(
              origin: event.position,
              color: rainbowColor,
              count: event.subdued ? 3 : 5,
              lifespan: 0.7,
              random: _random,
            ),
          );
        }
        _addEffect(
          stage.createFloatingStarParticles(
            origin: event.position,
            count: event.subdued ? 4 : 8,
            random: _random,
          ),
        );
      case BugGardenEffectType.leafShake:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _leafPuffColor,
            count: 12,
            lifespan: 0.55,
            random: _random,
          ),
        );
      case BugGardenEffectType.splatSquish:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: event.splatColor ?? const Color(0xFFFFCA3A),
            count: 7,
            lifespan: 0.42,
            random: _random,
          ),
        );
      case BugGardenEffectType.grassPuff:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _dandelionPuffColor,
            count: 7,
            lifespan: 0.48,
            random: _random,
          ),
        );
      case BugGardenEffectType.gardenPartyCelebration:
        if (event.subdued) {
          _addEffect(
            stage.createFloatingStarParticles(
              origin: event.position,
              count: 6,
              random: _random,
            ),
          );
        } else {
          for (var i = 0; i < 4; i++) {
            final origin = Offset(270.0 + i * 275.0, 360.0 + (i.isEven ? 0 : 75));
            _addEffect(
              stage.createFloatingStarParticles(
                origin: origin,
                count: 6,
                random: _random,
              ),
            );
            _addEffect(
              stage.createBurstParticles(
                origin: origin,
                color: bugGardenRainbowColors[i % bugGardenRainbowColors.length],
                count: 10,
                lifespan: 0.85,
                random: _random,
              ),
            );
          }
        }
      case BugGardenEffectType.powerUpExplosion:
        final primary = event.splatColor ?? const Color(0xFFFF8F3A);
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: primary,
            count: event.subdued ? 12 : 24,
            lifespan: 0.85,
            random: _random,
          ),
        );
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFFFF3C4),
            count: event.subdued ? 6 : 12,
            lifespan: 0.65,
            random: _random,
          ),
        );
        for (final rainbowColor in bugGardenRainbowColors) {
          _addEffect(
            stage.createBurstParticles(
              origin: event.position,
              color: rainbowColor,
              count: event.subdued ? 4 : 8,
              lifespan: 0.85,
              random: _random,
            ),
          );
        }
        _addEffect(
          stage.createFloatingStarParticles(
            origin: event.position,
            count: event.subdued ? 6 : 12,
            lifespan: 1.6,
            random: _random,
          ),
        );
      case BugGardenEffectType.sleepyZzz:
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
