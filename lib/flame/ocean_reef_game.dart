import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:playbox/controllers/ocean_reef_controller.dart';
import 'package:playbox/controllers/ocean_reef_tuning.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/ocean_reef_backdrop.dart';
import 'package:playbox/flame/ocean_reef_components.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;

final List<Offset> _nightStarPositions = stage.stageFractions(const [
  (190.0, 75.0),
  (310.0, 150.0),
  (440.0, 62.0),
  (570.0, 185.0),
  (700.0, 88.0),
  (830.0, 165.0),
  (960.0, 64.0),
  (1090.0, 145.0),
  (1185.0, 195.0),
]);

const Offset _nightMoonCenter = Offset(
  1120 / stage.worldStageVirtualWidth,
  105 / stage.worldStageVirtualHeight,
);

/// Flame 2D canvas rendering the Ocean Reef hide-and-seek & bubble/slime World.
class OceanReefGame extends FlameGame {
  /// Creates an Ocean Reef canvas driven by [controller].
  OceanReefGame({
    required this.controller,
    this.skyColor = defaultSkyColor,
  }) : _fade = WindDownFade(isSleeping: () => controller.isSleeping),
       super(camera: createCoverStageCamera());

  /// Default Ocean Reef daytime backdrop fallback color.
  static const Color defaultSkyColor = Color(0xFF80DEEA);

  /// Night ocean background color rendered during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  static const int _effectPriority = 35;
  static const Color _bubblePopColor = Color(0xFFD8F7FF);
  static const Color _revealSparkleColor = Color(0xFFFFF3B0);
  static const Color _rustleSandColor = Color(0xFFE6CFA3);

  /// Pure-Dart state controller driving this canvas.
  final OceanReefController controller;

  /// Daytime fallback colour behind the painted backdrop until it decodes.
  final Color skyColor;

  final WindDownFade _fade;
  final math.Random _random = math.Random();

  final Map<SeaAnimalKind, Sprite> _animalSprites = {};
  final List<OceanHidingSpotComponent> _spotComponents = [];
  final Map<int, RevealedAnimalComponent> _animalComponents = {};
  final Map<int, OceanBubbleComponent> _bubbleComponents = {};
  final Map<int, OceanInkBlobComponent> _inkBlobComponents = {};
  final List<Component> _activeEffects = [];
  StreamSubscription<OceanReefEffectEvent>? _effectsSubscription;

  late final OceanReefBackdrop _backdrop = OceanReefBackdrop(
    size: controller.viewportSize,
    nightness: () => _fade.nightness,
  );
  late final WhaleParadeComponent _whale = WhaleParadeComponent(
    controller: controller,
    nightness: () => _fade.nightness,
  );

  /// The Wind-Down fade driving this World's dimming, for tests.
  @visibleForTesting
  WindDownFade get fade => _fade;

  /// Hiding spot components currently mounted on stage, for tests.
  @visibleForTesting
  List<OceanHidingSpotComponent> get spotComponents =>
      List.unmodifiable(_spotComponents);

  /// Revealed sea animal components currently mounted on stage, for tests.
  @visibleForTesting
  List<RevealedAnimalComponent> get animalComponents =>
      _animalComponents.values.toList();

  /// Active bubble components currently mounted on stage, for tests.
  @visibleForTesting
  List<OceanBubbleComponent> get bubbleComponents =>
      _bubbleComponents.values.toList();

  /// Active squishy ink-slime blob components on stage, for tests.
  @visibleForTesting
  List<OceanInkBlobComponent> get inkBlobComponents =>
      _inkBlobComponents.values.toList();

  /// Number of transient particle effects currently active on stage, for tests.
  @visibleForTesting
  int get activeEffectCount {
    _activeEffects.removeWhere((c) => c.isRemoved || c.isRemoving);
    return _activeEffects.length;
  }

  /// Bundled sprites of the scene's props & Whale Toy, without backdrop.
  Iterable<BundledSprite> get spriteComponents => [..._spotComponents, _whale];

  /// Whether every bundled sprite in this scene has finished decoding.
  bool get hasAllSpritesLoaded =>
      _backdrop.hasSprite &&
      _whale.hasSprite &&
      _spotComponents.every((s) => s.hasSprite) &&
      _animalSprites.length == SeaAnimalKind.values.length;

  /// Preloads every bundled sprite used by the Ocean Reef stage.
  Future<void> preloadSprites() async {
    await Future.wait([
      _backdrop.ensureSpriteLoaded(),
      _whale.ensureSpriteLoaded(),
      for (final spot in _spotComponents) spot.ensureSpriteLoaded(),
      for (final kind in SeaAnimalKind.values) _loadAnimalSprite(kind),
    ]);
  }

