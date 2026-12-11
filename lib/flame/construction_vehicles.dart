import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show protected, visibleForTesting;
import 'package:playbox/controllers/construction_controller.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Filename relative to [WorldAssets.imagePrefix] for [vehicle].
String constructionVehicleSpriteFile(ConstructionVehicle vehicle) =>
    switch (vehicle) {
      ConstructionVehicle.excavator => WorldAssets.excavatorSprite,
      ConstructionVehicle.dumpTruck => WorldAssets.dumpTruckSprite,
      ConstructionVehicle.crane => WorldAssets.craneSprite,
    };

/// Daytime colours of the Crane's hook block and stack, in stacking order.
const List<Color> craneBlockColors = [
  Color(0xFFD9533F),
  Color(0xFF9BC8DE),
  Color(0xFF7BA674),
  Color(0xFFE9B44C),
];

/// Daytime outline of the code-drawn Crane blocks and Dump Truck rocks.
const Color digSiteOutlineColor = Color(0xFF5A4032);

const List<Color> _rockColors = [
  Color(0xFFA89A8C),
  Color(0xFFC2B5A3),
  Color(0xFF8F6F55),
];

RiveActorContract _contractFor(ConstructionVehicle vehicle) =>
    switch (vehicle) {
      ConstructionVehicle.excavator => RiveActorContracts.excavator,
      ConstructionVehicle.dumpTruck => RiveActorContracts.dumpTruck,
      ConstructionVehicle.crane => RiveActorContracts.crane,
    };

Vector2 _sizeFor(ConstructionVehicle vehicle) =>
    _contractFor(vehicle).artboardSize.toVector2();

double _centerYFor(ConstructionVehicle vehicle) => switch (vehicle) {
  ConstructionVehicle.excavator => 770.0,
  ConstructionVehicle.dumpTruck => 772.0,
  ConstructionVehicle.crane => 707.0,
};

/// The drawn Toy of one [ConstructionVehicle], shown when its Rive file is
/// absent. It draws the sprite and everything the Flame version adds to it.
abstract class VehicleToyComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates the Toy for [vehicle], sized to the vehicle's Rive artboard.
  VehicleToyComponent({
    required this.vehicle,
    required this.controller,
    required this.nightness,
  }) : super(anchor: Anchor.center, size: _sizeFor(vehicle));

  /// Construction vehicle this Toy draws.
  final ConstructionVehicle vehicle;

  /// Dig Site controller supplying facing, load and sleep state.
  final ConstructionController controller;

  /// Returns the current 0-1 Wind-Down dimming applied to the Toy.
  final double Function() nightness;

  @override
  String get spriteAssetFile => constructionVehicleSpriteFile(vehicle);

  /// Plays a playful squash-and-stretch bounce tween on the Toy.
  void playBounce() {
    stage.playBounceEffect(this);
  }

  /// Draws the vehicle facing right, in a box of [size].
  @protected
  void renderToy(Canvas canvas);

  @override
  void render(Canvas canvas) {
    canvas.save();
    if (controller.facingLeft) {
      canvas.translate(size.x / 2, 0);
      canvas.scale(-1, 1);
      canvas.translate(-size.x / 2, 0);
    }
    renderToy(canvas);
    canvas.restore();

    if (controller.isSleeping) {
      stage.renderSleepCue(canvas, centerX: size.x / 2);
    }
  }

  /// Draws the vehicle sprite, contained in the Toy's box.
  @protected
  void renderSprite(Canvas canvas) {
    renderSpriteOrFallback(
      canvas,
      nightness: nightness(),
      fallbackRadius: 18,
      keepAspect: true,
    );
  }
}

/// The Excavator Toy: the sprite, with a scoop tilt.
class ExcavatorToy extends VehicleToyComponent {
  /// Creates the Excavator Toy driven by [controller].
  ExcavatorToy({required super.controller, required super.nightness})
    : super(vehicle: ConstructionVehicle.excavator);

  /// Tilts the Excavator toward the way it faces and back.
  void playScoop() {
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

  @override
  void renderToy(Canvas canvas) => renderSprite(canvas);
}

/// The Dump Truck Toy: the sprite, its bed rocks, and the tipping tilt.
class DumpTruckToy extends VehicleToyComponent {
  /// Creates the Dump Truck Toy driven by [controller].
  DumpTruckToy({required super.controller, required super.nightness})
    : super(vehicle: ConstructionVehicle.dumpTruck);

  @override
  void renderToy(Canvas canvas) {
    final shouldTilt = controller.isDumpTruckTipping;
    if (shouldTilt) {
      canvas.save();
      canvas.translate(size.x * 0.35, size.y * 0.72);
      canvas.rotate(-0.22);
      canvas.translate(-size.x * 0.35, -size.y * 0.72);
    }

    if (controller.isDumpTruckLoaded) {
      _renderChunkyBedRocks(canvas);
    }

    renderSprite(canvas);

    if (shouldTilt) {
      canvas.restore();
    }
  }

  void _renderChunkyBedRocks(Canvas canvas) {
    final night = nightness();
    final outlinePaint = Paint()
      ..color = nightTintColor(digSiteOutlineColor, night)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    final rockCenters = [
      Offset(size.x * 0.20, size.y * 0.12),
      Offset(size.x * 0.34, size.y * 0.06),
      Offset(size.x * 0.48, size.y * 0.12),
      Offset(size.x * 0.27, size.y * 0.16),
      Offset(size.x * 0.41, size.y * 0.16),
    ];

    for (var i = 0; i < rockCenters.length; i++) {
      final center = rockCenters[i];
      final radius = i == 1 ? 18.0 : 15.0;
      final rockColor = _rockColors[i % _rockColors.length];
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = nightTintColor(rockColor, night),
      );
      canvas.drawCircle(center, radius, outlinePaint);
    }
  }
}

