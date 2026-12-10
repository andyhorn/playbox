import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';

/// Categories of drifting sky Hotspots inside the Airplane Sky World.
enum AirplaneSkyTargetKind {
  /// Fluffy cloud Hotspot that puffs apart softly when flown through.
  cloud,

  /// Floating golden star Hotspot that bursts with chimes and counts toward celebration.
  star,

  /// Glowing rainbow ring Hotspot that bursts with chimes and counts toward celebration.
  rainbowRing,
}

/// Visual effect types emitted by [AirplaneSkyController] for the Flame canvas.
enum AirplaneSkyEffectType {
  /// Soft white cloud puffs when flying through a cloud Hotspot.
  cloudPuff,

  /// Rainbow sparkles when collecting a floating star Hotspot.
  starBurst,

  /// Rainbow sparkles when gliding through a glowing rainbow ring Hotspot.
  rainbowRingBurst,

  /// Playful sparkle trail triggered by tapping directly on the Airplane Toy.
  barrelRoll,

  /// Celebratory sky-sparkle burst after collecting 5 stars or rainbow rings.
  skyCelebration,

  /// Rising Zzz particles emitted on any tap during Wind-Down.
  sleepyZzz,
}

/// Transient visual effect event emitted by [AirplaneSkyController].
class AirplaneSkyEffectEvent {
  /// Creates an Airplane Sky visual effect event at [position].
  const AirplaneSkyEffectEvent({
    required this.type,
    required this.position,
    this.subdued = false,
  });

  /// Kind of visual effect to spawn on the Flame canvas.
  final AirplaneSkyEffectType type;

  /// Origin coordinate in virtual World space.
  final Offset position;

  /// Whether Quiet Mode asks the canvas to soften celebratory sparkles.
  final bool subdued;
}

/// A drifting cloud, floating golden star, or glowing rainbow ring Hotspot.
class SkyTarget {
  /// Creates a sky Hotspot with [id], [kind], [position], [radius], and [speed].
  const SkyTarget({
    required this.id,
    required this.kind,
    required this.position,
    required this.radius,
    required this.speed,
    this.bobPhase = 0.0,
  });

  /// Unique identifier for this drifting sky Hotspot.
  final int id;

  /// Target category determining visual styling, sound, and celebration credit.
  final AirplaneSkyTargetKind kind;

  /// Center coordinate in virtual World space.
  final Offset position;

  /// Generous collision radius in virtual units.
  final double radius;

  /// Horizontal leftward drift speed in virtual units per second.
  final double speed;

  /// Phase offset for gentle vertical bobbing motion.
  final double bobPhase;

  /// Whether flying through this Hotspot counts toward the 5-collectible celebration.
  bool get isCollectible =>
      kind == AirplaneSkyTargetKind.star ||
      kind == AirplaneSkyTargetKind.rainbowRing;

  /// Returns a copy of this sky Hotspot with an updated [position].
  SkyTarget copyWith({Offset? position}) {
    return SkyTarget(
      id: id,
      kind: kind,
      position: position ?? this.position,
      radius: radius,
      speed: speed,
      bobPhase: bobPhase,
    );
  }
}

