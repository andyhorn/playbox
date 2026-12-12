import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/controllers/fire_station_hotspots.dart';
import 'package:playbox/flame/fire_station_hydrant.dart';
import 'package:playbox/flame/fire_station_scenery.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/rive_slot_owner.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/worlds/world_assets.dart';

final List<Offset> _nightStarPositions = stage.stageFractions(const [
  (90.0, 60.0),
  (200.0, 130.0),
  (310.0, 45.0),
  (370.0, 160.0),
  (420.0, 110.0),
  (530.0, 60.0),
  (640.0, 150.0),
  (860.0, 50.0),
  (900.0, 140.0),
  (140.0, 165.0),
]);

const Offset _nightMoonCenter = Offset(0.55, 0.11);

/// Flame 2D canvas onto the Fire Station World: a camera that looks at part of
/// a World wider than the screen, over still and scrolling sky layers.
class FireStationGame extends FlameGame with RiveSlotOwner {
  /// Creates a Flame canvas driven by [controller] at the fixed virtual landscape resolution.
  FireStationGame({
    required this.controller,
    this.skyColor = const Color(0xFF90CAF9),
    this.riveActors = const NoRiveActorPort(),
  }) : _fade = WindDownFade(isSleeping: () => controller.isSleeping),
       super(
         camera: stage.createWorldStageCamera(
           viewportSize: controller.viewportSize,
         ),
       );

  /// Night sky background color used during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  static const double _fountainHeight = 160;

  /// Pure-Dart Fire Station simulation controller.
  final FireStationController controller;

  /// Daytime colour of the letterbox around the stage.
  final Color skyColor;

  /// Supplies Rive files for Actors; the default shows every sprite fallback.
  final RiveActorPort riveActors;

  StreamSubscription<FireStationEffectEvent>? _effectsSubscription;
  final WindDownFade _fade;
  Offset? _cameraOverride;
  late final List<stage.AmbientSwayComponent> _cloudLayers = [
    for (final cloud in fireStationCloudLayers)
      stage.AmbientSwayComponent(
        imageFile: cloud.imageFile,
        offset: cloud.offset,
        nightness: () => _fade.nightness,
        tint: fireStationNightTint,
        period: cloud.period,
        phase: cloud.phase,
        driftPixels: stage.cloudDriftPixels,
      ),
  ];
  late final StationHydrantComponent _hydrant = StationHydrantComponent(
    hotspot: controller.hotspots.singleWhere(
      (hotspot) => hotspot.kind == StationHotspotKind.hydrant,
    ),
    nightness: () => _fade.nightness,
  );
  RiveActorSlot<FireTruckComponent>? _truckSlot;
  late _WaterStreamArcComponent _waterStreamArc;

  @override
  Color backgroundColor() => controller.isSleeping ? nightSkyColor : skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _followCamera();
    final size = controller.viewportSize;
    double nightness() => _fade.nightness;
    double cameraLeft() => camera.visibleWorldRect.left;

    final truck = FireTruckComponent(
      controller: controller,
      nightness: nightness,
    );
    final truckSlot = RiveActorSlot<FireTruckComponent>(
      port: riveActors,
      contract: RiveActorContracts.fireTruck,
      fallback: truck,
      syncs: [
        RiveBoolSync('isSleeping', () => controller.isSleeping),
        RiveBoolSync('isReacting', () => controller.isTruckReacting),
      ],
      position: controller.truckPosition.toVector2(),
      size: controller.truckSize.toVector2(),
      prepareFallback: truck.ensureSpriteLoaded,
    );
    _truckSlot = truckSlot;
    _waterStreamArc = _WaterStreamArcComponent(controller: controller);

    camera.backdrop.addAll([
      FireStationSky(size: size, cameraLeft: cameraLeft, nightness: nightness),
      stage.NightSkyComponent(
        viewportSize: size,
        opacity: nightness,
        starPositions: _nightStarPositions,
        moonCenter: _nightMoonCenter,
      ),
      FireStationFarStrip(
        size: size,
        cameraLeft: cameraLeft,
        nightness: nightness,
      ),
      FireStationNearStrip(
        size: size,
        cameraLeft: cameraLeft,
        nightness: nightness,
      ),
    ]);
    camera.viewport.add(
      stage.SleepAtmosphereComponent(
        viewportSize: size,
        nightness: nightness,
        starlightRegion: fireStationOpenSky.deflate(12),
      ),
    );
    world.addAll([
      FireStationRoadComponent(nightness: nightness),
      FireStationBuildingComponent(nightness: nightness),
      ..._cloudLayers,
      _hydrant,
      truckSlot,
      _waterStreamArc,
    ]);

