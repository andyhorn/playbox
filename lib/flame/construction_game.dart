import 'dart:async';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/construction_controller.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

/// Bundled sprite filenames used by the simplified Dig Site World.
abstract final class ConstructionSprites {
  /// Filename relative to `assets/images/` for [vehicle].
  static String vehicleSpriteFile(ConstructionVehicle vehicle) => switch (vehicle) {
        ConstructionVehicle.excavator => WorldAssets.excavatorSprite,
        ConstructionVehicle.dumpTruck => WorldAssets.dumpTruckSprite,
        ConstructionVehicle.crane => WorldAssets.craneSprite,
      };

  /// Filename relative to `assets/images/` for the scenic dirt mound Hotspot.
  static const String dirtMound = WorldAssets.dirtMoundSprite;

  /// Filename relative to `assets/images/` for the Crane block stack base pad.
  static const String blockPad = WorldAssets.blockPadSprite;
}

/// Flame 2D canvas rendering the simplified single-vehicle Dig Site World.
class ConstructionGame extends FlameGame with TapCallbacks {
  /// Creates a Dig Site Flame game bound to [controller].
  ConstructionGame({
    required this.controller,
    this.skyColor = defaultSkyColor,
    this.groundColor = defaultGroundColor,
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

    _vehicleComponent = ConstructionVehicleComponent(controller: controller);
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
    with HasGameReference<FlameGame>, BundledSprite {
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

  final int moundIndex;
  final ConstructionController controller;
  late bool _wasActive;

  @override
  String get spriteAssetFile => ConstructionSprites.dirtMound;

  @override
  void update(double dt) {
    super.update(dt);
    final mound = controller.dirtMounds[moundIndex];
    if (mound.isActive != _wasActive) {
      _wasActive = mound.isActive;
      _playBounce();
    }
  }

  void _playBounce() {
    for (final effect in children.whereType<ScaleEffect>().toList()) {
      effect.removeFromParent();
    }
    scale = Vector2.all(1);
    add(
      ScaleEffect.to(
        Vector2(1.12, 0.88),
        EffectController(duration: 0.14, reverseDuration: 0.16),
      ),
    );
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
      renderSpriteOrFallback(canvas, sleeping: sleeping, fallbackRadius: 14);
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
    with TapCallbacks, HasGameReference<FlameGame>, BundledSprite {
  /// Creates the Crane block stack component bound to [controller].
  CraneBlockStackComponent({required this.controller})
      : super(anchor: Anchor.center, size: Vector2(104, 170));

  final ConstructionController controller;
  int _lastHeight = 0;

  static const List<Color> _awakeBlockColors = [
    Color(0xFFFF7043),
    Color(0xFF29B6F6),
    Color(0xFF66BB6A),
    Color(0xFFAB47BC),
  ];

  static const List<Color> _sleepingBlockColors = [
    Color(0xFF9E3A24),
    Color(0xFF1E5D8B),
    Color(0xFF356B38),
    Color(0xFF6A2E75),
  ];

  @override
  String get spriteAssetFile => ConstructionSprites.blockPad;

  bool get _isVisible =>
      controller.activeVehicle == ConstructionVehicle.crane &&
      controller.craneStackHeight > 0 &&
      controller.craneStackPosition != null;

  @override
  bool containsLocalPoint(Vector2 point) {
    if (!_isVisible) return false;
    final topY = (size.y - 42 - controller.craneStackHeight * 32.0 - 20)
        .clamp(-16.0, size.y);
    return point.x >= -10 &&
        point.x <= size.x + 10 &&
        point.y >= topY &&
        point.y <= size.y + 16;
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
      _playBounce();
    }
    _lastHeight = height;
  }

  void _playBounce() {
    for (final effect in children.whereType<ScaleEffect>().toList()) {
      effect.removeFromParent();
    }
    scale = Vector2.all(1);
    add(
      ScaleEffect.to(
        Vector2(1.12, 0.9),
        EffectController(duration: 0.12, reverseDuration: 0.14),
      ),
    );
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
    final colors = sleeping ? _sleepingBlockColors : _awakeBlockColors;
    final cx = size.x / 2;

    renderSpriteOrFallback(
      canvas,
      sleeping: sleeping,
      position: Vector2(0, size.y - 120),
      renderSize: Vector2(size.x, 120),
      fallbackRadius: 12,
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

/// Preloaded bundled sprite holder for one [ConstructionVehicle].
class VehicleSpriteLayer extends PositionComponent
    with HasGameReference<FlameGame>, BundledSprite {
  /// Creates a bundled sprite holder for [vehicle].
  VehicleSpriteLayer({required this.vehicle});

  final ConstructionVehicle vehicle;

  @override
  String get spriteAssetFile => ConstructionSprites.vehicleSpriteFile(vehicle);

  @override
  void render(Canvas canvas) {}
}

/// Single active construction vehicle Toy rendered on the Dig Site lane.
class ConstructionVehicleComponent extends PositionComponent
    with TapCallbacks, PaddedHitbox, HasGameReference<FlameGame> {
  /// Creates the active vehicle component bound to [controller].
  ConstructionVehicleComponent({required this.controller})
      : _layers = {
          for (final vehicle in ConstructionVehicle.values)
            vehicle: VehicleSpriteLayer(vehicle: vehicle),
        },
        super(anchor: Anchor.center) {
    _syncGeometry();
  }

  final ConstructionController controller;
  final Map<ConstructionVehicle, VehicleSpriteLayer> _layers;
  bool _wasReacting = false;

  /// Bundled sprite layers for all three construction vehicles.
  Iterable<BundledSprite> get spriteLayers => _layers.values;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await addAll(_layers.values);
  }

  Vector2 _sizeFor(ConstructionVehicle vehicle) => switch (vehicle) {
        ConstructionVehicle.excavator => Vector2(220, 150),
        ConstructionVehicle.dumpTruck => Vector2(230, 146),
        ConstructionVehicle.crane => Vector2(196, 276),
      };

  double _centerYFor(ConstructionVehicle vehicle) => switch (vehicle) {
        ConstructionVehicle.excavator => 770.0,
        ConstructionVehicle.dumpTruck => 772.0,
        ConstructionVehicle.crane => 707.0,
      };

  void _syncGeometry() {
    final vehicle = controller.activeVehicle;
    size = _sizeFor(vehicle);
    position.setValues(controller.vehicleX, _centerYFor(vehicle));
  }

  @override
  void update(double dt) {
    super.update(dt);
    _syncGeometry();

    if (controller.isReacting && !_wasReacting) {
      _playActionTweens();
    }
    _wasReacting = controller.isReacting;
  }

  void _playActionTweens() {
    for (final effect in children.whereType<ScaleEffect>().toList()) {
      effect.removeFromParent();
    }
    scale = Vector2.all(1);
    add(
      ScaleEffect.to(
        Vector2(1.14, 0.88),
        EffectController(duration: 0.14, reverseDuration: 0.16),
      ),
    );

    if (controller.activeVehicle == ConstructionVehicle.excavator) {
      for (final effect in children.whereType<RotateEffect>().toList()) {
        effect.removeFromParent();
      }
      angle = 0;
      final scoopAngle = controller.facingRight ? 0.12 : -0.12;
      add(
        RotateEffect.to(
          scoopAngle,
          EffectController(duration: 0.14, reverseDuration: 0.18),
        ),
      );
    }
  }

  @override
  void onTapUp(TapUpEvent event) {
    controller.tapVehicle();
  }

  @override
  void render(Canvas canvas) {
    final vehicle = controller.activeVehicle;
    final sleeping = controller.isSleeping;
    final layer = _layers[vehicle]!;

    canvas.save();
    if (controller.facingLeft) {
      canvas.translate(size.x / 2, 0);
      canvas.scale(-1, 1);
      canvas.translate(-size.x / 2, 0);
    }

    switch (vehicle) {
      case ConstructionVehicle.excavator:
        layer.renderSpriteOrFallback(
          canvas,
          sleeping: sleeping,
          renderSize: size,
          fallbackRadius: 18,
        );
      case ConstructionVehicle.dumpTruck:
        _renderDumpTruck(canvas, layer, sleeping);
      case ConstructionVehicle.crane:
        layer.renderSpriteOrFallback(
          canvas,
          sleeping: sleeping,
          renderSize: size,
          fallbackRadius: 18,
        );
        _renderCraneHookBlock(canvas, sleeping);
    }
    canvas.restore();

    if (sleeping) {
      _renderSleepCue(canvas);
    }
  }

  void _renderDumpTruck(
    Canvas canvas,
    VehicleSpriteLayer layer,
    bool sleeping,
  ) {
    final shouldTilt = controller.isDumpTruckTipping;
    if (shouldTilt) {
      canvas.save();
      canvas.translate(size.x * 0.35, size.y * 0.72);
      canvas.rotate(-0.22);
      canvas.translate(-size.x * 0.35, -size.y * 0.72);
    }

    if (controller.isDumpTruckLoaded) {
      _renderChunkyBedRocks(canvas, sleeping);
    }

    layer.renderSpriteOrFallback(
      canvas,
      sleeping: sleeping,
      renderSize: size,
      fallbackRadius: 18,
    );

    if (shouldTilt) {
      canvas.restore();
    }
  }

  void _renderChunkyBedRocks(Canvas canvas, bool sleeping) {
    final rockColors = sleeping
        ? const [Color(0xFF455A64), Color(0xFF546E7A), Color(0xFF5D4037)]
        : const [Color(0xFF78909C), Color(0xFF90A4AE), Color(0xFF8D6E63)];
    final outlinePaint = Paint()
      ..color = const Color(0xFF263238)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    final rockCenters = [
      Offset(size.x * 0.20, size.y * 0.21),
      Offset(size.x * 0.34, size.y * 0.15),
      Offset(size.x * 0.48, size.y * 0.21),
      Offset(size.x * 0.27, size.y * 0.25),
      Offset(size.x * 0.41, size.y * 0.25),
    ];

    for (var i = 0; i < rockCenters.length; i++) {
      final center = rockCenters[i];
      final radius = i == 1 ? 18.0 : 15.0;
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = rockColors[i % rockColors.length],
      );
      canvas.drawCircle(center, radius, outlinePaint);
    }
  }

  void _renderCraneHookBlock(Canvas canvas, bool sleeping) {
    if (controller.craneStackHeight >= ConstructionController.maxCraneStackHeight) {
      return;
    }
    const awakeColors = [
      Color(0xFFFF7043),
      Color(0xFF29B6F6),
      Color(0xFF66BB6A),
      Color(0xFFAB47BC),
    ];
    const sleepingColors = [
      Color(0xFF9E3A24),
      Color(0xFF1E5D8B),
      Color(0xFF356B38),
      Color(0xFF6A2E75),
    ];
    final palette = sleeping ? sleepingColors : awakeColors;
    final hookX = size.x * 0.82;
    final blockY = controller.isReacting ? size.y * 0.56 : size.y * 0.49;
    final blockRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(hookX, blockY), width: 38, height: 24),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      blockRect,
      Paint()..color = palette[controller.craneStackHeight % palette.length],
    );
    canvas.drawRRect(
      blockRect,
      Paint()
        ..color = const Color(0xFF263238)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  void _renderSleepCue(Canvas canvas) {
    final zPaint = Paint()
      ..color = const Color(0xFFFFF59D)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final cx = size.x / 2;
    const top = 6.0;
    final zPath = Path()
      ..moveTo(cx - 8, top - 14)
      ..lineTo(cx + 6, top - 14)
      ..lineTo(cx - 8, top)
      ..lineTo(cx + 6, top);
    canvas.drawPath(zPath, zPaint);
  }
}
