import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/ocean_reef_controller.dart';
import 'package:playbox/controllers/ocean_reef_tuning.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);
  DateTime _now;

  void advance(Duration d) => _now = _now.add(d);

  @override
  DateTime now() => _now;
}

class _RecordedCue {
  const _RecordedCue(this.cue, this.intensity, this.volume);
  final SoundCue cue;
  final SoundIntensity intensity;
  final double volume;
}

class _FakeAudioPort implements AudioPort {
  final List<_RecordedCue> played = [];

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {
    played.add(_RecordedCue(cue, intensity, volume));
  }
}

void main() {
  late _FakeClock clock;
  late _FakeAudioPort audio;
  late ParentSettingsController settings;
  late OceanReefController controller;

  setUp(() {
    clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));
    audio = _FakeAudioPort();
    settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    controller = OceanReefController(
      audio: audio,
      clock: clock,
      parentSettings: settings,
      random: math.Random(42),
    );
  });

  tearDown(() {
    controller.dispose();
    settings.dispose();
  });

  test('starts in exploring phase with six spots and four hidden animals', () {
    expect(controller.phase, equals(OceanReefPhase.exploring));
    expect(controller.spots, hasLength(6));
    expect(
      controller.spots.where((s) => s.isOccupied),
      hasLength(OceanReefTuning.activeHiddenCount),
    );
    expect(controller.bubbles, isNotEmpty);
    expect(controller.foundInRound, equals(0));
  });

  test('tapping an occupied hiding spot reveals the animal and plays splash', () {
    final events = <OceanReefEffectEvent>[];
    controller.effects.listen(events.add);

    final occupied = controller.spots.firstWhere((s) => s.isOccupied);
    final hiddenKind = occupied.hiddenAnimal!;

    // Clear initial bubbles near the spot so our tap hits the spot directly.
    controller.handlePointerDown(1, occupied.position);
    controller.handlePointerEnd(1);

    expect(controller.foundInRound, equals(1));
    expect(controller.revealedAnimals, hasLength(1));
    expect(controller.revealedAnimals.first.kind, equals(hiddenKind));
    expect(
      audio.played.map((c) => c.cue),
      contains(SoundCue.oceanRevealSplash),
    );
    expect(
      events.map((e) => e.type),
      contains(OceanReefEffectType.spotReveal),
    );
  });

  test('revealing an octopus squirts squishy ink blobs that squish then pop', () {
    final events = <OceanReefEffectEvent>[];
    controller.effects.listen(events.add);

    final spot = controller.spots.first;
    spot.hiddenAnimal = SeaAnimalKind.octopus;

    controller.handlePointerDown(1, spot.position);
    controller.handlePointerEnd(1);

    expect(controller.inkBlobs, hasLength(3));
    expect(
      audio.played.map((c) => c.cue),
      contains(SoundCue.oceanSlimeSquish),
    );

    final blob = controller.inkBlobs.first;
    final blobPos = blob.position;
    audio.played.clear();
    events.clear();

    // First tap squishes and stretches the slime blob.
    controller.handlePointerDown(2, blobPos);
    controller.handlePointerEnd(2);
    expect(blob.squishCount, equals(1));
    expect(blob.squishPulseTimer, greaterThan(0));
    expect(controller.inkBlobs, contains(blob));
    expect(audio.played.last.cue, equals(SoundCue.oceanSlimeSquish));
    expect(events.last.type, equals(OceanReefEffectType.inkSquish));

    // Second tap pops it into jelly droplets!
    controller.handlePointerDown(3, blobPos);
    controller.handlePointerEnd(3);
    expect(controller.inkBlobs, isNot(contains(blob)));
    expect(audio.played.last.cue, equals(SoundCue.oceanBubblePop));
    expect(events.last.type, equals(OceanReefEffectType.inkPop));
  });

  test('tapping a revealed pufferfish puffs it up with boing sound', () {
    final spot = controller.spots.first;
    spot.hiddenAnimal = SeaAnimalKind.pufferfish;

    controller.handlePointerDown(1, spot.position);
    controller.handlePointerEnd(1);

    final puffer = controller.revealedAnimals.first;
    expect(puffer.isPuffed, isTrue);

    // Let initial puff wear off, then poke it directly.
    controller.tick(OceanReefTuning.reactionDurationSeconds + 0.1);
    expect(puffer.isPuffed, isFalse);

    audio.played.clear();
    controller.handlePointerDown(2, puffer.position);
    controller.handlePointerEnd(2);

    expect(puffer.isPuffed, isTrue);
    expect(puffer.reactionCount, equals(1));
    expect(audio.played.last.cue, equals(SoundCue.oceanPufferBoing));
  });

  test('tapping an empty hiding spot rustles it and releases bubbles', () {
    final emptySpot = controller.spots.firstWhere((s) => !s.isOccupied);
    final beforeBubbles = controller.bubbles.length;
    audio.played.clear();

    controller.handlePointerDown(1, emptySpot.position);
    controller.handlePointerEnd(1);

    expect(audio.played.map((c) => c.cue), contains(SoundCue.oceanSpotRustle));
    expect(controller.bubbles.length, greaterThan(beforeBubbles));
  });

  test('tapping open water spawns bubbles and swiping pops them', () {
    // Tap calm open water near top-center.
    const openWater = Offset(680, 260);
    controller.handlePointerDown(1, openWater);
    controller.handlePointerEnd(1);

    expect(controller.bubbles, isNotEmpty);
    final target = controller.bubbles.last;
    audio.played.clear();

    // Swipe straight across the bubble to pop it.
    controller.handlePointerDown(2, target.position.translate(-80, 0));
    controller.handlePointerMove(2, target.position.translate(80, 0));
    controller.handlePointerEnd(2);

    expect(controller.bubbles, isNot(contains(target)));
    expect(audio.played.map((c) => c.cue), contains(SoundCue.oceanBubblePop));
  });

  test('finding roundTarget animals triggers Whale Parade and starts a new round', () {
    final target = controller.roundTarget;
    for (var i = 0; i < target; i++) {
      // Clear any bubbles/blobs/revealed animals overlapping so we cleanly tap the spot.
      final spot = controller.spots.firstWhere((s) => s.isOccupied);
      controller.handlePointerDown(10 + i, spot.position);
      controller.handlePointerEnd(10 + i);
      // Wait for revealed animals to move away from spot coordinates.
      controller.tick(0.3);
    }

    expect(controller.phase, equals(OceanReefPhase.whaleParade));
    expect(controller.completedRounds, equals(1));
    expect(
      audio.played.map((c) => c.cue),
      containsAll([SoundCue.celebrationFanfare, SoundCue.oceanWhaleSong]),
    );

    // Advance through the full Whale Parade duration.
    for (var i = 0; i < 45; i++) {
      controller.tick(0.1);
    }

    expect(controller.phase, equals(OceanReefPhase.exploring));
    expect(controller.foundInRound, equals(0));
    expect(
      controller.spots.where((s) => s.isOccupied),
      hasLength(OceanReefTuning.activeHiddenCount),
    );
  });

  test('Quiet Mode suppresses celebrationFanfare but keeps gentle whale song', () {
    settings.setQuietMode(true);
    audio.played.clear();

    final target = controller.roundTarget;
    for (var i = 0; i < target; i++) {
      final spot = controller.spots.firstWhere((s) => s.isOccupied);
      controller.handlePointerDown(20 + i, spot.position);
      controller.handlePointerEnd(20 + i);
      controller.tick(0.3);
    }

    expect(controller.phase, equals(OceanReefPhase.whaleParade));
    expect(
      audio.played.map((c) => c.cue),
      isNot(contains(SoundCue.celebrationFanfare)),
    );
    expect(audio.played.map((c) => c.cue), contains(SoundCue.oceanWhaleSong));
  });

  test('Wind-Down clears active reef entities and responds to taps with sleepy Zzzs', () {
    final events = <OceanReefEffectEvent>[];
    controller.effects.listen(events.add);

    settings.triggerWindDownNow();

    expect(controller.isSleeping, isTrue);
    expect(controller.bubbles, isEmpty);
    expect(controller.inkBlobs, isEmpty);
    expect(controller.revealedAnimals, isEmpty);
    expect(controller.spots.every((s) => !s.isOccupied), isTrue);

    audio.played.clear();
    events.clear();

    controller.handlePointerDown(1, const Offset(683, 512));
    controller.handlePointerDown(2, const Offset(683, 512));

    expect(
      audio.played.map((c) => c.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
    expect(
      events.map((e) => e.type),
      equals([OceanReefEffectType.sleepyZzz, OceanReefEffectType.sleepyZzz]),
    );
  });

  test('caps simultaneous active pointers to maxTrackedPointers', () {
    // Land four simultaneous fingers in open water.
    for (var i = 1; i <= OceanReefTuning.maxTrackedPointers; i++) {
      controller.handlePointerDown(i, Offset(250.0 + i * 90, 220));
    }

    final occupied = controller.spots.firstWhere((s) => s.isOccupied);
    final beforeFound = controller.foundInRound;

    // A fifth simultaneous finger is ignored while four pointers are held.
    controller.handlePointerDown(5, occupied.position);
    expect(controller.foundInRound, equals(beforeFound));

    // Lifting one tracked finger frees a slot for the next touch.
    controller.handlePointerEnd(1);
    controller.handlePointerDown(6, occupied.position);
    expect(controller.foundInRound, equals(beforeFound + 1));

    for (var i = 2; i <= OceanReefTuning.maxTrackedPointers; i++) {
      controller.handlePointerEnd(i);
    }
    controller.handlePointerEnd(6);
  });

  test(
    'throttles high-frequency pointer moves without skipping bubbles along the drag',
    () {
      // Spawn a target bubble at a known spot in calm open water.
      const targetAnchor = Offset(620, 260);
      controller.handlePointerDown(1, targetAnchor);
      controller.handlePointerEnd(1);
      final target = controller.bubbles.last;

      // Start a drag to the left of the bubble.
      controller.handlePointerDown(2, target.position.translate(-160, 0));
      // First move is processed immediately.
      controller.handlePointerMove(2, target.position.translate(-120, 0));

      // Move straight across the bubble within pointerMoveThrottle -> throttled.
      clock.advance(const Duration(milliseconds: 8));
      controller.handlePointerMove(2, target.position.translate(20, 0));
      expect(controller.bubbles, contains(target));

      // Once pointerMoveThrottle elapses, the next move sweeps from the last
      // processed point (-120) to (+120) and still pops the bubble in between.
      clock.advance(OceanReefTuning.pointerMoveThrottle);
      controller.handlePointerMove(2, target.position.translate(120, 0));
      expect(controller.bubbles, isNot(contains(target)));
      controller.handlePointerEnd(2);
    },
  );

  test(
    'globally throttles multi-finger trail bubbles and prevents instant cross-finger popping',
    () {
      // Land four fingers in upper open water well above seeded bubbles (y >= 420).
      const ys = [140.0, 210.0, 280.0, 350.0];
      for (var i = 0; i < ys.length; i++) {
        controller.handlePointerDown(i + 1, Offset(160, ys[i]));
      }

      // First move sweeps clear of the open-water tap bubbles created at x = 160.
      for (var i = 0; i < ys.length; i++) {
        controller.handlePointerMove(i + 1, Offset(320, ys[i]));
      }

      clock.advance(OceanReefTuning.pointerMoveThrottle);
      final beforeCount = controller.bubbles.length;
      final existingIds = {for (final b in controller.bubbles) b.id};

      // Drag all four fingers across open water past waterTrailSpacing at the same instant.
      for (var i = 0; i < ys.length; i++) {
        controller.handlePointerMove(
          i + 1,
          Offset(320 + OceanReefTuning.waterTrailSpacing + 40, ys[i]),
        );
      }

      // Only one trail bubble should spawn across all four fingers within the cooldown.
      final trailBubbles = controller.bubbles
          .where((b) => !existingIds.contains(b.id))
          .toList();
      expect(trailBubbles, hasLength(1));
      expect(controller.bubbles.length, equals(beforeCount + 1));

      final freshTrailBubble = trailBubbles.first;

      // Another finger dragging straight across the brand-new trail bubble
      // during its grace period does not immediately annihilate it.
      clock.advance(OceanReefTuning.pointerMoveThrottle);
      controller.handlePointerMove(
        2,
        freshTrailBubble.position.translate(0, -40),
      );
      expect(controller.bubbles, contains(freshTrailBubble));

      // After trailBubblePopGrace passes, swiping back across it pops it cleanly.
      clock.advance(OceanReefTuning.trailBubblePopGrace);
      controller.handlePointerMove(
        2,
        freshTrailBubble.position.translate(0, 40),
      );
      expect(controller.bubbles, isNot(contains(freshTrailBubble)));

      for (var p = 1; p <= ys.length; p++) {
        controller.handlePointerEnd(p);
      }
    },
  );

  test('throttles bubble-pop audio and batches listener notifications during drag', () {
    // Seed a horizontal row of bubbles in open water.
    for (var i = 0; i < 4; i++) {
      controller.handlePointerDown(10 + i, Offset(300.0 + i * 90, 240));
      controller.handlePointerEnd(10 + i);
    }
    expect(controller.bubbles.length, greaterThanOrEqualTo(8));

    audio.played.clear();
    var notifications = 0;
    controller.addListener(() => notifications += 1);

    // Sweep a single drag across the entire row of bubbles.
    controller.handlePointerDown(1, const Offset(200, 240));
    notifications = 0;
    audio.played.clear();

    controller.handlePointerMove(1, const Offset(700, 240));
    controller.handlePointerEnd(1);

    // Every bubble in the row pops, but audio is throttled to one cue and
    // listeners are notified once for the whole drag step.
    expect(
      audio.played.where((c) => c.cue == SoundCue.oceanBubblePop),
      hasLength(1),
    );
    expect(notifications, equals(1));
  });
}