    _effectsSubscription = controller.effects.listen(_handleEffect);
    controller.addListener(_syncSleepState);
    unawaited(preloadSprites());
  }

  /// The slot wrapping the Fire Truck, for tests.
  @visibleForTesting
  RiveActorSlot<FireTruckComponent> get truckSlot => _truckSlot!;

  /// The Wind-Down fade driving this World's dimming, for tests.
  @visibleForTesting
  WindDownFade get fade => _fade;

  /// Whether the water stream arc is currently drawn, for tests.
  @visibleForTesting
  bool get isStreamVisible => _waterStreamArc.isVisible;

  /// Where the drawn water stream arc ends, for tests.
  @visibleForTesting
  Offset? get streamTarget => _waterStreamArc.target;

  /// Centres the camera on World point [target] instead of the controller's
  /// camera target, so a test can move the camera.
  @visibleForTesting
  void moveCameraTo(Offset target) {
    _cameraOverride = target;
    _followCamera();
  }

  void _followCamera() {
    final target = _cameraOverride ?? controller.cameraTarget;
    final viewport = controller.viewportSize;
    camera.viewfinder.position = Vector2(
      target.dx - viewport.width / 2,
      target.dy - viewport.height / 2,
    );
  }

  /// Preloads every bundled 2D sprite used by the Fire Station World.
  Future<void> preloadSprites() async {
    final futures = <Future<void>>[
      for (final layer in _cloudLayers) layer.ensureSpriteLoaded(),
      _truckSlot!.fallback.ensureSpriteLoaded(),
      _hydrant.ensureSpriteLoaded(),
    ];
    await Future.wait(futures);
  }

  /// Handles a raw pointer down in widget-local coordinates.
  void handlePointerDown(int pointerId, Offset widgetPosition) {
    final worldPoint = stage.toWorldStageOffset(camera, widgetPosition);
    controller.handlePointerDown(pointerId, worldPoint);
  }

  /// Handles a raw pointer move in widget-local coordinates.
  void handlePointerMove(int pointerId, Offset widgetPosition) {
    final worldPoint = stage.toWorldStageOffset(camera, widgetPosition);
    controller.handlePointerMove(pointerId, worldPoint);
  }

  /// Handles a raw pointer lift in widget-local coordinates.
  void handlePointerUp(int pointerId, Offset widgetPosition) {
    final worldPoint = stage.toWorldStageOffset(camera, widgetPosition);
    controller.handlePointerUp(pointerId, worldPoint);
  }

  /// Handles an interrupted pointer in widget-local coordinates.
  void handlePointerCancel(int pointerId, Offset widgetPosition) {
    controller.handlePointerCancel(pointerId);
  }

  void _syncSleepState() {
    if (controller.isSleeping) {
      _waterStreamArc.clear();
    }
  }

  void _handleEffect(FireStationEffectEvent event) {
    switch (event.type) {
      case FireStationEffectType.waterStream:
        _waterStreamArc.showStream(event.targetPosition ?? event.position);
      case FireStationEffectType.waterSplash:
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFF81D4FA),
            count: 12,
            lifespan: 0.55,
          ),
        );
      case FireStationEffectType.fireTruckBounce:
        _truckSlot?.fireTrigger(
          'bounce',
          orElse: (truck) => truck.playBounce(),
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(
              controller.truckSize.width * 0.27,
              -controller.truckSize.height * 0.36,
            ),
            color: const Color(0xFFFFEB3B),
            count: event.subdued ? 4 : 8,
            lifespan: 0.45,
          ),
        );
      case FireStationEffectType.sleepyZzz:
        world.add(stage.createSleepyZzzParticles(origin: event.position));
      case FireStationEffectType.cloudPuff:
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFFFFFFF),
            count: event.subdued ? 6 : 12,
            lifespan: 0.6,
          ),
        );
      case FireStationEffectType.hydrantFountain:
        final spout = Offset(event.position.dx, fireStationHydrantArt.top);
        world.add(
          stage.createStreamParticles(
            origin: spout,
            target: spout.translate(0, -_fountainHeight),
            color: const Color(0xFF81D4FA),
            count: event.subdued ? 8 : 16,
            lifespan: 0.7,
          ),
        );
    }
  }

  @override
  void update(double dt) {
    _fade.advance(dt);
    controller.tick();
    _followCamera();
    super.update(dt);
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    controller.removeListener(_syncSleepState);
    super.onRemove();
  }
}

