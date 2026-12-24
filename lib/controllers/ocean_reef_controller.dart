import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/ocean_reef_tuning.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';

/// Current phase of the Ocean Reef hide-and-seek World.
enum OceanReefPhase {
  /// Sea animals hide behind reef spots; tapping reveals them and pops bubbles/slime.
  exploring,

  /// A giant friendly Whale glides across the reef spouting rainbow bubbles.
  whaleParade,
}

/// The six distinct hiding-spot Hotspots across the reef.
enum OceanSpotKind {
  /// Tall swaying kelp grove on the left.
  kelp,

  /// Bubbly pink coral cluster on the left-center shelf.
  coral,

  /// Oversized pastel clamshell on the center-left seafloor.
  clam,

  /// Friendly wooden sunken treasure chest on the center-right seafloor.
  chest,

  /// Cozy mossy rock cave archway on the right-center shelf.
  rock,

  /// Bouncy sea anemone on the far right.
  anemone,
}

/// Sea animals that hide around the reef and pop out with distinct reactions.
enum SeaAnimalKind {
  /// Lavender octopus that squirts squishy, poppable ink-slime blobs.
  octopus,

  /// Chubby golden pufferfish that inflates huge and bounces.
  pufferfish,

  /// Cheerful coral-red crab that scuttles sideways snapping its claws.
  crab,

  /// Gentle sage-green sea turtle that leaves a trail of rainbow bubbles.
  turtle,

  /// Smiling baby blue shark that swoops playfully across the reef.
  shark,

  /// Bright orange-and-cream clownfish that spins in a happy loop-de-loop.
  clownfish,
}

/// Transient visual effect types emitted by [OceanReefController].
enum OceanReefEffectType {
  /// An occupied hiding spot popped open to reveal a sea animal.
  spotReveal,

  /// An empty hiding spot rustled with a puff of bubbles.
  spotRustle,

  /// A revealed sea animal performed its signature follow-up reaction.
  animalReaction,

  /// A drifting water bubble popped.
  bubblePop,

  /// A squishy octopus ink blob was squished and stretched.
  inkSquish,

  /// A squishy octopus ink blob popped into colorful jelly droplets.
  inkPop,

  /// The giant friendly Whale Parade started across the reef.
  whaleParadeStart,

  /// Rising sleepy Zzz particles during Wind-Down.
  sleepyZzz,
}

/// Transient visual effect event emitted by [OceanReefController].
class OceanReefEffectEvent {
  /// Creates an Ocean Reef visual effect event at [position].
  const OceanReefEffectEvent({
    required this.type,
    required this.position,
    this.animalKind,
    this.spotKind,
    this.hueIndex = 0,
    this.subdued = false,
  });

  /// Kind of effect to render on the Flame canvas.
  final OceanReefEffectType type;

  /// Origin coordinate in virtual stage units.
  final Offset position;

  /// Optional sea animal associated with this effect.
  final SeaAnimalKind? animalKind;

  /// Optional hiding spot associated with this effect.
  final OceanSpotKind? spotKind;

  /// Palette index for squishy ink-slime effects.
  final int hueIndex;

  /// Whether Quiet Mode asks the canvas to soften celebratory sparkles.
  final bool subdued;
}

/// One of the six hiding-spot Hotspots on the Ocean Reef stage.
class OceanHidingSpot {
  /// Creates a hiding spot of [kind] grounded at [position].
  OceanHidingSpot({
    required this.id,
    required this.kind,
    required this.position,
    required this.peekPhase,
    required this.hintBubbleTimer,
    this.hiddenAnimal,
  });

  /// Unique index (`0..5`) for this hiding spot.
  final int id;

  /// Visual prop type of this hiding spot.
  final OceanSpotKind kind;

  /// Center coordinate in virtual stage units.
  final Offset position;

  /// Animal currently peeking out behind this spot, or `null` when empty.
  SeaAnimalKind? hiddenAnimal;

  /// Continuous phase driving gentle peek-a-boo bobbing and prop sway.
  double peekPhase;

  /// Remaining seconds of reveal/rustle bounce animation.
  double bounceTimer = 0;

  /// Countdown in seconds until the next subtle hint bubble rises from this spot.
  double hintBubbleTimer;

  /// Whether a sea animal is currently hiding here.
  bool get isOccupied => hiddenAnimal != null;
}

/// A revealed sea animal actively playing in the reef before swimming off.
class RevealedSeaAnimal {
  /// Creates a revealed sea animal emerging at [position].
  RevealedSeaAnimal({
    required this.id,
    required this.kind,
    required this.position,
    required this.velocity,
    required this.facingRight,
    required this.bobPhase,
    required this.lingerRemaining,
  });

  /// Unique id within the session.
  final int id;

  /// Species determining sprite and silly reaction.
  final SeaAnimalKind kind;

  /// Current center coordinate in virtual stage units.
  Offset position;

  /// Current travel velocity in stage units per second.
  Offset velocity;

  /// Horizontal facing direction (`true` faces right).
  bool facingRight;

