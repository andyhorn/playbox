import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/rive_slot_owner.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/worlds/world_assets.dart';

const List<Offset> _celebrationFountainTargets = [
  Offset(540, 250),
  Offset(760, 220),
  Offset(980, 280),
];

/// Flame 2D canvas rendering the simplified Fire Station World.
class FireStationGame extends FlameGame with RiveSlotOwner {
  /// Creates a Flame canvas driven by [controller] at the fixed virtual landscape resolution.
  FireStationGame({
    required this.controller,
    this.skyColor = const Color(0xFF90CAF9),
    this.groundColor = const Color(0xFF8D99AE),
    this.riveActors = const NoRiveActorPort(),
  }) : super(
          camera: stage.createWorldStageCamera(
            viewportSize: controller.viewportSize,
          ),
        );

  /// Night sky background color used during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  /// Pure-Dart Fire Station simulation controller.
  final FireStationController controller;

  /// Daytime sky color for the Fire Station backdrop.
  final Color skyColor;

  /// Daytime ground color for the station yard.
  final Color groundColor;

  /// Supplies Rive files for Actors; the default shows every sprite fallback.
  final RiveActorPort riveActors;

  StreamSubscription<FireStationEffectEvent>? _effectsSubscription;
  late RectangleComponent _ground;
  late stage.NightSkyComponent _nightSky;
  RiveActorSlot<FireTruckComponent>? _truckSlot;
  late _WaterStreamArcComponent _waterStreamArc;
  final List<FireSlotComponent> _fireSlots = [];
  final Set<int> _activePointers = {};
  final Set<int> _truckOriginPointers = {};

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
    final truck = FireTruckComponent(controller: controller);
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
    _waterStreamArc = _WaterStreamArcComponent(
      nozzlePosition: controller.nozzlePosition,
    );

    world.add(_nightSky);
    world.add(_ground);
    world.add(FireStationBackdrop(isSleeping: () => controller.isSleeping));

    for (var i = 0; i < controller.fireSlots.length; i++) {
      final slot = FireSlotComponent(slotIndex: i, controller: controller);
      _fireSlots.add(slot);
      world.add(slot);
    }

    world.add(truckSlot);
    world.add(_waterStreamArc);

