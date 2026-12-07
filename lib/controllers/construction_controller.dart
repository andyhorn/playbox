import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';

/// Playable construction vehicle Toys in the simplified Dig Site World.
enum ConstructionVehicle {
  excavator,
  dumpTruck,
  crane,
}

/// Horizontal drive direction held by the child on the Dig Site controls.
enum DriveDirection {
  left,
  right,
}

/// Horizontal facing orientation of the active construction vehicle.
enum VehicleFacing {
  left,
  right,
}

/// Visual particle and animation effects emitted by [ConstructionController].
enum ConstructionEffectType {
  excavatorScoop,
  excavatorMoundBurst,
  dumpTruckLoad,
  dumpTruckDump,
  craneStack,
  craneSmash,
  sleepyZzz,
}

/// Transient visual effect event emitted on [ConstructionController.effects].
class ConstructionEffectEvent {
  /// Creates a visual effect event at [position].
  const ConstructionEffectEvent({
    required this.type,
    required this.position,
    this.count = 1,
    this.facingRight = true,
  });

  /// Kind of visual effect to render on the Dig Site canvas.
  final ConstructionEffectType type;

  /// World-space origin coordinate for the visual effect.
  final Offset position;

  /// Magnitude or block count associated with the effect.
  final int count;

  /// Whether the active vehicle was facing right when the effect fired.
  final bool facingRight;
}

/// Runtime state of a scenic dirt mound Hotspot in the Dig Site World.
class DirtMoundState {
  /// Creates a dirt mound Hotspot state at [position].
  const DirtMoundState({
    required this.id,
    required this.position,
    this.isActive = true,
    this.regrowAt,
  });

  /// Stable index identifying this scenic dirt mound Hotspot.
  final int id;

  /// Fixed center coordinate of the dirt mound Hotspot in virtual World space.
  final Offset position;

  /// Whether the dirt mound is currently raised and ready to be scooped.
  final bool isActive;

  /// Timestamp when a flattened dirt mound will regrow, or `null` if active.
  final DateTime? regrowAt;

  /// Returns a copy of this dirt mound state with updated fields.
  DirtMoundState copyWith({
    bool? isActive,
    DateTime? regrowAt,
    bool clearRegrowAt = false,
  }) {
    return DirtMoundState(
      id: id,
      position: position,
      isActive: isActive ?? this.isActive,
      regrowAt: clearRegrowAt ? null : (regrowAt ?? this.regrowAt),
    );
  }
}