  /// Continuous animation phase for swimming bob/wiggle.
  double bobPhase;

  /// Remaining seconds before this animal glides happily off-screen.
  double lingerRemaining;

  /// Remaining seconds of an active silly reaction (puff, spin, bounce).
  double reactionTimer = 0;

  /// Total times the child has tapped this revealed animal.
  int reactionCount = 0;

  /// Countdown for turtle bubble trail drops.
  double trailTimer = 0.55;

  /// Whether the pufferfish is currently puffed up big.
  bool get isPuffed =>
      kind == SeaAnimalKind.pufferfish && reactionTimer > 0;

  /// Normalized spin angle progress (`0..1`) for clownfish loop-de-loop.
  double get spinProgress {
    if (kind != SeaAnimalKind.clownfish || reactionTimer <= 0) return 0;
    return (1 - reactionTimer / OceanReefTuning.reactionDurationSeconds)
        .clamp(0.0, 1.0);
  }
}

/// A poppable rising water bubble.
class OceanBubble {
  /// Creates a drifting bubble at [position].
  OceanBubble({
    required this.id,
    required this.position,
    required this.radius,
    required this.riseSpeed,
    required this.wobblePhase,
    this.isRainbow = false,
    this.dragPoppableAfter,
  });

  /// Unique id within the session.
  final int id;

  /// Current center coordinate in virtual stage units.
  Offset position;

  /// Visual bubble radius in stage units.
  final double radius;

  /// Upward rise speed in stage units per second.
  final double riseSpeed;

  /// Phase offset for gentle side-to-side wobble.
  double wobblePhase;

  /// Whether this bubble shimmers with rainbow tints (turtle/whale spout).
  final bool isRainbow;

  /// Earliest timestamp at which a drag move may pop this bubble, or `null`
  /// when immediately poppable.
  final DateTime? dragPoppableAfter;
}

/// A squishy, jiggly octopus ink-slime blob that stretches on tap and pops.
class OceanInkBlob {
  /// Creates a squishy ink blob at [position].
  OceanInkBlob({
    required this.id,
    required this.position,
    required this.radius,
    required this.driftVelocity,
    required this.wobblePhase,
    required this.hueIndex,
  });

  /// Unique id within the session.
  final int id;

  /// Current center coordinate in virtual stage units.
  Offset position;

  /// Base visual radius in stage units.
  final double radius;

  /// Slow floaty velocity in stage units per second.
  Offset driftVelocity;

  /// Phase offset for organic gooey wobble.
  double wobblePhase;

  /// Palette index for colorful octopus slime-ink hues.
  final int hueIndex;

  /// Number of squish pokes received so far.
  int squishCount = 0;

  /// Remaining seconds of dramatic stretch/jiggle pulse after a squish.
  double squishPulseTimer = 0;