/// Pure-Dart flight and Hotspot simulation controller for the Airplane Sky World.
class AirplaneSkyController extends ChangeNotifier {
  /// Creates an Airplane Sky controller backed by [audio], [clock], and [parentSettings].
  AirplaneSkyController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    math.Random? random,
  })  : _parentSettings = parentSettings,
        _random = random ?? math.Random(),
        _wasSleeping = parentSettings.windDownActive {
    _parentSettings.addListener(_handleParentSettingsChanged);
    if (!isSleeping) {
      _spawnInitialTargets();
    }
  }

  /// Fixed virtual landscape viewport size for the Airplane Sky canvas.
  static const Size defaultViewportSize = Size(1366, 1024);

  /// Initial cruising center coordinate for the Airplane Toy.
  static const Offset defaultAirplanePosition = Offset(340, 480);

  /// Display dimensions for the Airplane Toy matching `airplane.png` aspect ratio.
  static const Size defaultAirplaneSize = Size(216, 128);

  /// Visible sky flight margins clear of top-left Home button and top-right Parent Gate.
  static const Rect safeFlightBounds = Rect.fromLTRB(170, 195, 1196, 860);

  /// Maximum upward or downward nose-pitch angle in radians during vertical flight.
  static const double maxNosePitchRadians = 0.42;

  /// Top 2D glide speed toward the finger in virtual units per second.
  static const double maxFollowSpeed = 680.0;

  /// Longest press-to-lift time that still counts as a barrel-roll tap.
  static const Duration barrelRollTapWindow = Duration(milliseconds: 600);

  /// Default [touchSlop] in virtual units; the canvas reuses the number as its
  /// slop in logical points and rescales it per viewport.
  static const double defaultTouchSlop = 18.0;

  /// Daytime leftward sky scroll speed in virtual units per second.
  static const double daytimeScrollSpeed = 135.0;

  /// Slow sleepy leftward sky scroll speed during Wind-Down.
  static const double windDownScrollSpeed = 42.0;

  /// Effective collision radius around the Airplane center in virtual units.
  static const double airplaneCollisionRadius = 76.0;

  /// Number of stars or rainbow rings required to trigger a sky celebration.
  static const int celebrationTarget = 5;

  /// Duration of the brief celebratory sky-sparkle burst.
  static const Duration celebrationDuration = Duration(milliseconds: 1200);

  /// Steady respawn pacing interval for drifting sky Hotspots in seconds.
  static const double targetSpawnIntervalSeconds = 0.9;

  /// Maximum number of concurrent sky Hotspots drifting across the canvas.
  static const int maxConcurrentTargets = 6;

  /// Generous hit padding around the Airplane Toy for direct barrel-roll taps.
  static const double airplaneHitPadding = 32.0;

  /// Duration of the joyful 360-degree barrel roll spin in seconds.
  static const double barrelRollDurationSeconds = 0.65;

  static const double _followGain = 7.5;

  static const double _followArrivalDistance = 4.0;
  static const double _pitchLerpRate = 10.0;
  static const double _glideDamping = 5.0;
  static const double _targetMinY = 220.0;
  static const double _targetMaxY = 815.0;
  static const double _targetDespawnX = -140.0;
  static const double _targetSpawnX = 1476.0;

  /// Movement from touch-down in virtual units that turns a press into a drag.
  ///
  /// The canvas rescales this from logical points whenever its viewport resizes.
  double touchSlop = defaultTouchSlop;

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  final List<SkyTarget> _targets = [];
  final StreamController<AirplaneSkyEffectEvent> _effectsController =
      StreamController<AirplaneSkyEffectEvent>.broadcast(sync: true);

  Offset _airplanePosition = defaultAirplanePosition;
  Offset _velocity = Offset.zero;
  double _airplanePitchRadians = 0.0;
  Offset _cruisePosition = defaultAirplanePosition;
  double _flightTime = 0.0;
  double _skyScrollOffset = 0.0;
  double _spawnCooldown = targetSpawnIntervalSeconds;

  final Map<int, _TrackedPointer> _pointers = {};
  int? _steeringPointer;
  Offset? _targetPosition;
  bool _disposed = false;
  int _nextTargetId = 1;
  int _collectedCount = 0;
  bool _isCelebrating = false;
  DateTime? _celebrationEndsAt;
  bool _isBarrelRolling = false;
  double _barrelRollElapsedSeconds = 0.0;
  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;

  /// Fixed virtual landscape viewport size for the World canvas.
  Size get viewportSize => defaultViewportSize;

  /// Current center coordinate of the Airplane Toy in virtual World space.
  Offset get airplanePosition => _airplanePosition;

  /// Display size of the Airplane Toy in virtual World units.
  Size get airplaneSize => defaultAirplaneSize;

  /// Current nose-pitch tilt angle in radians (negative climbs up, positive dives down).
  double get airplanePitchRadians => _airplanePitchRadians;

  /// Current horizontal flight velocity in virtual units per second.
  double get airplaneHorizontalVelocity => _velocity.dx;

  /// Cumulative horizontal sky scroll offset for parallax clouds and backdrop.
  double get skyScrollOffset => _skyScrollOffset;

  /// Currently drifting sky Hotspots (clouds, golden stars, and rainbow rings).
  List<SkyTarget> get targets => List.unmodifiable(_targets);

  /// Number of stars or rainbow rings collected in the current 5-item cycle.
  int get collectedCount => _collectedCount;

  /// Whether the brief celebratory sky-sparkle burst is currently active.
  bool get isCelebrating => _isCelebrating;

  /// Whether the Airplane Toy is currently performing a barrel roll spin.
  bool get isBarrelRolling => _isBarrelRolling;

  /// Normalized progress (`0.0–1.0`) of the active barrel roll animation.
  double get barrelRollProgress => _isBarrelRolling
      ? (_barrelRollElapsedSeconds / barrelRollDurationSeconds).clamp(0.0, 1.0)
      : 0.0;

  /// Whether Wind-Down sleep mode is currently active.
  bool get isSleeping => _parentSettings.windDownActive;

  /// Whether Quiet Mode is currently enabled.
  bool get isQuietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects emitted by flight interactions.
  Stream<AirplaneSkyEffectEvent> get effects => _effectsController.stream;

  /// Returns whether [position] falls inside the Airplane Toy direct-tap hit area.
  bool isAirplaneHit(Offset position) {
    final hitRect = Rect.fromCenter(
      center: _airplanePosition,
      width: airplaneSize.width + airplaneHitPadding * 2,
      height: airplaneSize.height + airplaneHitPadding * 2,
    );
    return hitRect.contains(position);
  }

  /// Clamps a vertical [altitude] cleanly inside [safeFlightBounds].
  double clampFlightAltitude(double altitude) {
    return altitude
        .clamp(safeFlightBounds.top, safeFlightBounds.bottom)
        .toDouble();
  }

  /// Clamps [position] cleanly inside [safeFlightBounds].
  Offset clampFlightPosition(Offset position) {
    return Offset(
      position.dx.clamp(safeFlightBounds.left, safeFlightBounds.right).toDouble(),
      clampFlightAltitude(position.dy),
    );
  }

  /// Handles a raw canvas pointer down at [position] in virtual World space.
  ///
  /// During daytime flight, a pointer landing in empty sky steers the plane to
  /// that 2D point when nothing else is steering. A pointer landing on the
  /// Airplane Toy is a barrel-roll candidate until it moves past [touchSlop].
  /// During Wind-Down, tapping anywhere plays sleepy yawns/chimes with Zzzs.
  void handlePointerDown(int pointer, Offset position) {
    if (_disposed) return;
    if (isSleeping) {
      _interactDuringSleep(position);
      return;
    }
    if (_pointers.containsKey(pointer)) return;

    final onAirplane = isAirplaneHit(position);
    _pointers[pointer] = _TrackedPointer(
      downPosition: position,
      downTime: _clock.now(),
      isRollCandidate: onAirplane,
    );
    if (!onAirplane && _steeringPointer == null) {
      _steeringPointer = pointer;
      _targetPosition = clampFlightPosition(position);
    }
  }

  /// Handles a raw canvas pointer move at [position] in virtual World space.
  ///
  /// The steering pointer keeps setting the 2D target position. Any other
  /// pointer that moves past [touchSlop] from its touch-down point takes
  /// steering, unless it has already lost steering once.
  void handlePointerMove(int pointer, Offset position) {
    if (_disposed) return;
    final tracked = _pointers[pointer];
    if (tracked == null) return;

    final pastSlop = (position - tracked.downPosition).distance > touchSlop;
    if (pastSlop) {
      tracked.isRollCandidate = false;
    }

    if (_steeringPointer == pointer) {
      _targetPosition = clampFlightPosition(position);
    } else if (pastSlop && !tracked.lostSteering) {
      final previousSteerer = _steeringPointer;
      if (previousSteerer != null) {
        _pointers[previousSteerer]?.lostSteering = true;
      }
      _steeringPointer = pointer;
      _targetPosition = clampFlightPosition(position);
    }
  }

  /// Handles a raw canvas pointer up at [position] in virtual World space.
  ///
  /// A quick, nearly stationary lift of a pointer that landed on the Airplane
  /// Toy triggers a barrel roll. A lifting steerer leaves the target active so
  /// the plane finishes gliding to the last finger position.
  void handlePointerUp(int pointer, Offset position) {
    if (_disposed) return;
    final tracked = _removePointer(pointer);
    if (tracked == null) return;

    final withinSlop = (position - tracked.downPosition).distance <= touchSlop;
    final heldFor = _clock.now().difference(tracked.downTime);
    if (tracked.isRollCandidate &&
        withinSlop &&
        heldFor <= barrelRollTapWindow) {
      _triggerBarrelRoll();
    }
  }

  /// Handles an interrupted pointer, releasing steering without a barrel roll.
  void handlePointerCancel(int pointer) {
    if (_disposed) return;
    _removePointer(pointer);
  }

  _TrackedPointer? _removePointer(int pointer) {
    final tracked = _pointers.remove(pointer);
    if (tracked != null && _steeringPointer == pointer) {
      _steeringPointer = null;
    }
    return tracked;
  }

  void _triggerBarrelRoll() {
    _isBarrelRolling = true;
    _barrelRollElapsedSeconds = 0.0;
    _audio.play(
      SoundCue.airplaneBarrelRoll,
      intensity: SoundIntensity.standard,
    );
    _effectsController.add(
      AirplaneSkyEffectEvent(
        type: AirplaneSkyEffectType.barrelRoll,
        position: _airplanePosition,
        subdued: isQuietMode,
      ),
    );
    notifyListeners();
  }

  void _interactDuringSleep(Offset position) {
    final cue =
        _nextSleepCueIsChime ? SoundCue.windDownChime : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, intensity: SoundIntensity.standard);
    _effectsController.add(
      AirplaneSkyEffectEvent(
        type: AirplaneSkyEffectType.sleepyZzz,
        position: position,
      ),
    );
  }

  /// Advances Airplane flight, sky scrolling, and drifting targets by [dt] seconds.
  void update(double dt) {
    if (dt <= 0) {
      tick();
      return;
    }
    _flightTime += dt;
    final scrollSpeed = isSleeping ? windDownScrollSpeed : daytimeScrollSpeed;
    _skyScrollOffset += scrollSpeed * dt;

    _updateAirplaneMotion(dt);

    if (!isSleeping) {
      _advanceBarrelRoll(dt);
      _updateTargets(dt);
      _checkTargetCollisions();
      _maintainTargetRespawns(dt);
    }

    tick(notify: false);
    notifyListeners();
  }

  void _advanceBarrelRoll(double dt) {
    if (!_isBarrelRolling) return;
    _barrelRollElapsedSeconds += dt;
    if (_barrelRollElapsedSeconds >= barrelRollDurationSeconds) {
      _isBarrelRolling = false;
      _barrelRollElapsedSeconds = 0.0;
    }
  }

  /// Evaluates clock-backed timers such as celebration completion.
  void tick({bool notify = true}) {
    final now = _clock.now();
    var changed = false;

    if (_isCelebrating && _isExpired(_celebrationEndsAt, now)) {
      _finishCelebration();
      changed = true;
    }

    if (changed && notify) {
      notifyListeners();
    }
  }

  void _finishCelebration() {
    _isCelebrating = false;
    _celebrationEndsAt = null;
    _collectedCount = 0;
  }

  void _updateTargets(double dt) {
    for (var i = _targets.length - 1; i >= 0; i--) {
      final target = _targets[i];
      final nextX = target.position.dx - target.speed * dt;
      if (nextX < _targetDespawnX) {
        _targets.removeAt(i);
        continue;
      }
      final bobDelta = math.sin(_flightTime * 2.0 + target.bobPhase) * 18.0 * dt;
      final nextY = (target.position.dy + bobDelta)
          .clamp(_targetMinY, _targetMaxY)
          .toDouble();
      _targets[i] = target.copyWith(position: Offset(nextX, nextY));
    }
  }

  void _checkTargetCollisions() {
    for (var i = _targets.length - 1; i >= 0; i--) {
      final target = _targets[i];
      final hitDistance = airplaneCollisionRadius + target.radius;
      if ((target.position - _airplanePosition).distance > hitDistance) {
        continue;
      }
      _targets.removeAt(i);
      _handleTargetCollision(target);
    }
  }

  void _handleTargetCollision(SkyTarget target) {
    switch (target.kind) {
      case AirplaneSkyTargetKind.cloud:
        _audio.play(SoundCue.cloudPuff, intensity: SoundIntensity.standard);
        _effectsController.add(
          AirplaneSkyEffectEvent(
            type: AirplaneSkyEffectType.cloudPuff,
            position: target.position,
          ),
        );
      case AirplaneSkyTargetKind.star:
        _audio.play(SoundCue.skyStarChime, intensity: SoundIntensity.standard);
        _effectsController.add(
          AirplaneSkyEffectEvent(
            type: AirplaneSkyEffectType.starBurst,
            position: target.position,
            subdued: isQuietMode,
          ),
        );
        _recordCollectibleHit();
      case AirplaneSkyTargetKind.rainbowRing:
        _audio.play(
          SoundCue.rainbowRingChime,
          intensity: SoundIntensity.standard,
        );
        _effectsController.add(
          AirplaneSkyEffectEvent(
            type: AirplaneSkyEffectType.rainbowRingBurst,
            position: target.position,
            subdued: isQuietMode,
          ),
        );
        _recordCollectibleHit();
    }
  }

  void _recordCollectibleHit() {
    if (_isCelebrating) return;
    _collectedCount += 1;
    if (_collectedCount >= celebrationTarget) {
      _startCelebration();
    }
  }

  void _startCelebration() {
    _isCelebrating = true;
    _celebrationEndsAt = _clock.now().add(celebrationDuration);
    _audio.play(
      SoundCue.celebrationFanfare,
      intensity: SoundIntensity.loudAlert,
    );
    _effectsController.add(
      AirplaneSkyEffectEvent(
        type: AirplaneSkyEffectType.skyCelebration,
        position: _airplanePosition,
        subdued: isQuietMode,
      ),
    );
  }

  void _maintainTargetRespawns(double dt) {
    _spawnCooldown -= dt;
    if (_spawnCooldown > 0) return;
    if (_targets.length >= maxConcurrentTargets) {
      _spawnCooldown = 0.3;
      return;
    }
    _spawnNextTarget();
    _spawnCooldown = targetSpawnIntervalSeconds;
  }

  void _spawnNextTarget() {
    final kind = _chooseNextTargetKind();
    final (radius, minSpeed, maxSpeed) = switch (kind) {
      AirplaneSkyTargetKind.cloud => (72.0, 108.0, 134.0),
      AirplaneSkyTargetKind.star => (48.0, 132.0, 162.0),
      AirplaneSkyTargetKind.rainbowRing => (74.0, 138.0, 165.0),
    };
    final speed = minSpeed + _random.nextDouble() * (maxSpeed - minSpeed);
    final y = _pickSpacedSpawnY();
    _targets.add(
      SkyTarget(
        id: _nextTargetId++,
        kind: kind,
        position: Offset(_targetSpawnX, y),
        radius: radius,
        speed: speed,
        bobPhase: _random.nextDouble() * math.pi * 2,
      ),
    );
  }

  AirplaneSkyTargetKind _chooseNextTargetKind() {
    final cloudCount =
        _targets.where((t) => t.kind == AirplaneSkyTargetKind.cloud).length;
    final starCount =
        _targets.where((t) => t.kind == AirplaneSkyTargetKind.star).length;
    final ringCount = _targets
        .where((t) => t.kind == AirplaneSkyTargetKind.rainbowRing)
        .length;

    if (cloudCount < 2) return AirplaneSkyTargetKind.cloud;
    if (ringCount < 1) return AirplaneSkyTargetKind.rainbowRing;
    if (starCount < 2) return AirplaneSkyTargetKind.star;

    final roll = _random.nextDouble();
    if (roll < 0.35) return AirplaneSkyTargetKind.cloud;
    if (roll < 0.72) return AirplaneSkyTargetKind.star;
    return AirplaneSkyTargetKind.rainbowRing;
  }

  double _pickSpacedSpawnY() {
    var bestY = _targetMinY + _random.nextDouble() * (_targetMaxY - _targetMinY);
    var bestMinDistance = -1.0;
    final recentRightTargets = _targets.where((t) => t.position.dx > 960).toList();
    if (recentRightTargets.isEmpty) return bestY;

    for (var attempt = 0; attempt < 4; attempt++) {
      final candidate =
          _targetMinY + _random.nextDouble() * (_targetMaxY - _targetMinY);
      var minDistance = double.infinity;
      for (final other in recentRightTargets) {
        final dist = (other.position.dy - candidate).abs();
        if (dist < minDistance) minDistance = dist;
      }
      if (minDistance > bestMinDistance) {
        bestMinDistance = minDistance;
        bestY = candidate;
      }
    }
    return bestY;
  }

  bool _isExpired(DateTime? deadline, DateTime now) {
    return deadline != null && !now.isBefore(deadline);
  }

  void _updateAirplaneMotion(double dt) {
    final targetPosition = _targetPosition;
    if (targetPosition != null && !isSleeping) {
      final delta = targetPosition - _airplanePosition;
      final distance = delta.distance;
      if (distance > 0) {
        final speed = math.min(distance * _followGain, maxFollowSpeed);
        _velocity = delta * (speed / distance);
      } else {
        _velocity = Offset.zero;
      }
      final nextPosition = clampFlightPosition(
        _airplanePosition + _velocity * dt,
      );
      _airplanePosition = nextPosition;
      final arrived =
          (targetPosition - nextPosition).distance <= _followArrivalDistance;
      if (_steeringPointer == null && arrived) {
        _cruisePosition = targetPosition;
        _targetPosition = null;
      }
    } else {
      final decay = math.exp(-_glideDamping * dt);
      _velocity = _velocity * decay;
      final bobFrequency = isSleeping ? 1.1 : 2.2;
      final bobAmplitude = isSleeping ? 12.0 : 10.0;
      final gentleBobOffset = math.sin(_flightTime * bobFrequency) * bobAmplitude;
      final desiredY = clampFlightAltitude(_cruisePosition.dy + gentleBobOffset);
      final blend = math.min(1.0, dt * 3.5);
      final desiredPosition = Offset(_cruisePosition.dx, desiredY);
      _airplanePosition = clampFlightPosition(
        Offset.lerp(_airplanePosition, desiredPosition, blend)!,
      );
    }

    final targetPitch = isSleeping
        ? math.cos(_flightTime * 1.1) * 0.04
        : ((_velocity.dy / maxFollowSpeed).clamp(-1.0, 1.0)) *
            maxNosePitchRadians;
    final pitchBlend = math.min(1.0, dt * _pitchLerpRate);
    _airplanePitchRadians +=
        (targetPitch - _airplanePitchRadians) * pitchBlend;
  }

  void _spawnInitialTargets() {
    _targets.clear();
    final initialSpecs = [
      (AirplaneSkyTargetKind.cloud, 650.0, 300.0, 72.0, 118.0),
      (AirplaneSkyTargetKind.star, 820.0, 560.0, 48.0, 138.0),
      (AirplaneSkyTargetKind.rainbowRing, 1010.0, 390.0, 74.0, 148.0),
      (AirplaneSkyTargetKind.cloud, 1150.0, 680.0, 72.0, 112.0),
      (AirplaneSkyTargetKind.star, 1270.0, 270.0, 48.0, 142.0),
    ];
    for (final (kind, x, y, radius, speed) in initialSpecs) {
      _targets.add(
        SkyTarget(
          id: _nextTargetId++,
          kind: kind,
          position: Offset(x, y),
          radius: radius,
          speed: speed,
          bobPhase: _random.nextDouble() * math.pi * 2,
        ),
      );
    }
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = isSleeping;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;

    if (sleepingNow) {
      _targets.clear();
      _pointers.clear();
      _steeringPointer = null;
      _targetPosition = null;
      _velocity = Offset.zero;
      _isCelebrating = false;
      _celebrationEndsAt = null;
      _isBarrelRolling = false;
      _barrelRollElapsedSeconds = 0.0;
      _cruisePosition = _airplanePosition;
    } else {
      _collectedCount = 0;
      _spawnCooldown = targetSpawnIntervalSeconds;
      _spawnInitialTargets();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _parentSettings.removeListener(_handleParentSettingsChanged);
    _effectsController.close();
    super.dispose();
  }
}

class _TrackedPointer {
  _TrackedPointer({
    required this.downPosition,
    required this.downTime,
    required this.isRollCandidate,
  });

  final Offset downPosition;
  final DateTime downTime;
  bool isRollCandidate;
  bool lostSteering = false;
}