/// Pure-Dart state and interaction controller for the simplified Dig Site World.
class ConstructionController extends ChangeNotifier {
  /// Creates a Dig Site controller bound to [audio], [clock], and [parentSettings].
  ConstructionController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    this.viewportSize = defaultViewportSize,
  })  : _parentSettings = parentSettings,
        _wasSleeping = parentSettings.windDownActive,
        _dirtMounds = [
          for (var i = 0; i < defaultDirtMoundPositions.length; i++)
            DirtMoundState(id: i, position: defaultDirtMoundPositions[i]),
        ] {
    _parentSettings.addListener(_handleParentSettingsChanged);
  }

  /// Default virtual landscape size matching the shared Flame stage camera.
  static const Size defaultViewportSize = Size(1366, 1024);

  /// Initial horizontal center position for the active vehicle Toy.
  static const double initialVehicleX = 683.0;

  /// Minimum clamped horizontal vehicle center position within the Dig Site lane.
  static const double minVehicleX = 160.0;

  /// Maximum clamped horizontal vehicle center position within the Dig Site lane.
  static const double maxVehicleX = 1206.0;

  /// Horizontal driving speed in virtual units per second.
  static const double driveSpeedPerSecond = 340.0;

  /// Generous horizontal reach for Excavator dirt mound Hotspot scooping.
  static const double moundScoopRange = 180.0;

  /// Cooldown before a flattened dirt mound Hotspot regrows.
  static const Duration moundRegrowDuration = Duration(seconds: 3);

  /// Maximum block stack height built by the Crane before smashing down.
  static const int maxCraneStackHeight = 4;

  /// Horizontal offset from Crane center to its hanging hook.
  static const double craneHookOffsetX = 62.0;

  /// Duration of transient vehicle action animation feedback.
  static const Duration reactionDuration = Duration(milliseconds: 650);

  /// Vertical ground-lane coordinate for vehicle placement.
  static const double vehicleGroundY = 770.0;

  /// Positions of the two scenic dirt mound Hotspots along the ground lane.
  static const List<Offset> defaultDirtMoundPositions = [
    Offset(370, 770),
    Offset(995, 770),
  ];

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;

  /// Fixed virtual landscape viewport dimensions for the Dig Site canvas.
  final Size viewportSize;

  final List<DirtMoundState> _dirtMounds;
  final StreamController<ConstructionEffectEvent> _effectsController =
      StreamController<ConstructionEffectEvent>.broadcast(sync: true);

  ConstructionVehicle _activeVehicle = ConstructionVehicle.excavator;
  double _vehicleX = initialVehicleX;
  VehicleFacing _facing = VehicleFacing.right;
  bool _holdingLeft = false;
  bool _holdingRight = false;
  bool _isReacting = false;
  DateTime? _reactionEndsAt;
  bool _isDumpTruckLoaded = false;
  int _craneStackHeight = 0;
  double? _craneStackX;
  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;

  /// Currently selected construction vehicle Toy.
  ConstructionVehicle get activeVehicle => _activeVehicle;

  /// Current horizontal center position of the active vehicle Toy.
  double get vehicleX => _vehicleX;

  /// Current center coordinate of the active vehicle Toy in virtual World space.
  Offset get vehiclePosition => Offset(_vehicleX, vehicleGroundY);

  /// Current horizontal facing orientation of the active vehicle Toy.
  VehicleFacing get facing => _facing;

  /// Whether the active vehicle is currently facing left.
  bool get facingLeft => _facing == VehicleFacing.left;

  /// Whether the active vehicle is currently facing right.
  bool get facingRight => _facing == VehicleFacing.right;

  /// Whether either drive direction is currently active.
  bool get isDriving => _holdingLeft != _holdingRight;

  /// Whether the vehicle is actively driving left.
  bool get isDrivingLeft => _holdingLeft && !_holdingRight;

  /// Whether the vehicle is actively driving right.
  bool get isDrivingRight => _holdingRight && !_holdingLeft;

  /// Whether a transient vehicle action animation is currently playing.
  bool get isReacting => _isReacting;

  /// Whether the Dump Truck bed is currently filled with chunky rocks.
  bool get isDumpTruckLoaded => _isDumpTruckLoaded;

  /// Whether the Dump Truck is currently tipping its bed during a dump reaction.
  bool get isDumpTruckTipping =>
      _activeVehicle == ConstructionVehicle.dumpTruck &&
      _isReacting &&
      !_isDumpTruckLoaded;

  /// Current number of blocks stacked beneath the Crane (`0..4`).
  int get craneStackHeight => _craneStackHeight;

  /// Horizontal drop coordinate directly beneath the Crane's hanging hook.
  double get craneHookX {
    final offset = facingRight ? craneHookOffsetX : -craneHookOffsetX;
    return (_vehicleX + offset)
        .clamp(100.0, viewportSize.width - 100.0)
        .toDouble();
  }

  /// Center coordinate of the active Crane block stack base, or `null` if empty.
  Offset? get craneStackPosition {
    final stackX = _craneStackX;
    if (stackX == null || _craneStackHeight == 0) return null;
    return Offset(stackX, vehicleGroundY + 35);
  }

  /// Whether Wind-Down sleep mode is currently active.
  bool get isSleeping => _parentSettings.windDownActive;

  /// Unmodifiable list of the scenic dirt mound Hotspots.
  List<DirtMoundState> get dirtMounds => List.unmodifiable(_dirtMounds);

  /// Broadcast stream of transient visual effects emitted by Dig Site actions.
  Stream<ConstructionEffectEvent> get effects => _effectsController.stream;

  /// Switches the single active vehicle Toy to [vehicle] with welcoming audio.
  void selectVehicle(ConstructionVehicle vehicle) {
    if (isSleeping || vehicle == _activeVehicle) return;
    if (_activeVehicle == ConstructionVehicle.crane) {
      _craneStackHeight = 0;
      _craneStackX = null;
    }
    _activeVehicle = vehicle;
    _isReacting = false;
    _reactionEndsAt = null;
    _audio.play(SoundCue.digSiteEntry);
    notifyListeners();
  }

  /// Updates whether [direction] is currently held by the child.
  void setDriving(DriveDirection direction, {required bool active}) {
    if (isSleeping) {
      stopDriving();
      return;
    }
    final previousLeft = _holdingLeft;
    final previousRight = _holdingRight;
    final previousFacing = _facing;

    switch (direction) {
      case DriveDirection.left:
        _holdingLeft = active;
      case DriveDirection.right:
        _holdingRight = active;
    }

    if (isDrivingLeft) {
      _facing = VehicleFacing.left;
    } else if (isDrivingRight) {
      _facing = VehicleFacing.right;
    }

    if (_holdingLeft != previousLeft ||
        _holdingRight != previousRight ||
        _facing != previousFacing) {
      notifyListeners();
    }
  }

  /// Clears all active horizontal drive holds immediately.
  void stopDriving() {
    if (!_holdingLeft && !_holdingRight) return;
    _holdingLeft = false;
    _holdingRight = false;
    notifyListeners();
  }

  /// Triggers the signature action of the currently active vehicle Toy.
  void triggerAction() {
    if (isSleeping) {
      interactDuringSleep(position: vehiclePosition);
      return;
    }
    final now = _clock.now();
    _isReacting = true;
    _reactionEndsAt = now.add(reactionDuration);

    switch (_activeVehicle) {
      case ConstructionVehicle.excavator:
        _triggerExcavatorScoop(now);
      case ConstructionVehicle.dumpTruck:
        _triggerDumpTruckAction();
      case ConstructionVehicle.crane:
        _triggerCraneAction();
    }

    notifyListeners();
  }

  /// Handles a direct tap on the active construction vehicle Toy.
  void tapVehicle() {
    if (isSleeping) {
      interactDuringSleep(position: vehiclePosition);
      return;
    }
    triggerAction();
  }

  /// Smashes an active Crane block stack directly when tapped on the canvas.
  void tapCraneStack() {
    if (isSleeping) {
      interactDuringSleep(position: craneStackPosition ?? vehiclePosition);
      return;
    }
    if (_activeVehicle != ConstructionVehicle.crane || _craneStackHeight < 1) {
      return;
    }
    _smashCraneStack();
    notifyListeners();
  }

  /// Plays alternating yawn/chime cues and emits rising Zzzs during Wind-Down.
  void interactDuringSleep({Offset? position}) {
    if (!isSleeping) return;
    final cue =
        _nextSleepCueIsChime ? SoundCue.windDownChime : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, intensity: SoundIntensity.standard);
    _effectsController.add(
      ConstructionEffectEvent(
        type: ConstructionEffectType.sleepyZzz,
        position: position ?? vehiclePosition,
      ),
    );
  }

  /// Advances horizontal driving by [dt] seconds and evaluates time-based state.
  void update(double dt) {
    if (!isSleeping && dt > 0 && isDriving) {
      final deltaX = (isDrivingRight ? 1.0 : -1.0) * driveSpeedPerSecond * dt;
      final clamped =
          (_vehicleX + deltaX).clamp(minVehicleX, maxVehicleX).toDouble();
      if (clamped != _vehicleX) {
        _vehicleX = clamped;
        notifyListeners();
      }
    }
    tick();
  }

  /// Evaluates time-based reactions and dirt mound Hotspot regrow timers.
  void tick() {
    final now = _clock.now();
    var changed = false;

    if (_isReacting && _isExpired(_reactionEndsAt, now)) {
      _isReacting = false;
      _reactionEndsAt = null;
      changed = true;
    }

    for (var i = 0; i < _dirtMounds.length; i++) {
      final mound = _dirtMounds[i];
      if (!mound.isActive && _isExpired(mound.regrowAt, now)) {
        _dirtMounds[i] = mound.copyWith(isActive: true, clearRegrowAt: true);
        changed = true;
      }
    }

    if (changed) {
      notifyListeners();
    }
  }

  void _triggerExcavatorScoop(DateTime now) {
    _audio.play(SoundCue.excavatorScoop);

    final nearestIndex = _findNearestActiveMoundIndex();
    if (nearestIndex != null) {
      final mound = _dirtMounds[nearestIndex];
      _dirtMounds[nearestIndex] = mound.copyWith(
        isActive: false,
        regrowAt: now.add(moundRegrowDuration),
      );
      _effectsController.add(
        ConstructionEffectEvent(
          type: ConstructionEffectType.excavatorMoundBurst,
          position: mound.position,
          facingRight: facingRight,
        ),
      );
      return;
    }

    final scoopOffset = facingRight ? 115.0 : -115.0;
    final scoopX = (_vehicleX + scoopOffset)
        .clamp(60.0, viewportSize.width - 60.0)
        .toDouble();
    _effectsController.add(
      ConstructionEffectEvent(
        type: ConstructionEffectType.excavatorScoop,
        position: Offset(scoopX, vehicleGroundY + 20),
        facingRight: facingRight,
      ),
    );
  }

  void _triggerDumpTruckAction() {
    if (!_isDumpTruckLoaded) {
      _isDumpTruckLoaded = true;
      _audio.play(SoundCue.dumpTruckLoad);
      _effectsController.add(
        ConstructionEffectEvent(
          type: ConstructionEffectType.dumpTruckLoad,
          position: Offset(_vehicleX, vehicleGroundY - 35),
          facingRight: facingRight,
        ),
      );
      return;
    }

    _isDumpTruckLoaded = false;
    _audio.play(SoundCue.dumpTruckRumble);
    final dumpOffset = facingRight ? -75.0 : 75.0;
    final dumpX = (_vehicleX + dumpOffset)
        .clamp(60.0, viewportSize.width - 60.0)
        .toDouble();
    _effectsController.add(
      ConstructionEffectEvent(
        type: ConstructionEffectType.dumpTruckDump,
        position: Offset(dumpX, vehicleGroundY + 10),
        facingRight: facingRight,
      ),
    );
  }

  void _triggerCraneAction() {
    if (_craneStackHeight >= maxCraneStackHeight) {
      _smashCraneStack();
      return;
    }
    if (_craneStackHeight == 0) {
      _craneStackX = craneHookX;
    }
    _craneStackHeight += 1;
    _audio.play(SoundCue.craneStack);
    final stackX = _craneStackX ?? craneHookX;
    final topBlockY = vehicleGroundY + 35 - _craneStackHeight * 32.0;
    _effectsController.add(
      ConstructionEffectEvent(
        type: ConstructionEffectType.craneStack,
        position: Offset(stackX, topBlockY),
        count: _craneStackHeight,
        facingRight: facingRight,
      ),
    );
  }

  void _smashCraneStack() {
    final smashedCount = _craneStackHeight;
    final smashPosition =
        craneStackPosition ?? Offset(craneHookX, vehicleGroundY + 35);
    _craneStackHeight = 0;
    _craneStackX = null;
    _audio.play(SoundCue.blockKnock);
    _effectsController.add(
      ConstructionEffectEvent(
        type: ConstructionEffectType.craneSmash,
        position: smashPosition.translate(0, -smashedCount * 16.0),
        count: smashedCount,
        facingRight: facingRight,
      ),
    );
  }

  int? _findNearestActiveMoundIndex() {
    int? bestIndex;
    double bestDistance = double.infinity;
    for (var i = 0; i < _dirtMounds.length; i++) {
      final mound = _dirtMounds[i];
      if (!mound.isActive) continue;
      final distance = (mound.position.dx - _vehicleX).abs();
      if (distance <= moundScoopRange && distance < bestDistance) {
        bestDistance = distance;
        bestIndex = i;
      }
    }
    return bestIndex;
  }

  bool _isExpired(DateTime? deadline, DateTime now) {
    return deadline != null && !now.isBefore(deadline);
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = isSleeping;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;
    if (sleepingNow) {
      _holdingLeft = false;
      _holdingRight = false;
      _isReacting = false;
      _reactionEndsAt = null;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _parentSettings.removeListener(_handleParentSettingsChanged);
    _effectsController.close();
    super.dispose();
  }
}