/// Anchored Fire Truck Toy component with flashing lights, bounce, and Wind-Down sleep cue.
class FireTruckComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates the anchored Fire Truck component driven by [controller].
  FireTruckComponent({required this.controller, required this.nightness})
    : super(anchor: Anchor.center) {
    size = Vector2(controller.truckSize.width, controller.truckSize.height);
  }

  /// Fire Station controller supplying reaction and sleep state.
  final FireStationController controller;

  /// Returns the current 0-1 Wind-Down dimming applied to the truck sprite.
  final double Function() nightness;

  double _flashElapsed = 0;

  @override
  String get spriteAssetFile => WorldAssets.fireTruckSprite;

  /// Plays a playful squash-and-stretch bounce tween on the Fire Truck.
  void playBounce() {
    stage.playBounceEffect(this);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _flashElapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    final sleeping = controller.isSleeping;
    renderSpriteOrFallback(
      canvas,
      nightness: nightness(),
      fallbackRadius: 18,
      keepAspect: true,
    );
    if (!sleeping && controller.isTruckReacting) {
      _renderBeaconFlash(canvas);
    }
    if (sleeping) {
      stage.renderSleepCue(canvas, centerX: size.x / 2);
    }
  }

  void _renderBeaconFlash(Canvas canvas) {
    if (!(_flashElapsed * 8).floor().isEven) return;
    final spriteRect = fittedSpriteRect(Offset.zero & size.toSize());
    final center = Offset(
      spriteRect.left + spriteRect.width * 0.74,
      spriteRect.top + spriteRect.height * 0.13,
    );
    canvas.drawCircle(center, 28, Paint()..color = const Color(0x66FFEB3B));
    canvas.drawCircle(center, 12, Paint()..color = const Color(0xFFFFEB3B));
  }
}

class _WaterStreamArcComponent extends Component {
  _WaterStreamArcComponent({required this.controller});

  final FireStationController controller;

  Offset? _target;
  double _streamRemaining = 0;

  static const double _streamFadeOut = 0.26;

  bool get isVisible => _streamRemaining > 0 && _target != null;

  Offset? get target => _target;

  void showStream(Offset target) {
    _target = target;
    _streamRemaining = _streamFadeOut;
  }

  void clear() {
    _target = null;
    _streamRemaining = 0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final heldTarget = controller.streamTarget;
    if (heldTarget != null) {
      _target = heldTarget;
      _streamRemaining = _streamFadeOut;
    } else if (_streamRemaining > 0) {
      _streamRemaining = math.max(0, _streamRemaining - dt);
    }
  }

  @override
  void render(Canvas canvas) {
    final nozzle = controller.nozzlePosition;
    if (isVisible) {
      final alpha = (_streamRemaining / _streamFadeOut).clamp(0.0, 1.0);
      _drawArc(canvas, nozzle, _target!, alpha: alpha);
    }
  }

  void _drawArc(
    Canvas canvas,
    Offset start,
    Offset end, {
    required double alpha,
  }) {
    final midX = (start.dx + end.dx) / 2;
    final arcLift = math.max(90.0, (end - start).distance * 0.28);
    final control = Offset(midX, math.min(start.dy, end.dy) - arcLift);

    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);

    final haloPaint = Paint()
      ..color = const Color(0xFF9AD4F5).withValues(alpha: 0.28 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 30
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    final ribbonPaint = Paint()
      ..color = const Color(0xFF7CC6EE).withValues(alpha: 0.7 * alpha);
    final highlightPaint = Paint()
      ..color = const Color(0xFFF4FBFF).withValues(alpha: 0.8 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, haloPaint);
    canvas.drawPath(_buildRibbon(start, control, end), ribbonPaint);
    canvas.drawPath(path, highlightPaint);
  }

  Path _buildRibbon(Offset start, Offset control, Offset end) {
    const samples = 24;
    const nozzleHalfWidth = 10.0;
    const targetHalfWidth = 5.0;

    final leftEdge = <Offset>[];
    final rightEdge = <Offset>[];
    var normal = const Offset(1, 0);
    for (var i = 0; i <= samples; i++) {
      final t = i / samples;
      final point = _quadraticPoint(start, control, end, t);
      final tangent = _quadraticTangent(start, control, end, t);
      if (tangent.distance > 1e-6) {
        normal = Offset(-tangent.dy, tangent.dx) / tangent.distance;
      }
      final halfWidth =
          nozzleHalfWidth + (targetHalfWidth - nozzleHalfWidth) * t;
      leftEdge.add(point + normal * halfWidth);
      rightEdge.add(point - normal * halfWidth);
    }

    final outline = [...leftEdge, ...rightEdge.reversed];
    return Path()..addPolygon(outline, true);
  }

  Offset _quadraticPoint(Offset p0, Offset p1, Offset p2, double t) {
    final inverse = 1 - t;
    return p0 * (inverse * inverse) + p1 * (2 * inverse * t) + p2 * (t * t);
  }

  Offset _quadraticTangent(Offset p0, Offset p1, Offset p2, double t) {
    final inverse = 1 - t;
    return (p1 - p0) * (2 * inverse) + (p2 - p1) * (2 * t);
  }
}
