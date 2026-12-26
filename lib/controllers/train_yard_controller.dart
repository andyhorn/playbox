import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/train_yard_tuning.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';

/// Current phase of the Train Yard World.
enum TrainYardPhase {
  /// The steam engine loops around the track picking up peeking animal friends.
  chugging,

  /// All aboard! The full multi-car train celebrates with whistle & sparkles.
  parade,
}

/// The four trackside hiding-spot Hotspots around the Train Yard loop.
enum TrainSpotKind {
  /// Cozy stone hill tunnel on the upper-left bend.
  tunnel,

  /// Sunny wooden train station on the upper-right bend.
  station,

  /// Leafy flowering meadow bush on the lower-left bend.
  bush,

  /// Cheerful red countryside barn shed on the lower-right bend.
  barn,
}

/// Storybook animal passengers that peek out and hop aboard the train cars.
enum TrainAnimalKind {
  /// Cheerful golden puppy.
  puppy,

  /// Friendly fuzzy teddy bear.
  bear,

  /// Floppy-eared cream bunny.
  bunny,

  /// Sunny yellow duckling.
  duck,

  /// Playful orange baby fox.
  fox,
}

/// Transient visual effect types emitted by [TrainYardController].
enum TrainYardEffectType {
  /// The steam engine blew its whistle with a burst of steam and stars.
  engineWhistle,

  /// A peeking animal hopped joyfully from a hiding spot onto a new car.
  animalBoarded,

  /// An empty hiding spot rustled or rang with a puff of clouds/sparkles.
  spotRustle,

  /// A coupled train car & its riding animal hopped happily on tap.
  carHop,

  /// A cheerful puff cloud popped into open meadow or sky on tap.
  meadowPuff,

  /// The All Aboard Whistle Parade celebration started.
  paradeStart,

  /// Periodic rainbow sparkles burst from the celebrating parade train.
  paradeBurst,

  /// Rising sleepy Zzz particles during Wind-Down.
  sleepyZzz,
}

/// Transient visual effect event emitted by [TrainYardController].
class TrainYardEffectEvent {
  /// Creates a Train Yard visual effect event at [position].
  const TrainYardEffectEvent({
    required this.type,
    required this.position,
    this.animalKind,
    this.spotKind,
    this.subdued = false,
  });

  /// Kind of effect to render on the Flame canvas.
  final TrainYardEffectType type;

  /// Origin coordinate in virtual stage units.
  final Offset position;

  /// Optional animal passenger associated with this effect.
  final TrainAnimalKind? animalKind;

  /// Optional hiding spot associated with this effect.
  final TrainSpotKind? spotKind;

  /// Whether Quiet Mode asks the canvas to soften celebratory sparkles.
  final bool subdued;
}

/// One of the four trackside hiding-spot Hotspots around the Train Yard.
class TrainHidingSpot {
  /// Creates a hiding spot of [kind] grounded at [position].
  TrainHidingSpot({
    required this.id,
    required this.kind,
    required this.position,
    required this.peekPhase,
    this.hiddenAnimal,
  });

  /// Unique index (`0..3`) for this hiding spot.
  final int id;

  /// Visual prop type of this hiding spot.
  final TrainSpotKind kind;

  /// Center coordinate in virtual stage units.
  final Offset position;

  /// Animal currently peeking behind this spot, or `null` when empty.
  TrainAnimalKind? hiddenAnimal;

  /// Continuous phase driving gentle peek-a-boo bobbing and waving clues.
  double peekPhase;

  /// Remaining seconds of bounce/rustle animation after a tap.
  double bounceTimer = 0;

  /// Whether an animal passenger is currently hiding here.
  bool get isOccupied => hiddenAnimal != null;
}

/// A coupled open passenger car trailing behind the steam engine.
class CoupledTrainCar {
  /// Creates a coupled open train car carrying [animal] from [boardOrigin].
  CoupledTrainCar({
    required this.id,
    required this.animal,
    required this.boardOrigin,
    required this.colorIndex,
  }) : boardingTimer = TrainYardTuning.boardingHopSeconds;

