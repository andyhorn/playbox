import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/bug_garden_controller.dart';
import 'package:playbox/controllers/bug_garden_tuning.dart';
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
  late BugGardenController controller;

  setUp(() {
    clock = _FakeClock(DateTime(2026, 12, 23, 10, 0));
    audio = _FakeAudioPort();
    settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    controller = BugGardenController(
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

  test('starts with three hiding leaves and lively active bugs', () {
    expect(controller.leaves, hasLength(3));
    expect(
      controller.bugs.length,
      inInclusiveRange(
        BugGardenTuning.minActiveBugs,
        BugGardenTuning.targetActiveBugs,
      ),
    );
    expect(controller.splats, isEmpty);
    expect(controller.poppedInWave, equals(0));
    expect(controller.completedWaves, equals(0));
  });

  test('tapping 1-touch bugs pops them with splat puddle and bugSplatPop', () {
    final events = <BugGardenEffectEvent>[];
    controller.effects.listen(events.add);

    for (final kind in const [
      GardenBugKind.ladybug,
      GardenBugKind.bee,
      GardenBugKind.caterpillar,
    ]) {
      final bug = controller.spawnBugForTest(
        kind: kind,
        position: const Offset(680, 520),
      );
      audio.played.clear();
      events.clear();

      controller.handlePointerDown(1, bug.position);
      controller.handlePointerEnd(1);

      expect(controller.bugs, isNot(contains(bug)));
      expect(audio.played.last.cue, equals(SoundCue.bugSplatPop));
      expect(events.last.type, equals(BugGardenEffectType.bugSplat));
      expect(controller.splats.last.color, equals(BugGardenController.splatColorFor(kind)));
      expect(controller.splats.last.isBig, isFalse);
    }

    expect(controller.poppedInWave, equals(3));
  });

  test('big blue beetle takes 3 touches (2 bonks + huge rainbow splat pop)', () {
    final events = <BugGardenEffectEvent>[];
    controller.effects.listen(events.add);

    final beetle = controller.spawnBugForTest(
      kind: GardenBugKind.beetle,
      position: const Offset(700, 560),
    );

    // Touch 1: shell bonk.
    audio.played.clear();
    events.clear();
    controller.handlePointerDown(1, beetle.position);
    controller.handlePointerEnd(1);

    expect(controller.bugs, contains(beetle));
    expect(beetle.touchesTaken, equals(1));
    expect(beetle.bonkTimer, greaterThan(0));
    expect(audio.played.last.cue, equals(SoundCue.bugShellBonk));
    expect(events.last.type, equals(BugGardenEffectType.beetleBonk));

    // Touch 2: shell bonk.
    audio.played.clear();
    events.clear();
    controller.handlePointerDown(2, beetle.position);
    controller.handlePointerEnd(2);

    expect(controller.bugs, contains(beetle));
    expect(beetle.touchesTaken, equals(2));
    expect(audio.played.last.cue, equals(SoundCue.bugShellBonk));
    expect(events.last.type, equals(BugGardenEffectType.beetleBonk));

    // Touch 3: huge sky-blue & rainbow splat pop!
    audio.played.clear();
    events.clear();
    controller.handlePointerDown(3, beetle.position);
    controller.handlePointerEnd(3);

    expect(controller.bugs, isNot(contains(beetle)));
    expect(audio.played.last.cue, equals(SoundCue.bugSplatPop));
    expect(events.last.type, equals(BugGardenEffectType.bugSplat));
    expect(events.last.isBig, isTrue);

    final splat = controller.splats.last;
    expect(splat.isBig, isTrue);
    expect(splat.isRainbow, isTrue);
    expect(splat.radius, equals(BugGardenTuning.bigSplatRadius));
  });

  test('swiping across a beetle counts 1 hit per pass instead of instant 3-hit', () {
    final beetle = controller.spawnBugForTest(
      kind: GardenBugKind.beetle,
      position: const Offset(700, 560),
    );

    // Start outside beetle, drag across it in multiple small move steps.
    controller.handlePointerDown(10, const Offset(520, 560));
    controller.handlePointerMove(10, const Offset(630, 560));
    controller.handlePointerMove(10, const Offset(670, 560));
    controller.handlePointerMove(10, const Offset(710, 560));
    controller.handlePointerMove(10, const Offset(745, 560));

    // Only 1 hit registered while continuously inside the beetle's hit radius.
    expect(beetle.touchesTaken, equals(1));
    expect(controller.bugs, contains(beetle));

    // Leave the beetle's reach, then swipe back across for hit #2.
    controller.handlePointerMove(10, const Offset(900, 560));
    controller.handlePointerMove(10, const Offset(700, 560));
    controller.handlePointerEnd(10);

    expect(beetle.touchesTaken, equals(2));
    expect(controller.bugs, contains(beetle));
  });

  test('mini 3-ant parade pops whole line in a single finger swipe', () {
    final parade = controller.spawnAntParadeForTest(
      leadPosition: const Offset(760, 620),
      direction: 1.0,
    );
    expect(parade, hasLength(BugGardenTuning.antParadeCount));
    audio.played.clear();

    // Single continuous swipe across all three marching ants.
    controller.handlePointerDown(20, const Offset(540, 620));
    controller.handlePointerMove(20, const Offset(640, 620));
    controller.handlePointerMove(20, const Offset(720, 620));
    controller.handlePointerMove(20, const Offset(820, 620));
    controller.handlePointerEnd(20);

    for (final ant in parade) {
      expect(controller.bugs, isNot(contains(ant)));
    }
    expect(
      audio.played.where((c) => c.cue == SoundCue.bugSplatPop),
      hasLength(BugGardenTuning.antParadeCount),
    );
  });

  test('tapping a butterfly emits rainbow stardust chime without floor splat', () {
    final events = <BugGardenEffectEvent>[];
    controller.effects.listen(events.add);

    final butterfly = controller.spawnBugForTest(
      kind: GardenBugKind.butterfly,
      position: const Offset(680, 420),
    );
    final splatsBefore = controller.splats.length;
    audio.played.clear();
    events.clear();

    controller.handlePointerDown(1, butterfly.position);
    controller.handlePointerEnd(1);

    expect(controller.bugs, isNot(contains(butterfly)));
    expect(controller.splats, hasLength(splatsBefore));
    expect(audio.played.last.cue, equals(SoundCue.bugFlutterChime));
    expect(events.last.type, equals(BugGardenEffectType.butterflyStardust));
  });

  test('tapping an interactive hiding leaf shakes it and scatters 2-3 new bugs', () {
    final events = <BugGardenEffectEvent>[];
    controller.effects.listen(events.add);

    // Move existing bugs well away from leaf 0 so our tap cleanly hits the leaf.
    final leaf = controller.leaves.first;
    for (final bug in controller.bugs) {
      bug.position = const Offset(1000, 750);
    }

    final beforeBugs = controller.bugs.length;
    audio.played.clear();
    events.clear();

    controller.handlePointerDown(1, leaf.position);
    controller.handlePointerEnd(1);

    expect(leaf.shakeTimer, greaterThan(0));
    expect(audio.played.last.cue, equals(SoundCue.bugLeafShake));
    expect(events.last.type, equals(BugGardenEffectType.leafShake));

    final added = controller.bugs.length - beforeBugs;
    expect(
      added,
      inInclusiveRange(
        BugGardenTuning.leafScatterMin,
        BugGardenTuning.leafScatterMax,
      ),
    );
  });

  test('splats squish on tap, cap at maxSplats, and fade out over lifetime', () {
    final events = <BugGardenEffectEvent>[];
    controller.effects.listen(events.add);

    // Move initial bugs away from test area.
    for (final bug in controller.bugs) {
      bug.position = const Offset(1150, 260);
    }

    // Pop 16 bugs to verify splat cap of 14.
    for (var i = 0; i < BugGardenTuning.maxSplats + 2; i++) {
      final bug = controller.spawnBugForTest(
        kind: GardenBugKind.ladybug,
        position: Offset(400 + (i % 5) * 90, 500 + (i ~/ 5) * 80),
      );
      controller.handlePointerDown(100 + i, bug.position);
      controller.handlePointerEnd(100 + i);
    }
    expect(controller.splats, hasLength(BugGardenTuning.maxSplats));

    // Move any bugs away from our target splat so we squish the splat directly.
    final targetSplat = controller.splats.last;
    for (final bug in controller.bugs) {
      bug.position = const Offset(1200, 250);
    }

    events.clear();
    controller.handlePointerDown(200, targetSplat.position);
    controller.handlePointerEnd(200);

    expect(targetSplat.squishCount, equals(1));
    expect(targetSplat.squishTimer, greaterThan(0));
    expect(events.last.type, equals(BugGardenEffectType.splatSquish));

    // Advance past splatLifetimeSeconds and confirm splats fade and clear.
    controller.tick(BugGardenTuning.splatLifetimeSeconds + 0.5);
    expect(controller.splats, isEmpty);
  });

  test('bare grass tap emits dandelion puff and soft leaf shake with cooldown', () {
    final events = <BugGardenEffectEvent>[];
    controller.effects.listen(events.add);

    // Move bugs away from center clearing.
    for (final bug in controller.bugs) {
      bug.position = const Offset(1150, 260);
    }

    const bareSpot = Offset(680, 560);
    audio.played.clear();
    events.clear();

    controller.handlePointerDown(1, bareSpot);
    controller.handlePointerEnd(1);
    controller.handlePointerDown(2, bareSpot);
    controller.handlePointerEnd(2);

    // Both emit visual puffs, but audio respects cooldown.
    expect(
      events.where((e) => e.type == BugGardenEffectType.grassPuff),
      hasLength(2),
    );
    expect(audio.played, hasLength(1));
    expect(audio.played.first.cue, equals(SoundCue.bugLeafShake));
    expect(audio.played.first.volume, lessThan(1.0));

    clock.advance(BugGardenTuning.bareGrassAudioCooldown);
    controller.handlePointerDown(3, bareSpot);
    controller.handlePointerEnd(3);
    expect(audio.played, hasLength(2));
  });

  test('popping waveTarget bugs triggers Garden Party Celebration without blocking play', () {
    final events = <BugGardenEffectEvent>[];
    controller.effects.listen(events.add);
    audio.played.clear();

    for (var i = 0; i < BugGardenTuning.waveTarget; i++) {
      final bug = controller.spawnBugForTest(
        kind: GardenBugKind.ladybug,
        position: Offset(450 + i * 35, 540),
      );
      controller.handlePointerDown(300 + i, bug.position);
      controller.handlePointerEnd(300 + i);
    }

    expect(controller.completedWaves, equals(1));
    expect(controller.poppedInWave, equals(0));
    expect(
      audio.played.map((c) => c.cue),
      containsAll([SoundCue.celebrationFanfare, SoundCue.bugFlutterChime]),
    );
    expect(
      events.map((e) => e.type),
      contains(BugGardenEffectType.gardenPartyCelebration),
    );
    expect(
      controller.bugs.where((b) => b.kind == GardenBugKind.butterfly),
      isNotEmpty,
    );
  });

  test('Quiet Mode suppresses celebrationFanfare while keeping gentle flutter chime', () {
    settings.setQuietMode(true);
    audio.played.clear();

    for (var i = 0; i < BugGardenTuning.waveTarget; i++) {
      final bug = controller.spawnBugForTest(
        kind: GardenBugKind.bee,
        position: Offset(500 + i * 25, 420),
      );
      controller.handlePointerDown(400 + i, bug.position);
      controller.handlePointerEnd(400 + i);
    }

    expect(controller.completedWaves, equals(1));
    expect(
      audio.played.map((c) => c.cue),
      isNot(contains(SoundCue.celebrationFanfare)),
    );
    expect(audio.played.map((c) => c.cue), contains(SoundCue.bugFlutterChime));
  });

  test('tapping a bomb or heart explodes and clears all bugs with celebration', () async {
    final events = <BugGardenEffectEvent>[];
    final subscription = controller.effects.listen(events.add);
    for (final kind in GardenPowerUpKind.values) {
      // A butterfly among the bugs must sparkle, not splat, on explosion.
      final butterfly = controller.spawnBugForTest(
        kind: GardenBugKind.butterfly,
        position: const Offset(300, 400),
      );
      final powerUp = controller.spawnPowerUpForTest(
        kind: kind,
        position: const Offset(683, 512),
      );
      audio.played.clear();
      events.clear();

      controller.handlePointerDown(1, powerUp.position);
      controller.handlePointerEnd(1);

      expect(controller.powerUps, isNot(contains(powerUp)));
      expect(controller.bugs, isEmpty);
      expect(controller.bugs, isNot(contains(butterfly)));
      expect(
        audio.played.map((c) => c.cue),
        containsAll([
          SoundCue.bugPowerUpExplosion,
          SoundCue.celebrationFanfare,
          SoundCue.bugFlutterChime,
        ]),
      );
      expect(events.last.type, equals(BugGardenEffectType.powerUpExplosion));
      expect(events.last.powerUpKind, equals(kind));
      expect(
        events.map((e) => e.type),
        contains(BugGardenEffectType.butterflyStardust),
      );
      // A big rainbow splat marks the detonation point.
      expect(controller.splats.last.position, equals(powerUp.position));
      expect(controller.splats.last.isBig, isTrue);
      expect(controller.splats.last.isRainbow, isTrue);
      expect(
        controller.splats.last.color,
        equals(BugGardenController.powerUpSplatColorFor(kind)),
      );
    }
    await subscription.cancel();
  });

  test('swiping across a heart detonates it and clears all bugs', () {
    final powerUp = controller.spawnPowerUpForTest(
      kind: GardenPowerUpKind.heart,
      position: const Offset(683, 512),
    );
    audio.played.clear();

    controller.handlePointerDown(7, const Offset(520, 512));
    controller.handlePointerMove(7, const Offset(683, 512));
    controller.handlePointerEnd(7);

    expect(controller.powerUps, isEmpty);
    expect(controller.bugs, isEmpty);
    expect(
      audio.played.map((c) => c.cue),
      contains(SoundCue.bugPowerUpExplosion),
    );
    expect(powerUp.position.dx, greaterThan(520));
  });

  test('a power-up takes priority over a bug tapped at the same spot', () {
    final bug = controller.spawnBugForTest(
      kind: GardenBugKind.ladybug,
      position: const Offset(683, 512),
    );
    controller.spawnPowerUpForTest(
      kind: GardenPowerUpKind.bomb,
      position: const Offset(683, 512),
    );

    controller.handlePointerDown(1, const Offset(683, 512));
    controller.handlePointerEnd(1);

    expect(controller.bugs, isNot(contains(bug)));
    expect(controller.powerUps, isEmpty);
    expect(
      audio.played.map((c) => c.cue),
      contains(SoundCue.bugPowerUpExplosion),
    );
  });

  test('power-ups appear occasionally and only one is active at a time', () {
    expect(controller.powerUps, isEmpty);
    // First surprise arrives within the first-spawn window.
    controller.tick(
      BugGardenTuning.powerUpFirstSpawnMaxSeconds + 0.5,
    );
    expect(controller.powerUps, hasLength(1));

    // Ticking through the next respawn window while one is active spawns
    // none and the original is still on stage. Step in small ticks so the
    // power-up drifts like it does in real time.
    final first = controller.powerUps.single;
    for (var i = 0; i < 24; i++) {
      controller.tick(0.5);
    }
    expect(controller.powerUps, hasLength(1));
    expect(controller.powerUps.single, same(first));
  });

  test('detonation keeps wave overflow instead of resetting to zero', () {
    // Clear the seeded bugs first so poppedInWave and the stage are known.
    var guard = 0;
    while (controller.bugs.isNotEmpty && guard++ < 30) {
      final bug = controller.bugs.first;
      controller.handlePointerDown(1, bug.position);
      controller.handlePointerEnd(1);
    }
    expect(controller.bugs, isEmpty);

    // Bring the wave to 7, then detonate 6 bugs: 7 + 6 = 13 rolls over
    // once (waveTarget 8) leaving 5 toward the next wave.
    for (final x in [300.0, 500.0]) {
      final bug = controller.spawnBugForTest(
        kind: GardenBugKind.ladybug,
        position: Offset(x, 400),
      );
      controller.handlePointerDown(1, bug.position);
      controller.handlePointerEnd(1);
    }
    expect(controller.poppedInWave, equals(7));

    for (var i = 0; i < 6; i++) {
      controller.spawnBugForTest(
        kind: GardenBugKind.ladybug,
        position: Offset(200 + i * 100, 600),
      );
    }
    final powerUp = controller.spawnPowerUpForTest(
      kind: GardenPowerUpKind.bomb,
      position: const Offset(683, 512),
    );
    controller.handlePointerDown(1, powerUp.position);
    controller.handlePointerEnd(1);

    expect(controller.bugs, isEmpty);
    expect(controller.completedWaves, equals(1));
    expect(controller.poppedInWave, equals(5));
  });

  test('a power-up bounces off the far edge before its lifetime ends', () {
    final powerUp = controller.spawnPowerUpForTest(
      kind: GardenPowerUpKind.heart,
      position: const Offset(-48, 512),
      direction: 1.0,
    );
    var sawBounce = false;
    for (var i = 0; i < 28; i++) {
      controller.tick(0.5);
      if (powerUp.direction < 0) sawBounce = true;
    }
    expect(sawBounce, isTrue);
  });

  test('a power-up wanders off after its lifetime', () {
    final powerUp = controller.spawnPowerUpForTest(
      kind: GardenPowerUpKind.bomb,
      position: const Offset(-48, 512),
      direction: 1.0,
    );
    for (var i = 0; i < 60; i++) {
      controller.tick(0.5);
    }
    expect(controller.powerUps, isNot(contains(powerUp)));
    expect(controller.powerUps.length, lessThanOrEqualTo(1));
  });

  test('respawn countdown runs while a power-up is active', () {
    final powerUp = controller.spawnPowerUpForTest(
      kind: GardenPowerUpKind.bomb,
      position: const Offset(683, 512),
      direction: 1.0,
    );
    // 14s of drift: still on stage, but most of the 16–26s respawn
    // countdown has already elapsed.
    for (var i = 0; i < 28; i++) {
      controller.tick(0.5);
    }
    expect(controller.powerUps, contains(powerUp));

    controller.handlePointerDown(1, powerUp.position);
    controller.handlePointerEnd(1);
    expect(controller.powerUps, isEmpty);

    // Only the remainder of the countdown is left, so a fresh power-up
    // appears well before a full respawn window would elapse.
    controller.tick(BugGardenTuning.powerUpRespawnMaxSeconds + 0.5 - 14);
    expect(controller.powerUps, hasLength(1));
  });

  test('an off-screen power-up cannot be tapped or swiped through', () {
    final powerUp = controller.spawnPowerUpForTest(
      kind: GardenPowerUpKind.bomb,
      position: const Offset(-48, 512),
      direction: 1.0,
    );

    controller.handlePointerDown(1, const Offset(0, 512));
    controller.handlePointerMove(1, const Offset(48, 512));
    controller.handlePointerEnd(1);

    expect(controller.powerUps, contains(powerUp));
  });

  test('Wind-Down clears active power-ups', () {
    controller.spawnPowerUpForTest(
      kind: GardenPowerUpKind.heart,
      position: const Offset(683, 512),
    );
    expect(controller.powerUps, hasLength(1));

    settings.triggerWindDownNow();

    expect(controller.isSleeping, isTrue);
    expect(controller.powerUps, isEmpty);
  });

  test('Quiet Mode softens the explosion and suppresses the fanfare', () {
    settings.setQuietMode(true);
    final powerUp = controller.spawnPowerUpForTest(
      kind: GardenPowerUpKind.bomb,
      position: const Offset(683, 512),
    );
    audio.played.clear();

    controller.handlePointerDown(1, powerUp.position);
    controller.handlePointerEnd(1);

    expect(controller.bugs, isEmpty);
    expect(
      audio.played.map((c) => c.cue),
      isNot(contains(SoundCue.celebrationFanfare)),
    );
    final explosion = audio.played
        .singleWhere((c) => c.cue == SoundCue.bugPowerUpExplosion);
    expect(explosion.volume, lessThan(1.0));
  });

  test('auto-spawning keeps 4-6 lively bugs on stage after popping', () {
    // Pop all currently active bugs (some may be 3-touch beetles).
    var pointer = 500;
    while (controller.bugs.isNotEmpty) {
      final bug = controller.bugs.first;
      controller.handlePointerDown(pointer, bug.position);
      controller.handlePointerEnd(pointer);
      pointer++;
    }
    expect(controller.bugs, isEmpty);

    // Tick once -> immediately refills at least minActiveBugs.
    controller.tick(0.1);
    expect(
      controller.bugs.length,
      greaterThanOrEqualTo(BugGardenTuning.minActiveBugs),
    );
  });

  test('Wind-Down clears bugs & splats and responds to taps with sleepy Zzzs', () {
    final events = <BugGardenEffectEvent>[];
    controller.effects.listen(events.add);

    // Create a splat first.
    final bug = controller.spawnBugForTest(
      kind: GardenBugKind.ladybug,
      position: const Offset(680, 520),
    );
    controller.handlePointerDown(1, bug.position);
    controller.handlePointerEnd(1);
    expect(controller.splats, isNotEmpty);

    settings.triggerWindDownNow();

    expect(controller.isSleeping, isTrue);
    expect(controller.bugs, isEmpty);
    expect(controller.splats, isEmpty);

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
      equals([BugGardenEffectType.sleepyZzz, BugGardenEffectType.sleepyZzz]),
    );

    // Waking back up repopulates lively garden bugs.
    settings.wakeUp();
    expect(controller.isSleeping, isFalse);
    expect(
      controller.bugs.length,
      greaterThanOrEqualTo(BugGardenTuning.minActiveBugs),
    );
  });
}