/// The Crane Toy: the sprite and the block hanging from its hook.
class CraneToy extends VehicleToyComponent {
  /// Creates the Crane Toy driven by [controller].
  CraneToy({required super.controller, required super.nightness})
    : super(vehicle: ConstructionVehicle.crane);

  @override
  void renderToy(Canvas canvas) {
    renderSprite(canvas);
    _renderHookBlock(canvas);
  }

  void _renderHookBlock(Canvas canvas) {
    if (controller.craneStackHeight >=
        ConstructionController.maxCraneStackHeight) {
      return;
    }
    final night = nightness();
    final blockColor =
        craneBlockColors[controller.craneStackHeight % craneBlockColors.length];
    final hookX = size.x * 0.82;
    final blockY = controller.isReacting ? size.y * 0.56 : size.y * 0.49;
    final blockRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(hookX, blockY), width: 38, height: 24),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      blockRect,
      Paint()..color = nightTintColor(blockColor, night),
    );
    canvas.drawRRect(
      blockRect,
      Paint()
        ..color = nightTintColor(digSiteOutlineColor, night)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }
}

/// Tap target and mover for the active construction vehicle on the Dig Site
/// lane. It draws nothing itself: each vehicle's slot does.
class ConstructionVehicleComponent extends PositionComponent
    with TapCallbacks, PaddedHitbox, HasGameReference<FlameGame> {
  /// Creates the active vehicle component bound to [controller], loading Rive
  /// files from [riveActors] and dimming its Toys by [nightness].
  ConstructionVehicleComponent({
    required this.controller,
    required this.riveActors,
    required this.nightness,
  }) : super(anchor: Anchor.center) {
    _syncGeometry();
  }

  /// Dig Site controller supplying active vehicle state, facing, and sleep mode.
  final ConstructionController controller;

  /// Supplies Rive files for the three vehicle Actors.
  final RiveActorPort riveActors;

  /// Returns the current 0-1 Wind-Down dimming applied to the Toys.
  final double Function() nightness;

  late final RiveActorSlot<ExcavatorToy> _excavatorSlot = _buildSlot(
    toy: ExcavatorToy(controller: controller, nightness: nightness),
    syncs: _commonSyncs,
  );
  late final RiveActorSlot<DumpTruckToy> _dumpTruckSlot = _buildSlot(
    toy: DumpTruckToy(controller: controller, nightness: nightness),
    syncs: [
      ..._commonSyncs,
      RiveBoolSync('isLoaded', () => controller.isDumpTruckLoaded),
      RiveBoolSync('isTipping', () => controller.isDumpTruckTipping),
    ],
  );
  late final RiveActorSlot<CraneToy> _craneSlot = _buildSlot(
    toy: CraneToy(controller: controller, nightness: nightness),
    syncs: [
      ..._commonSyncs,
      RiveNumberSync(
        'stackHeight',
        () => controller.craneStackHeight.toDouble(),
      ),
      RiveBoolSync(
        'isReacting',
        () =>
            controller.activeVehicle == ConstructionVehicle.crane &&
            controller.isReacting,
      ),
    ],
  );

  late final Map<ConstructionVehicle, RiveActorSlot<VehicleToyComponent>>
  _slots = {
    ConstructionVehicle.excavator: _excavatorSlot,
    ConstructionVehicle.dumpTruck: _dumpTruckSlot,
    ConstructionVehicle.crane: _craneSlot,
  };

  List<RiveSync> get _commonSyncs => [
    RiveBoolSync('isSleeping', () => controller.isSleeping),
    RiveBoolSync('facingRight', () => controller.facingRight),
    RiveBoolSync('isDriving', () => controller.isDriving),
  ];

  RiveActorSlot<T> _buildSlot<T extends VehicleToyComponent>({
    required T toy,
    required List<RiveSync> syncs,
  }) {
    final slotSize = _sizeFor(toy.vehicle);
    return RiveActorSlot<T>(
      port: riveActors,
      contract: _contractFor(toy.vehicle),
      fallback: toy,
      syncs: syncs,
      position: slotSize / 2,
      size: slotSize,
      prepareFallback: toy.ensureSpriteLoaded,
    );
  }

  RiveActorSlot<VehicleToyComponent> get _activeSlot =>
      _slots[controller.activeVehicle]!;

  /// Drawn Toys for all three construction vehicles.
  Iterable<BundledSprite> get spriteLayers =>
      _slots.values.map((slot) => slot.fallback);

  /// The Toy of the active vehicle, for tests.
  @visibleForTesting
  VehicleToyComponent get activeToy => _activeSlot.fallback;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await addAll(_slots.values);
  }

  void _syncGeometry() {
    final vehicle = controller.activeVehicle;
    size = _sizeFor(vehicle);
    position.setValues(controller.vehicleX, _centerYFor(vehicle));
    for (final entry in _slots.entries) {
      entry.value.isVisible = entry.key == vehicle;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _syncGeometry();
  }

  /// Plays the active vehicle's bounce, and the Excavator's scoop, through its
  /// Rive file when it has one and through its Toy otherwise.
  void playActionFeedback() {
    _activeSlot.fireTrigger('bounce', orElse: (toy) => toy.playBounce());
    if (controller.activeVehicle == ConstructionVehicle.excavator) {
      _excavatorSlot.fireTrigger('scoop', orElse: (toy) => toy.playScoop());
    }
  }

  @override
  void onTapUp(TapUpEvent event) {
    controller.tapVehicle();
  }
}
