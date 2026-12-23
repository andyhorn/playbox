import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/slime_lab_controller.dart';
import 'package:playbox/controllers/slime_lab_tuning.dart';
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
  late SlimeLabController controller;

  setUp(() {
    clock = _FakeClock(DateTime(2026, 12, 23, 10, 0));
    audio = _FakeAudioPort();
    settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    controller = SlimeLabController(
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

  test('starts in playing phase with 4 color pots, 4 buried toys, and empty shelf', () {
    expect(controller.phase, equals(SlimeLabPhase.playing));
    expect(controller.colorPots, hasLength(4));
    expect(controller.buriedToys, hasLength(SlimeLabTuning.activeBuriedCount));
    expect(controller.foundToys, isEmpty);
    expect(controller.bubbles, isNotEmpty);
    expect(controller.stretches, isEmpty);
  });

  test('poking open slime creates a squish ripple, jiggle, and 1-2 glossy bubbles', () {
    final events = <SlimeLabEffectEvent>[];
    controller.effects.listen(events.add);

    // Pop any initial bubbles near slimeCenter so our tap pokes open slime.
    const pokePoint = SlimeLabTuning.slimeCenter;
    final initialBubbles = controller.bubbles.length;
    audio.played.clear();

    controller.handlePointerDown(1, pokePoint);
    controller.handlePointerEnd(1);

    expect(controller.ripples, isNotEmpty);
    expect(controller.jiggleAmplitude, greaterThan(0));
    expect(controller.bubbles.length, greaterThanOrEqualTo(initialBubbles + 1));
    expect(controller.bubbles.length, lessThanOrEqualTo(initialBubbles + 2));
    expect(audio.played.map((c) => c.cue), contains(SoundCue.slimeSquish));
    expect(
      events.map((e) => e.type),
      contains(SlimeLabEffectType.slimeSquish),
    );
  });

  test('dragging slime stretches elastically toward finger and snaps back on release', () {
    const start = SlimeLabTuning.slimeCenter;
    const dragged = Offset(940, 560);

    controller.handlePointerDown(1, start);
    expect(controller.stretches, hasLength(1));

    controller.handlePointerMove(1, dragged);
    final stretch = controller.stretches.first;
    expect(stretch.isReleased, isFalse);
    expect(stretch.displacement.distance, greaterThan(40));

    controller.handlePointerEnd(1);
    expect(stretch.isReleased, isTrue);

    // Tick elastic spring snap-back until settled.
    for (var i = 0; i < 40; i++) {
      controller.tick(0.05);
    }
    expect(controller.stretches, isEmpty);
  });

  test('surface slime bubbles pop immediately on tap and on swipe', () {
    final events = <SlimeLabEffectEvent>[];
    controller.effects.listen(events.add);

    // Tap first bubble.
    final firstBubble = controller.bubbles.first;
    audio.played.clear();
    controller.handlePointerDown(1, firstBubble.position);
    controller.handlePointerEnd(1);

    expect(controller.bubbles, isNot(contains(firstBubble)));
    expect(audio.played.last.cue, equals(SoundCue.slimeBubblePop));
    expect(events.last.type, equals(SlimeLabEffectType.bubblePop));

    // Swipe across remaining bubble.
    final secondBubble = controller.bubbles.first;
    audio.played.clear();
    events.clear();
    controller.handlePointerDown(2, secondBubble.position.translate(-90, 0));
    controller.handlePointerMove(2, secondBubble.position.translate(90, 0));
    controller.handlePointerEnd(2);

    expect(controller.bubbles, isNot(contains(secondBubble)));
    expect(audio.played.map((c) => c.cue), contains(SoundCue.slimeBubblePop));
    expect(events.map((e) => e.type), contains(SlimeLabEffectType.bubblePop));
  });

  test('tapping a color squeeze pot bounces it, splashes, and blends slime color', () {
    final events = <SlimeLabEffectEvent>[];
    controller.effects.listen(events.add);

    final mintPot = controller.colorPots.firstWhere(
      (p) => p.kind == SlimeColorKind.mintAqua,
    );
    audio.played.clear();

    controller.handlePointerDown(1, mintPot.position);
    controller.handlePointerEnd(1);

    expect(mintPot.bounceTimer, greaterThan(0));
    expect(controller.currentColorKind, equals(SlimeColorKind.mintAqua));
    expect(controller.colorBlendProgress, equals(0.0));
    expect(audio.played.last.cue, equals(SoundCue.slimeColorSplash));
    expect(events.last.type, equals(SlimeLabEffectType.colorSplash));

    // Smoothly blends toward Mint Aqua over ticks.
    for (var i = 0; i < 20; i++) {
      controller.tick(0.05);
    }
    expect(controller.colorBlendProgress, equals(1.0));
    expect(controller.currentSlimeColor, equals(SlimeColorKind.mintAqua.color));
  });

  test('buried toy surfaces on 1st poke, pops to shelf on 2nd poke, and bounces on tap', () {
    final events = <SlimeLabEffectEvent>[];
    controller.effects.listen(events.add);

    final toy = controller.buriedToys.first;
    final kind = toy.kind;
    final toyPos = toy.position;
    audio.played.clear();

    // 1st poke wiggles & surfaces the buried toy.
    controller.handlePointerDown(1, toyPos);
    controller.handlePointerEnd(1);

    expect(toy.pokes, equals(1));
    expect(toy.wiggleTimer, greaterThan(0));
    expect(controller.buriedToys, contains(toy));
    expect(controller.foundToys, isEmpty);
    expect(audio.played.last.cue, equals(SoundCue.slimeSquish));
    expect(events.last.type, equals(SlimeLabEffectType.toyPeekWiggle));

    // 2nd poke pops it out onto the found display shelf!
    audio.played.clear();
    events.clear();
    controller.handlePointerDown(2, toyPos);
    controller.handlePointerEnd(2);

    expect(controller.buriedToys, isNot(contains(toy)));
    expect(controller.foundToys, hasLength(1));
    expect(controller.foundToys.first.kind, equals(kind));
    expect(audio.played.last.cue, equals(SoundCue.slimeTreasurePop));
    expect(events.last.type, equals(SlimeLabEffectType.toyUncovered));

    // Let toy hop onto the shelf, then tap it to bounce!
    for (var i = 0; i < 15; i++) {
      controller.tick(0.05);
    }
    final found = controller.foundToys.first;
    expect(found.hopProgress, equals(1.0));

    audio.played.clear();
    events.clear();
    controller.handlePointerDown(3, found.shelfPosition);
    controller.handlePointerEnd(3);

    expect(found.bounceCount, equals(1));
    expect(found.bounceTimer, greaterThan(0));
    expect(audio.played.last.cue, equals(SoundCue.slimeTreasurePop));
    expect(events.last.type, equals(SlimeLabEffectType.foundToyBounce));
  });

  test('squish-dragging across a buried toy digs it out in two passes', () {
    final toy = controller.buriedToys.first;
    final pos = toy.position;

    // Start outside buriedToyHitRadius, then squish-drag into the toy.
    final approach = pos.dy < SlimeLabTuning.slimeCenter.dy
        ? pos.translate(0, -82)
        : pos.translate(0, 82);

    // Pass 1: squish-drag onto the buried toy.
    controller.handlePointerDown(1, approach);
    expect(toy.pokes, equals(0));
    controller.handlePointerMove(1, pos);
    controller.handlePointerEnd(1);
    expect(toy.pokes, equals(1));
    expect(controller.buriedToys, contains(toy));

    // Pass 2: squish-drag onto the buried toy again to pop it out!
    controller.handlePointerDown(2, approach);
    controller.handlePointerMove(2, pos);
    controller.handlePointerEnd(2);
    expect(controller.buriedToys, isNot(contains(toy)));
    expect(controller.foundToys.map((t) => t.kind), contains(toy.kind));
  });

  test('finding batchTarget (5) toys triggers Rainbow Slime Mega-Celebration and resets batch', () {
    final events = <SlimeLabEffectEvent>[];
    controller.effects.listen(events.add);
    final initialColor = controller.currentColorKind;

    for (var i = 0; i < SlimeLabTuning.batchTarget; i++) {
      final toy = controller.buriedToys.first;
      final pos = toy.position;
      controller.handlePointerDown(10 + i * 2, pos);
      controller.handlePointerEnd(10 + i * 2);
      controller.handlePointerDown(11 + i * 2, pos);
      controller.handlePointerEnd(11 + i * 2);
    }

    expect(controller.phase, equals(SlimeLabPhase.celebrating));
    expect(controller.completedBatches, equals(1));
    expect(controller.foundToys, hasLength(SlimeLabTuning.batchTarget));
    expect(
      audio.played.map((c) => c.cue),
      contains(SoundCue.celebrationFanfare),
    );
    expect(
      events.map((e) => e.type),
      contains(SlimeLabEffectType.megaCelebrationStart),
    );

    // Advance past the celebration duration.
    for (var i = 0; i < 40; i++) {
      controller.tick(0.1);
    }

    expect(controller.phase, equals(SlimeLabPhase.playing));
    expect(controller.foundToys, isEmpty);
    expect(controller.buriedToys, hasLength(SlimeLabTuning.activeBuriedCount));
    expect(controller.currentColorKind, isNot(equals(initialColor)));
  });

  test('Quiet Mode suppresses celebrationFanfare during Mega-Celebration', () {
    settings.setQuietMode(true);
    audio.played.clear();

    for (var i = 0; i < SlimeLabTuning.batchTarget; i++) {
      final toy = controller.buriedToys.first;
      final pos = toy.position;
      controller.handlePointerDown(30 + i * 2, pos);
      controller.handlePointerEnd(30 + i * 2);
      controller.handlePointerDown(31 + i * 2, pos);
      controller.handlePointerEnd(31 + i * 2);
    }

    expect(controller.phase, equals(SlimeLabPhase.celebrating));
    expect(
      audio.played.map((c) => c.cue),
      isNot(contains(SoundCue.celebrationFanfare)),
    );
    expect(audio.played.map((c) => c.cue), contains(SoundCue.slimeColorSplash));
  });

  test('Wind-Down clears active bubbles and stretches, calms jiggle, and plays sleepy cues', () {
    final events = <SlimeLabEffectEvent>[];
    controller.effects.listen(events.add);

    // Create active stretch, ripple, jiggle, and bubbles.
    controller.handlePointerDown(1, SlimeLabTuning.slimeCenter);
    controller.handlePointerMove(1, SlimeLabTuning.slimeCenter.translate(90, 0));
    expect(controller.stretches, isNotEmpty);
    expect(controller.bubbles, isNotEmpty);
    expect(controller.jiggleAmplitude, greaterThan(0));

    settings.triggerWindDownNow();

    expect(controller.isSleeping, isTrue);
    expect(controller.bubbles, isEmpty);
    expect(controller.stretches, isEmpty);
    expect(controller.ripples, isEmpty);
    expect(controller.jiggleAmplitude, equals(0));

    audio.played.clear();
    events.clear();

    controller.handlePointerDown(2, const Offset(683, 512));
    controller.handlePointerDown(3, const Offset(683, 512));

    expect(
      audio.played.map((c) => c.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
    expect(
      events.map((e) => e.type),
      equals([SlimeLabEffectType.sleepyZzz, SlimeLabEffectType.sleepyZzz]),
    );
  });
}
