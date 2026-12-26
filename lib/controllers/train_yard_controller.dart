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
  /// The train is parked at a siding or just before a junction.
  stopped,

  /// The train is moving (either diverting to a siding or looping the main line).
  looping,

  /// The four-leg Parade circuit is running.
  parade,

  /// Wind-Down is active; the train is parked.
  windDown,
}

/// Storybook animal passengers that ride in coupled cars.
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
  /// The steam engine blew its whistle.
  engineWhistle,

  /// An animal boarded a new car on stopping at a siding.
  animalBoarded,

  /// A switch lever was pulled.
  switchPulled,

  /// A waiting animal bounced/waved at a siding tap (never boards).
  sidingBounce,

  /// An empty siding rustled on tap.
  sidingRustle,

  /// A coupled train car & its riding animal hopped happily on tap.
  carHop,

  /// A cheerful puff cloud popped into open meadow or sky on tap.
  meadowPuff,

  /// The Parade celebration started.
  paradeStart,

  /// Periodic rainbow sparkles burst from the parade train.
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
    this.siding,
    this.subdued = false,
  });

  /// Kind of effect to render on the Flame canvas.
  final TrainYardEffectType type;

  /// Origin coordinate in virtual stage units.
  final Offset position;

  /// Optional animal passenger associated with this effect.
  final TrainAnimalKind? animalKind;

  /// Optional siding associated with this effect.
  final TrainSiding? siding;

  /// Whether Quiet Mode asks the canvas to soften celebratory sparkles.
  final bool subdued;
}

/// One siding prop (tunnel, station, barn, bush) with its waiting animal.
class TrainSidingState {
  /// Creates a siding state for [kind] grounded at [position].
  TrainSidingState({
    required this.id,
    required this.kind,
    required this.position,
    required this.wavePhase,
    this.waitingAnimal,
  });

  /// Unique index in clockwise travel order (`0..3`).
  final int id;

  /// Siding this prop serves.
  final TrainSiding kind;

  /// Center coordinate in virtual stage units (the spur stop).
  final Offset position;

  /// Animal currently waiting at this siding, or `null` when empty.
  TrainAnimalKind? waitingAnimal;

  /// Continuous phase driving gentle bobbing and waving clues.
  double wavePhase;

  /// Remaining seconds of bounce animation after a tap.
  double bounceTimer = 0;

  /// Whether an animal passenger is currently waiting here.
  bool get isOccupied => waitingAnimal != null;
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

  /// Stage coordinate of the siding where this animal boarded.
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

  /// Normalized boarding progress (`0` at siding -> `1` seated in car).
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

  /// Optional rainbow tint index used during the Parade celebration.
  final int? rainbowTintIndex;

  /// Seconds elapsed since this puff spawned.
  double age = 0;

  /// Normalized age (`0..1`).
  double get progress => (age / lifetime).clamp(0.0, 1.0);
}