  /// Seconds remaining before the blob gently fades away on its own.
  double lifetimeRemaining = 14.0;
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

/// Pure-Dart controller for the Ocean Reef hide-and-seek & bubble/slime World.
class OceanReefController extends ChangeNotifier {
  /// Creates an Ocean Reef controller backed by [audio], [clock], and
  /// [parentSettings].
  OceanReefController({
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

  final StreamController<OceanReefEffectEvent> _effectsController =
      StreamController<OceanReefEffectEvent>.broadcast(sync: true);

  final List<OceanHidingSpot> _spots = [];
  final List<RevealedSeaAnimal> _revealedAnimals = [];
  final List<OceanBubble> _bubbles = [];
  final List<OceanInkBlob> _inkBlobs = [];

  final Map<int, Offset> _pointers = {};
  final Map<int, DateTime> _lastPointerMoveAt = {};
  final Map<int, Offset> _lastTrailPoints = {};
  final Map<int, Set<int>> _dragSquishedBlobIds = {};

  OceanReefPhase _phase = OceanReefPhase.exploring;
  int _nextEntityId = 1;
  int _foundInRound = 0;
  int _roundTarget = OceanReefTuning.smallestRoundTarget;
  int _completedRounds = 0;
  double _whaleElapsed = 0;
  double _whaleSpoutCooldown = 0;
  double _elapsedTime = 0;
  DateTime? _lastWaterBubbleAudioAt;
  DateTime? _lastTrailBubbleSpawnAt;
  DateTime? _lastDragInteractionAudioAt;
  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;
  bool _disposed = false;

  /// Current World phase (`exploring` or `whaleParade`).
  OceanReefPhase get phase => _phase;

  /// All six reef hiding spots.
  List<OceanHidingSpot> get spots => List.unmodifiable(_spots);

  /// Sea animals currently revealed and swimming/playing on stage.
  List<RevealedSeaAnimal> get revealedAnimals =>
      List.unmodifiable(_revealedAnimals);

  /// Active poppable bubbles drifting upward.
  List<OceanBubble> get bubbles => List.unmodifiable(_bubbles);

  /// Active squishy octopus ink-slime blobs floating on stage.
  List<OceanInkBlob> get inkBlobs => List.unmodifiable(_inkBlobs);

  /// Number of hidden sea animals found so far in the current round.
  int get foundInRound => _foundInRound;

  /// Target finds before triggering the Whale Parade celebration.
  int get roundTarget => _roundTarget;

  /// Number of Whale Parade rounds completed in this visit.
  int get completedRounds => _completedRounds;

  /// Normalized progress (`0..1`) of the active Whale Parade crossing.
  double get whaleProgress => _phase == OceanReefPhase.whaleParade
      ? (_whaleElapsed / OceanReefTuning.whaleParadeDurationSeconds)
            .clamp(0.0, 1.0)
      : 0.0;

  /// Current center position of the giant friendly Whale during [OceanReefPhase.whaleParade].
  Offset get whalePosition {
    final t = whaleProgress;
    final startX = -OceanReefTuning.whaleSize.width * 0.6;
    final endX = viewportSize.width + OceanReefTuning.whaleSize.width * 0.6;
    final x = lerpDouble(startX, endX, t)!;
    final y = OceanReefTuning.whaleParadeY + math.sin(t * math.pi * 3) * 32;
    return Offset(x, y);
  }

  /// Whether Wind-Down sleep mode is active.
  bool get isSleeping => _parentSettings.windDownActive;

  /// Whether Quiet Mode is active.
  bool get quietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects.
  Stream<OceanReefEffectEvent> get effects => _effectsController.stream;

  /// Advances hiding-spot clues, swimming animals, bubbles, slime blobs, and
  /// the Whale Parade by [dt] seconds.
  void tick(double dt) {
    if (_disposed || dt <= 0 || isSleeping) return;
    _elapsedTime += dt;

    _tickSpots(dt);
    _tickRevealedAnimals(dt);
    _tickBubbles(dt);
    _tickInkBlobs(dt);

    if (_phase == OceanReefPhase.whaleParade) {
      _tickWhaleParade(dt);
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

    if (!_pointers.containsKey(pointer) &&
        _pointers.length >= OceanReefTuning.maxTrackedPointers) {
      return;
    }

    _pointers[pointer] = point;
    _lastPointerMoveAt.remove(pointer);
    _lastTrailPoints[pointer] = point;
    _dragSquishedBlobIds[pointer] = {};

    // 1. Squishy octopus ink-slime blobs (most tactile, top layer).
    final blob = _nearestInkBlobWithinReach(point);
    if (blob != null) {
      _dragSquishedBlobIds[pointer]!.add(blob.id);
      _squishInkBlob(blob);
      return;
    }

    // 2. Revealed sea animals (silly follow-up reactions!).
    final animal = _nearestAnimalWithinReach(point);
    if (animal != null) {
      _triggerAnimalReaction(animal);
      return;
    }

    // 3. Occupied hiding spots (peeking animals should never be stolen by a stray bubble).
    final occupiedSpot = _nearestSpotWithinReach(point, occupiedOnly: true);
    if (occupiedSpot != null) {
      _tapSpot(occupiedSpot);
      return;
    }

    // 4. Drifting poppable bubbles.
    final bubble = _nearestBubbleWithinReach(point);
    if (bubble != null) {
      _popBubble(bubble);
      return;
    }

    // 5. Empty hiding spots (rustle + puff bubbles).
    final emptySpot = _nearestSpotWithinReach(point);
    if (emptySpot != null) {
      _tapSpot(emptySpot);
      return;
    }

    // 6. Open water: spawn joyful poppable bubbles right under the finger.
    _spawnWaterTapBubbles(point);
  }

  /// Handles a pointer dragging/swiping across the reef at [point].
  void handlePointerMove(int pointer, Offset point) {
    if (_disposed || isSleeping) return;
    final previous = _pointers[pointer];
    if (previous == null) return;

    final now = _clock.now();
    final lastMoveAt = _lastPointerMoveAt[pointer];
    if (lastMoveAt != null &&
        now.difference(lastMoveAt) < OceanReefTuning.pointerMoveThrottle) {
      return;
    }
    const minStepSq = OceanReefTuning.minDragStep * OceanReefTuning.minDragStep;
    if ((point - previous).distanceSquared < minStepSq) {
      return;
    }

    _lastPointerMoveAt[pointer] = now;
    _pointers[pointer] = point;

    var touchedSomething = false;
    var changed = false;

    // Swipe-pop any eligible bubbles crossed by the finger.
    for (var i = _bubbles.length - 1; i >= 0; i--) {
      final bubble = _bubbles[i];
      final poppableAfter = bubble.dragPoppableAfter;
      if (poppableAfter != null && now.isBefore(poppableAfter)) {
        continue;
      }
      if (_distanceToSegment(bubble.position, previous, point) <=
          math.max(OceanReefTuning.bubbleHitRadius, bubble.radius + 20)) {
        _popBubble(bubble, fromDrag: true, now: now, notify: false);
        touchedSomething = true;
        changed = true;
      }
    }

    // Swipe-squish any ink blobs crossed (once per pass per blob).
    if (_inkBlobs.isEmpty) {
      _dragSquishedBlobIds[pointer]?.clear();
    } else {
      final alreadySquished = _dragSquishedBlobIds.putIfAbsent(
        pointer,
        () => {},
      );
      final crossedBlobs = <OceanInkBlob>[];
      final crossedIds = <int>{};
      for (final blob in _inkBlobs) {
        if (_distanceToSegment(blob.position, previous, point) <=
            math.max(OceanReefTuning.inkBlobHitRadius, blob.radius + 18)) {
          crossedBlobs.add(blob);
          crossedIds.add(blob.id);
        }
      }
      alreadySquished.removeWhere((id) => !crossedIds.contains(id));
      for (final blob in crossedBlobs) {
        if (alreadySquished.add(blob.id)) {
          _squishInkBlob(blob, fromDrag: true, now: now, notify: false);
          touchedSomething = true;
          changed = true;
        }
      }
    }

    // Otherwise leave a throttled bubble trail as the finger glides through water.
    if (!touchedSomething) {
      final lastTrail = _lastTrailPoints[pointer] ?? previous;
      if ((point - lastTrail).distance >= OceanReefTuning.waterTrailSpacing) {
        final lastSpawn = _lastTrailBubbleSpawnAt;
        if (lastSpawn == null ||
            now.difference(lastSpawn) >=
                OceanReefTuning.waterTrailSpawnCooldown) {
          _lastTrailPoints[pointer] = point;
          _lastTrailBubbleSpawnAt = now;
          _spawnBubble(
            point,
            radius: 13 + _random.nextDouble() * 10,
            isRainbow: _random.nextDouble() < 0.25,
            dragPoppableAfter: now.add(OceanReefTuning.trailBubblePopGrace),
          );
          _playWaterBubbleSoundIfReady(now);
          changed = true;
        }
      }
    }

    if (changed) {
      notifyListeners();
    }
  }

  /// Handles a pointer lifting or cancelling.
  void handlePointerEnd(int pointer) {
    _pointers.remove(pointer);
    _lastPointerMoveAt.remove(pointer);
    _lastTrailPoints.remove(pointer);
    _dragSquishedBlobIds.remove(pointer);
  }

  void _initSpots() {
    _spots.clear();
    const kinds = OceanSpotKind.values;
    for (var i = 0; i < kinds.length; i++) {
      _spots.add(
        OceanHidingSpot(
          id: i,
          kind: kinds[i],
          position: OceanReefTuning.spotPositions[i],
          peekPhase: i * 1.15,
          hintBubbleTimer: 0.7 + i * 0.45,
        ),
      );
    }
  }

  void _startRound({required bool notify}) {
    _phase = OceanReefPhase.exploring;
    _foundInRound = 0;
    const spread =
        OceanReefTuning.largestRoundTarget -
        OceanReefTuning.smallestRoundTarget +
        1;
    _roundTarget =
        OceanReefTuning.smallestRoundTarget + _random.nextInt(spread);

    for (final spot in _spots) {
      spot.hiddenAnimal = null;
    }

    final spotIndices = [for (var i = 0; i < _spots.length; i++) i]
      ..shuffle(_random);
    final animals = List<SeaAnimalKind>.from(SeaAnimalKind.values)
      ..shuffle(_random);

    final count = math.min(OceanReefTuning.activeHiddenCount, _spots.length);
    for (var i = 0; i < count; i++) {
      _spots[spotIndices[i]].hiddenAnimal = animals[i % animals.length];
    }

    // Seed a few gentle welcome bubbles so the reef immediately feels alive.
    for (var i = 0; i < 4; i++) {
      _spawnBubble(
        Offset(
          200 + _random.nextDouble() * (viewportSize.width - 400),
          420 + _random.nextDouble() * 340,
        ),
        radius: 15 + _random.nextDouble() * 10,
      );
    }

    if (notify) {
      notifyListeners();
    }
  }

  void _tapSpot(OceanHidingSpot spot) {
    spot.bounceTimer = OceanReefTuning.spotBounceSeconds;
    final hidden = spot.hiddenAnimal;
    if (hidden == null) {
      _audio.play(SoundCue.oceanSpotRustle);
      _emit(
        OceanReefEffectEvent(
          type: OceanReefEffectType.spotRustle,
          position: spot.position,
          spotKind: spot.kind,
        ),
      );
      for (var i = 0; i < 3; i++) {
        _spawnBubble(
          spot.position.translate(
            (_random.nextDouble() - 0.5) * 70,
            -30 - _random.nextDouble() * 30,
          ),
          radius: 13 + _random.nextDouble() * 10,
        );
      }
      notifyListeners();
      return;
    }

    // Reveal the hidden sea animal!
    spot.hiddenAnimal = null;
    _foundInRound += 1;

    _audio.play(SoundCue.oceanRevealSplash);
    _playSpeciesAccentCue(hidden);

    final animal = _spawnRevealedAnimal(hidden, spot.position);
    _emit(
      OceanReefEffectEvent(
        type: OceanReefEffectType.spotReveal,
        position: spot.position,
        animalKind: hidden,
        spotKind: spot.kind,
        subdued: quietMode,
      ),
    );

    // Give each species an immediate, joyful signature bonus on reveal!
    switch (hidden) {
      case SeaAnimalKind.octopus:
        _squirtInkBlobs(animal.position, count: 3);
      case SeaAnimalKind.pufferfish:
        animal.reactionTimer = OceanReefTuning.reactionDurationSeconds;
      case SeaAnimalKind.turtle:
        for (var i = 0; i < 4; i++) {
          _spawnBubble(
            animal.position.translate((i - 1.5) * 34, -22 - i * 14),
            radius: 17 + _random.nextDouble() * 9,
            isRainbow: true,
          );
        }
      case SeaAnimalKind.crab:
      case SeaAnimalKind.shark:
      case SeaAnimalKind.clownfish:
        for (var i = 0; i < 3; i++) {
          _spawnBubble(
            spot.position.translate(
              (_random.nextDouble() - 0.5) * 76,
              -46 - _random.nextDouble() * 34,
            ),
            radius: 14 + _random.nextDouble() * 10,
          );
        }
    }

    if (_phase == OceanReefPhase.exploring && _foundInRound >= _roundTarget) {
      _startWhaleParade();
    } else if (_phase == OceanReefPhase.exploring) {
      _refillOneSpot(avoidSpotId: spot.id);
    }

    notifyListeners();
  }

  RevealedSeaAnimal _spawnRevealedAnimal(SeaAnimalKind kind, Offset origin) {
    final goRight = origin.dx < viewportSize.width * 0.52;
    final dir = goRight ? 1.0 : -1.0;
    final velocity = switch (kind) {
      SeaAnimalKind.octopus => Offset(dir * 52, -48),
      SeaAnimalKind.pufferfish => Offset(dir * 68, -56),
      SeaAnimalKind.crab => Offset(dir * 125, 0),
      SeaAnimalKind.turtle => Offset(dir * 92, -38),
      SeaAnimalKind.shark => Offset(dir * 148, -42),
      SeaAnimalKind.clownfish => Offset(dir * 112, -52),
    };
    final startPos = kind == SeaAnimalKind.crab
        ? Offset(origin.dx, math.min(origin.dy + 12, 855))
        : origin.translate(0, -72);

    final animal = RevealedSeaAnimal(
      id: _nextEntityId++,
      kind: kind,
      position: startPos,
      velocity: velocity,
      facingRight: goRight,
      bobPhase: _random.nextDouble() * math.pi * 2,
      lingerRemaining: OceanReefTuning.revealedLingerSeconds,
    );
    _revealedAnimals.add(animal);
    return animal;
  }

  void _triggerAnimalReaction(RevealedSeaAnimal animal) {
    animal.reactionTimer = OceanReefTuning.reactionDurationSeconds;
    animal.reactionCount += 1;
    animal.lingerRemaining = OceanReefTuning.revealedLingerSeconds;

    switch (animal.kind) {
      case SeaAnimalKind.octopus:
        _audio.play(SoundCue.oceanSlimeSquish);
        _squirtInkBlobs(animal.position, count: 2);
      case SeaAnimalKind.pufferfish:
        _audio.play(SoundCue.oceanPufferBoing);
        // Bounce playfully in the opposite direction when poked!
        animal.facingRight = !animal.facingRight;
        animal.velocity = Offset(
          (animal.facingRight ? 1 : -1) * 115,
          -45,
        );
      case SeaAnimalKind.crab:
        _audio.play(SoundCue.oceanCrabSnap);
        animal.facingRight = !animal.facingRight;
        animal.velocity = Offset(
          (animal.facingRight ? 1 : -1) * 150,
          0,
        );
      case SeaAnimalKind.turtle:
        _audio.play(SoundCue.oceanRevealSplash);
        for (var i = 0; i < 3; i++) {
          _spawnBubble(
            animal.position.translate((i - 1) * 44, -26),
            radius: 26 + _random.nextDouble() * 12,
            isRainbow: true,
          );
        }
      case SeaAnimalKind.shark:
        _audio.play(SoundCue.oceanRevealSplash);
        animal.velocity = Offset(
          (animal.facingRight ? 1 : -1) * 210,
          -25,
        );
      case SeaAnimalKind.clownfish:
        _audio.play(SoundCue.oceanBubblePop);
        _spawnBubble(
          animal.position.translate(0, -34),
          radius: 24,
          isRainbow: true,
        );
    }

    _emit(
      OceanReefEffectEvent(
        type: OceanReefEffectType.animalReaction,
        position: animal.position,
        animalKind: animal.kind,
        subdued: quietMode,
      ),
    );
    notifyListeners();
  }

  void _playSpeciesAccentCue(SeaAnimalKind kind) {
    switch (kind) {
      case SeaAnimalKind.octopus:
        _audio.play(SoundCue.oceanSlimeSquish);
      case SeaAnimalKind.pufferfish:
        _audio.play(SoundCue.oceanPufferBoing);
      case SeaAnimalKind.crab:
        _audio.play(SoundCue.oceanCrabSnap);
      case SeaAnimalKind.turtle:
      case SeaAnimalKind.shark:
      case SeaAnimalKind.clownfish:
        break;
    }
  }

  void _refillOneSpot({required int avoidSpotId}) {
    final occupiedCount = _spots.where((s) => s.isOccupied).length;
    if (occupiedCount >= OceanReefTuning.activeHiddenCount) return;

    final openSpots = _spots
        .where((s) => !s.isOccupied && s.id != avoidSpotId)
        .toList();
    if (openSpots.isEmpty) return;

    final chosenSpot = openSpots[_random.nextInt(openSpots.length)];
    final currentlyHidden = {
      for (final s in _spots)
        if (s.hiddenAnimal != null) s.hiddenAnimal!,
    };
    final freshAnimals = [
      for (final k in SeaAnimalKind.values)
        if (!currentlyHidden.contains(k)) k,
    ];
    final pool = freshAnimals.isNotEmpty ? freshAnimals : SeaAnimalKind.values;
    chosenSpot.hiddenAnimal = pool[_random.nextInt(pool.length)];
  }

  void _startWhaleParade() {
    _phase = OceanReefPhase.whaleParade;
    _whaleElapsed = 0;
    _whaleSpoutCooldown = 0.25;
    _completedRounds += 1;

    if (!quietMode) {
      _audio.play(
        SoundCue.celebrationFanfare,
        intensity: SoundIntensity.loudAlert,
      );
    }
    _audio.play(SoundCue.oceanWhaleSong);
    _emit(
      OceanReefEffectEvent(
        type: OceanReefEffectType.whaleParadeStart,
        position: Offset(viewportSize.width * 0.5, OceanReefTuning.whaleParadeY),
        subdued: quietMode,
      ),
    );
  }

  void _tickWhaleParade(double dt) {
    _whaleElapsed += dt;
    _whaleSpoutCooldown -= dt;
    if (_whaleSpoutCooldown <= 0) {
      _whaleSpoutCooldown = OceanReefTuning.whaleSpoutIntervalSeconds;
      final blowhole = whalePosition.translate(54, -58);
      if (blowhole.dx > 40 && blowhole.dx < viewportSize.width - 40) {
        for (var i = 0; i < 2; i++) {
          _spawnBubble(
            blowhole.translate((_random.nextDouble() - 0.5) * 44, -i * 14),
            radius: 19 + _random.nextDouble() * 11,
            isRainbow: true,
          );
        }
      }
    }

    if (_whaleElapsed >= OceanReefTuning.whaleParadeDurationSeconds) {
      _startRound(notify: false);
    }
  }

  void _tickSpots(double dt) {
    for (final spot in _spots) {
      spot.peekPhase += dt * 2.4;
      if (spot.bounceTimer > 0) {
        spot.bounceTimer = math.max(0, spot.bounceTimer - dt);
      }
      if (spot.isOccupied && _phase == OceanReefPhase.exploring) {
        spot.hintBubbleTimer -= dt;
        if (spot.hintBubbleTimer <= 0) {
          spot.hintBubbleTimer =
              OceanReefTuning.spotHintIntervalSeconds +
              _random.nextDouble() * 1.4;
          _spawnBubble(
            spot.position.translate((_random.nextDouble() - 0.5) * 34, -52),
            radius: 12 + _random.nextDouble() * 7,
          );
        }
      }
    }
  }

  void _tickRevealedAnimals(double dt) {
    for (var i = _revealedAnimals.length - 1; i >= 0; i--) {
      final animal = _revealedAnimals[i];
      animal.bobPhase += dt * 4.2;
      if (animal.reactionTimer > 0) {
        animal.reactionTimer = math.max(0, animal.reactionTimer - dt);
      }
      animal.lingerRemaining -= dt;

      if (animal.lingerRemaining <= 0) {
        // Glide smoothly off the nearest side edge once play time finishes.
        final exitDir = animal.facingRight ? 1.0 : -1.0;
        animal.position = animal.position.translate(exitDir * 280 * dt, -20 * dt);
        if (animal.position.dx < -180 ||
            animal.position.dx > viewportSize.width + 180) {
          _revealedAnimals.removeAt(i);
        }
        continue;
      }

      // Playful species-specific swim motion inside safe visible bounds.
      final nextPos = animal.position + animal.velocity * dt;
      var vx = animal.velocity.dx;
      var vy = animal.velocity.dy;

      // Softly steer into the expansive open-water swim zone (except crab on sand).
      if (animal.kind == SeaAnimalKind.crab) {
        vy = 0;
        const sandY = 855.0;
        animal.position = Offset(nextPos.dx, sandY);
      } else {
        final targetY = 340 + math.sin(animal.bobPhase * 0.65) * 125;
        vy += (targetY - nextPos.dy) * 1.4 * dt;
        vy *= math.exp(-1.5 * dt);
        animal.position = Offset(
          nextPos.dx,
          nextPos.dy.clamp(175.0, 680.0),
        );
      }

      // Bounce gently off left/right margins so the animal stays playable.
      if (animal.position.dx < 110) {
        vx = vx.abs().clamp(60.0, 180.0);
        animal.facingRight = true;
      } else if (animal.position.dx > viewportSize.width - 110) {
        vx = -vx.abs().clamp(60.0, 180.0);
        animal.facingRight = false;
      }
      animal.velocity = Offset(vx, vy);

      // Sea turtle leaves a gentle trail of rainbow bubbles!
      if (animal.kind == SeaAnimalKind.turtle) {
        animal.trailTimer -= dt;
        if (animal.trailTimer <= 0) {
          animal.trailTimer = 0.72;
          _spawnBubble(
            animal.position.translate(animal.facingRight ? -48 : 48, -6),
            radius: 16 + _random.nextDouble() * 8,
            isRainbow: true,
          );
        }
      }
    }
  }

  void _tickBubbles(double dt) {
    for (var i = _bubbles.length - 1; i >= 0; i--) {
      final b = _bubbles[i];
      b.wobblePhase += dt * 3.1;
      final driftX = math.sin(b.wobblePhase) * 28 * dt;
      b.position = b.position.translate(driftX, -b.riseSpeed * dt);
      if (b.position.dy < -60) {
        _bubbles.removeAt(i);
      }
    }
  }

  void _tickInkBlobs(double dt) {
    for (var i = _inkBlobs.length - 1; i >= 0; i--) {
      final blob = _inkBlobs[i];
      blob.wobblePhase += dt * 4.6;
      if (blob.squishPulseTimer > 0) {
        blob.squishPulseTimer = math.max(0, blob.squishPulseTimer - dt);
      }
      blob.lifetimeRemaining -= dt;
      final damp = math.exp(-1.2 * dt);
      blob.driftVelocity = Offset(
        blob.driftVelocity.dx * damp,
        (blob.driftVelocity.dy * damp) - 6 * dt,
      );
      final next = blob.position + blob.driftVelocity * dt;
      blob.position = Offset(
        next.dx.clamp(120.0, viewportSize.width - 120.0),
        next.dy.clamp(180.0, 820.0),
      );
      if (blob.lifetimeRemaining <= 0) {
        _inkBlobs.removeAt(i);
      }
    }
  }

  void _squirtInkBlobs(Offset origin, {required int count}) {
    for (var i = 0; i < count; i++) {
      if (_inkBlobs.length >= OceanReefTuning.maxActiveInkBlobs) {
        _inkBlobs.removeAt(0);
      }
      final angle = -math.pi * 0.15 - _random.nextDouble() * math.pi * 0.7;
      final speed = 90 + _random.nextDouble() * 90;
      _inkBlobs.add(
        OceanInkBlob(
          id: _nextEntityId++,
          position: origin.translate(
            (_random.nextDouble() - 0.5) * 60,
            (_random.nextDouble() - 0.5) * 40,
          ),
          radius: 29 + _random.nextDouble() * 10,
          driftVelocity: Offset(
            math.cos(angle) * speed,
            math.sin(angle) * speed,
          ),
          wobblePhase: _random.nextDouble() * math.pi * 2,
          hueIndex: _random.nextInt(4),
        ),
      );
    }
  }

  void _squishInkBlob(
    OceanInkBlob blob, {
    bool fromDrag = false,
    DateTime? now,
    bool notify = true,
  }) {
    blob.squishCount += 1;
    if (blob.squishCount >= OceanReefTuning.inkBlobTouchesToPop) {
      _inkBlobs.remove(blob);
      _playInteractionSound(
        SoundCue.oceanBubblePop,
        fromDrag: fromDrag,
        now: now,
      );
      _emit(
        OceanReefEffectEvent(
          type: OceanReefEffectType.inkPop,
          position: blob.position,
          hueIndex: blob.hueIndex,
          subdued: quietMode,
        ),
      );
    } else {
      blob.squishPulseTimer = 0.55;
      blob.lifetimeRemaining = math.max(blob.lifetimeRemaining, 10.0);
      _playInteractionSound(
        SoundCue.oceanSlimeSquish,
        fromDrag: fromDrag,
        now: now,
      );
      _emit(
        OceanReefEffectEvent(
          type: OceanReefEffectType.inkSquish,
          position: blob.position,
          hueIndex: blob.hueIndex,
        ),
      );
    }
    if (notify) {
      notifyListeners();
    }
  }

  void _popBubble(
    OceanBubble bubble, {
    bool fromDrag = false,
    DateTime? now,
    bool notify = true,
  }) {
    _bubbles.remove(bubble);
    _playInteractionSound(
      SoundCue.oceanBubblePop,
      fromDrag: fromDrag,
      now: now,
    );
    _emit(
      OceanReefEffectEvent(
        type: OceanReefEffectType.bubblePop,
        position: bubble.position,
        subdued: quietMode,
      ),
    );
    if (notify) {
      notifyListeners();
    }
  }

  void _playInteractionSound(
    SoundCue cue, {
    required bool fromDrag,
    DateTime? now,
  }) {
    if (!fromDrag) {
      _audio.play(cue);
      return;
    }
    final timestamp = now ?? _clock.now();
    final last = _lastDragInteractionAudioAt;
    if (last == null ||
        timestamp.difference(last) >=
            OceanReefTuning.dragInteractionAudioCooldown) {
      _lastDragInteractionAudioAt = timestamp;
      _audio.play(cue);
    }
  }

  void _spawnWaterTapBubbles(Offset point) {
    for (var i = 0; i < 2; i++) {
      _spawnBubble(
        point.translate(
          (_random.nextDouble() - 0.5) * 34,
          (_random.nextDouble() - 0.5) * 24,
        ),
        radius: 14 + _random.nextDouble() * 10,
        isRainbow: _random.nextDouble() < 0.3,
      );
    }
    _playWaterBubbleSoundIfReady(_clock.now());
    notifyListeners();
  }

  void _playWaterBubbleSoundIfReady(DateTime now) {
    final last = _lastWaterBubbleAudioAt;
    if (last == null ||
        now.difference(last) >= OceanReefTuning.waterBubbleCooldown) {
      _lastWaterBubbleAudioAt = now;
      _audio.play(SoundCue.oceanBubblePop, volume: 0.75);
    }
  }

  void _spawnBubble(
    Offset position, {
    required double radius,
    bool isRainbow = false,
    DateTime? dragPoppableAfter,
  }) {
    if (_bubbles.length >= OceanReefTuning.maxActiveBubbles) {
      _bubbles.removeAt(0);
    }
    _bubbles.add(
      OceanBubble(
        id: _nextEntityId++,
        position: position,
        radius: radius,
        riseSpeed: 68 + _random.nextDouble() * 48,
        wobblePhase: _random.nextDouble() * math.pi * 2,
        isRainbow: isRainbow,
        dragPoppableAfter: dragPoppableAfter,
      ),
    );
  }

  OceanInkBlob? _nearestInkBlobWithinReach(Offset point) {
    OceanInkBlob? best;
    var bestDist = double.infinity;
    for (final blob in _inkBlobs) {
      final reach = math.max(
        OceanReefTuning.inkBlobHitRadius,
        blob.radius + 18,
      );
      final dist = (blob.position - point).distance;
      if (dist <= reach && dist < bestDist) {
        best = blob;
        bestDist = dist;
      }
    }
    return best;
  }

  OceanBubble? _nearestBubbleWithinReach(Offset point) {
    OceanBubble? best;
    var bestDist = double.infinity;
    for (final bubble in _bubbles) {
      final reach = math.max(
        OceanReefTuning.bubbleHitRadius,
        bubble.radius + 22,
      );
      final dist = (bubble.position - point).distance;
      if (dist <= reach && dist < bestDist) {
        best = bubble;
        bestDist = dist;
      }
    }
    return best;
  }

  RevealedSeaAnimal? _nearestAnimalWithinReach(Offset point) {
    RevealedSeaAnimal? best;
    var bestDist = double.infinity;
    for (final animal in _revealedAnimals) {
      final dist = (animal.position - point).distance;
      if (dist <= OceanReefTuning.animalHitRadius && dist < bestDist) {
        best = animal;
        bestDist = dist;
      }
    }
    return best;
  }

  OceanHidingSpot? _nearestSpotWithinReach(
    Offset point, {
    bool occupiedOnly = false,
  }) {
    OceanHidingSpot? best;
    var bestDist = double.infinity;
    for (final spot in _spots) {
      if (occupiedOnly && !spot.isOccupied) continue;
      final dist = (spot.position - point).distance;
      if (dist <= OceanReefTuning.spotHitRadius && dist < bestDist) {
        best = spot;
        bestDist = dist;
      }
    }
    return best;
  }

  void _interactDuringSleep(Offset point) {
    final cue = _nextSleepCueIsChime
        ? SoundCue.windDownChime
        : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, volume: 0.4);
    _emit(
      OceanReefEffectEvent(
        type: OceanReefEffectType.sleepyZzz,
        position: point,
      ),
    );
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = _parentSettings.windDownActive;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;

    _pointers.clear();
    _lastPointerMoveAt.clear();
    _lastTrailPoints.clear();
    _dragSquishedBlobIds.clear();
    _lastTrailBubbleSpawnAt = null;
    _lastDragInteractionAudioAt = null;

    if (sleepingNow) {
      _revealedAnimals.clear();
      _bubbles.clear();
      _inkBlobs.clear();
      for (final spot in _spots) {
        spot.hiddenAnimal = null;
        spot.bounceTimer = 0;
      }
      _phase = OceanReefPhase.exploring;
      _nextSleepCueIsChime = false;
      notifyListeners();
    } else {
      _startRound(notify: true);
    }
  }

  void _emit(OceanReefEffectEvent event) {
    if (!_effectsController.isClosed) {
      _effectsController.add(event);
    }
  }

  /// Cumulative simulation time in seconds, useful for synchronized sway.
  double get elapsedTime => _elapsedTime;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _parentSettings.removeListener(_handleParentSettingsChanged);
    _effectsController.close();
    super.dispose();
  }
}
