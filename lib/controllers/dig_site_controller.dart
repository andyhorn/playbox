import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/dig_site_tuning.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_contracts.dart';

/// Current phase of the Dig Site Dump Truck Load loop.
enum DigLoadPhase {
  /// Boulders roll onto the site and can be smashed into the truck bed.
  filling,

  /// The full Dump Truck drives off the right edge, then backs in empty.
  truckSwap,
}

/// Visual effect types emitted by [DigSiteController] for the Flame canvas.
enum DigSiteEffectType {
  /// A big boulder took a non-final touch and cracked.
  boulderCrack,

  /// A boulder broke apart.
  boulderSmash,

  /// Rubble arcs from a smashed boulder into the Dump Truck bed.
  rubbleFlight,

  /// A dirt/dust puff where bare ground was touched.
  dirtPuff,

  /// The Dump Truck bounces and honks.
  truckHonk,

  /// Rotating send-off celebrating a completed Load.
  loadCelebration,

  /// A sleepy Zzz emitted during Wind-Down.
  sleepyZzz,
}

/// Send-off visual celebrating a completed Load.
enum DigCelebrationKind {
  /// Burst of confetti and floating stars around the truck bed.
  confetti,

  /// Row of floating stars across the sky.
  starShower,

  /// Three confetti fountains across the yard.
  fountain,
}

/// Transient visual effect event emitted by [DigSiteController].
class DigSiteEffectEvent {
  /// Creates an effect event at [position].
  const DigSiteEffectEvent({
    required this.type,
    required this.position,
    this.targetPosition,
    this.big = false,
    this.celebration = DigCelebrationKind.confetti,
    this.subdued = false,
  });

  /// Kind of visual effect to render.
  final DigSiteEffectType type;

  /// Origin coordinate in virtual stage units.
  final Offset position;

  /// Destination coordinate for flying rubble.
  final Offset? targetPosition;

  /// Whether the effect belongs to a big boulder.
  final bool big;

  /// Send-off style to show for [DigSiteEffectType.loadCelebration].
  final DigCelebrationKind celebration;

  /// Whether Quiet Mode asks the canvas to soften sparkles.
  final bool subdued;
}

/// A rolling boulder on the Dig Site stage.
class DigBoulder {
  /// Creates a boulder starting just off one edge of the stage.
  DigBoulder({
    required this.id,
    required this.radius,
    required this.lane,
    required this.laneY,
    required bool fromLeft,
    required this.speed,
    required this.seed,
    this.touchesToBreak = 1,
    double stageWidth = DigSiteController.defaultViewportWidth,
  }) : direction = fromLeft ? 1 : -1,
       x = fromLeft ? -radius : stageWidth + radius;

  /// Unique id for this boulder within the session.
  final int id;

  /// Distance from the boulder's centre to its outline, in stage units.
  final double radius;

  /// Lane index (`0..2`), back to front, used for draw priority.
  final int lane;

  /// Vertical centre coordinate of the boulder's rolling lane.
  final double laneY;

  /// Rolling speed in stage units per second.
  final double speed;

  /// Deterministic seed for lumpy outline, flecks and crack angles.
  final int seed;

  /// Touches required to break this boulder.
  final int touchesToBreak;

  /// Horizontal centre coordinate in stage units.
  double x;

  /// Horizontal travel sign (`1` moving right, `-1` moving left).
  double direction;

  /// Accumulated roll angle in radians.
  double spin = 0;

  /// Touches taken so far.
  int touchesTaken = 0;

  /// Centre coordinate in stage units.
  Offset get center => Offset(x, laneY);

  /// Whether this is a big multi-touch boulder.
  bool get isBig => touchesToBreak > 1;

  /// Whether one more touch breaks the boulder.
  bool get isOnLastTouch => touchesTaken >= touchesToBreak - 1;

