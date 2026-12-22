import 'dart:async';

import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/fire_alarm_controller.dart';
import 'package:playbox/controllers/fire_map_flow.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/fire_alarm_backdrops.dart';
import 'package:playbox/flame/fire_alarm_effects.dart';
import 'package:playbox/flame/fire_alarm_fire_component.dart';
import 'package:playbox/flame/fire_alarm_truck_component.dart';
import 'package:playbox/flame/fire_pin_component.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/rive_slot_owner.dart';
import 'package:playbox/flame/water_stream_arc.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/worlds/fire_alarm_scenes.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Scale of the Fire Truck while it drives across the town map.
const double fireAlarmMapTruckScale = 0.5;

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

/// Flame 2D canvas for the Fire Station: the town map, the drive and each Alarm.
class FireAlarmGame extends FlameGame with RiveSlotOwner {
  /// Creates a canvas driven by [flow], scaled to fill the whole screen.
  FireAlarmGame({
    required this.flow,
    this.skyColor = const Color(0xFF90CAF9),
    this.riveActors = const NoRiveActorPort(),
  }) : _fade = WindDownFade(isSleeping: () => flow.controller.isSleeping),
       super(camera: createCoverStageCamera());

  /// Night sky background color used during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  /// Map, drive and Alarm loop this canvas shows.
  final FireMapFlow flow;

  /// Daytime colour behind the painted backdrops, shown until the first one
  /// decodes.
  final Color skyColor;

  /// Supplies Rive files for Actors; the default shows every sprite fallback.
  final RiveActorPort riveActors;

  final WindDownFade _fade;
  final Map<FirePin, FirePinComponent> _pinComponents = {};
  final Map<AlarmFire, FireAlarmFireComponent> _fireComponents = {};

