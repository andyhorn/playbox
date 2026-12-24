import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/slime_lab_tuning.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';

/// Current phase of the Slime Lab sandbox World.
enum SlimeLabPhase {
  /// Squishing, stretching, coloring slime, popping bubbles, and digging toys.
  playing,

  /// Rainbow Slime Mega-Celebration after filling the found-toy shelf.
  celebrating,
}

/// The four cozy pastel squeeze-bottle colors that dye the slime puddle.
enum SlimeColorKind {
  /// Warm strawberry pink (`#EC7EA4`).
  strawberryPink(Color(0xFFEC7EA4)),

  /// Cool mint aqua (`#5CC9BE`).
  mintAqua(Color(0xFF5CC9BE)),

  /// Soft lavender grape (`#A57CD4`).
  lavenderGrape(Color(0xFFA57CD4)),

  /// Cheerful sunny mango (`#F5B951`).
  sunnyMango(Color(0xFFF5B951));

  const SlimeColorKind(this.color);

  /// Base storybook slime pigment for this squeeze bottle.
  final Color color;
}

/// Cute painted surprise toys buried inside the translucent slime.
enum SlimeToyKind {
  /// Smiling golden starfish.
  star,

  /// Cheerful yellow rubber ducky.
  duck,

  /// Friendly pastel baby dino.
  dino,

  /// Pearly pink seashell.
  shell,

  /// Sparkling faceted crystal gem.
  gem,

  /// Silly googly-eyed buddy.
  eyes,
}

/// Transient visual effect types emitted by [SlimeLabController].
enum SlimeLabEffectType {
  /// Slime puddle was poked or squished with droplets.
  slimeSquish,

  /// A glossy surface slime bubble popped with a colorful splatter burst.
  bubblePop,

  /// A buried toy wiggled and surfaced closer on its first poke.
  toyPeekWiggle,

  /// A buried surprise toy popped right out of the slime onto the shelf.
  toyUncovered,

  /// A found toy on the display shelf bounced and sparkled on tap.
  foundToyBounce,

  /// A color squeeze bottle splashed fresh pigment into the slime.
  colorSplash,

  /// Finding all toys triggered the Rainbow Slime Mega-Celebration.
  megaCelebrationStart,

  /// Rising sleepy Zzz particles during Wind-Down.
  sleepyZzz,
}

/// Transient visual effect event emitted by [SlimeLabController].
class SlimeLabEffectEvent {
  /// Creates a Slime Lab visual effect event at [position].
  const SlimeLabEffectEvent({
    required this.type,
    required this.position,
    this.color,
    this.toyKind,
    this.subdued = false,
  });

  /// Kind of visual effect to render on the Flame canvas.
  final SlimeLabEffectType type;

  /// Origin coordinate in virtual stage units.
  final Offset position;

  /// Optional pigment color for splashes, pops, or squishes.
  final Color? color;

  /// Optional surprise toy associated with this effect.
  final SlimeToyKind? toyKind;

  /// Whether Quiet Mode asks the canvas to soften celebratory sparkles.
  final bool subdued;
}

/// One of the four color squeeze bottles flanking the slime table.
class SlimeColorPot {
  /// Creates a squeeze bottle for [kind] resting at [position].
  SlimeColorPot({
    required this.id,
    required this.kind,
    required this.position,
  });

  /// Stable index (`0..3`) for this bottle.
  final int id;

  /// Color palette identity for this bottle.
  final SlimeColorKind kind;

  /// Center coordinate in virtual stage units.
  final Offset position;

  /// Remaining seconds of squeeze-bounce animation after a tap.
  double bounceTimer = 0;

  /// Base pigment color of this squeeze bottle.
  Color get color => kind.color;
}

/// An expanding translucent squish ripple ring across the slime surface.
class SlimeSquishRipple {
  /// Creates a squish ripple starting at [position].
  SlimeSquishRipple({
    required this.id,
    required this.position,
    this.maxRadius = 118,
  });

  /// Unique id within the session.
  final int id;

  /// Origin point on the slime surface.
  final Offset position;

  /// Maximum radius reached at the end of the ripple.
  final double maxRadius;

  /// Elapsed ripple age in seconds.
  double age = 0;

  /// Normalized ripple lifecycle progress (`0..1`).
  double get progress =>
      (age / SlimeLabTuning.squishRippleDurationSeconds).clamp(0.0, 1.0);
}

/// An elastic stretch pull attached to a pointer dragging the slime contour.
class SlimeStretchPull {
  /// Creates an elastic stretch anchored at [anchor] pulled toward [targetPoint].
  SlimeStretchPull({
    required this.pointerId,
    required this.anchor,
    required this.targetPoint,
  }) : currentPoint = targetPoint;

  /// Active pointer id driving this stretch (or last pointer id once released).
  final int pointerId;

  /// Rest point on the slime contour where the pull originated.
  final Offset anchor;

  /// Current rendered tip of the stretched slime lobe.
  Offset currentPoint;

  /// Target pull destination while dragging (snaps to [anchor] on release).
  Offset targetPoint;

  /// Elastic spring velocity used during snap-back bounce.
  Offset velocity = Offset.zero;

  /// Whether the finger has lifted and this lobe is springing back.
  bool isReleased = false;

