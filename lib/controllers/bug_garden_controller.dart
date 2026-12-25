import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/bug_garden_tuning.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';

/// Distinct storybook bug species scurrying and fluttering across Bug Garden.
enum GardenBugKind {
  /// Cheerful red-spotted ladybug — 1 touch pops into a berry-red pastel splat.
  ladybug,

  /// Zippy bumblebee flying in gentle waves — 1 touch pops into a honey splat.
  bee,

  /// Friendly mint caterpillar crawling lower paths — 1 touch pops into lime jelly.
  caterpillar,

  /// Big chunky blue beetle — 3 touches (2 bonks + huge rainbow splat pop!).
  beetle,

  /// Speedy tiny chestnut ants that often march in a 3-ant mini-parade.
  ant,

  /// Gentle lavender butterfly — tapping emits rainbow stardust instead of splat.
  butterfly,
}

/// Rare surprise power-ups that drift across the garden. Tapping either one
/// triggers a big friendly explosion that clears every bug with a celebration.
enum GardenPowerUpKind {
  /// Friendly cartoon bomb — tapping explodes and clears all bugs.
  bomb,

  /// Cheerful heart — tapping bursts and clears all bugs.
  heart,
}

/// Visual effect events emitted by [BugGardenController] for the Flame canvas.
enum BugGardenEffectType {
  /// A bug popped into a colorful pastel paint/pollen/jelly splat.
  bugSplat,

  /// The big blue beetle took a non-final shell bonk.
  beetleBonk,

  /// A fluttering butterfly burst into magical rainbow stardust.
  butterflyStardust,

  /// A hiding garden leaf shook and scattered new bugs.
  leafShake,

  /// An existing floor splat squished and wiggled on tap.
  splatSquish,

  /// A bare-grass tap puffed dandelion fluff and clover petals.
  grassPuff,

  /// Every 8 bugs popped launches a Rainbow Firefly & Butterfly Celebration.
  gardenPartyCelebration,

  /// Rising sleepy Zzz particles during Wind-Down.
  sleepyZzz,

  /// A tapped bomb or heart exploded and cleared every bug with celebration.
  powerUpExplosion,
}

/// Transient visual effect event emitted by [BugGardenController].
class BugGardenEffectEvent {
  /// Creates an effect event at [position].
  const BugGardenEffectEvent({
    required this.type,
    required this.position,
    this.bugKind,
    this.powerUpKind,
    this.splatColor,
    this.isBig = false,
    this.subdued = false,
  });

  /// Kind of visual effect to render on the Flame canvas.
  final BugGardenEffectType type;

  /// Origin coordinate in virtual stage units.
  final Offset position;

  /// Optional bug species associated with this effect.
  final GardenBugKind? bugKind;

  /// Optional surprise power-up kind associated with this effect.
  final GardenPowerUpKind? powerUpKind;

  /// Optional pastel splat or stardust color for particles.
  final Color? splatColor;

  /// Whether this event belongs to the chunky big blue beetle.
  final bool isBig;

  /// Whether Quiet Mode asks the canvas to soften celebration sparkles.
  final bool subdued;
}

/// One of the three interactive hiding garden leaves around the meadow.
class BugLeafSpot {
  /// Creates an interactive leaf spot grounded at [position].
  BugLeafSpot({
    required this.id,
    required this.position,
    required this.restAngle,
    required this.wigglePhase,
    required this.nextWiggleIn,
  });

  /// Stable index (`0..2`) of this hiding leaf.
  final int id;

  /// Center coordinate in virtual stage units.
  final Offset position;

  /// Resting rotation angle in radians.
  final double restAngle;

  /// Continuous phase for gentle leaf breath/sway.
  double wigglePhase;

  /// Seconds until the next playful hint wiggle inviting a tap.
  double nextWiggleIn;

  /// Remaining seconds of an active idle hint wiggle.
  double hintWiggleTimer = 0;

  /// Remaining seconds of an active tap-to-shake bounce animation.
  double shakeTimer = 0;
}

/// One active bug scurrying, crawling, or fluttering across the Bug Garden.
class GardenBug {
  /// Creates a garden bug of [kind] starting at [position].
  GardenBug({
    required this.id,
    required this.kind,
    required this.position,
    required this.baseY,
    required this.speed,
    required this.direction,
    required this.animPhase,
    required this.waveAmplitude,
    required this.waveFrequency,
    required this.touchesToPop,
    required this.lifetimeRemaining,
    this.paradeGroupId,
    this.scatterVelocity = Offset.zero,
  });

  /// Unique id within this session.
  final int id;

  /// Species determining movement, visual appearance, and pop reward.
  final GardenBugKind kind;

  /// Current center coordinate in virtual stage units.
  Offset position;

  /// Baseline vertical lane coordinate for wavy flight/crawl paths.
  double baseY;

  /// Horizontal cruise speed in stage units per second.
  final double speed;

  /// Horizontal travel direction (`1.0` moving right, `-1.0` moving left).
  double direction;

  /// Continuous animation phase for leg waddle, wing flap, or wave motion.
  double animPhase;

  /// Vertical sine-wave amplitude in stage units.
  final double waveAmplitude;

  /// Vertical sine-wave angular frequency in radians per second.
  final double waveFrequency;

  /// Total touches needed to pop this bug (`3` for beetle, `1` for others).
  final int touchesToPop;

  /// Optional shared id linking ants spawned in the same 3-ant mini-parade.
  final int? paradeGroupId;

  /// Seconds remaining before this bug happily exits off-screen.
  double lifetimeRemaining;

  /// Short-lived burst velocity applied when scattered from under a leaf.
  Offset scatterVelocity;