  StreamSubscription<FireAlarmEffectEvent>? _effectsSubscription;
  late final FireMapBackdrop _mapBackdrop = FireMapBackdrop(
    size: flow.controller.viewportSize,
    nightness: () => _fade.nightness,
    isShown: _showsMap,
  );
  late final List<FireSceneBackdrop> _sceneBackdrops = [
    for (final scene in FireAlarmScene.values)
      FireSceneBackdrop(
        scene: scene,
        size: flow.controller.viewportSize,
        nightness: () => _fade.nightness,
        isShown: () => _showsScene(scene),
      ),
  ];
  late final WaterStreamArcComponent _waterStreamArc;
  late final FireAlarmEffectPlayer _effects;
  RiveActorSlot<FireAlarmTruckComponent>? _truckSlot;
  bool _truckFacingLeft = false;
  Offset _lastTruckMapPosition = Offset.zero;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    applyCoverStageZoom(camera, size);
  }

  @override
  Color backgroundColor() =>
      flow.controller.isSleeping ? nightSkyColor : skyColor;

  /// The slot wrapping the Fire Truck, for tests.
  @visibleForTesting
  RiveActorSlot<FireAlarmTruckComponent> get truckSlot => _truckSlot!;

  /// The Wind-Down fade driving this World's dimming, for tests.
  @visibleForTesting
  WindDownFade get fade => _fade;

  /// The painted town map, for tests.
  @visibleForTesting
  FireMapBackdrop get mapBackdrop => _mapBackdrop;

  /// The painted backdrops of the Alarm scenes, for tests.
  @visibleForTesting
  List<FireSceneBackdrop> get sceneBackdrops => _sceneBackdrops;

  /// The pins currently on the stage, for tests.
  @visibleForTesting
  List<FirePinComponent> get pinComponents => _pinComponents.values.toList();

  /// The flames currently on the stage, for tests.
  @visibleForTesting
  List<FireAlarmFireComponent> get fireComponents =>
      _fireComponents.values.toList();

  bool _showsMap() =>
      flow.phase == FireMapPhase.map || flow.phase == FireMapPhase.driving;

  bool _showsScene(FireAlarmScene scene) =>
      !_showsMap() && flow.controller.scene == scene;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final controller = flow.controller;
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
      starlightRegion: fireStationOpenSky.deflate(12),
    );
    final truck = FireAlarmTruckComponent(
      flow: flow,
      nightness: () => _fade.nightness,
    );
    final truckSlot = RiveActorSlot<FireAlarmTruckComponent>(
      port: riveActors,
      contract: RiveActorContracts.fireTruck,
      fallback: truck,
      syncs: [
        RiveBoolSync('isSleeping', () => controller.isSleeping),
        RiveBoolSync(
          'isReacting',
          () =>
              controller.isTruckReacting ||
              flow.phase == FireMapPhase.driving,
        ),
      ],
      position: flow.truckMapPosition.toVector2(),
      size: controller.truckSize.toVector2(),
      prepareFallback: truck.ensureSpriteLoaded,
    );
    _truckSlot = truckSlot;
    _waterStreamArc = WaterStreamArcComponent(
      nozzlePosition: controller.nozzlePosition,
    );
    _effects = FireAlarmEffectPlayer(
      stageRoot: world,
      waterArc: _waterStreamArc,
      bounceTruck: () => truckSlot.fireTrigger(
        'bounce',
        orElse: (truck) => truck.playBounce(),
      ),
    );

    world.add(_mapBackdrop);
    world.addAll(_sceneBackdrops);
    world.add(nightSky);
    world.add(atmosphere);
    world.add(truckSlot);
    world.add(_waterStreamArc);

    _lastTruckMapPosition = flow.truckMapPosition;
    _syncPins();
    _effectsSubscription = controller.effects.listen(_effects.play);
    controller.addListener(_syncSleepState);
    unawaited(preloadSprites());
  }

  /// Preloads every bundled 2D sprite used by the Fire Station World.
  Future<void> preloadSprites() async {
    final futures = <Future<void>>[
      _mapBackdrop.ensureSpriteLoaded(),
      for (final backdrop in _sceneBackdrops) backdrop.ensureSpriteLoaded(),
      _truckSlot!.fallback.ensureSpriteLoaded(),
      images.load(WorldAssets.popupFlamesSprite),
      images.load(WorldAssets.fireStationPinSmall),
      images.load(WorldAssets.fireStationPinMedium),
      images.load(WorldAssets.fireStationPinBig),
    ];
    await Future.wait(futures);
  }

  /// Handles a raw pointer down in widget-local coordinates.
  void handlePointerDown(int pointerId, Offset widgetPosition) {
    if (!isLoaded) return;
    final worldPoint = stage.toWorldStageOffset(camera, widgetPosition);
    flow.handlePointerDown(pointerId, worldPoint);
  }

  /// Handles a raw pointer move in widget-local coordinates.
  void handlePointerMove(int pointerId, Offset widgetPosition) {
    if (!isLoaded) return;
    final worldPoint = stage.toWorldStageOffset(camera, widgetPosition);
    flow.handlePointerMove(pointerId, worldPoint);
  }

  /// Releases pointer tracking for [pointerId].
  void handlePointerUp(int pointerId) {
    flow.handlePointerUp(pointerId);
  }

  /// Cancels pointer tracking for [pointerId].
  void handlePointerCancel(int pointerId) {
    flow.handlePointerUp(pointerId);
  }

  void _syncSleepState() {
    if (flow.controller.isSleeping) _waterStreamArc.clear();
  }

  void _syncPins() {
    final current = flow.pins;
    final stale = _pinComponents.keys.where((pin) => !current.contains(pin));
    for (final pin in stale.toList()) {
      _pinComponents.remove(pin)?.removeFromParent();
    }
    for (final pin in current) {
      if (_pinComponents.containsKey(pin)) continue;
      final component = FirePinComponent(
        pin: pin,
        isShown: () => flow.phase == FireMapPhase.map,
        nightness: () => _fade.nightness,
      );
      _pinComponents[pin] = component;
      world.add(component);
    }
  }

  void _syncFires() {
    final current = flow.controller.activeFires;
    final stale = _fireComponents.keys.where((fire) => !current.contains(fire));
    for (final fire in stale.toList()) {
      _fireComponents.remove(fire)?.removeFromParent();
    }
    for (final fire in current) {
      if (_fireComponents.containsKey(fire)) continue;
      final component = FireAlarmFireComponent(fire: fire);
      _fireComponents[fire] = component;
      world.add(component);
    }
  }

  void _placeTruck() {
    final slot = _truckSlot;
    if (slot == null) return;
    if (_showsMap()) {
      final position = flow.truckMapPosition;
      final travelled = position.dx - _lastTruckMapPosition.dx;
      if (flow.phase != FireMapPhase.driving) {
        _truckFacingLeft = false;
      } else if (travelled != 0) {
        _truckFacingLeft = travelled < 0;
      }
      _lastTruckMapPosition = position;
      slot.position.setFrom(position.toVector2());
      slot.scale = Vector2(
        _truckFacingLeft ? -fireAlarmMapTruckScale : fireAlarmMapTruckScale,
        fireAlarmMapTruckScale,
      );
      return;
    }
    _truckFacingLeft = false;
    slot.position.setFrom(flow.controller.truckPosition.toVector2());
    slot.scale = Vector2.all(1);
  }

  @override
  void update(double dt) {
    _fade.advance(dt);
    super.update(dt);
    flow.tick();
    if (_truckSlot == null) return;
    _syncPins();
    _syncFires();
    _placeTruck();
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    flow.controller.removeListener(_syncSleepState);
    super.onRemove();
  }
}
