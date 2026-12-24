import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:playbox/controllers/slime_lab_controller.dart';
import 'package:playbox/controllers/slime_lab_tuning.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/slime_lab_backdrop.dart';
import 'package:playbox/flame/slime_lab_components.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;

final List<Offset> _nightStarPositions = stage.stageFractions(const [
  (195.0, 68.0),
  (320.0, 128.0),
  (455.0, 62.0),
  (590.0, 118.0),
  (730.0, 74.0),
  (865.0, 122.0),
  (995.0, 66.0),
  (1110.0, 134.0),
  (1185.0, 182.0),
]);

const Offset _nightMoonCenter = Offset(
  1120 / stage.worldStageVirtualWidth,
  102 / stage.worldStageVirtualHeight,
);

/// Flame 2D canvas rendering the Slime Lab squishy sandbox & surprise World.
class SlimeLabGame extends FlameGame {
  /// Creates a Slime Lab canvas driven by [controller].
  SlimeLabGame({
    required this.controller,
    this.skyColor = defaultSkyColor,
  }) : _fade = WindDownFade(isSleeping: () => controller.isSleeping),
       super(camera: createCoverStageCamera());

  /// Default Slime Lab daytime backdrop fallback color.
  static const Color defaultSkyColor = Color(0xFFF3E5F5);

  /// Night room background color rendered during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  static const int _effectPriority = 35;
  static const Color _sparkleColor = Color(0xFFFFF3B0);

  /// Pure-Dart state controller driving this canvas.
  final SlimeLabController controller;

  /// Daytime fallback colour behind the painted backdrop until it decodes.
  final Color skyColor;

  final WindDownFade _fade;
  final math.Random _random = math.Random();

  final Map<SlimeToyKind, Sprite> _toySprites = {};
  final List<SlimeColorPotComponent> _potComponents = [];
  final Map<int, SlimeBubbleComponent> _bubbleComponents = {};
  final Map<int, FoundSlimeToyComponent> _foundToyComponents = {};
  StreamSubscription<SlimeLabEffectEvent>? _effectsSubscription;

  late final SlimeLabBackdrop _backdrop = SlimeLabBackdrop(
    size: controller.viewportSize,
    nightness: () => _fade.nightness,
  );
  late final SlimeFoundShelfComponent _shelf = SlimeFoundShelfComponent(
    controller: controller,
    nightness: () => _fade.nightness,
  );
  late final SlimePuddleComponent _puddle = SlimePuddleComponent(
    controller: controller,
    nightness: () => _fade.nightness,
    toySpriteFor: (kind) => _toySprites[kind],
  );

  /// The Wind-Down fade driving this World's dimming, for tests.
  @visibleForTesting
  WindDownFade get fade => _fade;

  /// Slime puddle component mounted on stage, for tests.
  @visibleForTesting
  SlimePuddleComponent get puddleComponent => _puddle;

  /// Color squeeze bottle components mounted on stage, for tests.
  @visibleForTesting
  List<SlimeColorPotComponent> get potComponents =>
      List.unmodifiable(_potComponents);

  /// Active surface slime bubble components mounted on stage, for tests.
  @visibleForTesting
  List<SlimeBubbleComponent> get bubbleComponents =>
      _bubbleComponents.values.toList();

  /// Active found surprise toy components mounted on stage, for tests.
  @visibleForTesting
  List<FoundSlimeToyComponent> get foundToyComponents =>
      _foundToyComponents.values.toList();

  /// Whether every bundled sprite in this scene has finished decoding.
  bool get hasAllSpritesLoaded =>
      _backdrop.hasSprite && _toySprites.length == SlimeToyKind.values.length;

  /// Preloads every bundled sprite used by the Slime Lab stage.
  Future<void> preloadSprites() async {
    await Future.wait([
      _backdrop.ensureSpriteLoaded(),
      for (final kind in SlimeToyKind.values) _loadToySprite(kind),
    ]);
  }