  /// How far from [center] a touch still reaches this boulder.
  double get reach =>
      math.max(DigSiteTuning.hitRadius, radius + DigSiteTuning.outlinePadding);
}

double _distanceToSegment(Offset point, Offset start, Offset end) {
  final segment = end - start;
  final lengthSquared = segment.distanceSquared;
  if (lengthSquared == 0) return (point - start).distance;
  final fromStart = point - start;
  final along =
      (fromStart.dx * segment.dx + fromStart.dy * segment.dy) / lengthSquared;
  final closest = start + segment * along.clamp(0.0, 1.0);
  return (point - closest).distance;
}

/// Pure-Dart controller for the Dig Site Dump Truck Load game.
class DigSiteController extends ChangeNotifier {
  /// Creates a Dig Site controller bound to [audio], [clock] and
  /// [parentSettings].
  DigSiteController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    math.Random? random,
    this.viewportSize = defaultViewportSize,
  }) : _parentSettings = parentSettings,
       _random = random ?? math.Random(),
       _wasSleeping = parentSettings.windDownActive {
    _parentSettings.addListener(_handleParentSettingsChanged);
    _startLoad(notify: false);
  }

  /// Default virtual landscape width in stage units.
  static const double defaultViewportWidth = 1366;

  /// Default virtual landscape height in stage units.
  static const double defaultViewportHeight = 1024;

  /// Default virtual landscape size matching the shared stage layout.
  static const Size defaultViewportSize = Size(
    defaultViewportWidth,
    defaultViewportHeight,
  );

  /// Fraction of the Dump Truck sprite where flying rubble enters the bed.
  static const Offset _bedMouthFraction = Offset(0.30, 0.20);

  /// Hitbox padding around the Dump Truck body, matching toddler tap sizing.
  static const double truckHitPadding = 28;

  /// Display size of the Dump Truck Toy in stage units.
  static Size get truckSize =>
      RiveActorContracts.dumpTruck.artboardSize * DigSiteTuning.toyScale;

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  /// Virtual stage dimensions.
  final Size viewportSize;

  final StreamController<DigSiteEffectEvent> _effectsController =
      StreamController<DigSiteEffectEvent>.broadcast(sync: true);

  final List<DigBoulder> _boulders = [];
  final Map<int, Offset> _pointers = {};
  final Map<int, Offset> _landingPoints = {};
  final Map<int, Set<DigBoulder>> _dragContacts = {};

  DigLoadPhase _phase = DigLoadPhase.filling;
  int _nextBoulderId = 1;
  int _loadSize = DigSiteTuning.smallestLoad;
  bool _batchStartsFromLeft = true;
  bool _loadHasBigBoulder = false;
  double _batchClock = 0;
  int _batchRolledIn = 0;
  int _rockCount = 0;
  int _completedLoads = 0;
  int _hueIndex = 0;
  double _truckX = DigSiteTuning.parkedTruckGroundPoint.dx;
  double _truckMotionSeconds = 0;
  bool _truckReturning = false;
  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;
  bool _disposed = false;
  DateTime? _lastBareTouchAudioAt;

  /// Current Load phase.
  DigLoadPhase get phase => _phase;

  /// Target number of boulders in the current Load.
  int get loadSize => _loadSize;

  /// Active rolling boulders on the site.
  List<DigBoulder> get boulders => List.unmodifiable(_boulders);

  /// Number of rubble rocks currently piled in the Dump Truck bed.
  int get rockCount => _rockCount;

  /// Number of Loads completed in this visit.
  int get completedLoads => _completedLoads;

  /// Current index into [DigSiteTuning.truckHueDegrees].
  int get hueIndex => _hueIndex;

  /// Current hue shift in degrees for the Dump Truck.
  double get truckHueDegrees => DigSiteTuning.truckHueDegrees[_hueIndex];

  /// Current horizontal centre coordinate of the Dump Truck.
  double get truckX => _truckX;

  /// Current ground contact point of the Dump Truck.
  Offset get truckGroundPoint =>
      Offset(_truckX, DigSiteTuning.parkedTruckGroundPoint.dy);

  /// Drawn body rectangle of the Dump Truck in stage units.
  Rect get truckBodyRect {
    final size = truckSize;
    return Rect.fromLTWH(
      _truckX - size.width / 2,
      DigSiteTuning.parkedTruckGroundPoint.dy - size.height,
      size.width,
      size.height,
    );
  }

  /// Where flying rubble lands in the Dump Truck bed, in stage units.
  Offset get bedMouth {
    final rect = truckBodyRect;
    return Offset(
      rect.left + _bedMouthFraction.dx * rect.width,
      rect.top + _bedMouthFraction.dy * rect.height,
    );
  }

  /// Whether Wind-Down sleep mode is active.
  bool get isSleeping => _parentSettings.windDownActive;

  /// Whether Quiet Mode is active.
  bool get quietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects.
  Stream<DigSiteEffectEvent> get effects => _effectsController.stream;

  /// Advances the Load loop, rolling boulders and truck swap by [dt] seconds.
  void tick(double dt) {
    if (_disposed || dt <= 0 || isSleeping) return;

    for (final boulder in _boulders) {
      final step = boulder.direction * boulder.speed * dt;
      boulder.x += step;
      boulder.spin += step / boulder.radius;
      final reachedFarEdge = boulder.direction > 0
          ? boulder.x >= viewportSize.width - boulder.radius
          : boulder.x <= boulder.radius;
      if (reachedFarEdge) {
        boulder.direction = -boulder.direction;
      }
    }

    switch (_phase) {
      case DigLoadPhase.filling:
        _rollInBatchWhenDue(dt);
      case DigLoadPhase.truckSwap:
        _advanceTruckSwap(dt);
    }
  }

  /// Handles a pointer landing at virtual stage position [point].
  void handlePointerDown(int pointer, Offset point) {
    if (_disposed) return;
    if (isSleeping) {
      _interactDuringSleep(point);
      return;
    }

    _pointers[pointer] = point;
    _landingPoints[pointer] = point;

    final touched = _nearestBoulderWithinReach(point);
    if (touched != null) {
      _dragContacts[pointer] = {touched};
      _touchBoulder(touched);
      return;
    }
    if (truckBodyRect.inflate(truckHitPadding).contains(point)) {
      _honkTruck();
      return;
    }
    _puffBareGround(point);
  }

  /// Handles a pointer moving to virtual stage position [point].
  void handlePointerMove(int pointer, Offset point) {
    if (_disposed || isSleeping) return;
    final previous = _pointers[pointer];
    if (previous == null) return;

    final landingPoint = _landingPoints[pointer];
    if (landingPoint != null) {
      if ((point - landingPoint).distance < DigSiteTuning.dragSlop) return;
      _landingPoints.remove(pointer);
    }
    _pointers[pointer] = point;

    final crossed = _boulders
        .where(
          (boulder) =>
              _distanceToSegment(boulder.center, previous, point) <=
              boulder.reach,
        )
        .toSet();
    final alreadyUnderFinger = _dragContacts[pointer] ?? const <DigBoulder>{};
    final newlyCrossed = crossed.difference(alreadyUnderFinger);
    _dragContacts[pointer] = crossed;
    for (final boulder in newlyCrossed) {
      _touchBoulder(boulder);
    }
  }

  /// Handles a pointer lifting or cancelling.
  void handlePointerEnd(int pointer) {
    _pointers.remove(pointer);
    _dragContacts.remove(pointer);
    _landingPoints.remove(pointer);
  }

  /// Records rubble landing in the Dump Truck bed.
  void landRubble() {
    if (_disposed || isSleeping) return;
    _rockCount += 1;
    _audio.play(SoundCue.dumpTruckLoad);
    if (_phase == DigLoadPhase.filling && _rockCount >= _loadSize) {
      _completeLoad();
    } else {
      notifyListeners();
    }
  }

  void _touchBoulder(DigBoulder boulder) {
    if (boulder.isOnLastTouch) {
      _smash(boulder);
      return;
    }
    boulder.touchesTaken += 1;
    _audio.play(SoundCue.blockKnock);
    _emit(
      DigSiteEffectEvent(
        type: DigSiteEffectType.boulderCrack,
        position: boulder.center,
        big: boulder.isBig,
      ),
    );
    notifyListeners();
  }

  void _smash(DigBoulder boulder) {
    final spot = boulder.center;
    _boulders.remove(boulder);
    _audio.play(SoundCue.blockKnock);
    if (boulder.isBig) {
      _audio.play(SoundCue.dumpTruckRumble);
    }
    _emit(
      DigSiteEffectEvent(
        type: DigSiteEffectType.boulderSmash,
        position: spot,
        big: boulder.isBig,
      ),
    );
    _emit(
      DigSiteEffectEvent(
        type: DigSiteEffectType.rubbleFlight,
        position: spot,
        targetPosition: bedMouth,
        big: boulder.isBig,
      ),
    );
    notifyListeners();
  }

  void _completeLoad() {
    _phase = DigLoadPhase.truckSwap;
    _truckMotionSeconds = 0;
    _truckReturning = false;
    _completedLoads += 1;

    if (!quietMode) {
      _audio.play(SoundCue.celebrationFanfare);
    }
    _audio.play(SoundCue.trafficConeBeep);
    _emit(
      DigSiteEffectEvent(
        type: DigSiteEffectType.loadCelebration,
        position: bedMouth,
        celebration: DigCelebrationKind
            .values[_completedLoads % DigCelebrationKind.values.length],
        subdued: quietMode,
      ),
    );
    notifyListeners();
  }

  void _advanceTruckSwap(double dt) {
    final pauseSeconds =
        DigSiteTuning.loadPauseDuration.inMilliseconds / 1000.0;
    final parkedX = DigSiteTuning.parkedTruckGroundPoint.dx;
    final awayX = viewportSize.width + truckSize.width;
    _truckMotionSeconds += dt;

    if (!_truckReturning) {
      final duration = pauseSeconds * DigSiteTuning.truckLeavingShare;
      final t = (_truckMotionSeconds / duration).clamp(0.0, 1.0);
      final eased = t * t;
      _truckX = lerpDouble(parkedX, awayX, eased)!;
      if (t >= 1) {
        _rockCount = 0;
        _hueIndex = (_hueIndex + 1) % DigSiteTuning.truckHueDegrees.length;
        _truckReturning = true;
        _truckMotionSeconds = 0;
        notifyListeners();
      }
      return;
    }

    final duration = pauseSeconds * (1 - DigSiteTuning.truckLeavingShare);
    final t = (_truckMotionSeconds / duration).clamp(0.0, 1.0);
    final eased = 1 - (1 - t) * (1 - t);
    _truckX = lerpDouble(awayX, parkedX, eased)!;
    if (t >= 1) {
      _truckX = parkedX;
      _startLoad(notify: true);
    }
  }

  void _rollInBatchWhenDue(double dt) {
    _batchClock += dt;
    final arrivalSeconds =
        DigSiteTuning.batchArrivalDuration.inMilliseconds / 1000.0;
    final entryGap = arrivalSeconds / _loadSize;
    var added = false;
    while (_batchRolledIn < _loadSize &&
        _batchClock >= _batchRolledIn * entryGap) {
      _rollInBoulder();
      _batchRolledIn += 1;
      added = true;
    }
    if (added) {
      notifyListeners();
    }
  }

  void _rollInBoulder() {
    final lane = _random.nextInt(DigSiteTuning.laneYs.length);
    final crossingSeconds = _randomBetween(
      DigSiteTuning.fastestCrossingSeconds,
      DigSiteTuning.slowestCrossingSeconds,
    );
    final isBig = _loadHasBigBoulder && _batchRolledIn == _loadSize - 1;
    final boulder = DigBoulder(
      id: _nextBoulderId++,
      radius: isBig
          ? DigSiteTuning.bigBoulderRadius
          : DigSiteTuning.boulderMinRadius +
                _random.nextDouble() * DigSiteTuning.boulderRadiusSpread,
      lane: lane,
      laneY: DigSiteTuning.laneYs[lane],
      fromLeft: _batchStartsFromLeft == _batchRolledIn.isEven,
      speed:
          viewportSize.width /
          (isBig ? DigSiteTuning.slowestCrossingSeconds : crossingSeconds),
      seed: _random.nextInt(1 << 20),
      touchesToBreak: isBig ? DigSiteTuning.bigBoulderTouches : 1,
      stageWidth: viewportSize.width,
    );
    _boulders.add(boulder);
  }

  void _startLoad({required bool notify}) {
    _phase = DigLoadPhase.filling;
    _loadSize = _pickLoadSize();
    _batchStartsFromLeft = _random.nextBool();
    _loadHasBigBoulder = _random.nextDouble() < DigSiteTuning.bigBoulderChance;
    _batchClock = 0;
    _batchRolledIn = 0;
    _truckX = DigSiteTuning.parkedTruckGroundPoint.dx;
    if (notify) {
      notifyListeners();
    }
  }

  void _honkTruck() {
    _audio.play(SoundCue.trafficConeBeep);
    _emit(
      DigSiteEffectEvent(
        type: DigSiteEffectType.truckHonk,
        position: truckBodyRect.center,
      ),
    );
  }

  void _puffBareGround(Offset point) {
    final now = _clock.now();
    final last = _lastBareTouchAudioAt;
    if (last == null ||
        now.difference(last) >= DigSiteTuning.bareTouchAudioCooldown) {
      _lastBareTouchAudioAt = now;
      _audio.play(SoundCue.excavatorScoop);
    }
    _emit(DigSiteEffectEvent(type: DigSiteEffectType.dirtPuff, position: point));
  }

  void _interactDuringSleep(Offset point) {
    final cue = _nextSleepCueIsChime
        ? SoundCue.windDownChime
        : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, volume: 0.4);
    _emit(
      DigSiteEffectEvent(type: DigSiteEffectType.sleepyZzz, position: point),
    );
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = _parentSettings.windDownActive;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;

    _pointers.clear();
    _landingPoints.clear();
    _dragContacts.clear();

    if (sleepingNow) {
      _boulders.clear();
      _rockCount = 0;
      _truckX = DigSiteTuning.parkedTruckGroundPoint.dx;
      _phase = DigLoadPhase.filling;
      _nextSleepCueIsChime = false;
      notifyListeners();
    } else {
      _startLoad(notify: true);
    }
  }

  DigBoulder? _nearestBoulderWithinReach(Offset point) {
    final withinReach = _boulders
        .where((boulder) => (boulder.center - point).distance <= boulder.reach)
        .toList();
    if (withinReach.isEmpty) return null;
    return withinReach.reduce(
      (nearest, boulder) =>
          (boulder.center - point).distance < (nearest.center - point).distance
          ? boulder
          : nearest,
    );
  }

  int _pickLoadSize() {
    const choices = DigSiteTuning.largestLoad - DigSiteTuning.smallestLoad + 1;
    return DigSiteTuning.smallestLoad + _random.nextInt(choices);
  }

  double _randomBetween(double low, double high) =>
      low + _random.nextDouble() * (high - low);

  void _emit(DigSiteEffectEvent event) {
    if (!_effectsController.isClosed) {
      _effectsController.add(event);
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _parentSettings.removeListener(_handleParentSettingsChanged);
    _effectsController.close();
    super.dispose();
  }
}