/// Pure-Dart controller for the switch-driven Train Yard.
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
    _initSidings();
    _spurs = {for (final s in TrainSiding.values) s: s == TrainSiding.tunnel};
    if (_wasSleeping) {
      _phase = TrainYardPhase.windDown;
      _engineLocation = TrainTrackLocation.main(
        TrainYardTuning.initialEngineDistance,
      );
      _nextJunction = _nextJunctionAhead(_engineLocation.distance);
      for (final siding in _sidings) {
        siding.waitingAnimal = null;
      }
    } else {
      _refillAll();
      _phase = TrainYardPhase.looping;
      _destination = TrainSiding.tunnel;
      _engineLocation = TrainTrackLocation.main(
        TrainYardTuning.trackGraph.wrapMainDistance(
          TrainYardTuning.trackGraph.junctionDistance(TrainSiding.tunnel) -
              TrainYardTuning.entryApproachDistance,
        ),
      );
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

  final List<TrainSidingState> _sidings = [];
  final List<CoupledTrainCar> _coupledCars = [];
  final List<TrainSteamPuff> _steamPuffs = [];
  final Map<int, Offset> _lastTrailPoints = {};
  late final Map<TrainSiding, bool> _spurs;
  final List<TrainSiding> _visitedOrder = [];

  TrainYardPhase _phase = TrainYardPhase.stopped;
  TrainTrackLocation _engineLocation = const TrainTrackLocation.main(0);
  TrainSiding? _currentSiding;
  TrainSiding? _nextJunction;
  TrainSiding? _destination;
  TrainSiding? _returningFromSiding;
  TrainSiding? _exitSiding;
  TrainSiding? _mainStopTarget;
  TrainSiding? _loopNextJunction;
  int _paradeLegsRemaining = 0;
  int _nextEntityId = 1;
  double _engineBounceTimer = 0;
  double _steamPuffCooldown = 0.2;
  int _paradeLegsCompleted = 0;
  double _paradeBurstCooldown = 0;
  double _elapsedTime = 0;
  DateTime? _lastMeadowChugAt;
  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;
  bool _disposed = false;

  /// Current World phase.
  TrainYardPhase get phase => _phase;

  /// All four siding props in clockwise travel order.
  List<TrainSidingState> get sidings => List.unmodifiable(_sidings);

  /// Open passenger cars currently coupled behind the steam engine.
  List<CoupledTrainCar> get coupledCars => List.unmodifiable(_coupledCars);

  /// Active drifting watercolor steam and meadow puff clouds.
  List<TrainSteamPuff> get steamPuffs => List.unmodifiable(_steamPuffs);

  /// Current engine location on the track graph.
  TrainTrackLocation get engineLocation => _engineLocation;

  /// Whether the engine is on a spur at its stop for [currentSiding].
  TrainSiding? get currentSiding => _currentSiding;

  /// Next junction ahead when stopped on (or looping along) the main line.
  TrainSiding? get nextJunction => _nextJunction ?? _loopNextJunction;

  /// Sidings visited in this Parade cycle, in visit order.
  List<TrainSiding> get visitedSidings => List.unmodifiable(_visitedOrder);

  /// Whether [siding]'s spur is currently open.
  bool isSpurOpen(TrainSiding siding) => _spurs[siding] ?? false;

  /// All spur settings.
  Map<TrainSiding, bool> get spurOpen => Map.unmodifiable(_spurs);

  /// Animal waiting at [siding], or `null` when empty.
  TrainAnimalKind? waitingAnimalFor(TrainSiding siding) =>
      _sidings.firstWhere((s) => s.kind == siding).waitingAnimal;

  /// Whether the train is currently moving.
  bool get isMoving =>
      _phase == TrainYardPhase.looping || _phase == TrainYardPhase.parade;

  /// Main-loop arc length when on the main line; the junction distance when on a spur.
  double get engineDistance => _engineLocation.isMain
      ? _engineLocation.distance
      : TrainYardTuning.trackGraph.junctionDistance(_engineLocation.siding!);

  /// Sampled track pose of the steam engine.
  TrainTrackSample get engineSample =>
      TrainYardTuning.trackGraph.sampleAtLocation(_engineLocation);

  /// Current center position of the steam engine in stage units.
  Offset get enginePosition => engineSample.position;

  /// Whether the steam engine is currently facing right.
  bool get engineFacingRight => engineSample.facingRight;

  /// Current gentle curve tilt angle of the steam engine in radians.
  double get engineTiltAngle => engineSample.tiltAngle;

  /// Remaining seconds of the engine's tap bounce animation.
  double get engineBounceTimer => _engineBounceTimer;

  /// Normalized progress (`0..1`) of the active Parade circuit: legs
  /// completed of the four-leg circuit.
  double get paradeProgress => _phase == TrainYardPhase.parade
      ? (_paradeLegsCompleted / TrainSiding.values.length).clamp(0.0, 1.0)
      : 0.0;

  /// Current forward travel speed of the train in stage units per second.
  double get currentTrainSpeed {
    if (isSleeping) return 0;
    if (_phase == TrainYardPhase.parade) {
      return TrainYardTuning.baseTrainSpeed *
          TrainYardTuning.paradeSpeedMultiplier;
    }
    if (_phase == TrainYardPhase.looping) return TrainYardTuning.baseTrainSpeed;
    return 0;
  }

  /// Whether Wind-Down sleep mode is active.
  bool get isSleeping => _parentSettings.windDownActive;

  /// Whether Quiet Mode is active.
  bool get quietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects.
  Stream<TrainYardEffectEvent> get effects => _effectsController.stream;

  /// Cumulative active simulation time in seconds.
  double get elapsedTime => _elapsedTime;

  /// Sampled track pose of the coupled car at [index].
  TrainTrackSample sampleForCar(int index) =>
      TrainYardTuning.trackGraph.sampleBehind(
        _engineLocation,
        TrainYardTuning.firstCarSpacing + index * TrainYardTuning.carSpacing,
        exiting: _exitSiding != null,
      );

  /// Pulls the switch for [siding]. Only works while stopped.
  void pullSwitch(TrainSiding siding) {
    if (_disposed || _phase != TrainYardPhase.stopped) return;
    _spurs[siding] = !_spurs[siding]!;
    _audio.play(SoundCue.trainChug, volume: 0.75);
    _emit(
      TrainYardEffectEvent(
        type: TrainYardEffectType.switchPulled,
        position: TrainYardTuning.trackGraph.junctionPosition(siding),
        siding: siding,
        subdued: quietMode,
      ),
    );
    notifyListeners();
  }

  /// GO: tap the engine while stopped. Diverts at the first open spur,
  /// or loops the main line when every spur is closed.
  void go() {
    if (_disposed || _phase != TrainYardPhase.stopped) return;
    final int startIndex;
    if (_currentSiding != null) {
      // Auto-close the current siding's spur before scanning.
      _spurs[_currentSiding!] = false;
      startIndex = (_indexOf(_currentSiding!) + 1) % TrainSiding.values.length;
    } else {
      startIndex = _indexOf(_nextJunction!);
    }
    _destination = _firstOpenSpurFrom(startIndex);
    _phase = TrainYardPhase.looping;
    _paradeLegsCompleted = 0;
    if (_currentSiding != null) {
      _returningFromSiding = _currentSiding;
      _exitSiding = _currentSiding;
      _currentSiding = null;
    }
    if (_destination == null) {
      _loopNextJunction = TrainSiding.values[startIndex];
    }
    notifyListeners();
  }

  /// Stop on the main line, just before the next junction ahead.
  void stopOnMain() {
    if (_disposed || _phase != TrainYardPhase.looping || _destination != null) {
      return;
    }
    if (_mainStopTarget != null) return;
    // While returning from a spur, the next main-line position is the
    // junction we are heading back to, not the spur offset.
    final baseDistance = _returningFromSiding != null
        ? TrainYardTuning.trackGraph.junctionDistance(_returningFromSiding!)
        : _engineLocation.distance;
    _mainStopTarget = _nextStopJunctionAhead(baseDistance);
    notifyListeners();
  }

  /// Advances train motion, siding clues, cars, and steam puffs by [dt].
  void tick(double dt) {
    if (_disposed || dt <= 0 || isSleeping) return;
    _elapsedTime += dt;
    if (_engineBounceTimer > 0) {
      _engineBounceTimer = math.max(0, _engineBounceTimer - dt);
    }
    _tickSidings(dt);
    _tickCoupledCars(dt);
    _tickSteamPuffs(dt);
    if (_phase == TrainYardPhase.looping || _phase == TrainYardPhase.parade) {
      _advance(dt);
      _tickEngineSteam(dt);
      if (_phase == TrainYardPhase.parade) _tickParade(dt);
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

    if ((enginePosition - point).distance <= TrainYardTuning.engineHitRadius) {
      _tapEngine();
      return;
    }
    final carIndex = _nearestCarIndexWithinReach(point);
    if (carIndex != null) {
      _tapCoupledCar(carIndex);
      return;
    }
    final switchSiding = _nearestSwitchWithinReach(point);
    if (switchSiding != null) {
      pullSwitch(switchSiding); // inert while moving
      return;
    }
    final siding = _nearestSidingWithinReach(point);
    if (siding != null) {
      _tapSiding(siding);
      return;
    }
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

  // --- motion ---------------------------------------------------------------

  void _advance(double dt) {
    var remaining = currentTrainSpeed * dt;
    var guard = 0;
    while (remaining > 0 && guard++ < 8) {
      if (_returningFromSiding != null) {
        final siding = _returningFromSiding!;
        final offset = _engineLocation.distance;
        if (remaining >= offset) {
          remaining -= offset;
          _engineLocation = TrainTrackLocation.main(
            TrainYardTuning.trackGraph.junctionDistance(siding),
          );
          _returningFromSiding = null;
        } else {
          _engineLocation = TrainTrackLocation.spur(siding, offset - remaining);
          remaining = 0;
        }
        continue;
      }
      if (_mainStopTarget != null) {
        final target = _mainStopDistance(_mainStopTarget!);
        final delta = _forwardDistance(_engineLocation.distance, target);
        if (remaining >= delta) {
          _engineLocation = TrainTrackLocation.main(target);
          _nextJunction = _mainStopTarget;
          _mainStopTarget = null;
          _currentSiding = null;
          _phase = TrainYardPhase.stopped;
        } else {
          _engineLocation = TrainTrackLocation.main(
            TrainYardTuning.trackGraph.wrapMainDistance(
              _engineLocation.distance + remaining,
            ),
          );
        }
        remaining = 0;
        break;
      }
      if (!_engineLocation.isMain) {
        final siding = _engineLocation.siding!;
        final length = TrainYardTuning.trackGraph.spurLength(siding);
        final delta = length - _engineLocation.distance;
        if (remaining >= delta) {
          remaining -= delta;
          _engineLocation = TrainTrackLocation.spur(siding, length);
          _arrive(siding);
          remaining = 0;
        } else {
          _engineLocation = TrainTrackLocation.spur(
            siding,
            _engineLocation.distance + remaining,
          );
          remaining = 0;
        }
        break;
      }
      if (_destination == null) {
        _engineLocation = TrainTrackLocation.main(
          TrainYardTuning.trackGraph.wrapMainDistance(
            _engineLocation.distance + remaining,
          ),
        );
        _loopNextJunction = _nextJunctionAhead(_engineLocation.distance);
        remaining = 0;
        break;
      }
      final junction = TrainYardTuning.trackGraph.junctionDistance(
        _destination!,
      );
      final delta = _forwardDistance(_engineLocation.distance, junction);
      if (remaining < delta) {
        _engineLocation = TrainTrackLocation.main(
          TrainYardTuning.trackGraph.wrapMainDistance(
            _engineLocation.distance + remaining,
          ),
        );
        remaining = 0;
      } else {
        remaining -= delta;
        _engineLocation = TrainTrackLocation.spur(_destination!, 0);
        _exitSiding = null;
        // Loop continues on the spur.
      }
    }
  }

  void _arrive(TrainSiding siding) {
    final wasParade = _phase == TrainYardPhase.parade;
    _destination = null;
    _returningFromSiding = null;
    if (wasParade) {
      _paradeLegsRemaining -= 1;
      _paradeLegsCompleted += 1;
      _currentSiding = siding;
      if (_paradeLegsRemaining <= 0) {
        _finishParade();
      } else {
        // Departure: auto-close this siding's spur, force the next leg.
        _spurs[siding] = false;
        _destination = _nextSiding(siding);
        _returningFromSiding = siding;
        _exitSiding = siding;
      }
      return;
    }
    _phase = TrainYardPhase.stopped;
    _currentSiding = siding;
    _exitSiding = null;
    _nextJunction = null;
    _boardAt(siding);
    if (!_visitedOrder.contains(siding)) _visitedOrder.add(siding);
    if (_visitedOrder.length == TrainSiding.values.length) {
      _startParade();
    }
  }

  void _boardAt(TrainSiding siding) {
    final state = _sidings.firstWhere((s) => s.kind == siding);
    final animal = state.waitingAnimal;
    if (animal == null) return; // still counts as a Visit (caller handles)
    state.waitingAnimal = null;
    _audio.play(SoundCue.trainAnimalHop);
    _audio.play(_sidingCue(siding));
    _coupledCars.add(
      CoupledTrainCar(
        id: _nextEntityId++,
        animal: animal,
        boardOrigin: state.position.translate(0, -34),
        colorIndex: _coupledCars.length,
      ),
    );
    _emit(
      TrainYardEffectEvent(
        type: TrainYardEffectType.animalBoarded,
        position: state.position,
        animalKind: animal,
        siding: siding,
        subdued: quietMode,
      ),
    );
    _refillOne(siding);
  }

  void _startParade() {
    _phase = TrainYardPhase.parade;
    _paradeLegsCompleted = 0;
    _paradeBurstCooldown = 0.28;
    _paradeLegsRemaining = TrainSiding.values.length;
    // Departure: auto-close the starting siding's spur.
    _spurs[_currentSiding!] = false;
    _destination = _nextSiding(_currentSiding!);
    _returningFromSiding = _currentSiding;
    _exitSiding = _currentSiding;
    _audio.play(SoundCue.trainWhistle);
    if (!quietMode) {
      _audio.play(
        SoundCue.celebrationFanfare,
        intensity: SoundIntensity.loudAlert,
      );
    }
    _spawnPuffBurst(
      count: 5,
      spreadX: 48,
      stepY: 12.0,
      velocityXSpread: 60,
      velocityYBase: -72,
      velocityYSpread: 38,
      baseRadiusBase: 20,
      baseRadiusSpread: 10,
      lifetime: 1.5,
      rainbow: true,
    );
    _emit(
      TrainYardEffectEvent(
        type: TrainYardEffectType.paradeStart,
        position: enginePosition,
        subdued: quietMode,
      ),
    );
  }

  void _finishParade() {
    _exitSiding = null;
    _coupledCars.clear();
    _visitedOrder.clear();
    _refillAll();
    _phase = TrainYardPhase.stopped;
    _destination = null;
    _returningFromSiding = null;
    _paradeLegsRemaining = 0;
  }

  // --- animals ---------------------------------------------------------------

  void _initSidings() {
    _sidings.clear();
    for (var i = 0; i < TrainSiding.values.length; i++) {
      final siding = TrainSiding.values[i];
      _sidings.add(
        TrainSidingState(
          id: i,
          kind: siding,
          position: TrainYardTuning.trackGraph.spurStopPosition(siding),
          wavePhase: i * 1.45,
        ),
      );
    }
  }

  void _refillAll() {
    for (final siding in _sidings) {
      siding.waitingAnimal = null;
      siding.bounceTimer = 0;
    }
    final animals = List<TrainAnimalKind>.from(TrainAnimalKind.values)
      ..shuffle(_random);
    for (var i = 0; i < _sidings.length; i++) {
      _sidings[i].waitingAnimal = animals[i];
    }
  }

  void _refillOne(TrainSiding siding) {
    final waiting = {
      for (final s in _sidings)
        if (s.waitingAnimal != null) s.waitingAnimal!,
    };
    final riding = {for (final c in _coupledCars) c.animal};
    final unused = [
      for (final k in TrainAnimalKind.values)
        if (!waiting.contains(k) && !riding.contains(k)) k,
    ];
    final notWaiting = [
      for (final k in TrainAnimalKind.values)
        if (!waiting.contains(k)) k,
    ];
    final pool = unused.isNotEmpty
        ? unused
        : (notWaiting.isNotEmpty ? notWaiting : TrainAnimalKind.values);
    _sidings.firstWhere((s) => s.kind == siding).waitingAnimal =
        pool[_random.nextInt(pool.length)];
  }

  // --- taps ------------------------------------------------------------------

  void _tapEngine() {
    // Only GO (stopped) and stop (all-closed loop) are specified: taps
    // during a divert or Parade leg are inert.
    if (_phase == TrainYardPhase.parade ||
        (_phase == TrainYardPhase.looping && _destination != null)) {
      return;
    }
    _engineBounceTimer = TrainYardTuning.engineBounceSeconds;
    if (_phase == TrainYardPhase.stopped) {
      go();
    } else if (_phase == TrainYardPhase.looping) {
      stopOnMain();
    }
    _audio.play(SoundCue.trainWhistle);
    final stack = _spawnPuffBurst(
      count: 4,
      spreadX: 32,
      stepY: 14.0,
      velocityXSpread: 44,
      velocityYBase: -62,
      velocityYSpread: 34,
      baseRadiusBase: 18,
      baseRadiusSpread: 10,
      lifetime: 1.45,
      rainbow: false,
    );
    _emit(
      TrainYardEffectEvent(
        type: TrainYardEffectType.engineWhistle,
        position: stack,
        subdued: quietMode,
      ),
    );
    notifyListeners();
  }

  /// Spawns a fan of steam puffs above the smokestack; returns the stack tip.
  Offset _spawnPuffBurst({
    required int count,
    required double spreadX,
    required double stepY,
    required double velocityXSpread,
    required double velocityYBase,
    required double velocityYSpread,
    required double baseRadiusBase,
    required double baseRadiusSpread,
    required double lifetime,
    required bool rainbow,
  }) {
    final stack = TrainYardTuning.trackGraph.smokestackPosition(engineSample);
    for (var i = 0; i < count; i++) {
      _spawnSteamPuff(
        stack.translate((_random.nextDouble() - 0.5) * spreadX, -i * stepY),
        velocity: Offset(
          (_random.nextDouble() - 0.5) * velocityXSpread,
          velocityYBase - _random.nextDouble() * velocityYSpread,
        ),
        baseRadius: baseRadiusBase + _random.nextDouble() * baseRadiusSpread,
        lifetime: lifetime,
        rainbowTintIndex: rainbow ? i % 5 : null,
      );
    }
    return stack;
  }

  /// The cue for a siding: bell at station/tunnel, chug elsewhere.
  SoundCue _sidingCue(TrainSiding siding) =>
      siding == TrainSiding.station || siding == TrainSiding.tunnel
      ? SoundCue.trainBell
      : SoundCue.trainChug;

  void _tapCoupledCar(int index) {
    final car = _coupledCars[index];
    car.hopTimer = TrainYardTuning.carHopSeconds;
    car.hopCount += 1;
    _audio.play(SoundCue.trainAnimalHop);
    _emit(
      TrainYardEffectEvent(
        type: TrainYardEffectType.carHop,
        position: sampleForCar(index).position,
        animalKind: car.animal,
        subdued: quietMode,
      ),
    );
    notifyListeners();
  }

  void _tapSiding(TrainSidingState siding) {
    siding.bounceTimer = TrainYardTuning.sidingBounceSeconds;
    _audio.play(_sidingCue(siding.kind));
    if (siding.waitingAnimal != null) {
      // Waiting animals bounce/wave but never board on tap.
      _emit(
        TrainYardEffectEvent(
          type: TrainYardEffectType.sidingBounce,
          position: siding.position,
          animalKind: siding.waitingAnimal,
          siding: siding.kind,
          subdued: quietMode,
        ),
      );
    } else {
      for (var i = 0; i < 2; i++) {
        _spawnSteamPuff(
          siding.position.translate((i - 0.5) * 44, -44 - i * 10.0),
          velocity: const Offset(0, -42),
          baseRadius: 15 + _random.nextDouble() * 7,
          lifetime: 1.1,
        );
      }
      _emit(
        TrainYardEffectEvent(
          type: TrainYardEffectType.sidingRustle,
          position: siding.position,
          siding: siding.kind,
          subdued: quietMode,
        ),
      );
    }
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

  // --- helpers -----------------------------------------------------------------

  int _indexOf(TrainSiding s) => TrainSiding.values.indexOf(s);

  TrainSiding _nextSiding(TrainSiding s) =>
      TrainSiding.values[(_indexOf(s) + 1) % TrainSiding.values.length];

  TrainSiding? _firstOpenSpurFrom(int startIndex) {
    for (var step = 0; step < TrainSiding.values.length; step++) {
      final candidate =
          TrainSiding.values[(startIndex + step) % TrainSiding.values.length];
      if (_spurs[candidate]!) return candidate;
    }
    return null;
  }

  double _forwardDistance(double from, double to) {
    final d = (to - from) % TrainYardTuning.trackGraph.perimeter;
    return d < 0 ? d + TrainYardTuning.trackGraph.perimeter : d;
  }

  double _mainStopDistance(TrainSiding siding) =>
      TrainYardTuning.trackGraph.wrapMainDistance(
        TrainYardTuning.trackGraph.junctionDistance(siding) -
            TrainYardTuning.mainStopMargin,
      );

  /// The junction whose [targetDistance] point is nearest ahead of
  /// [distance] (forward arc length >= [minForward]). Enum order is not arc
  /// order, so scanning in enum order would pick a junction just behind the
  /// train as "next". With [minForward] 0, a junction exactly under the
  /// engine counts as next (inclusive GO scan).
  TrainSiding _nearestJunctionAhead(
    double distance, {
    required double Function(TrainSiding) targetDistance,
    required double minForward,
  }) {
    TrainSiding? best;
    var bestForward = double.infinity;
    for (final siding in TrainSiding.values) {
      final forward = _forwardDistance(distance, targetDistance(siding));
      if (forward >= minForward && forward < bestForward) {
        best = siding;
        bestForward = forward;
      }
    }
    return best ?? TrainSiding.values.first;
  }

  /// The junction nearest ahead of [distance], inclusively.
  TrainSiding _nextJunctionAhead(double distance) => _nearestJunctionAhead(
    distance,
    targetDistance: TrainYardTuning.trackGraph.junctionDistance,
    minForward: 0,
  );

  /// The junction whose main-stop point is nearest ahead of [distance].
  TrainSiding _nextStopJunctionAhead(double distance) => _nearestJunctionAhead(
    distance,
    targetDistance: _mainStopDistance,
    minForward: 1.0,
  );

  /// The nearest candidate whose [position] is within [radius] of [point],
  /// or `null`.
  T? _nearestWithinReach<T>(
    Iterable<T> candidates,
    Offset Function(T) position,
    double radius,
    Offset point,
  ) {
    T? best;
    var bestDist = double.infinity;
    for (final candidate in candidates) {
      final dist = (position(candidate) - point).distance;
      if (dist <= radius && dist < bestDist) {
        best = candidate;
        bestDist = dist;
      }
    }
    return best;
  }

  TrainSiding? _nearestSwitchWithinReach(Offset point) => _nearestWithinReach(
    TrainSiding.values,
    TrainYardTuning.trackGraph.junctionPosition,
    TrainYardTuning.switchHitRadius,
    point,
  );

  TrainSidingState? _nearestSidingWithinReach(Offset point) =>
      _nearestWithinReach(
        _sidings,
        (siding) => siding.position,
        TrainYardTuning.sidingHitRadius,
        point,
      );

  int? _nearestCarIndexWithinReach(Offset point) => _nearestWithinReach(
    List<int>.generate(_coupledCars.length, (i) => i),
    (i) => sampleForCar(i).position,
    TrainYardTuning.carHitRadius,
    point,
  );

  void _tickSidings(double dt) {
    for (final siding in _sidings) {
      siding.wavePhase += dt * 2.5;
      if (siding.bounceTimer > 0) {
        siding.bounceTimer = math.max(0, siding.bounceTimer - dt);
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
    final interval = _phase == TrainYardPhase.parade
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

  void _tickParade(double dt) {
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
      // Park where we are: a main-line train stays put; a train mid-spur
      // (diverting, returning, or on a Parade leg) parks on the main line
      // just before its spur's junction, matching main-stop semantics.
      // Clear cars and waiting animals, reset visited, keep spur settings.
      _phase = TrainYardPhase.windDown;
      _steamPuffs.clear();
      _coupledCars.clear();
      _visitedOrder.clear();
      _destination = null;
      _mainStopTarget = null;
      _returningFromSiding = null;
      _exitSiding = null;
      _paradeLegsRemaining = 0;
      _paradeLegsCompleted = 0;
      if (_engineLocation.isMain) {
        _nextJunction = _nextJunctionAhead(_engineLocation.distance);
        _currentSiding = null;
      } else if (_engineLocation.distance >=
          TrainYardTuning.trackGraph.spurLength(_engineLocation.siding!)) {
        _currentSiding = _engineLocation.siding;
      } else {
        final spurSiding = _engineLocation.siding!;
        _engineLocation = TrainTrackLocation.main(
          _mainStopDistance(spurSiding),
        );
        _currentSiding = null;
        _nextJunction = spurSiding;
      }
      _engineBounceTimer = 0;
      for (final siding in _sidings) {
        siding.waitingAnimal = null;
        siding.bounceTimer = 0;
      }
      _nextSleepCueIsChime = false;
      notifyListeners();
    } else {
      _phase = TrainYardPhase.stopped;
      _destination = null;
      _mainStopTarget = null;
      _returningFromSiding = null;
      _exitSiding = null;
      if (_engineLocation.isMain) {
        _nextJunction = _nextJunctionAhead(_engineLocation.distance);
        _currentSiding = null;
      } else {
        _currentSiding = _engineLocation.siding;
        _nextJunction = null;
      }
      _refillAll(); // cars stay cleared, spurs stay as parked
      notifyListeners();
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