  Future<void> _loadAnimalSprite(SeaAnimalKind kind) async {
    if (_animalSprites.containsKey(kind)) return;
    try {
      final image = await images.load(oceanAnimalSpriteFile(kind));
      _animalSprites[kind] = Sprite(image);
    } on Object {
      // Allow headless tests without full asset decoding to fall back cleanly.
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

    final shimmer = stage.AmbientDustComponent(
      region: oceanReefShimmerRegion,
      nightness: () => _fade.nightness,
      random: math.Random(19),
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
      starlightRegion: oceanReefOpenWater.deflate(12),
    )..priority = 6;

    _spotComponents.clear();
    for (final spot in controller.spots) {
      _spotComponents.add(
        OceanHidingSpotComponent(
          spot: spot,
          nightness: () => _fade.nightness,
          animalSpriteFor: (kind) => _animalSprites[kind],
        ),
      );
    }

    world.add(_backdrop);
    world.add(shimmer);
    world.add(nightSky);
    world.add(atmosphere);
    world.addAll(_spotComponents);
    world.add(_whale);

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
    // Sync revealed sea animals.
    final activeAnimalIds = {for (final a in controller.revealedAnimals) a.id};
    for (final id in _animalComponents.keys.toList()) {
      if (!activeAnimalIds.contains(id)) {
        _animalComponents.remove(id)?.removeFromParent();
      }
    }
    for (final animal in controller.revealedAnimals) {
      if (_animalComponents.containsKey(animal.id)) continue;
      final component = RevealedAnimalComponent(
        animal: animal,
        nightness: () => _fade.nightness,
        spriteFor: (kind) => _animalSprites[kind],
      );
      _animalComponents[animal.id] = component;
      world.add(component);
    }

    // Sync poppable bubbles.
    final activeBubbleIds = {for (final b in controller.bubbles) b.id};
    for (final id in _bubbleComponents.keys.toList()) {
      if (!activeBubbleIds.contains(id)) {
        _bubbleComponents.remove(id)?.removeFromParent();
      }
    }
    for (final bubble in controller.bubbles) {
      if (_bubbleComponents.containsKey(bubble.id)) continue;
      final component = OceanBubbleComponent(
        bubble: bubble,
        nightness: () => _fade.nightness,
      );
      _bubbleComponents[bubble.id] = component;
      world.add(component);
    }

    // Sync squishy octopus ink-slime blobs.
    final activeBlobIds = {for (final b in controller.inkBlobs) b.id};
    for (final id in _inkBlobComponents.keys.toList()) {
      if (!activeBlobIds.contains(id)) {
        _inkBlobComponents.remove(id)?.removeFromParent();
      }
    }
    for (final blob in controller.inkBlobs) {
      if (_inkBlobComponents.containsKey(blob.id)) continue;
      final component = OceanInkBlobComponent(
        blob: blob,
        nightness: () => _fade.nightness,
      );
      _inkBlobComponents[blob.id] = component;
      world.add(component);
    }
  }

  void _handleEffect(OceanReefEffectEvent event) {
    switch (event.type) {
      case OceanReefEffectType.spotReveal:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position.translate(0, -30),
            color: _bubblePopColor,
            count: event.subdued ? 8 : 16,
            random: _random,
          ),
        );
        if (!event.subdued) {
          _addEffect(
            stage.createFloatingStarParticles(
              origin: event.position.translate(0, -45),
              count: 5,
              random: _random,
            ),
          );
        }
      case OceanReefEffectType.spotRustle:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _rustleSandColor,
            count: 10,
            lifespan: 0.5,
            random: _random,
          ),
        );
      case OceanReefEffectType.animalReaction:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _revealSparkleColor,
            count: event.subdued ? 6 : 12,
            lifespan: 0.55,
            random: _random,
          ),
        );
      case OceanReefEffectType.bubblePop:
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: _bubblePopColor,
            count: 10,
            lifespan: 0.45,
            random: _random,
          ),
          droppable: true,
        );
      case OceanReefEffectType.inkSquish:
        final slimeColor =
            oceanInkBlobColors[event.hueIndex % oceanInkBlobColors.length];
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: slimeColor,
            count: 8,
            lifespan: 0.5,
            random: _random,
          ),
          droppable: true,
        );
      case OceanReefEffectType.inkPop:
        final slimeColor =
            oceanInkBlobColors[event.hueIndex % oceanInkBlobColors.length];
        _addEffect(
          stage.createBurstParticles(
            origin: event.position,
            color: slimeColor,
            count: event.subdued ? 10 : 18,
            lifespan: 0.7,
            random: _random,
          ),
        );
      case OceanReefEffectType.whaleParadeStart:
        if (event.subdued) {
          _addEffect(
            stage.createFloatingStarParticles(
              origin: event.position,
              count: 4,
              random: _random,
            ),
          );
        } else {
          for (final x in const [280.0, 560.0, 840.0, 1100.0]) {
            _addEffect(
              stage.createFloatingStarParticles(
                origin: Offset(x, 380),
                count: 5,
                random: _random,
              ),
            );
          }
        }
      case OceanReefEffectType.sleepyZzz:
        _addEffect(stage.createSleepyZzzParticles(origin: event.position));
    }
  }

  void _addEffect(Component effect, {bool droppable = false}) {
    _activeEffects.removeWhere((c) => c.isRemoved || c.isRemoving);
    if (droppable &&
        _activeEffects.length >= OceanReefTuning.maxActiveParticleEffects) {
      return;
    }
    _activeEffects.add(effect);
    world.add(effect..priority = _effectPriority);
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    _activeEffects.clear();
    super.onRemove();
  }
}