  /// Peak stretch distance achieved while dragging, for snap-back jiggle.
  double maxDistance = 0;

  /// Current displacement vector from [anchor].
  Offset get displacement => currentPoint - anchor;
}

/// A glossy, poppable slime bubble sitting on top of the slime puddle.
class SlimeBubble {
  /// Creates a surface slime bubble at [position].
  SlimeBubble({
    required this.id,
    required this.position,
    required this.radius,
    required this.wobblePhase,
    required this.color,
    this.isRainbow = false,
  });

  /// Unique id within the session.
  final int id;

  /// Center coordinate in virtual stage units.
  Offset position;

  /// Full inflated bubble radius in stage units.
  final double radius;

  /// Phase offset for gentle jelly wobble.
  double wobblePhase;

  /// Slime pigment tinting this bubble.
  final Color color;

  /// Whether this bubble shimmers with rainbow celebration highlights.
  final bool isRainbow;

  /// Smooth inflation scale (`0..1`) when first formed.
  double growProgress = 0.25;

  /// Remaining seconds before gently deflating on its own.
  double lifetimeRemaining = SlimeLabTuning.bubbleLifetimeSeconds;
}

/// A surprise toy partially buried inside the translucent slime puddle.
class BuriedSlimeToy {
  /// Creates a buried toy of [kind] at slot [slotIndex] and [position].
  BuriedSlimeToy({
    required this.id,
    required this.slotIndex,
    required this.kind,
    required this.position,
    required this.wigglePhase,
  });

  /// Unique id within the session.
  final int id;

  /// Anchor slot index (`0..5`) in [SlimeLabTuning.buriedSlotOffsets].
  final int slotIndex;

  /// Toy species determining its painted sprite.
  final SlimeToyKind kind;

  /// Center coordinate inside the slime puddle.
  final Offset position;

  /// Continuous animation phase for gentle peeking wiggle & glint.
  double wigglePhase;

  /// Number of pokes/squishes received (`0` deep, `1` surfaced, `2` pops out).
  int pokes = 0;

  /// Remaining seconds of excited wiggle pulse after a poke.
  double wiggleTimer = 0;

  /// Smooth entrance progress (`0..1`) when sinking into the slime.
  double settleProgress = 0;
}

/// An uncovered surprise toy displayed on the cozy shelf arc above the slime.
class FoundSlimeToy {
  /// Creates a found toy hopping from [startPosition] to [shelfPosition].
  FoundSlimeToy({
    required this.id,
    required this.shelfIndex,
    required this.kind,
    required this.startPosition,
    required this.shelfPosition,
    required this.bobPhase,
  });

  /// Unique id within the session.
  final int id;

  /// Display shelf slot (`0..4`).
  final int shelfIndex;

  /// Toy species determining its painted sprite.
  final SlimeToyKind kind;

  /// Slime coordinate where the toy popped out.
  final Offset startPosition;

  /// Final resting coordinate on the display shelf.
  final Offset shelfPosition;

  /// Continuous animation phase for gentle shelf bobbing.
  double bobPhase;

  /// Hop-arc animation progress (`0..1`) from slime to shelf.
  double hopProgress = 0;

  /// Remaining seconds of joyful bounce after a child taps this found toy.
  double bounceTimer = 0;

  /// Number of times the child has tapped this found toy on the shelf.
  int bounceCount = 0;