    _effectsSubscription = controller.effects.listen(_handleEffect);
    controller.addListener(_syncSleepState);
    unawaited(preloadSprites());
  }

  /// The slot wrapping the Fire Truck, for tests.
  @visibleForTesting
  RiveActorSlot<FireTruckComponent> get truckSlot => _truckSlot!;

  /// Preloads every bundled 2D sprite used by the Fire Station World.
  Future<void> preloadSprites() async {
    final futures = <Future<void>>[
      _truckSlot!.fallback.ensureSpriteLoaded(),
      for (final slot in _fireSlots) slot.ensureSpriteLoaded(),
    ];
    await Future.wait(futures);
  }

  /// Handles a raw pointer down in widget-local coordinates.
  void handlePointerDown(int pointerId, Offset widgetPosition) {
    final worldPoint = stage.toWorldStageOffset(camera, widgetPosition);
    _activePointers.add(pointerId);
    if (controller.isTruckHit(worldPoint)) {
      _truckOriginPointers.add(pointerId);
    }
    controller.handleTapDown(worldPoint);
  }

  /// Handles a raw pointer move in widget-local coordinates.
  void handlePointerMove(int pointerId, Offset widgetPosition) {
    if (!_activePointers.contains(pointerId)) return;
    final worldPoint = stage.toWorldStageOffset(camera, widgetPosition);
    if (_truckOriginPointers.contains(pointerId)) {
      if (controller.isTruckHit(worldPoint)) return;
      _truckOriginPointers.remove(pointerId);
    }
    controller.handleDragUpdate(worldPoint);
  }

  /// Releases pointer tracking for [pointerId].
  void handlePointerUp(int pointerId) {
    _activePointers.remove(pointerId);
    _truckOriginPointers.remove(pointerId);
  }

  /// Cancels pointer tracking for [pointerId].
  void handlePointerCancel(int pointerId) {
    _activePointers.remove(pointerId);
    _truckOriginPointers.remove(pointerId);
  }

  Color _currentGroundColor() {
    if (!controller.isSleeping) return groundColor;
    return stage.dimGroundForWindDown(groundColor);
  }

  void _syncSleepState() {
    _ground.paint.color = _currentGroundColor();
    if (controller.isSleeping) {
      _waterStreamArc.clear();
    }
  }

  void _handleEffect(FireStationEffectEvent event) {
    switch (event.type) {
      case FireStationEffectType.waterStream:
        final target = event.targetPosition ?? event.position;
        _waterStreamArc.showStream(target);
        world.add(
          stage.createStreamParticles(
            origin: event.position,
            target: target,
            color: const Color(0xFF4FC3F7),
            count: 10,
            lifespan: 0.45,
          ),
        );
      case FireStationEffectType.waterSplash:
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFF81D4FA),
            count: 12,
            lifespan: 0.55,
          ),
        );
      case FireStationEffectType.fireExtinguished:
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFECEFF1),
            count: 14,
            lifespan: 0.65,
          ),
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFFFF176),
            count: event.subdued ? 5 : 12,
            lifespan: 0.6,
          ),
        );
      case FireStationEffectType.fireTruckBounce:
        _truckSlot?.fireTrigger(
          'bounce',
          orElse: (truck) => truck.playBounce(),
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(70, -56),
            color: const Color(0xFFFFEB3B),
            count: event.subdued ? 4 : 8,
            lifespan: 0.45,
          ),
        );
      case FireStationEffectType.waveCelebration:
        _spawnWaveCelebration(event);
      case FireStationEffectType.sleepyZzz:
        world.add(stage.createSleepyZzzParticles(origin: event.position));
    }
  }

  void _spawnWaveCelebration(FireStationEffectEvent event) {
    final sparkleCount = event.subdued ? 6 : 16;
    _waterStreamArc.showCelebrationFountain();
    for (final target in _celebrationFountainTargets) {
      world.add(
        stage.createStreamParticles(
          origin: event.position,
          target: target,
          color: const Color(0xFF29B6F6),
          count: event.subdued ? 8 : 14,
          lifespan: 0.9,
        ),
      );
      world.add(
        stage.createBurstParticles(
          origin: target,
          color: const Color(0xFFFFD54F),
          count: sparkleCount,
          lifespan: 0.95,
        ),
      );
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    controller.tick();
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
    with HasGameReference<FlameGame>, BundledSprite {
  /// Creates the anchored Fire Truck component driven by [controller].
  FireTruckComponent({required this.controller})
    : super(anchor: Anchor.center) {
    size = Vector2(controller.truckSize.width, controller.truckSize.height);
  }

  /// Fire Station controller supplying reaction and sleep state.
  final FireStationController controller;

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
    renderSpriteOrFallback(canvas, sleeping: sleeping, fallbackRadius: 18);
    if (!sleeping && controller.isTruckReacting) {
      _renderBeaconFlash(canvas);
    }
    if (sleeping) {
      stage.renderSleepCue(canvas, centerX: size.x / 2);
    }
  }

  void _renderBeaconFlash(Canvas canvas) {
    if (!(_flashElapsed * 8).floor().isEven) return;
    final center = Offset(size.x * 0.77, size.y * 0.17);
    canvas.drawCircle(center, 28, Paint()..color = const Color(0x66FFEB3B));
    canvas.drawCircle(center, 12, Paint()..color = const Color(0xFFFFEB3B));
  }
}

/// Animated, gently pulsing pop-up fire Hotspot rendered on a scenic slot.
class FireSlotComponent extends PositionComponent
    with HasGameReference<FlameGame>, BundledSprite {
  /// Creates a scenic pop-up fire slot for [slotIndex].
  FireSlotComponent({
    required this.slotIndex,
    required this.controller,
  }) : super(anchor: Anchor.center) {
    final slotPos = controller.fireSlots[slotIndex];
    position = Vector2(slotPos.dx, slotPos.dy);
    size = Vector2(136, 146);
  }

  /// Index into [FireStationController.fireSlots].
  final int slotIndex;

  /// Fire Station controller supplying active and sleep state.
  final FireStationController controller;

  double _elapsed = 0;

  @override
  String get spriteAssetFile => WorldAssets.popupFlamesSprite;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    if (controller.isSleeping || !controller.isSlotActive(slotIndex)) return;

    final cx = size.x / 2;
    final cy = size.y * 0.56;
    final bottom = size.y - 10;
    final phase = _elapsed * 7 + slotIndex * 1.1;
    final pulse = 1.0 + math.sin(phase) * 0.06;

    final outerGlowPaint = Paint()
      ..color = const Color(0x44FFAB00);
    final innerGlowPaint = Paint()
      ..color = const Color(0x66FFD54F);
    canvas.drawCircle(Offset(cx, cy), 56 * pulse, outerGlowPaint);
    canvas.drawCircle(Offset(cx, cy), 38 * pulse, innerGlowPaint);

    canvas.save();
    canvas.translate(cx, bottom);
    canvas.scale(1.0 + math.sin(phase * 0.8) * 0.03, pulse);
    canvas.translate(-cx, -bottom);
    renderSpriteOrFallback(canvas, sleeping: false, fallbackRadius: 14);
    canvas.restore();
  }
}

class _WaterStreamArcComponent extends Component {
  _WaterStreamArcComponent({required this.nozzlePosition});

  final Offset nozzlePosition;

  Offset? _target;
  double _streamRemaining = 0;
  double _celebrationRemaining = 0;

  static const double _streamLifespan = 0.26;
  static const double _celebrationLifespan = 1.2;

  void showStream(Offset target) {
    _target = target;
    _streamRemaining = _streamLifespan;
  }

  void showCelebrationFountain() {
    _celebrationRemaining = _celebrationLifespan;
  }

  void clear() {
    _target = null;
    _streamRemaining = 0;
    _celebrationRemaining = 0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_streamRemaining > 0) {
      _streamRemaining = math.max(0, _streamRemaining - dt);
    }
    if (_celebrationRemaining > 0) {
      _celebrationRemaining = math.max(0, _celebrationRemaining - dt);
    }
  }

  @override
  void render(Canvas canvas) {
    if (_streamRemaining > 0 && _target != null) {
      final alpha = (_streamRemaining / _streamLifespan).clamp(0.0, 1.0);
      _drawArc(canvas, nozzlePosition, _target!, alpha: alpha);
    }
    if (_celebrationRemaining > 0) {
      final alpha =
          (_celebrationRemaining / _celebrationLifespan).clamp(0.0, 1.0);
      for (final target in _celebrationFountainTargets) {
        _drawArc(canvas, nozzlePosition, target, alpha: alpha);
      }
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

    final outerPaint = Paint()
      ..color = const Color(0xFF29B6F6).withValues(alpha: 0.75 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.round;
    final corePaint = Paint()
      ..color = const Color(0xFFE1F5FE).withValues(alpha: 0.9 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, outerPaint);
    canvas.drawPath(path, corePaint);
  }
}