  /// Unique id within the session.
  final int id;

  /// Animal passenger riding happily in this open car.
  final TrainAnimalKind animal;

  /// Stage coordinate of the hiding spot where this animal hopped from.
  final Offset boardOrigin;

  /// Palette index giving each coupled car a cheerful storybook trim accent.
  final int colorIndex;

  /// Remaining seconds of the initial boarding hop arc (`0` once seated).
  double boardingTimer;

  /// Remaining seconds of a playful tap-to-hop bounce animation.
  double hopTimer = 0;

  /// Total times the child has tapped this car to make it hop.
  int hopCount = 0;

  /// Continuous phase driving gentle riding bob of the passenger.
  double bobPhase = 0;

  /// Normalized boarding progress (`0` at spot -> `1` seated in car).
  double get boardingProgress {
    if (boardingTimer <= 0) return 1.0;
    return (1.0 - boardingTimer / TrainYardTuning.boardingHopSeconds).clamp(
      0.0,
      1.0,
    );
  }
}

/// A drifting watercolor steam or meadow puff cloud.
class TrainSteamPuff {
  /// Creates a drifting puff cloud starting at [position].
  TrainSteamPuff({
    required this.id,
    required this.position,
    required this.velocity,
    required this.baseRadius,
    required this.lifetime,
    this.rainbowTintIndex,
  });

  /// Unique id within the session.
  final int id;

  /// Current center coordinate in virtual stage units.
  Offset position;

  /// Drift velocity in stage units per second.
  Offset velocity;

  /// Starting visual radius in stage units.
  final double baseRadius;

  /// Total seconds before this puff fades completely.
  final double lifetime;

  /// Optional rainbow tint index used during the Whistle Parade celebration.
  final int? rainbowTintIndex;

  /// Seconds elapsed since this puff spawned.
  double age = 0;

  /// Normalized age (`0..1`).
  double get progress => (age / lifetime).clamp(0.0, 1.0);
}