  /// Current animated position along the parabolic hop arc to [shelfPosition].
  Offset get currentPosition {
    if (hopProgress >= 1.0) return shelfPosition;
    final t = hopProgress.clamp(0.0, 1.0);
    final eased = 1.0 - math.pow(1.0 - t, 3).toDouble();
    final linear = Offset.lerp(startPosition, shelfPosition, eased)!;
    final arcLift = math.sin(t * math.pi) * 115;
    return linear.translate(0, -arcLift);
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

/// Pure-Dart controller for the Slime Lab squishy sandbox & surprise-finding World.
class SlimeLabController extends ChangeNotifier {
  /// Creates a Slime Lab controller backed by [audio], [clock], and
  /// [parentSettings].
  SlimeLabController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    math.Random? random,
    this.viewportSize = defaultViewportSize,
  }) : _parentSettings = parentSettings,
       _random = random ?? math.Random(),
       _wasSleeping = parentSettings.windDownActive {
    _parentSettings.addListener(_handleParentSettingsChanged);
    _initColorPots();
    if (!_wasSleeping) {
      _startFreshBatch(notify: false);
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

  final StreamController<SlimeLabEffectEvent> _effectsController =
      StreamController<SlimeLabEffectEvent>.broadcast(sync: true);

  final List<SlimeColorPot> _colorPots = [];
  final List<SlimeSquishRipple> _ripples = [];
  final List<SlimeStretchPull> _stretches = [];
  final List<SlimeBubble> _bubbles = [];
  final List<BuriedSlimeToy> _buriedToys = [];
  final List<FoundSlimeToy> _foundToys = [];

  final Map<int, Offset> _pointers = {};
  final Map<int, Offset> _lastBubbleTrailPoints = {};
  final Map<int, Set<int>> _dragPokedToyIds = {};

  SlimeLabPhase _phase = SlimeLabPhase.playing;
  SlimeColorKind _currentColorKind = SlimeColorKind.strawberryPink;
  Color _previousSlimeColor = SlimeColorKind.strawberryPink.color;
  Color _targetSlimeColor = SlimeColorKind.strawberryPink.color;
  double _colorBlendProgress = 1.0;

  double _jiggleAmplitude = 0;
  double _jigglePhase = 0;
  double _elapsedTime = 0;
  double _celebrationElapsed = 0;
  double _celebrationBubbleCooldown = 0;
  int _completedBatches = 0;
  int _nextEntityId = 1;
  DateTime? _lastDragSquishAudioAt;
  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;
  bool _disposed = false;

  /// Current World phase (`playing` or `celebrating`).
  SlimeLabPhase get phase => _phase;

  /// Currently selected slime color palette kind.
  SlimeColorKind get currentColorKind => _currentColorKind;

  /// Previous slime pigment color during a smooth swirl transition.
  Color get previousSlimeColor => _previousSlimeColor;

  /// Target slime pigment color during a smooth swirl transition.
  Color get targetSlimeColor => _targetSlimeColor;

  /// Smooth color-blend progress (`0..1`).
  double get colorBlendProgress => _colorBlendProgress;

  /// Currently rendered slime color (blending smoothly or cycling rainbow).
  Color get currentSlimeColor {
    if (_phase == SlimeLabPhase.celebrating) {
      return _rainbowColorAt(_celebrationElapsed * 1.4);
    }
    final t = _colorBlendProgress.clamp(0.0, 1.0);
    final smooth = t * t * (3 - 2 * t);
    return Color.lerp(_previousSlimeColor, _targetSlimeColor, smooth)!;
  }

  /// Current slime contour jiggle energy (`0..1`).
  double get jiggleAmplitude => _jiggleAmplitude;

  /// Continuous phase driving slime contour jiggle oscillation.
  double get jigglePhase => _jigglePhase;

  /// Cumulative simulation time in seconds for synchronized idle motion.
  double get elapsedTime => _elapsedTime;

  /// Normalized progress (`0..1`) through the active Rainbow Slime Celebration.
  double get celebrationProgress => _phase == SlimeLabPhase.celebrating
      ? (_celebrationElapsed / SlimeLabTuning.celebrationDurationSeconds).clamp(
          0.0,
          1.0,
        )
      : 0.0;

  /// Number of completed 5-toy Mega-Celebration batches in this visit.
  int get completedBatches => _completedBatches;

  /// The four color squeeze bottles flanking the craft table.
  List<SlimeColorPot> get colorPots => List.unmodifiable(_colorPots);

  /// Active squish ripples expanding across the slime surface.
  List<SlimeSquishRipple> get ripples => List.unmodifiable(_ripples);

  /// Active elastic stretch pulls (both held and springing back).
  List<SlimeStretchPull> get stretches => List.unmodifiable(_stretches);

  /// Active glossy poppable slime bubbles on top of the slime.
  List<SlimeBubble> get bubbles => List.unmodifiable(_bubbles);

  /// Surprise toys currently buried inside the translucent slime.
  List<BuriedSlimeToy> get buriedToys => List.unmodifiable(_buriedToys);

  /// Uncovered surprise toys displayed on the cozy shelf arc above the slime.
  List<FoundSlimeToy> get foundToys => List.unmodifiable(_foundToys);

  /// Whether Wind-Down sleep mode is active.
  bool get isSleeping => _parentSettings.windDownActive;

  /// Whether Quiet Mode is active.
  bool get quietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects for the Flame canvas.
  Stream<SlimeLabEffectEvent> get effects => _effectsController.stream;

  /// Returns whether [point] lies inside the slime puddle ellipse (plus [margin]).
  bool isInsideSlime(Offset point, {double margin = 0}) {
    final dx = point.dx - SlimeLabTuning.slimeCenter.dx;
    final dy = point.dy - SlimeLabTuning.slimeCenter.dy;
    final rx = SlimeLabTuning.slimeRadiusX + margin;
    final ry = SlimeLabTuning.slimeRadiusY + margin;
    return (dx * dx) / (rx * rx) + (dy * dy) / (ry * ry) <= 1.0;
  }

  /// Advances slime physics, ripples, stretch snap-backs, bubbles, toys,
  /// color blending, and Rainbow Slime Mega-Celebration by [dt] seconds.
  void tick(double dt) {
    if (_disposed || dt <= 0 || isSleeping) return;
    _elapsedTime += dt;

    // Smooth color swirl blend.
    if (_colorBlendProgress < 1.0) {
      _colorBlendProgress =
          (_colorBlendProgress + dt / SlimeLabTuning.colorBlendDurationSeconds)
              .clamp(0.0, 1.0);
    }

    // Damped slime contour jiggle.
    _jigglePhase += dt * 13.5;
    if (_jiggleAmplitude > 0) {
      _jiggleAmplitude *= math.exp(-3.8 * dt);
      if (_jiggleAmplitude < 0.005) {
        _jiggleAmplitude = 0;
      }
    }

    _tickColorPots(dt);
    _tickRipples(dt);
    _tickStretches(dt);
    _tickBubbles(dt);
    _tickBuriedToys(dt);
    _tickFoundToys(dt);

    if (_phase == SlimeLabPhase.celebrating) {
      _tickCelebration(dt);
    }

    notifyListeners();
  }

  /// Handles a pointer landing at virtual stage coordinate [point].
  void handlePointerDown(int pointer, Offset point) {
    if (_disposed) return;
    if (isSleeping) {
      _interactDuringSleep(point);
      return;
    }

    _pointers[pointer] = point;
    _lastBubbleTrailPoints[pointer] = point;
    _dragPokedToyIds[pointer] = {};

    // 1. Color squeeze bottles along the table edges.
    final pot = _nearestPotWithinReach(point);
    if (pot != null) {
      _tapColorPot(pot);
      return;
    }

    // 2. Uncovered surprise toys resting on the cozy display shelf.
    final foundToy = _nearestFoundToyWithinReach(point);
    if (foundToy != null) {
      _tapFoundToy(foundToy);
      return;
    }

    // 3. Buried surprise toys peeking through the slime (never stolen by bubbles).
    final buriedToy = _nearestBuriedToyWithinReach(point);
    if (buriedToy != null) {
      _dragPokedToyIds[pointer]!.add(buriedToy.id);
      _startStretchForPointer(pointer, point);
      _pokeBuriedToy(buriedToy);
      return;
    }

    // 4. Glossy poppable bubbles on the slime surface.
    final bubble = _nearestBubbleWithinReach(point);
    if (bubble != null) {
      _popBubble(bubble);
      return;
    }

    // 5. Big squishy slime puddle: squish ripple + elastic stretch + bubbles!
    if (isInsideSlime(point, margin: SlimeLabTuning.stretchStartMargin)) {
      _startStretchForPointer(pointer, point);
      _pokeSlime(point);
      return;
    }

    // 6. Friendly tabletop tap: gentle slime jiggle + welcome bubble near rim.
    final rimPoint = _clampPointInsideSlime(point, inset: 34);
    _impulseJiggle(0.28);
    _spawnBubble(rimPoint, radius: 22);
    _audio.play(SoundCue.slimeSquish, volume: 0.7);
    _emit(
      SlimeLabEffectEvent(
        type: SlimeLabEffectType.slimeSquish,
        position: rimPoint,
        color: currentSlimeColor,
      ),
    );
    notifyListeners();
  }

  /// Handles a pointer dragging/stretching across the table at [point].
  void handlePointerMove(int pointer, Offset point) {
    if (_disposed || isSleeping) return;
    final previous = _pointers[pointer];
    if (previous == null) return;
    _pointers[pointer] = point;

    var changed = false;

    // 1. Swipe-pop any surface bubbles crossed by the finger.
    final poppedBubbles = [
      for (final bubble in _bubbles)
        if (_distanceToSegment(bubble.position, previous, point) <=
            math.max(SlimeLabTuning.bubbleHitRadius, bubble.radius + 18))
          bubble,
    ];
    for (final bubble in poppedBubbles) {
      _popBubble(bubble);
      changed = true;
    }

    // 2. Squish-drag across buried toys to help dig them out!
    final alreadyPoked = _dragPokedToyIds.putIfAbsent(pointer, () => {});
    final crossedToys = [
      for (final toy in _buriedToys)
        if (_distanceToSegment(toy.position, previous, point) <=
            SlimeLabTuning.buriedToyHitRadius)
          toy,
    ];
    final crossedIds = {for (final t in crossedToys) t.id};
    alreadyPoked.removeWhere((id) => !crossedIds.contains(id));
    for (final toy in crossedToys) {
      if (alreadyPoked.add(toy.id)) {
        _pokeBuriedToy(toy);
        changed = true;
      }
    }

    // 3. Elastic slime stretch pull!
    var stretch = _activeStretchForPointer(pointer);
    if (stretch == null &&
        isInsideSlime(point, margin: SlimeLabTuning.stretchStartMargin * 0.5)) {
      stretch = _startStretchForPointer(pointer, point);
      _impulseJiggle(0.45);
      _playDragSquishAudioIfReady();
      changed = true;
    }
    if (stretch != null) {
      final clampedTarget = _clampStretchPoint(stretch.anchor, point);
      stretch.targetPoint = clampedTarget;
      stretch.currentPoint = Offset.lerp(
        stretch.currentPoint,
        clampedTarget,
        0.72,
      )!;
      final dist = (stretch.currentPoint - stretch.anchor).distance;
      if (dist > stretch.maxDistance) {
        stretch.maxDistance = dist;
      }
      _impulseJiggle((0.25 + dist / 420).clamp(0.25, 0.72));

      final lastTrail = _lastBubbleTrailPoints[pointer] ?? previous;
      if ((point - lastTrail).distance >=
          SlimeLabTuning.dragBubbleTrailSpacing) {
        _lastBubbleTrailPoints[pointer] = point;
        _playDragSquishAudioIfReady();
        if (isInsideSlime(point, margin: -18)) {
          _spawnBubble(
            _offsetAwayFromBuriedToys(point),
            radius:
                SlimeLabTuning.bubbleMinRadius +
                _random.nextDouble() *
                    (SlimeLabTuning.bubbleMaxRadius -
                        SlimeLabTuning.bubbleMinRadius),
            isRainbow: _phase == SlimeLabPhase.celebrating,
          );
        }
      }
      changed = true;
    }

    if (changed) {
      notifyListeners();
    }
  }

  /// Handles a pointer lifting or cancelling.
  void handlePointerEnd(int pointer) {
    _pointers.remove(pointer);
    _lastBubbleTrailPoints.remove(pointer);
    _dragPokedToyIds.remove(pointer);

    final stretch = _activeStretchForPointer(pointer);
    if (stretch != null) {
      stretch.isReleased = true;
      stretch.targetPoint = stretch.anchor;
      final snapStrength = (stretch.maxDistance / 160).clamp(0.25, 1.0);
      _impulseJiggle(snapStrength);
      if (stretch.maxDistance >= 48) {
        _audio.play(SoundCue.slimeSquish, volume: 0.85);
      }
      notifyListeners();
    }
  }

  void _initColorPots() {
    _colorPots.clear();
    const kinds = SlimeColorKind.values;
    for (var i = 0; i < kinds.length; i++) {
      _colorPots.add(
        SlimeColorPot(
          id: i,
          kind: kinds[i],
          position: SlimeLabTuning.colorPotPositions[i],
        ),
      );
    }
  }

  void _startFreshBatch({required bool notify}) {
    _phase = SlimeLabPhase.playing;
    _foundToys.clear();
    _buriedToys.clear();

    final slotIndices = [
      for (var i = 0; i < SlimeLabTuning.buriedSlotOffsets.length; i++) i,
    ]..shuffle(_random);
    final kinds = List<SlimeToyKind>.from(SlimeToyKind.values)
      ..shuffle(_random);

    final count = math.min(
      SlimeLabTuning.activeBuriedCount,
      SlimeLabTuning.buriedSlotOffsets.length,
    );
    for (var i = 0; i < count; i++) {
      final slot = slotIndices[i];
      _buriedToys.add(
        BuriedSlimeToy(
          id: _nextEntityId++,
          slotIndex: slot,
          kind: kinds[i % kinds.length],
          position:
              SlimeLabTuning.slimeCenter +
              SlimeLabTuning.buriedSlotOffsets[slot],
          wigglePhase: i * 1.4,
        )..settleProgress = 1.0,
      );
    }

    // Seed two glossy bubbles so the slime immediately invites poking & popping.
    for (var i = 0; i < 2; i++) {
      final spot = SlimeLabTuning.slimeCenter.translate(
        (i == 0 ? -68.0 : 72.0),
        (i == 0 ? -10.0 : 16.0),
      );
      _spawnBubble(
        _offsetAwayFromBuriedToys(spot),
        radius: 22 + i * 4.0,
      );
    }

    if (notify) {
      notifyListeners();
    }
  }

  void _tapColorPot(SlimeColorPot pot) {
    pot.bounceTimer = SlimeLabTuning.potBounceSeconds;
    _previousSlimeColor = currentSlimeColor;
    _currentColorKind = pot.kind;
    _targetSlimeColor = pot.color;
    _colorBlendProgress = 0.0;
    _impulseJiggle(0.82);

    _audio.play(SoundCue.slimeColorSplash);
    _emit(
      SlimeLabEffectEvent(
        type: SlimeLabEffectType.colorSplash,
        position: pot.position,
        color: pot.color,
        subdued: quietMode,
      ),
    );

    // Add a splash ripple near the side of the slime closest to the bottle.
    final splashSpot = _clampPointInsideSlime(pot.position, inset: 46);
    _ripples.add(
      SlimeSquishRipple(
        id: _nextEntityId++,
        position: splashSpot,
        maxRadius: 150,
      ),
    );
    _spawnBubble(
      _offsetAwayFromBuriedToys(splashSpot),
      radius: 24,
      color: pot.color,
    );

    notifyListeners();
  }

  void _pokeSlime(Offset point) {
    final insidePoint = _clampPointInsideSlime(point, inset: 26);
    _ripples.add(
      SlimeSquishRipple(
        id: _nextEntityId++,
        position: insidePoint,
      ),
    );
    _impulseJiggle(0.75);
    _audio.play(SoundCue.slimeSquish);
    _emit(
      SlimeLabEffectEvent(
        type: SlimeLabEffectType.slimeSquish,
        position: insidePoint,
        color: currentSlimeColor,
      ),
    );

    // Spawn 1–2 glossy poppable slime bubbles on top!
    final bubbleCount = 1 + _random.nextInt(2);
    for (var i = 0; i < bubbleCount; i++) {
      final offset = Offset(
        (_random.nextDouble() - 0.5) * 90,
        (_random.nextDouble() - 0.5) * 70,
      );
      final candidate = _clampPointInsideSlime(insidePoint + offset, inset: 34);
      _spawnBubble(
        _offsetAwayFromBuriedToys(candidate),
        radius:
            SlimeLabTuning.bubbleMinRadius +
            _random.nextDouble() *
                (SlimeLabTuning.bubbleMaxRadius -
                    SlimeLabTuning.bubbleMinRadius),
        isRainbow: _phase == SlimeLabPhase.celebrating,
      );
    }

    notifyListeners();
  }

  void _pokeBuriedToy(BuriedSlimeToy toy) {
    toy.pokes += 1;
    _ripples.add(
      SlimeSquishRipple(
        id: _nextEntityId++,
        position: toy.position,
        maxRadius: 108,
      ),
    );
    _impulseJiggle(0.8);

    if (toy.pokes < SlimeLabTuning.pokesToUncover) {
      toy.wiggleTimer = SlimeLabTuning.buriedWiggleSeconds;
      _audio.play(SoundCue.slimeSquish);
      _emit(
        SlimeLabEffectEvent(
          type: SlimeLabEffectType.toyPeekWiggle,
          position: toy.position,
          color: currentSlimeColor,
          toyKind: toy.kind,
        ),
      );
      notifyListeners();
      return;
    }

    // 2nd poke: pop the hidden surprise toy right out of the slime!
    _buriedToys.remove(toy);
    _audio.play(SoundCue.slimeTreasurePop);
    _emit(
      SlimeLabEffectEvent(
        type: SlimeLabEffectType.toyUncovered,
        position: toy.position,
        color: currentSlimeColor,
        toyKind: toy.kind,
        subdued: quietMode,
      ),
    );

    if (_foundToys.length < SlimeLabTuning.batchTarget) {
      final shelfIndex = _foundToys.length;
      _foundToys.add(
        FoundSlimeToy(
          id: _nextEntityId++,
          shelfIndex: shelfIndex,
          kind: toy.kind,
          startPosition: toy.position,
          shelfPosition: SlimeLabTuning.foundShelfPositions[shelfIndex],
          bobPhase: _random.nextDouble() * math.pi * 2,
        ),
      );
    }

    if (_phase == SlimeLabPhase.playing &&
        _foundToys.length >= SlimeLabTuning.batchTarget) {
      _startMegaCelebration();
    } else if (_phase == SlimeLabPhase.playing) {
      _refillOneBuriedToy(avoidSlotIndex: toy.slotIndex);
    }

    notifyListeners();
  }

  void _tapFoundToy(FoundSlimeToy toy) {
    toy.bounceTimer = SlimeLabTuning.foundToyBounceSeconds;
    toy.bounceCount += 1;
    _audio.play(SoundCue.slimeTreasurePop);
    _emit(
      SlimeLabEffectEvent(
        type: SlimeLabEffectType.foundToyBounce,
        position: toy.currentPosition,
        color: currentSlimeColor,
        toyKind: toy.kind,
        subdued: quietMode,
      ),
    );
    notifyListeners();
  }

  void _popBubble(SlimeBubble bubble) {
    _bubbles.remove(bubble);
    _audio.play(SoundCue.slimeBubblePop);
    _emit(
      SlimeLabEffectEvent(
        type: SlimeLabEffectType.bubblePop,
        position: bubble.position,
        color: bubble.color,
        subdued: quietMode,
      ),
    );
    notifyListeners();
  }

  void _refillOneBuriedToy({required int avoidSlotIndex}) {
    if (_buriedToys.length >= SlimeLabTuning.activeBuriedCount) return;

    final usedSlots = {for (final t in _buriedToys) t.slotIndex};
    final openSlots = [
      for (var i = 0; i < SlimeLabTuning.buriedSlotOffsets.length; i++)
        if (!usedSlots.contains(i) && i != avoidSlotIndex) i,
    ];
    if (openSlots.isEmpty) return;

    final chosenSlot = openSlots[_random.nextInt(openSlots.length)];
    final activeKinds = {for (final t in _buriedToys) t.kind};
    final freshKinds = [
      for (final kind in SlimeToyKind.values)
        if (!activeKinds.contains(kind)) kind,
    ];
    final pool = freshKinds.isNotEmpty ? freshKinds : SlimeToyKind.values;
    final kind = pool[_random.nextInt(pool.length)];

    _buriedToys.add(
      BuriedSlimeToy(
        id: _nextEntityId++,
        slotIndex: chosenSlot,
        kind: kind,
        position:
            SlimeLabTuning.slimeCenter +
            SlimeLabTuning.buriedSlotOffsets[chosenSlot],
        wigglePhase: _random.nextDouble() * math.pi * 2,
      ),
    );
  }

  void _startMegaCelebration() {
    _phase = SlimeLabPhase.celebrating;
    _celebrationElapsed = 0;
    _celebrationBubbleCooldown = 0.2;
    _completedBatches += 1;
    _impulseJiggle(1.0);

    // Bounce every found toy on the display shelf in celebration!
    for (final toy in _foundToys) {
      toy.bounceTimer = SlimeLabTuning.foundToyBounceSeconds;
    }

    if (!quietMode) {
      _audio.play(
        SoundCue.celebrationFanfare,
        intensity: SoundIntensity.loudAlert,
      );
    }
    _audio.play(SoundCue.slimeColorSplash);
    _emit(
      SlimeLabEffectEvent(
        type: SlimeLabEffectType.megaCelebrationStart,
        position: SlimeLabTuning.slimeCenter,
        color: currentSlimeColor,
        subdued: quietMode,
      ),
    );
  }

  void _tickCelebration(double dt) {
    _celebrationElapsed += dt;
    _celebrationBubbleCooldown -= dt;
    if (_celebrationBubbleCooldown <= 0) {
      _celebrationBubbleCooldown =
          SlimeLabTuning.celebrationBubbleIntervalSeconds;
      final angle = _random.nextDouble() * math.pi * 2;
      final dist = 0.25 + _random.nextDouble() * 0.6;
      final spot = SlimeLabTuning.slimeCenter.translate(
        math.cos(angle) * SlimeLabTuning.slimeRadiusX * dist,
        math.sin(angle) * SlimeLabTuning.slimeRadiusY * dist,
      );
      _spawnBubble(
        spot,
        radius: 22 + _random.nextDouble() * 10,
        color: _rainbowColorAt(_celebrationElapsed * 2.1 + angle),
        isRainbow: true,
      );
    }

    if (_celebrationElapsed >= SlimeLabTuning.celebrationDurationSeconds) {
      // Transition slime smoothly to a fresh color and sink a fresh batch!
      const allColors = SlimeColorKind.values;
      final nextIndex = (_currentColorKind.index + 1) % allColors.length;
      _previousSlimeColor = currentSlimeColor;
      _currentColorKind = allColors[nextIndex];
      _targetSlimeColor = _currentColorKind.color;
      _colorBlendProgress = 0.0;
      _startFreshBatch(notify: false);
    }
  }

  void _tickColorPots(double dt) {
    for (final pot in _colorPots) {
      if (pot.bounceTimer > 0) {
        pot.bounceTimer = math.max(0, pot.bounceTimer - dt);
      }
    }
  }

  void _tickRipples(double dt) {
    for (var i = _ripples.length - 1; i >= 0; i--) {
      final ripple = _ripples[i];
      ripple.age += dt;
      if (ripple.age >= SlimeLabTuning.squishRippleDurationSeconds) {
        _ripples.removeAt(i);
      }
    }
  }

  void _tickStretches(double dt) {
    const springStiffness = 140.0;
    const springDamping = 12.0;

    for (var i = _stretches.length - 1; i >= 0; i--) {
      final s = _stretches[i];
      if (!s.isReleased) {
        s.currentPoint = Offset.lerp(
          s.currentPoint,
          s.targetPoint,
          (dt * 20).clamp(0.0, 1.0),
        )!;
        continue;
      }

      // Elastic damped spring snap-back toward anchor!
      final delta = s.anchor - s.currentPoint;
      final accel = delta * springStiffness - s.velocity * springDamping;
      s.velocity += accel * dt;
      s.currentPoint += s.velocity * dt;

      if (delta.distance < 2.0 && s.velocity.distance < 12.0) {
        _stretches.removeAt(i);
      }
    }
  }

  void _tickBubbles(double dt) {
    for (var i = _bubbles.length - 1; i >= 0; i--) {
      final b = _bubbles[i];
      b.wobblePhase += dt * 3.8;
      if (b.growProgress < 1.0) {
        b.growProgress = (b.growProgress + dt * 5.0).clamp(0.0, 1.0);
      }
      b.lifetimeRemaining -= dt;
      if (b.lifetimeRemaining <= 0) {
        _bubbles.removeAt(i);
      }
    }
  }

  void _tickBuriedToys(double dt) {
    for (final toy in _buriedToys) {
      toy.wigglePhase += dt * (toy.pokes > 0 ? 4.4 : 2.5);
      if (toy.wiggleTimer > 0) {
        toy.wiggleTimer = math.max(0, toy.wiggleTimer - dt);
      }
      if (toy.settleProgress < 1.0) {
        toy.settleProgress = (toy.settleProgress + dt * 2.8).clamp(0.0, 1.0);
      }
    }
  }

  void _tickFoundToys(double dt) {
    for (final toy in _foundToys) {
      toy.bobPhase += dt * 3.0;
      if (toy.hopProgress < 1.0) {
        toy.hopProgress =
            (toy.hopProgress + dt / SlimeLabTuning.foundToyHopDurationSeconds)
                .clamp(0.0, 1.0);
      }
      if (toy.bounceTimer > 0) {
        toy.bounceTimer = math.max(0, toy.bounceTimer - dt);
      }
    }
  }

  SlimeStretchPull _startStretchForPointer(int pointer, Offset point) {
    final existing = _activeStretchForPointer(pointer);
    if (existing != null) return existing;
    final anchor = _clampPointInsideSlime(point, inset: 12);
    final stretch = SlimeStretchPull(
      pointerId: pointer,
      anchor: anchor,
      targetPoint: point,
    );
    _stretches.add(stretch);
    return stretch;
  }

  SlimeStretchPull? _activeStretchForPointer(int pointer) {
    for (final s in _stretches) {
      if (!s.isReleased && s.pointerId == pointer) return s;
    }
    return null;
  }

  void _spawnBubble(
    Offset position, {
    required double radius,
    Color? color,
    bool isRainbow = false,
  }) {
    if (_bubbles.length >= SlimeLabTuning.maxActiveBubbles) {
      _bubbles.removeAt(0);
    }
    _bubbles.add(
      SlimeBubble(
        id: _nextEntityId++,
        position: position,
        radius: radius,
        wobblePhase: _random.nextDouble() * math.pi * 2,
        color: color ?? currentSlimeColor,
        isRainbow: isRainbow,
      ),
    );
  }

  Offset _clampPointInsideSlime(Offset point, {double inset = 0}) {
    final rx = math.max(20.0, SlimeLabTuning.slimeRadiusX - inset);
    final ry = math.max(20.0, SlimeLabTuning.slimeRadiusY - inset);
    final dx = point.dx - SlimeLabTuning.slimeCenter.dx;
    final dy = point.dy - SlimeLabTuning.slimeCenter.dy;
    final norm = math.sqrt((dx * dx) / (rx * rx) + (dy * dy) / (ry * ry));
    if (norm <= 1.0 || norm == 0) return point;
    return Offset(
      SlimeLabTuning.slimeCenter.dx + dx / norm,
      SlimeLabTuning.slimeCenter.dy + dy / norm,
    );
  }

  Offset _clampStretchPoint(Offset anchor, Offset rawTarget) {
    // Limit pull distance both from the anchor and from the puddle center.
    var target = rawTarget;
    final fromAnchor = target - anchor;
    if (fromAnchor.distance > SlimeLabTuning.maxStretchExtension) {
      target =
          anchor +
          fromAnchor *
              (SlimeLabTuning.maxStretchExtension / fromAnchor.distance);
    }
    final fromCenter = target - SlimeLabTuning.slimeCenter;
    if (fromCenter.distance > SlimeLabTuning.maxStretchDistance) {
      target =
          SlimeLabTuning.slimeCenter +
          fromCenter *
              (SlimeLabTuning.maxStretchDistance / fromCenter.distance);
    }
    return Offset(
      target.dx.clamp(120.0, viewportSize.width - 120.0),
      target.dy.clamp(240.0, viewportSize.height - 105.0),
    );
  }

  Offset _offsetAwayFromBuriedToys(Offset candidate) {
    var adjusted = candidate;
    for (final toy in _buriedToys) {
      final delta = adjusted - toy.position;
      if (delta.distance < 58) {
        final dir = delta.distance > 1
            ? delta / delta.distance
            : const Offset(0, -1);
        adjusted = _clampPointInsideSlime(
          toy.position + dir * 64,
          inset: 30,
        );
      }
    }
    return adjusted;
  }

  void _impulseJiggle(double amount) {
    _jiggleAmplitude = math.max(_jiggleAmplitude, amount).clamp(0.0, 1.0);
  }

  void _playDragSquishAudioIfReady() {
    final now = _clock.now();
    final last = _lastDragSquishAudioAt;
    if (last == null ||
        now.difference(last) >= SlimeLabTuning.dragSquishAudioCooldown) {
      _lastDragSquishAudioAt = now;
      _audio.play(SoundCue.slimeSquish, volume: 0.72);
    }
  }

  Color _rainbowColorAt(double t) {
    const palette = SlimeColorKind.values;
    final scaled = (t % palette.length + palette.length) % palette.length;
    final indexA = scaled.floor() % palette.length;
    final indexB = (indexA + 1) % palette.length;
    final frac = scaled - indexA;
    return Color.lerp(palette[indexA].color, palette[indexB].color, frac)!;
  }

  SlimeColorPot? _nearestPotWithinReach(Offset point) {
    SlimeColorPot? best;
    var bestDist = double.infinity;
    for (final pot in _colorPots) {
      final dist = (pot.position - point).distance;
      if (dist <= SlimeLabTuning.potHitRadius && dist < bestDist) {
        best = pot;
        bestDist = dist;
      }
    }
    return best;
  }

  FoundSlimeToy? _nearestFoundToyWithinReach(Offset point) {
    FoundSlimeToy? best;
    var bestDist = double.infinity;
    for (final toy in _foundToys) {
      final dist = (toy.currentPosition - point).distance;
      if (dist <= SlimeLabTuning.foundToyHitRadius && dist < bestDist) {
        best = toy;
        bestDist = dist;
      }
    }
    return best;
  }

  BuriedSlimeToy? _nearestBuriedToyWithinReach(Offset point) {
    BuriedSlimeToy? best;
    var bestDist = double.infinity;
    for (final toy in _buriedToys) {
      final dist = (toy.position - point).distance;
      if (dist <= SlimeLabTuning.buriedToyHitRadius && dist < bestDist) {
        best = toy;
        bestDist = dist;
      }
    }
    return best;
  }

  SlimeBubble? _nearestBubbleWithinReach(Offset point) {
    SlimeBubble? best;
    var bestDist = double.infinity;
    for (final bubble in _bubbles) {
      final reach = math.max(
        SlimeLabTuning.bubbleHitRadius,
        bubble.radius + 20,
      );
      final dist = (bubble.position - point).distance;
      if (dist <= reach && dist < bestDist) {
        best = bubble;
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
      SlimeLabEffectEvent(
        type: SlimeLabEffectType.sleepyZzz,
        position: point,
      ),
    );
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = _parentSettings.windDownActive;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;

    _pointers.clear();
    _lastBubbleTrailPoints.clear();
    _dragPokedToyIds.clear();

    if (sleepingNow) {
      _bubbles.clear();
      _stretches.clear();
      _ripples.clear();
      _jiggleAmplitude = 0;
      for (final pot in _colorPots) {
        pot.bounceTimer = 0;
      }
      for (final toy in _buriedToys) {
        toy.wiggleTimer = 0;
      }
      for (final toy in _foundToys) {
        toy.bounceTimer = 0;
      }
      _phase = SlimeLabPhase.playing;
      _nextSleepCueIsChime = false;
      notifyListeners();
    } else {
      if (_buriedToys.isEmpty) {
        _startFreshBatch(notify: true);
      } else {
        notifyListeners();
      }
    }
  }

  void _emit(SlimeLabEffectEvent event) {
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