  /// Touches taken so far (relevant for the 3-touch blue beetle).
  int touchesTaken = 0;

  /// Remaining seconds of shell-bonk bounce/wiggle animation.
  double bonkTimer = 0;

  /// Whether this bug is the chunky 3-touch blue beetle boss bug.
  bool get isBigBeetle => kind == GardenBugKind.beetle;

  /// Whether one more touch pops this bug.
  bool get isOnLastTouch => touchesTaken >= touchesToPop - 1;

  /// Horizontal facing direction (`true` faces right).
  bool get facingRight => direction >= 0;

  /// Toddler-generous hit radius in stage units.
  double get reach => isBigBeetle
      ? BugGardenTuning.bigBeetleHitRadius
      : BugGardenTuning.bugHitRadius;
}

/// One rare surprise power-up (bomb or heart) drifting across the garden.
class GardenPowerUp {
  /// Creates a power-up of [kind] starting at [position].
  GardenPowerUp({
    required this.id,
    required this.kind,
    required this.position,
    required this.baseY,
    required this.speed,
    required this.direction,
    required this.animPhase,
    required this.waveAmplitude,
    required this.waveFrequency,
    required this.lifetimeRemaining,
  });

  /// Unique id within this session.
  final int id;

  /// Whether this is a friendly bomb or a cheerful heart.
  final GardenPowerUpKind kind;

  /// Current center coordinate in virtual stage units.
  Offset position;

  /// Baseline vertical lane coordinate for the gentle wave path.
  double baseY;

  /// Horizontal drift speed in stage units per second.
  final double speed;

  /// Horizontal travel direction (`1.0` moving right, `-1.0` moving left).
  double direction;

  /// Continuous animation phase for pulsing and wave motion.
  double animPhase;

  /// Vertical sine-wave amplitude in stage units.
  final double waveAmplitude;

  /// Vertical sine-wave angular frequency in radians per second.
  final double waveFrequency;

  /// Seconds remaining before this power-up happily exits off-screen.
  double lifetimeRemaining;

  /// Toddler-generous hit radius in stage units.
  double get reach => BugGardenTuning.powerUpHitRadius;
}

/// A colorful pastel watercolor-jelly splat left on the garden floor.
class GardenSplat {
  /// Creates a splat puddle at [position].
  GardenSplat({
    required this.id,
    required this.position,
    required this.color,
    required this.radius,
    required this.seed,
    required this.lifetimeSeconds,
    this.isBig = false,
    this.isRainbow = false,
  });

  /// Unique id within this session.
  final int id;

  /// Center coordinate in virtual stage units.
  final Offset position;

  /// Primary pastel watercolor color of the splat puddle.
  final Color color;

  /// Base puddle radius in stage units.
  final double radius;

  /// Deterministic seed shaping organic puddle lobes and satellite drops.
  final int seed;

  /// Total lifespan in seconds before the splat fully fades away.
  final double lifetimeSeconds;

  /// Whether this is a huge beetle splat.
  final bool isBig;

  /// Whether this splat includes joyful rainbow droplet accents.
  final bool isRainbow;

  /// Elapsed age in seconds.
  double ageSeconds = 0;

  /// Remaining seconds of playful squish-wiggle after being tapped.
  double squishTimer = 0;

  /// Number of times the child has playfully squished this splat.
  int squishCount = 0;