  Future<void> _loadToySprite(SlimeToyKind kind) async {
    if (_toySprites.containsKey(kind)) return;
    final file = slimeToySpriteFile(kind);
    try {
      await images.bundle.load('${images.prefix}$file');
      final image = await images.load(file);
      _toySprites[kind] = Sprite(image);
    } on Object {
      // Allow graceful fallback when bundled PNGs are unavailable.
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

    final sparkles = stage.AmbientDustComponent(
      region: slimeLabSparkleRegion,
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
      starlightRegion: slimeLabUpperSky.deflate(12),
    )..priority = 6;

    _potComponents.clear();
    for (final pot in controller.colorPots) {
      _potComponents.add(
        SlimeColorPotComponent(
          pot: pot,
          isSelected: () => controller.currentColorKind == pot.kind,
          nightness: () => _fade.nightness,
        ),
      );
    }

    world.add(_backdrop);
    world.add(sparkles);
    world.add(nightSky);
    world.add(atmosphere);
    world.add(_shelf);
    world.add(_puddle);
    world.addAll(_potComponents);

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
    // Sync surface poppable slime bubbles.
    final activeBubbleIds = {for (final b in controller.bubbles) b.id};
    for (final id in _bubbleComponents.keys.toList()) {
      if (!activeBubbleIds.contains(id)) {
        _bubbleComponents.remove(id)?.removeFromParent();
      }
    }
    for (final bubble in controller.bubbles) {
      if (_bubbleComponents.containsKey(bubble.id)) continue;
      final component = SlimeBubbleComponent(
        bubble: bubble,
        nightness: () => _fade.nightness,
      );
      _bubbleComponents[bubble.id] = component;
      world.add(component);
    }

    // Sync uncovered surprise toys displayed on the shelf arc.
    final activeFoundIds = {for (final t in controller.foundToys) t.id};
    for (final id in _foundToyComponents.keys.toList()) {
      if (!activeFoundIds.contains(id)) {
        _foundToyComponents.remove(id)?.removeFromParent();
      }
    }
    for (final toy in controller.foundToys) {
      if (_foundToyComponents.containsKey(toy.id)) continue;
      final component = FoundSlimeToyComponent(
        toy: toy,
        nightness: () => _fade.nightness,
        spriteFor: (kind) => _toySprites[kind],
      );
      _foundToyComponents[toy.id] = component;
      world.add(component);
    }
  }

  void _handleEffect(SlimeLabEffectEvent event) {
    final tint = event.color ?? controller.currentSlimeColor;
    switch (event.type) {
      case SlimeLabEffectType.slimeSquish:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: tint,
            count: 9,
            lifespan: 0.45,
            random: _random,
          ),
        );
      case SlimeLabEffectType.bubblePop:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: tint,
            count: event.subdued ? 8 : 14,
            lifespan: 0.5,
            random: _random,
          ),
        );
      case SlimeLabEffectType.toyPeekWiggle:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _sparkleColor,
            count: 8,
            lifespan: 0.45,
            random: _random,
          ),
        );
      case SlimeLabEffectType.toyUncovered:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _sparkleColor,
            count: event.subdued ? 8 : 16,
            lifespan: 0.65,
            random: _random,
          ),
        );
        if (!event.subdued) {
          _addEffect(
            stage.createFloatingStarParticles(
              origin: event.position.translate(0, -30),
              count: 6,
              random: _random,
            ),
          );
        }
      case SlimeLabEffectType.foundToyBounce:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _sparkleColor,
            count: event.subdued ? 6 : 12,
            lifespan: 0.5,
            random: _random,
          ),
        );
      case SlimeLabEffectType.colorSplash:
        _addEffect(
          stage.createStreamParticles(
            origin: event.position.translate(0, -42),
            target: SlimeLabTuning.slimeCenter,
            color: tint,
            count: event.subdued ? 10 : 18,
            lifespan: 0.55,
            random: _random,
          ),
        );
        _addEffect(
          stage.createBurstParticles(
            origin: SlimeLabTuning.slimeCenter,
            color: _sparkleColor,
            count: event.subdued ? 6 : 12,
            lifespan: 0.55,
            random: _random,
          ),
        );
      case SlimeLabEffectType.megaCelebrationStart:
        if (event.subdued) {
          _addEffect(
            stage.createFloatingStarParticles(
              origin: event.position,
              count: 5,
              random: _random,
            ),
          );
        } else {
          final confettiColors = [
            SlimeColorKind.strawberryPink.color,
            SlimeColorKind.mintAqua.color,
            SlimeColorKind.lavenderGrape.color,
            SlimeColorKind.sunnyMango.color,
          ];
          const origins = [
            Offset(360, 420),
            Offset(560, 340),
            Offset(806, 340),
            Offset(1006, 420),
          ];
          for (var i = 0; i < origins.length; i++) {
            _addEffect(
              stage.createBurstParticles(
                origin: origins[i],
                color: confettiColors[i % confettiColors.length],
                count: 16,
                lifespan: 0.9,
                random: _random,
              ),
            );
            _addEffect(
              stage.createFloatingStarParticles(
                origin: origins[i],
                count: 5,
                random: _random,
              ),
            );
          }
        }
      case SlimeLabEffectType.sleepyZzz:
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
