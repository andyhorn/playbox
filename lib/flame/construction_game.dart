import 'dart:async';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/construction_controller.dart';
import 'package:playbox/flame/construction_vehicles.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/rive_slot_owner.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Flame 2D canvas rendering the simplified single-vehicle Dig Site World.
class ConstructionGame extends FlameGame with TapCallbacks, RiveSlotOwner {
  /// Creates a Dig Site Flame game bound to [controller].
  ConstructionGame({
    required this.controller,
    this.skyColor = defaultSkyColor,
    this.groundColor = defaultGroundColor,
    this.riveActors = const NoRiveActorPort(),
  }) : super(
          camera: stage.createWorldStageCamera(
            viewportSize: controller.viewportSize,
          ),
        );

  /// Default Dig Site daytime sky color.
  static const Color defaultSkyColor = Color(0xFFB3E5FC);

  /// Default Dig Site daytime dirt ground color.
  static const Color defaultGroundColor = Color(0xFFD7A86E);

  /// Night sky background color rendered during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  /// Pure-Dart Dig Site state controller.
  final ConstructionController controller;

  /// Daytime sky color for the Dig Site canvas.
  final Color skyColor;

  /// Daytime ground lane color for the Dig Site canvas.
  final Color groundColor;

  /// Supplies Rive files for the vehicle Actors; the default shows every
  /// sprite fallback.
  final RiveActorPort riveActors;

  StreamSubscription<ConstructionEffectEvent>? _effectsSubscription;
  late RectangleComponent _ground;
  late stage.NightSkyComponent _nightSky;
  late ConstructionVehicleComponent _vehicleComponent;
  late CraneBlockStackComponent _blockStackComponent;
  final List<DirtMoundComponent> _moundComponents = [];

  /// Active vehicle Flame component on the Dig Site stage.
  ConstructionVehicleComponent get vehicleComponent => _vehicleComponent;

  /// Crane block stack Flame component on the Dig Site stage.
  CraneBlockStackComponent get blockStackComponent => _blockStackComponent;

  /// All bundled sprite components loaded by this Dig Site scene.
  Iterable<BundledSprite> get spriteComponents => [
        ..._moundComponents,
        _blockStackComponent,
        ..._vehicleComponent.spriteLayers,
      ];

  /// Whether every bundled Dig Site sprite has finished decoding.
  bool get hasAllSpritesLoaded =>
      spriteComponents.every((sprite) => sprite.hasSprite);

  @override
  Color backgroundColor() => controller.isSleeping ? nightSkyColor : skyColor;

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
    world.add(DigSiteBackdrop(isSleeping: () => controller.isSleeping));

    for (var i = 0; i < controller.dirtMounds.length; i++) {
      final moundComponent = DirtMoundComponent(
        moundIndex: i,
        controller: controller,
      );
      _moundComponents.add(moundComponent);
      world.add(moundComponent);
    }

    _vehicleComponent = ConstructionVehicleComponent(
      controller: controller,
      riveActors: riveActors,
    );
    world.add(_vehicleComponent);

    _blockStackComponent = CraneBlockStackComponent(controller: controller);
    world.add(_blockStackComponent);

    _effectsSubscription = controller.effects.listen(_spawnEffect);
    controller.addListener(_syncVisualState);
  }

  /// Preloads every bundled 2D sprite used by the simplified Dig Site World.
  Future<void> preloadSprites() async {
    final futures = <Future<void>>[
      for (final sprite in spriteComponents)
        if (sprite.isMounted) sprite.ensureSpriteLoaded(),
    ];
    await Future.wait(futures);
  }

  Color _currentGroundColor() {
    if (!controller.isSleeping) return groundColor;
    return stage.dimGroundForWindDown(groundColor);
  }

  void _syncVisualState() {
    _ground.paint.color = _currentGroundColor();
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
        const smashColors = [
          Color(0xFFFF7043),
          Color(0xFF29B6F6),
          Color(0xFF66BB6A),
          Color(0xFFFFD54F),
        ];
        for (final color in smashColors) {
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
    controller.removeListener(_syncVisualState);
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
  }) : super(anchor: Anchor.center) {
    final mound = controller.dirtMounds[moundIndex];
    position = Vector2(mound.position.dx, mound.position.dy);
    size = Vector2(190, 108);
    _wasActive = mound.isActive;
  }

  /// Index into [ConstructionController.dirtMounds].
  final int moundIndex;

  /// Dig Site controller supplying mound state and Wind-Down sleep mode.
  final ConstructionController controller;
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
    final sleeping = controller.isSleeping;
    final cx = size.x / 2;
    final bottom = size.y - 12;

    final pitPaint = Paint()
      ..color = sleeping ? const Color(0xFF3E2723) : const Color(0xFFA1887F);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, bottom), width: 170, height: 26),
      pitPaint,
    );

    if (mound.isActive) {
      renderSpriteOrFallback(
        canvas,
        nightness: sleeping ? 1 : 0,
        fallbackRadius: 14,
        keepAspect: true,
      );
      return;
    }

    final pebblePaint = Paint()
      ..color = sleeping ? const Color(0xFF546E7A) : const Color(0xFF8D6E63);
    canvas.drawCircle(Offset(cx - 34, bottom - 4), 8, pebblePaint);
    canvas.drawCircle(Offset(cx + 12, bottom - 2), 6, pebblePaint);
    canvas.drawCircle(Offset(cx + 42, bottom - 6), 7, pebblePaint);
  }
}

/// Interactive vertical stack of colorful Crane blocks that smashes on tap.
class CraneBlockStackComponent extends PositionComponent
    with TapCallbacks, HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates the Crane block stack component bound to [controller].
  CraneBlockStackComponent({required this.controller})
      : super(anchor: Anchor.center, size: Vector2(104, 170));

  /// Dig Site controller supplying Crane stack height, position, and sleep state.
  final ConstructionController controller;
  int _lastHeight = 0;

  static const double _hitHalfWidth = 47.0;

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
    final sleeping = controller.isSleeping;
    final colors = craneBlockPalette(sleeping: sleeping);
    final cx = size.x / 2;

    renderSpriteOrFallback(
      canvas,
      nightness: sleeping ? 1 : 0,
      position: Vector2(0, size.y - 120),
      renderSize: Vector2(size.x, 120),
      fallbackRadius: 12,
      keepAspect: true,
    );

    final outlinePaint = Paint()
      ..color = const Color(0xFF263238)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    for (var i = 0; i < controller.craneStackHeight; i++) {
      final blockRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, size.y - 42 - i * 32.0),
          width: 82 - i * 5.0,
          height: 30,
        ),
        const Radius.circular(7),
      );
      final fillPaint = Paint()..color = colors[i % colors.length];
      canvas.drawRRect(blockRect, fillPaint);
      canvas.drawRRect(blockRect, outlinePaint);
    }
  }
}