  /// Current opacity (`1.0` fresh, softly fading to `0.0` at end of life).
  double get opacity {
    final remaining = lifetimeSeconds - ageSeconds;
    if (remaining <= 0) return 0;
    if (remaining >= BugGardenTuning.splatFadeOutSeconds) return 1;
    return (remaining / BugGardenTuning.splatFadeOutSeconds).clamp(0.0, 1.0);
  }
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

/// Pure-Dart controller for the Bug Garden smash-and-splat World.
class BugGardenController extends ChangeNotifier {
  /// Creates a Bug Garden controller backed by [audio], [clock], and
  /// [parentSettings].
  BugGardenController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    math.Random? random,
    this.viewportSize = defaultViewportSize,
  }) : _parentSettings = parentSettings,
       _random = random ?? math.Random(),
       _wasSleeping = parentSettings.windDownActive {
    _parentSettings.addListener(_handleParentSettingsChanged);
    _initLeaves();
    if (!_wasSleeping) {
      _seedInitialBugs(notify: false);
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

  /// Returns the cheerful splat color left by a detonated power-up of [kind].
  static Color powerUpSplatColorFor(GardenPowerUpKind kind) => switch (kind) {
    GardenPowerUpKind.bomb => const Color(0xFFFF8F3A),
    GardenPowerUpKind.heart => const Color(0xFFFF6B9D),
  };

  /// Returns the cheerful storybook pastel splat/sparkle color for [kind].
  static Color splatColorFor(GardenBugKind kind) => switch (kind) {
    GardenBugKind.ladybug => const Color(0xFFFF6B7A),
    GardenBugKind.bee => const Color(0xFFFFCA3A),
    GardenBugKind.caterpillar => const Color(0xFF7BE495),
    GardenBugKind.beetle => const Color(0xFF4FC3F7),
    GardenBugKind.ant => const Color(0xFFD48C59),
    GardenBugKind.butterfly => const Color(0xFFC084FC),
  };

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  /// Virtual stage dimensions.
  final Size viewportSize;

  final StreamController<BugGardenEffectEvent> _effectsController =
      StreamController<BugGardenEffectEvent>.broadcast(sync: true);

  final List<BugLeafSpot> _leaves = [];
  final List<GardenBug> _bugs = [];
  final List<GardenSplat> _splats = [];
  final List<GardenPowerUp> _powerUps = [];

  final Map<int, Offset> _pointers = {};
  final Map<int, Offset> _landingPoints = {};
  final Map<int, Set<int>> _dragContactBugIds = {};
  final Map<int, Set<int>> _dragContactPowerUpIds = {};

  int _nextEntityId = 1;
  int _nextParadeGroupId = 1;
  int _poppedInWave = 0;
  int _totalPopped = 0;
  int _completedWaves = 0;
  double _autoSpawnClock = 0;
  double _nextPowerUpIn = BugGardenTuning.powerUpFirstSpawnMinSeconds;
  DateTime? _lastBareGrassAudioAt;
  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;
  bool _disposed = false;

  /// The three interactive hiding garden leaves on stage.
  List<BugLeafSpot> get leaves => List.unmodifiable(_leaves);

  /// Active bugs currently scurrying, crawling, or fluttering on stage.
  List<GardenBug> get bugs => List.unmodifiable(_bugs);

  /// Active pastel watercolor splat puddles on the garden floor.
  List<GardenSplat> get splats => List.unmodifiable(_splats);

  /// Surprise power-ups (bombs / hearts) currently drifting on stage.
  List<GardenPowerUp> get powerUps => List.unmodifiable(_powerUps);

  /// Bugs popped in the current wave toward [BugGardenTuning.waveTarget].
  int get poppedInWave => _poppedInWave;

  /// Total bugs popped during this garden visit.
  int get totalPopped => _totalPopped;

  /// Number of Garden Party Celebration waves completed in this visit.
  int get completedWaves => _completedWaves;

  /// Whether Wind-Down sleep mode is active.
  bool get isSleeping => _parentSettings.windDownActive;

  /// Whether Quiet Mode is active.
  bool get quietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects.
  Stream<BugGardenEffectEvent> get effects => _effectsController.stream;

  /// Advances leaves, bugs, auto-spawning, and splat fading by [dt] seconds.
  void tick(double dt) {
    if (_disposed || dt <= 0 || isSleeping) return;

    _tickLeaves(dt);
    _tickBugs(dt);
    _tickPowerUps(dt);
    _tickSplats(dt);
    _tickAutoSpawn(dt);

    notifyListeners();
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
    _dragContactBugIds[pointer] = {};
    _dragContactPowerUpIds[pointer] = {};

    // 1. Surprise power-ups within toddler reach (top priority — tap for a
    //    big friendly explosion that clears every bug with celebration).
    final powerUp = _nearestPowerUpWithinReach(point);
    if (powerUp != null) {
      _dragContactPowerUpIds[pointer]!.add(powerUp.id);
      _detonatePowerUp(powerUp);
      return;
    }

    // 2. Bugs within toddler reach (top priority for joyful smashing).
    final bug = _nearestBugWithinReach(point);
    if (bug != null) {
      _dragContactBugIds[pointer]!.add(bug.id);
      _hitBug(bug);
      return;
    }

    // 3. Interactive hiding garden leaves (shake to scatter 2-3 new bugs!).
    final leaf = _nearestLeafWithinReach(point);
    if (leaf != null) {
      _shakeLeaf(leaf);
      return;
    }

    // 4. Existing watercolor splats (squish-wiggle playfully!).
    final splat = _nearestSplatWithinReach(point);
    if (splat != null) {
      _squishSplat(splat);
      return;
    }

    // 5. Bare meadow grass (gentle dandelion & clover puff — no dead taps).
    _puffBareGrass(point);
  }

  /// Handles a pointer dragging/swiping across the garden at [point].
  void handlePointerMove(int pointer, Offset point) {
    if (_disposed || isSleeping) return;
    final previous = _pointers[pointer];
    if (previous == null) return;

    final landingPoint = _landingPoints[pointer];
    if (landingPoint != null) {
      if ((point - landingPoint).distance < BugGardenTuning.dragSlop) return;
      _landingPoints.remove(pointer);
    }
    _pointers[pointer] = point;

    // Power-ups first: a swipe through a bomb or heart detonates it and
    // clears every bug before any individual bug hit can register.
    final crossedPowerUps = [
      for (final powerUp in _powerUps)
        if (_isPowerUpOnScreen(powerUp) &&
            _distanceToSegment(powerUp.position, previous, point) <=
                powerUp.reach)
          powerUp,
    ];
    final alreadyContactedPowerUps = _dragContactPowerUpIds.putIfAbsent(
      pointer,
      () => {},
    );
    final newlyCrossedPowerUps = [
      for (final powerUp in crossedPowerUps)
        if (!alreadyContactedPowerUps.contains(powerUp.id)) powerUp,
    ];
    if (newlyCrossedPowerUps.isNotEmpty) {
      _detonatePowerUp(newlyCrossedPowerUps.first);
      return;
    }

    final crossed = [
      for (final bug in _bugs)
        if (_distanceToSegment(bug.position, previous, point) <= bug.reach) bug,
    ];
    final alreadyContacted = _dragContactBugIds.putIfAbsent(pointer, () => {});
    final newlyCrossed = [
      for (final bug in crossed)
        if (!alreadyContacted.contains(bug.id)) bug,
    ];

    for (final bug in newlyCrossed) {
      if (_bugs.contains(bug)) {
        _hitBug(bug);
      }
    }

    // Track only bugs still under the finger at [point] so leaving a beetle's
    // reach immediately allows the next swipe-back pass to register a hit.
    _dragContactBugIds[pointer] = {
      for (final bug in _bugs)
        if ((bug.position - point).distance <= bug.reach) bug.id,
    };
  }

  /// Handles a pointer lifting or cancelling.
  void handlePointerEnd(int pointer) {
    _pointers.remove(pointer);
    _landingPoints.remove(pointer);
    _dragContactBugIds.remove(pointer);
    _dragContactPowerUpIds.remove(pointer);
  }

  /// Spawns a specific bug at [position] for deterministic tests.
  @visibleForTesting
  GardenBug spawnBugForTest({
    required GardenBugKind kind,
    required Offset position,
    double direction = 1.0,
  }) {
    final bug = _buildBug(
      kind: kind,
      position: position,
      direction: direction,
    );
    _bugs.add(bug);
    notifyListeners();
    return bug;
  }

  /// Spawns a 3-ant marching parade starting at [leadPosition] for tests.
  @visibleForTesting
  List<GardenBug> spawnAntParadeForTest({
    required Offset leadPosition,
    double direction = 1.0,
  }) {
    final parade = _spawnAntParade(
      leadX: leadPosition.dx,
      laneY: leadPosition.dy,
      direction: direction,
    );
    notifyListeners();
    return parade;
  }

  /// Spawns a surprise power-up at [position] for deterministic tests.
  @visibleForTesting
  GardenPowerUp spawnPowerUpForTest({
    required GardenPowerUpKind kind,
    required Offset position,
    double direction = 1.0,
  }) {
    return _addPowerUp(kind: kind, position: position, direction: direction);
  }

  void _initLeaves() {
    _leaves.clear();
    for (var i = 0; i < BugGardenTuning.leafPositions.length; i++) {
      _leaves.add(
        BugLeafSpot(
          id: i,
          position: BugGardenTuning.leafPositions[i],
          restAngle: BugGardenTuning.leafRestAngles[i],
          wigglePhase: i * 1.4,
          nextWiggleIn: 1.0 + i * 1.1,
        ),
      );
    }
  }

  void _seedInitialBugs({required bool notify}) {
    _bugs.clear();
    // Start with 5 lively, varied bugs already cruising across the sunlit meadow.
    const initialKinds = [
      GardenBugKind.ladybug,
      GardenBugKind.bee,
      GardenBugKind.caterpillar,
      GardenBugKind.beetle,
      GardenBugKind.butterfly,
    ];
    for (var i = 0; i < initialKinds.length; i++) {
      final kind = initialKinds[i];
      final x = 280 + i * 195 + (_random.nextDouble() - 0.5) * 60;
      final y = _laneYForKind(kind);
      final direction = i.isEven ? 1.0 : -1.0;
      _bugs.add(
        _buildBug(
          kind: kind,
          position: Offset(x.clamp(220, viewportSize.width - 220), y),
          direction: direction,
        ),
      );
    }
    _autoSpawnClock = 0;
    _scheduleFirstPowerUp();
    if (notify) {
      notifyListeners();
    }
  }

  void _tickLeaves(double dt) {
    for (final leaf in _leaves) {
      leaf.wigglePhase += dt * 1.8;
      if (leaf.shakeTimer > 0) {
        leaf.shakeTimer = math.max(0, leaf.shakeTimer - dt);
      }
      if (leaf.hintWiggleTimer > 0) {
        leaf.hintWiggleTimer = math.max(0, leaf.hintWiggleTimer - dt);
      } else {
        leaf.nextWiggleIn -= dt;
        if (leaf.nextWiggleIn <= 0) {
          leaf.hintWiggleTimer = BugGardenTuning.leafHintWiggleSeconds;
          leaf.nextWiggleIn =
              BugGardenTuning.leafWiggleIntervalSeconds +
              _random.nextDouble() * 2.2;
        }
      }
    }
  }

  void _tickBugs(double dt) {
    final expired = <GardenBug>[];
    for (final bug in _bugs) {
      bug.animPhase += dt * _animSpeedFor(bug.kind);
      bug.lifetimeRemaining -= dt;
      if (bug.bonkTimer > 0) {
        bug.bonkTimer = math.max(0, bug.bonkTimer - dt);
      }

      // Apply decaying scatter impulse when bursting out from a tapped leaf.
      if (bug.scatterVelocity.distanceSquared > 4) {
        bug.position += bug.scatterVelocity * dt;
        bug.baseY = bug.position.dy.clamp(
          BugGardenTuning.minBugY,
          BugGardenTuning.maxBugY,
        );
        final damping = math.exp(-4.2 * dt);
        bug.scatterVelocity = bug.scatterVelocity * damping;
      } else {
        bug.scatterVelocity = Offset.zero;
        final nextX = bug.position.dx + bug.direction * bug.speed * dt;
        final waveOffset =
            math.sin(bug.animPhase * bug.waveFrequency) * bug.waveAmplitude;
        final nextY = (bug.baseY + waveOffset).clamp(
          BugGardenTuning.minBugY,
          BugGardenTuning.maxBugY,
        );
        bug.position = Offset(nextX, nextY);
      }

      // Gently turn around while still active, or wander off-screen once expired.
      if (bug.lifetimeRemaining > 0) {
        if (bug.direction > 0 && bug.position.dx >= viewportSize.width - 70) {
          bug.direction = -1.0;
        } else if (bug.direction < 0 && bug.position.dx <= 70) {
          bug.direction = 1.0;
        }
      } else {
        if (bug.position.dx < -140 ||
            bug.position.dx > viewportSize.width + 140) {
          expired.add(bug);
        }
      }
    }
    for (final bug in expired) {
      _bugs.remove(bug);
    }
  }

  void _tickPowerUps(double dt) {
    final expired = <GardenPowerUp>[];
    for (final powerUp in _powerUps) {
      powerUp.animPhase +=
          dt * (powerUp.kind == GardenPowerUpKind.bomb ? 4.5 : 5.8);
      powerUp.lifetimeRemaining -= dt;
      final nextX = powerUp.position.dx + powerUp.direction * powerUp.speed * dt;
      final waveOffset =
          math.sin(powerUp.animPhase * powerUp.waveFrequency) *
          powerUp.waveAmplitude;
      final nextY = (powerUp.baseY + waveOffset).clamp(
        BugGardenTuning.minBugY,
        BugGardenTuning.maxBugY,
      );
      powerUp.position = Offset(nextX, nextY);

      if (powerUp.lifetimeRemaining > 0) {
        if (powerUp.direction > 0 &&
            powerUp.position.dx >= viewportSize.width - 70) {
          powerUp.direction = -1.0;
        } else if (powerUp.direction < 0 && powerUp.position.dx <= 70) {
          powerUp.direction = 1.0;
        }
      } else {
        // Lifetime over: head for the nearest edge so it wanders off
        // promptly instead of coasting across the whole stage.
        powerUp.direction =
            powerUp.position.dx < viewportSize.width / 2 ? -1.0 : 1.0;
        if (powerUp.position.dx < -140 ||
            powerUp.position.dx > viewportSize.width + 140) {
          expired.add(powerUp);
        }
      }
    }
    for (final powerUp in expired) {
      _powerUps.remove(powerUp);
    }

    // Occasionally surprise the child with one drifting bomb or heart.
    // The countdown runs even while one is active, so the next spawn lands
    // 16–26s after the previous one as soon as the stage is free.
    _nextPowerUpIn -= dt;
    if (_powerUps.length >= BugGardenTuning.maxActivePowerUps ||
        _nextPowerUpIn > 0) {
      return;
    }
    final fromLeft = _random.nextBool();
    _addPowerUp(
      kind: _random.nextBool()
          ? GardenPowerUpKind.bomb
          : GardenPowerUpKind.heart,
      position: Offset(
        fromLeft ? -48.0 : viewportSize.width + 48.0,
        280 + _random.nextDouble() * 480,
      ),
      direction: fromLeft ? 1.0 : -1.0,
    );
  }

  GardenPowerUp _addPowerUp({
    required GardenPowerUpKind kind,
    required Offset position,
    required double direction,
  }) {
    final powerUp = GardenPowerUp(
      id: _nextEntityId++,
      kind: kind,
      position: position,
      baseY: position.dy.clamp(
        BugGardenTuning.minBugY,
        BugGardenTuning.maxBugY,
      ),
      // Fast enough to reach a bounce edge (1,344 units) within the
      // 14s lifetime, so it turns around before wandering off.
      speed: kind == GardenPowerUpKind.bomb
          ? 102 + _random.nextDouble() * 14
          : 116 + _random.nextDouble() * 14,
      direction: direction,
      animPhase: _random.nextDouble() * math.pi * 2,
      waveAmplitude: kind == GardenPowerUpKind.bomb ? 18.0 : 38.0,
      waveFrequency: kind == GardenPowerUpKind.bomb ? 0.5 : 0.7,
      lifetimeRemaining: BugGardenTuning.powerUpLifetimeSeconds,
    );
    _powerUps.add(powerUp);
    _scheduleNextPowerUp();
    notifyListeners();
    return powerUp;
  }

  void _scheduleFirstPowerUp() {
    _nextPowerUpIn = BugGardenTuning.powerUpFirstSpawnMinSeconds +
        _random.nextDouble() *
            (BugGardenTuning.powerUpFirstSpawnMaxSeconds -
                BugGardenTuning.powerUpFirstSpawnMinSeconds);
  }

  void _scheduleNextPowerUp() {
    _nextPowerUpIn = BugGardenTuning.powerUpRespawnMinSeconds +
        _random.nextDouble() *
            (BugGardenTuning.powerUpRespawnMaxSeconds -
                BugGardenTuning.powerUpRespawnMinSeconds);
  }

  void _tickSplats(double dt) {
    for (final splat in _splats) {
      splat.ageSeconds += dt;
      if (splat.squishTimer > 0) {
        splat.squishTimer = math.max(0, splat.squishTimer - dt);
      }
    }
    _splats.removeWhere((splat) => splat.ageSeconds >= splat.lifetimeSeconds);
  }

  void _tickAutoSpawn(double dt) {
    // Keep 4–6 lively bugs on stage at all times.
    while (_bugs.length < BugGardenTuning.minActiveBugs) {
      _spawnPacedBugOrParade();
    }

    if (_bugs.length >= BugGardenTuning.targetActiveBugs) {
      _autoSpawnClock = 0;
      return;
    }

    _autoSpawnClock += dt;
    if (_autoSpawnClock >= BugGardenTuning.autoSpawnIntervalSeconds) {
      _autoSpawnClock = 0;
      _spawnPacedBugOrParade();
    }
  }

  void _spawnPacedBugOrParade() {
    if (_bugs.length >= BugGardenTuning.maxActiveBugs) return;
    final kind = _pickNextBugKind();
    final fromLeft = _random.nextBool();
    final direction = fromLeft ? 1.0 : -1.0;
    final edgeX = fromLeft ? -48.0 : viewportSize.width + 48.0;

    if (kind == GardenBugKind.ant &&
        _bugs.length + BugGardenTuning.antParadeCount <=
            BugGardenTuning.maxActiveBugs) {
      _spawnAntParade(
        leadX: edgeX,
        laneY: _laneYForKind(GardenBugKind.ant),
        direction: direction,
      );
      return;
    }

    _bugs.add(
      _buildBug(
        kind: kind,
        position: Offset(edgeX, _laneYForKind(kind)),
        direction: direction,
      ),
    );
  }

  GardenBugKind _pickNextBugKind() {
    final hasBeetle = _bugs.any((b) => b.kind == GardenBugKind.beetle);
    final hasButterfly = _bugs.any((b) => b.kind == GardenBugKind.butterfly);
    final roll = _random.nextDouble();
    if (!hasBeetle && roll < 0.16) return GardenBugKind.beetle;
    if (!hasButterfly && roll < 0.30) return GardenBugKind.butterfly;
    if (roll < 0.48) return GardenBugKind.ant;
    if (roll < 0.68) return GardenBugKind.ladybug;
    if (roll < 0.84) return GardenBugKind.bee;
    return GardenBugKind.caterpillar;
  }

  List<GardenBug> _spawnAntParade({
    required double leadX,
    required double laneY,
    required double direction,
  }) {
    final groupId = _nextParadeGroupId++;
    final parade = <GardenBug>[];
    for (var i = 0; i < BugGardenTuning.antParadeCount; i++) {
      final antX = leadX - direction * i * BugGardenTuning.antParadeSpacing;
      final ant = _buildBug(
        kind: GardenBugKind.ant,
        position: Offset(antX, laneY),
        direction: direction,
        paradeGroupId: groupId,
      );
      _bugs.add(ant);
      parade.add(ant);
    }
    return parade;
  }

  GardenBug _buildBug({
    required GardenBugKind kind,
    required Offset position,
    required double direction,
    int? paradeGroupId,
    Offset scatterVelocity = Offset.zero,
  }) {
    final speed = switch (kind) {
      GardenBugKind.ladybug => 122 + _random.nextDouble() * 28,
      GardenBugKind.bee => 150 + _random.nextDouble() * 32,
      GardenBugKind.caterpillar => 82 + _random.nextDouble() * 22,
      GardenBugKind.beetle => 74 + _random.nextDouble() * 18,
      GardenBugKind.ant => 166 + _random.nextDouble() * 24,
      GardenBugKind.butterfly => 98 + _random.nextDouble() * 26,
    };
    final waveAmplitude = switch (kind) {
      GardenBugKind.ladybug => 12.0,
      GardenBugKind.bee => 44.0,
      GardenBugKind.caterpillar => 6.0,
      GardenBugKind.beetle => 8.0,
      GardenBugKind.ant => 4.0,
      GardenBugKind.butterfly => 52.0,
    };
    final waveFrequency = switch (kind) {
      GardenBugKind.ladybug => 0.45,
      GardenBugKind.bee => 0.85,
      GardenBugKind.caterpillar => 0.35,
      GardenBugKind.beetle => 0.3,
      GardenBugKind.ant => 0.5,
      GardenBugKind.butterfly => 0.65,
    };
    final touchesToPop = kind == GardenBugKind.beetle
        ? BugGardenTuning.beetleTouchesToPop
        : 1;
    final lifetime = kind == GardenBugKind.beetle ? 24.0 : 18.0;

    return GardenBug(
      id: _nextEntityId++,
      kind: kind,
      position: position,
      baseY: position.dy.clamp(
        BugGardenTuning.minBugY,
        BugGardenTuning.maxBugY,
      ),
      speed: speed,
      direction: direction,
      animPhase: _random.nextDouble() * math.pi * 2,
      waveAmplitude: waveAmplitude,
      waveFrequency: waveFrequency,
      touchesToPop: touchesToPop,
      lifetimeRemaining: lifetime,
      paradeGroupId: paradeGroupId,
      scatterVelocity: scatterVelocity,
    );
  }

  double _laneYForKind(GardenBugKind kind) => switch (kind) {
    GardenBugKind.bee => 255 + _random.nextDouble() * 260,
    GardenBugKind.butterfly => 245 + _random.nextDouble() * 310,
    GardenBugKind.caterpillar => 650 + _random.nextDouble() * 195,
    GardenBugKind.beetle => 440 + _random.nextDouble() * 340,
    GardenBugKind.ant => 480 + _random.nextDouble() * 345,
    GardenBugKind.ladybug => 320 + _random.nextDouble() * 480,
  };

  double _animSpeedFor(GardenBugKind kind) => switch (kind) {
    GardenBugKind.ladybug => 6.0,
    GardenBugKind.bee => 7.5,
    GardenBugKind.caterpillar => 4.6,
    GardenBugKind.beetle => 4.2,
    GardenBugKind.ant => 9.5,
    GardenBugKind.butterfly => 5.4,
  };

  void _hitBug(GardenBug bug) {
    if (!bug.isOnLastTouch) {
      bug.touchesTaken += 1;
      bug.bonkTimer = BugGardenTuning.beetleBonkSeconds;
      _audio.play(SoundCue.bugShellBonk);
      _emit(
        BugGardenEffectEvent(
          type: BugGardenEffectType.beetleBonk,
          position: bug.position,
          bugKind: bug.kind,
          splatColor: splatColorFor(bug.kind),
          isBig: true,
        ),
      );
      notifyListeners();
      return;
    }

    _popBug(bug);
  }

  void _popBug(GardenBug bug) {
    _bugs.remove(bug);
    _poppedInWave += 1;
    _totalPopped += 1;

    final color = splatColorFor(bug.kind);
    if (bug.kind == GardenBugKind.butterfly) {
      _audio.play(SoundCue.bugFlutterChime);
      _emit(
        BugGardenEffectEvent(
          type: BugGardenEffectType.butterflyStardust,
          position: bug.position,
          bugKind: bug.kind,
          splatColor: color,
          subdued: quietMode,
        ),
      );
    } else {
      _audio.play(SoundCue.bugSplatPop);
      _addSplat(
        position: bug.position,
        color: color,
        radius: switch (bug.kind) {
          GardenBugKind.beetle => BugGardenTuning.bigSplatRadius,
          GardenBugKind.ant => BugGardenTuning.antSplatRadius,
          _ => BugGardenTuning.normalSplatRadius,
        },
        isBig: bug.isBigBeetle,
        isRainbow: bug.isBigBeetle,
      );
      _emit(
        BugGardenEffectEvent(
          type: BugGardenEffectType.bugSplat,
          position: bug.position,
          bugKind: bug.kind,
          splatColor: color,
          isBig: bug.isBigBeetle,
          subdued: quietMode,
        ),
      );
    }

    if (_poppedInWave >= BugGardenTuning.waveTarget) {
      _triggerGardenPartyCelebration();
    }

    notifyListeners();
  }

  void _detonatePowerUp(GardenPowerUp powerUp) {
    if (!_powerUps.contains(powerUp)) return;
    _powerUps.remove(powerUp);

    // One big friendly explosion + celebration, not one cue per cleared bug.
    _audio.play(
      SoundCue.bugPowerUpExplosion,
      volume: quietMode ? 0.35 : 1.0,
    );
    if (!quietMode) {
      _audio.play(SoundCue.celebrationFanfare);
    }
    _audio.play(SoundCue.bugFlutterChime);

    // Every bug on stage pops into its usual splat (butterflies sparkle
    // instead), so the garden clears with color everywhere at once.
    final cleared = List<GardenBug>.of(_bugs);
    _bugs.clear();
    for (final bug in cleared) {
      _poppedInWave += 1;
      _totalPopped += 1;
      final color = splatColorFor(bug.kind);
      if (bug.kind == GardenBugKind.butterfly) {
        _emit(
          BugGardenEffectEvent(
            type: BugGardenEffectType.butterflyStardust,
            position: bug.position,
            bugKind: bug.kind,
            splatColor: color,
            subdued: quietMode,
          ),
        );
      } else {
        _addSplat(
          position: bug.position,
          color: color,
          radius: switch (bug.kind) {
            GardenBugKind.beetle => BugGardenTuning.bigSplatRadius,
            GardenBugKind.ant => BugGardenTuning.antSplatRadius,
            _ => BugGardenTuning.normalSplatRadius,
          },
          isBig: bug.isBigBeetle,
          isRainbow: bug.isBigBeetle,
        );
        _emit(
          BugGardenEffectEvent(
            type: BugGardenEffectType.bugSplat,
            position: bug.position,
            bugKind: bug.kind,
            splatColor: color,
            isBig: bug.isBigBeetle,
            subdued: quietMode,
          ),
        );
      }
    }

    _addSplat(
      position: powerUp.position,
      color: powerUpSplatColorFor(powerUp.kind),
      radius: BugGardenTuning.bigSplatRadius,
      isBig: true,
      isRainbow: true,
    );
    _emit(
      BugGardenEffectEvent(
        type: BugGardenEffectType.powerUpExplosion,
        position: powerUp.position,
        powerUpKind: powerUp.kind,
        splatColor: powerUpSplatColorFor(powerUp.kind),
        isBig: true,
        subdued: quietMode,
      ),
    );

    // The explosion itself is the celebration, so reaching the wave target
    // here just rolls the wave over without a second fanfare. Keep any
    // overflow toward the next wave instead of discarding it.
    while (_poppedInWave >= BugGardenTuning.waveTarget) {
      _poppedInWave -= BugGardenTuning.waveTarget;
      _completedWaves += 1;
    }

    notifyListeners();
  }

  void _addSplat({
    required Offset position,
    required Color color,
    required double radius,
    bool isBig = false,
    bool isRainbow = false,
  }) {
    if (_splats.length >= BugGardenTuning.maxSplats) {
      _splats.removeAt(0);
    }
    _splats.add(
      GardenSplat(
        id: _nextEntityId++,
        position: position,
        color: color,
        radius: radius,
        seed: _random.nextInt(1 << 20),
        lifetimeSeconds: BugGardenTuning.splatLifetimeSeconds,
        isBig: isBig,
        isRainbow: isRainbow,
      ),
    );
  }

  void _shakeLeaf(BugLeafSpot leaf) {
    leaf.shakeTimer = BugGardenTuning.leafShakeSeconds;
    leaf.hintWiggleTimer = 0;
    leaf.nextWiggleIn = BugGardenTuning.leafWiggleIntervalSeconds;
    _audio.play(SoundCue.bugLeafShake);

    final scatterCount =
        BugGardenTuning.leafScatterMin +
        _random.nextInt(
          BugGardenTuning.leafScatterMax - BugGardenTuning.leafScatterMin + 1,
        );

    final towardCenterX = leaf.position.dx < viewportSize.width * 0.5
        ? 1.0
        : -1.0;
    const leafPool = [
      GardenBugKind.ladybug,
      GardenBugKind.bee,
      GardenBugKind.caterpillar,
      GardenBugKind.ant,
      GardenBugKind.beetle,
      GardenBugKind.butterfly,
    ];

    for (var i = 0; i < scatterCount; i++) {
      if (_bugs.length >= BugGardenTuning.maxActiveBugs) break;
      final kind = leafPool[_random.nextInt(leafPool.length)];
      final spreadAngle = (i - (scatterCount - 1) / 2) * 0.55;
      final burstSpeed = 240 + _random.nextDouble() * 90;
      final scatterVx = towardCenterX * math.cos(spreadAngle) * burstSpeed;
      final scatterVy = math.sin(spreadAngle) * burstSpeed - 35;

      _bugs.add(
        _buildBug(
          kind: kind,
          position: leaf.position.translate(
            towardCenterX * 18,
            (i - 1) * 14.0,
          ),
          direction: towardCenterX,
          scatterVelocity: Offset(scatterVx, scatterVy),
        ),
      );
    }

    _emit(
      BugGardenEffectEvent(
        type: BugGardenEffectType.leafShake,
        position: leaf.position,
      ),
    );
    notifyListeners();
  }

  void _squishSplat(GardenSplat splat) {
    splat.squishTimer = BugGardenTuning.splatSquishSeconds;
    splat.squishCount += 1;
    // Gently refresh a little lifetime so playful splat squishing feels responsive.
    splat.ageSeconds = math.max(0, splat.ageSeconds - 0.8);
    _audio.play(SoundCue.bugSplatPop, volume: 0.55);
    _emit(
      BugGardenEffectEvent(
        type: BugGardenEffectType.splatSquish,
        position: splat.position,
        splatColor: splat.color,
        isBig: splat.isBig,
      ),
    );
    notifyListeners();
  }

  void _puffBareGrass(Offset point) {
    final now = _clock.now();
    final last = _lastBareGrassAudioAt;
    if (last == null ||
        now.difference(last) >= BugGardenTuning.bareGrassAudioCooldown) {
      _lastBareGrassAudioAt = now;
      _audio.play(SoundCue.bugLeafShake, volume: 0.42);
    }
    _emit(
      BugGardenEffectEvent(
        type: BugGardenEffectType.grassPuff,
        position: point,
      ),
    );
  }

  void _triggerGardenPartyCelebration() {
    _poppedInWave = 0;
    _completedWaves += 1;

    if (!quietMode) {
      _audio.play(SoundCue.celebrationFanfare);
    }
    _audio.play(SoundCue.bugFlutterChime);

    _emit(
      BugGardenEffectEvent(
        type: BugGardenEffectType.gardenPartyCelebration,
        position: Offset(viewportSize.width * 0.5, viewportSize.height * 0.45),
        subdued: quietMode,
      ),
    );

    // Release a joyful burst of friendly butterflies without pausing play!
    for (var i = 0; i < BugGardenTuning.celebrationButterflyCount; i++) {
      if (_bugs.length >= BugGardenTuning.maxActiveBugs) break;
      final fromLeft = i.isEven;
      final startX = fromLeft ? 160.0 + i * 70 : viewportSize.width - 160.0;
      final startY = 270.0 + i * 115;
      _bugs.add(
        _buildBug(
          kind: GardenBugKind.butterfly,
          position: Offset(startX, startY),
          direction: fromLeft ? 1.0 : -1.0,
        ),
      );
    }
  }

  void _interactDuringSleep(Offset point) {
    final cue = _nextSleepCueIsChime
        ? SoundCue.windDownChime
        : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, volume: 0.4);
    _emit(
      BugGardenEffectEvent(
        type: BugGardenEffectType.sleepyZzz,
        position: point,
      ),
    );
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = _parentSettings.windDownActive;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;

    _pointers.clear();
    _landingPoints.clear();
    _dragContactBugIds.clear();
    _dragContactPowerUpIds.clear();

    if (sleepingNow) {
      _bugs.clear();
      _powerUps.clear();
      _scheduleFirstPowerUp();
      _splats.clear();
      for (final leaf in _leaves) {
        leaf.shakeTimer = 0;
        leaf.hintWiggleTimer = 0;
      }
      _nextSleepCueIsChime = false;
      notifyListeners();
    } else {
      _seedInitialBugs(notify: true);
    }
  }

  /// Whether [powerUp] is at least partly on stage. Power-ups spawn just
  /// off-edge, so taps near the edge must not detonate one the child has
  /// not seen yet.
  bool _isPowerUpOnScreen(GardenPowerUp powerUp) =>
      powerUp.position.dx >= 0 &&
      powerUp.position.dx <= viewportSize.width &&
      powerUp.position.dy >= 0 &&
      powerUp.position.dy <= viewportSize.height;

  GardenPowerUp? _nearestPowerUpWithinReach(Offset point) {
    GardenPowerUp? best;
    var bestDist = double.infinity;
    for (final powerUp in _powerUps) {
      final d = (powerUp.position - point).distance;
      if (_isPowerUpOnScreen(powerUp) &&
          d <= powerUp.reach &&
          d < bestDist) {
        best = powerUp;
        bestDist = d;
      }
    }
    return best;
  }

  GardenBug? _nearestBugWithinReach(Offset point) {
    GardenBug? best;
    var bestDist = double.infinity;
    for (final bug in _bugs) {
      final d = (bug.position - point).distance;
      if (d <= bug.reach && d < bestDist) {
        best = bug;
        bestDist = d;
      }
    }
    return best;
  }

  BugLeafSpot? _nearestLeafWithinReach(Offset point) {
    BugLeafSpot? best;
    var bestDist = double.infinity;
    for (final leaf in _leaves) {
      final d = (leaf.position - point).distance;
      if (d <= BugGardenTuning.leafHitRadius && d < bestDist) {
        best = leaf;
        bestDist = d;
      }
    }
    return best;
  }

  GardenSplat? _nearestSplatWithinReach(Offset point) {
    GardenSplat? best;
    var bestDist = double.infinity;
    for (final splat in _splats) {
      final hitRadius = math.max(
        BugGardenTuning.splatHitRadius,
        splat.radius + 14,
      );
      final d = (splat.position - point).distance;
      if (d <= hitRadius && d < bestDist) {
        best = splat;
        bestDist = d;
      }
    }
    return best;
  }

  void _emit(BugGardenEffectEvent event) {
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