/// Pure-Dart controller for the Train Yard looping train & peek-a-boo World.
class TrainYardController extends ChangeNotifier {
  /// Creates a Train Yard controller backed by [audio], [clock], and
  /// [parentSettings].
  TrainYardController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    math.Random? random,
    this.viewportSize = defaultViewportSize,
  }) : _parentSettings = parentSettings,
       _random = random ?? math.Random(),
       _wasSleeping = parentSettings.windDownActive {
    _parentSettings.addListener(_handleParentSettingsChanged);
    _initSpots();
    if (!_wasSleeping) {
      _startRound(notify: false);
    }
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

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  /// Virtual stage dimensions.
  final Size viewportSize;

  final StreamController<TrainYardEffectEvent> _effectsController =
      StreamController<TrainYardEffectEvent>.broadcast(sync: true);

  final List<TrainHidingSpot> _spots = [];
  final List<CoupledTrainCar> _coupledCars = [];
  final List<TrainSteamPuff> _steamPuffs = [];
  final Map<int, Offset> _lastTrailPoints = {};

  TrainYardPhase _phase = TrainYardPhase.chugging;
  int _nextEntityId = 1;
  int _passengersBoarded = 0;
  int _roundTarget = TrainYardTuning.smallestRoundTarget;
  int _completedRounds = 0;
  double _engineDistance = TrainYardTuning.initialEngineDistance;
  double _engineBounceTimer = 0;
  double _speedBoostTimer = 0;
  double _steamPuffCooldown = 0.2;
  double _paradeElapsed = 0;
  double _paradeBurstCooldown = 0;
  double _elapsedTime = 0;
  DateTime? _lastMeadowChugAt;
  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;
  bool _disposed = false;

  /// Current World phase (`chugging` or `parade`).
  TrainYardPhase get phase => _phase;

  /// All four trackside hiding spots (`tunnel`, `station`, `bush`, `barn`).
  List<TrainHidingSpot> get spots => List.unmodifiable(_spots);

  /// Open passenger cars currently coupled behind the steam engine.
  List<CoupledTrainCar> get coupledCars => List.unmodifiable(_coupledCars);

  /// Active drifting watercolor steam and meadow puff clouds.
  List<TrainSteamPuff> get steamPuffs => List.unmodifiable(_steamPuffs);

  /// Number of animal passengers boarded in the current round.
  int get passengersBoarded => _passengersBoarded;

  /// Target passenger count before triggering the Whistle Parade (`4..5`).
  int get roundTarget => _roundTarget;

  /// Number of Whistle Parade rounds completed in this visit.
  int get completedRounds => _completedRounds;

  /// Current arc-length distance of the steam engine along [TrainYardTuning.track].
  double get engineDistance => _engineDistance;

  /// Sampled track pose of the steam engine at [engineDistance].
  TrainTrackSample get engineSample =>
      TrainYardTuning.trackGraph.sampleMain(_engineDistance);

  /// Current center position of the steam engine in stage units.
  Offset get enginePosition => engineSample.position;

  /// Whether the steam engine is currently facing right (`true`) or left.
  bool get engineFacingRight => engineSample.facingRight;

  /// Current gentle curve tilt angle of the steam engine in radians.
  double get engineTiltAngle => engineSample.tiltAngle;

  /// Remaining seconds of the engine's tap bounce animation.
  double get engineBounceTimer => _engineBounceTimer;

  /// Remaining seconds of the engine's temporary whistle speed boost.
  double get speedBoostTimer => _speedBoostTimer;

  /// Whether the engine is currently travelling with a whistle speed boost.
  bool get isBoosted => _speedBoostTimer > 0;

  /// Normalized progress (`0..1`) of the active Whistle Parade celebration.
  double get paradeProgress => _phase == TrainYardPhase.parade
      ? (_paradeElapsed / TrainYardTuning.paradeDurationSeconds).clamp(0.0, 1.0)
      : 0.0;

  /// Current forward travel speed of the train in stage units per second.
  double get currentTrainSpeed {
    if (isSleeping) return 0;
    if (_phase == TrainYardPhase.parade) {
      return TrainYardTuning.baseTrainSpeed *
          TrainYardTuning.paradeSpeedMultiplier;
    }
    if (_speedBoostTimer > 0) {
      return TrainYardTuning.baseTrainSpeed *
          TrainYardTuning.boostSpeedMultiplier;
    }
    return TrainYardTuning.baseTrainSpeed;
  }

  /// Whether Wind-Down sleep mode is active.
  bool get isSleeping => _parentSettings.windDownActive;

  /// Whether Quiet Mode is active.
  bool get quietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects.
  Stream<TrainYardEffectEvent> get effects => _effectsController.stream;

  /// Cumulative active simulation time in seconds.
  double get elapsedTime => _elapsedTime;

  /// Arc-length distance of the coupled car at [index] (`0` is first behind engine).
  double carDistanceAt(int index) {
    final trailOffset =
        TrainYardTuning.firstCarSpacing + index * TrainYardTuning.carSpacing;
    return TrainYardTuning.trackGraph.wrapMainDistance(
      _engineDistance - trailOffset,
    );
  }

  /// Sampled track pose of the coupled car at [index].
  TrainTrackSample sampleForCar(int index) =>
      TrainYardTuning.trackGraph.sampleBehind(
        TrainTrackLocation.main(_engineDistance),
        TrainYardTuning.firstCarSpacing + index * TrainYardTuning.carSpacing,
      );

  /// Advances train motion, peeking clues, cars, steam puffs, and parade by [dt].
  void tick(double dt) {
    if (_disposed || dt <= 0 || isSleeping) return;
    _elapsedTime += dt;

    final speed = currentTrainSpeed;
    _engineDistance = TrainYardTuning.trackGraph.wrapMainDistance(
      _engineDistance + speed * dt,
    );

    if (_engineBounceTimer > 0) {
      _engineBounceTimer = math.max(0, _engineBounceTimer - dt);
    }
    if (_speedBoostTimer > 0) {
      _speedBoostTimer = math.max(0, _speedBoostTimer - dt);
    }

    _tickSpots(dt);
    _tickCoupledCars(dt);
    _tickSteamPuffs(dt);
    _tickEngineSteam(dt);

    if (_phase == TrainYardPhase.parade) {
      _tickParade(dt);
    }

    notifyListeners();
  }

  /// Handles a pointer landing at virtual stage position [point].
  void handlePointerDown(int pointer, Offset point) {
    if (_disposed) return;
    if (isSleeping) {
      _interactDuringSleep(point);
      return;
    }

    _lastTrailPoints[pointer] = point;

    // 1. Steam Engine: whistle, steam burst, bounce & temporary speed boost!
    if ((enginePosition - point).distance <= TrainYardTuning.engineHitRadius) {
      _tapEngine();
      return;
    }

    // 2. Occupied trackside hiding spots: animal hops aboard a new coupled car!
    final occupiedSpot = _nearestSpotWithinReach(point, occupiedOnly: true);
    if (occupiedSpot != null) {
      _tapSpot(occupiedSpot);
      return;
    }

    // 3. Coupled passenger cars: car & riding animal hop happily!
    final carIndex = _nearestCarIndexWithinReach(point);
    if (carIndex != null) {
      _tapCoupledCar(carIndex);
      return;
    }

    // 4. Empty hiding spots: rustle or ring with a cheerful cloud puff!
    final emptySpot = _nearestSpotWithinReach(point);
    if (emptySpot != null) {
      _tapSpot(emptySpot);
      return;
    }

    // 5. Open meadow or sky: cheerful drifting puff cloud so no tap is dead!
    _tapOpenMeadow(point);
  }

  /// Handles a pointer dragging across open meadow/sky at [point].
  void handlePointerMove(int pointer, Offset point) {
    if (_disposed || isSleeping) return;
    final lastTrail = _lastTrailPoints[pointer];
    if (lastTrail == null) return;
    if ((point - lastTrail).distance >= TrainYardTuning.meadowTrailSpacing) {
      _lastTrailPoints[pointer] = point;
      _spawnSteamPuff(
        point,
        velocity: Offset((_random.nextDouble() - 0.5) * 26, -34),
        baseRadius: 16 + _random.nextDouble() * 8,
        lifetime: 1.2,
      );
      _playMeadowChugIfReady();
      notifyListeners();
    }
  }

  /// Handles a pointer lifting or cancelling.
  void handlePointerEnd(int pointer) {
    _lastTrailPoints.remove(pointer);
  }

  void _initSpots() {
    _spots.clear();
    const kinds = TrainSpotKind.values;
    for (var i = 0; i < kinds.length; i++) {
      _spots.add(
        TrainHidingSpot(
          id: i,
          kind: kinds[i],
          position: TrainYardTuning.spotPositions[i],
          peekPhase: i * 1.45,
        ),
      );
    }
  }

  void _startRound({required bool notify}) {
    _phase = TrainYardPhase.chugging;
    _passengersBoarded = 0;
    _coupledCars.clear();
    _paradeElapsed = 0;
    _paradeBurstCooldown = 0;

    const spread =
        TrainYardTuning.largestRoundTarget -
        TrainYardTuning.smallestRoundTarget +
        1;
    _roundTarget =
        TrainYardTuning.smallestRoundTarget + _random.nextInt(spread);

    for (final spot in _spots) {
      spot.hiddenAnimal = null;
      spot.bounceTimer = 0;
    }

    final spotIndices = [for (var i = 0; i < _spots.length; i++) i]
      ..shuffle(_random);
    final animals = List<TrainAnimalKind>.from(TrainAnimalKind.values)
      ..shuffle(_random);

    final count = math.min(TrainYardTuning.activeHiddenCount, _spots.length);
    for (var i = 0; i < count; i++) {
      _spots[spotIndices[i]].hiddenAnimal = animals[i % animals.length];
    }

    if (notify) {
      notifyListeners();
    }
  }

  void _tapEngine() {
    _engineBounceTimer = TrainYardTuning.engineBounceSeconds;
    _speedBoostTimer = TrainYardTuning.speedBoostSeconds;
    _audio.play(SoundCue.trainWhistle);

    final stack = TrainYardTuning.trackGraph.smokestackPosition(engineSample);
    for (var i = 0; i < 4; i++) {
      _spawnSteamPuff(
        stack.translate((_random.nextDouble() - 0.5) * 32, -i * 14.0),
        velocity: Offset(
          (_random.nextDouble() - 0.5) * 44,
          -62 - _random.nextDouble() * 34,
        ),
        baseRadius: 18 + _random.nextDouble() * 10,
        lifetime: 1.45,
        rainbowTintIndex: _phase == TrainYardPhase.parade
            ? _random.nextInt(5)
            : null,
      );
    }

    _emit(
      TrainYardEffectEvent(
        type: TrainYardEffectType.engineWhistle,
        position: stack,
        subdued: quietMode,
      ),
    );
    notifyListeners();
  }

  void _tapSpot(TrainHidingSpot spot) {
    spot.bounceTimer = TrainYardTuning.spotBounceSeconds;
    final hidden = spot.hiddenAnimal;

    if (hidden == null) {
      final cue = switch (spot.kind) {
        TrainSpotKind.station || TrainSpotKind.tunnel => SoundCue.trainBell,
        TrainSpotKind.bush || TrainSpotKind.barn => SoundCue.trainChug,
      };
      _audio.play(cue);
      for (var i = 0; i < 2; i++) {
        _spawnSteamPuff(
          spot.position.translate((i - 0.5) * 44, -44 - i * 10.0),
          velocity: Offset((_random.nextDouble() - 0.5) * 28, -42),
          baseRadius: 15 + _random.nextDouble() * 7,
          lifetime: 1.1,
        );
      }
      _emit(
        TrainYardEffectEvent(
          type: TrainYardEffectType.spotRustle,
          position: spot.position,
          spotKind: spot.kind,
          subdued: quietMode,
        ),
      );
      notifyListeners();
      return;
    }

    // Animal hops joyfully from this spot onto a brand-new coupled open car!
    spot.hiddenAnimal = null;
    _passengersBoarded += 1;

    _audio.play(SoundCue.trainAnimalHop);
    _audio.play(
      spot.kind == TrainSpotKind.station
          ? SoundCue.trainBell
          : SoundCue.trainChug,
    );

    _coupledCars.add(
      CoupledTrainCar(
        id: _nextEntityId++,
        animal: hidden,
        boardOrigin: spot.position.translate(0, -34),
        colorIndex: _coupledCars.length,
      ),
    );

    _emit(
      TrainYardEffectEvent(
        type: TrainYardEffectType.animalBoarded,
        position: spot.position,
        animalKind: hidden,
        spotKind: spot.kind,
        subdued: quietMode,
      ),
    );

    if (_phase == TrainYardPhase.chugging &&
        _passengersBoarded >= _roundTarget) {
      _startParade();
    } else if (_phase == TrainYardPhase.chugging) {
      _refillOneSpot(avoidSpotId: spot.id);
    }

    notifyListeners();
  }

  void _tapCoupledCar(int index) {
    final car = _coupledCars[index];
    car.hopTimer = TrainYardTuning.carHopSeconds;
    car.hopCount += 1;
    final pos = sampleForCar(index).position;

    _audio.play(SoundCue.trainAnimalHop);
    _emit(
      TrainYardEffectEvent(
        type: TrainYardEffectType.carHop,
        position: pos,
        animalKind: car.animal,
        subdued: quietMode,
      ),
    );
    notifyListeners();
  }

  void _tapOpenMeadow(Offset point) {
    _spawnSteamPuff(
      point,
      velocity: Offset((_random.nextDouble() - 0.5) * 24, -44),
      baseRadius: 18 + _random.nextDouble() * 8,
      lifetime: 1.35,
    );
    _playMeadowChugIfReady();
    _emit(
      TrainYardEffectEvent(
        type: TrainYardEffectType.meadowPuff,
        position: point,
        subdued: quietMode,
      ),
    );
    notifyListeners();
  }

  void _refillOneSpot({required int avoidSpotId}) {
    final occupiedCount = _spots.where((s) => s.isOccupied).length;
    if (occupiedCount >= TrainYardTuning.activeHiddenCount) return;

    final openSpots = _spots
        .where((s) => !s.isOccupied && s.id != avoidSpotId)
        .toList();
    if (openSpots.isEmpty) return;

    final chosenSpot = openSpots[_random.nextInt(openSpots.length)];
    final currentlyHidden = {
      for (final s in _spots)
        if (s.hiddenAnimal != null) s.hiddenAnimal!,
    };
    final currentlyRiding = {for (final c in _coupledCars) c.animal};
    final unused = [
      for (final k in TrainAnimalKind.values)
        if (!currentlyHidden.contains(k) && !currentlyRiding.contains(k)) k,
    ];
    final notHidden = [
      for (final k in TrainAnimalKind.values)
        if (!currentlyHidden.contains(k)) k,
    ];
    final pool = unused.isNotEmpty
        ? unused
        : (notHidden.isNotEmpty ? notHidden : TrainAnimalKind.values);
    chosenSpot.hiddenAnimal = pool[_random.nextInt(pool.length)];
  }

  void _startParade() {
    _phase = TrainYardPhase.parade;
    _paradeElapsed = 0;
    _paradeBurstCooldown = 0.28;
    _completedRounds += 1;

    _audio.play(SoundCue.trainWhistle);
    if (!quietMode) {
      _audio.play(
        SoundCue.celebrationFanfare,
        intensity: SoundIntensity.loudAlert,
      );
    }

    final stack = TrainYardTuning.trackGraph.smokestackPosition(engineSample);
    for (var i = 0; i < 5; i++) {
      _spawnSteamPuff(
        stack.translate((_random.nextDouble() - 0.5) * 48, -i * 12.0),
        velocity: Offset(
          (_random.nextDouble() - 0.5) * 60,
          -72 - _random.nextDouble() * 38,
        ),
        baseRadius: 20 + _random.nextDouble() * 10,
        lifetime: 1.5,
        rainbowTintIndex: i % 5,
      );
    }

    _emit(
      TrainYardEffectEvent(
        type: TrainYardEffectType.paradeStart,
        position: enginePosition,
        subdued: quietMode,
      ),
    );
  }

  void _tickParade(double dt) {
    _paradeElapsed += dt;
    _paradeBurstCooldown -= dt;

    if (_paradeBurstCooldown <= 0) {
      _paradeBurstCooldown = TrainYardTuning.paradeBurstIntervalSeconds;
      final stack = TrainYardTuning.trackGraph.smokestackPosition(engineSample);
      _spawnSteamPuff(
        stack,
        velocity: Offset(
          (_random.nextDouble() - 0.5) * 40,
          -68 - _random.nextDouble() * 24,
        ),
        baseRadius: 19 + _random.nextDouble() * 9,
        lifetime: 1.4,
        rainbowTintIndex: _random.nextInt(5),
      );
      _emit(
        TrainYardEffectEvent(
          type: TrainYardEffectType.paradeBurst,
          position: enginePosition.translate(0, -34),
          subdued: quietMode,
        ),
      );
    }

    if (_paradeElapsed >= TrainYardTuning.paradeDurationSeconds) {
      _startRound(notify: false);
    }
  }

  void _tickSpots(double dt) {
    for (final spot in _spots) {
      spot.peekPhase += dt * 2.5;
      if (spot.bounceTimer > 0) {
        spot.bounceTimer = math.max(0, spot.bounceTimer - dt);
      }
    }
  }

  void _tickCoupledCars(double dt) {
    for (final car in _coupledCars) {
      car.bobPhase += dt * 4.8;
      if (car.boardingTimer > 0) {
        car.boardingTimer = math.max(0, car.boardingTimer - dt);
      }
      if (car.hopTimer > 0) {
        car.hopTimer = math.max(0, car.hopTimer - dt);
      }
    }
  }

  void _tickSteamPuffs(double dt) {
    for (var i = _steamPuffs.length - 1; i >= 0; i--) {
      final puff = _steamPuffs[i];
      puff.age += dt;
      if (puff.age >= puff.lifetime) {
        _steamPuffs.removeAt(i);
        continue;
      }
      final drag = math.exp(-0.9 * dt);
      puff.velocity = Offset(
        puff.velocity.dx * drag,
        puff.velocity.dy * drag - 8 * dt,
      );
      puff.position = puff.position + puff.velocity * dt;
    }
  }

  void _tickEngineSteam(double dt) {
    _steamPuffCooldown -= dt;
    if (_steamPuffCooldown > 0) return;
    final interval = _phase == TrainYardPhase.parade || _speedBoostTimer > 0
        ? TrainYardTuning.steamPuffIntervalSeconds * 0.65
        : TrainYardTuning.steamPuffIntervalSeconds;
    _steamPuffCooldown = interval;

    final sample = engineSample;
    final stack = TrainYardTuning.trackGraph.smokestackPosition(sample);
    _spawnSteamPuff(
      stack,
      velocity: Offset(
        -sample.tangent.dx * 22 + (_random.nextDouble() - 0.5) * 18,
        -48 - _random.nextDouble() * 20,
      ),
      baseRadius: 14 + _random.nextDouble() * 7,
      lifetime: 1.35,
      rainbowTintIndex: _phase == TrainYardPhase.parade
          ? _random.nextInt(5)
          : null,
    );
  }

  void _spawnSteamPuff(
    Offset position, {
    required Offset velocity,
    required double baseRadius,
    required double lifetime,
    int? rainbowTintIndex,
  }) {
    if (_steamPuffs.length >= TrainYardTuning.maxSteamPuffs) {
      _steamPuffs.removeAt(0);
    }
    _steamPuffs.add(
      TrainSteamPuff(
        id: _nextEntityId++,
        position: position,
        velocity: velocity,
        baseRadius: baseRadius,
        lifetime: lifetime,
        rainbowTintIndex: rainbowTintIndex,
      ),
    );
  }

  void _playMeadowChugIfReady() {
    final now = _clock.now();
    final last = _lastMeadowChugAt;
    if (last == null ||
        now.difference(last) >= TrainYardTuning.meadowChugCooldown) {
      _lastMeadowChugAt = now;
      _audio.play(SoundCue.trainChug, volume: 0.75);
    }
  }

  TrainHidingSpot? _nearestSpotWithinReach(
    Offset point, {
    bool occupiedOnly = false,
  }) {
    TrainHidingSpot? best;
    var bestDist = double.infinity;
    for (final spot in _spots) {
      if (occupiedOnly && !spot.isOccupied) continue;
      final dist = (spot.position - point).distance;
      if (dist <= TrainYardTuning.spotHitRadius && dist < bestDist) {
        best = spot;
        bestDist = dist;
      }
    }
    return best;
  }

  int? _nearestCarIndexWithinReach(Offset point) {
    int? bestIndex;
    var bestDist = double.infinity;
    for (var i = 0; i < _coupledCars.length; i++) {
      final pos = sampleForCar(i).position;
      final dist = (pos - point).distance;
      if (dist <= TrainYardTuning.carHitRadius && dist < bestDist) {
        bestIndex = i;
        bestDist = dist;
      }
    }
    return bestIndex;
  }

  void _interactDuringSleep(Offset point) {
    final cue = _nextSleepCueIsChime
        ? SoundCue.windDownChime
        : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, volume: 0.4);
    _emit(
      TrainYardEffectEvent(
        type: TrainYardEffectType.sleepyZzz,
        position: point,
      ),
    );
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = _parentSettings.windDownActive;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;

    _lastTrailPoints.clear();

    if (sleepingNow) {
      _steamPuffs.clear();
      _coupledCars.clear();
      _passengersBoarded = 0;
      _engineBounceTimer = 0;
      _speedBoostTimer = 0;
      _paradeElapsed = 0;
      _phase = TrainYardPhase.chugging;
      for (final spot in _spots) {
        spot.hiddenAnimal = null;
        spot.bounceTimer = 0;
      }
      _nextSleepCueIsChime = false;
      notifyListeners();
    } else {
      _startRound(notify: true);
    }
  }

  void _emit(TrainYardEffectEvent event) {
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
