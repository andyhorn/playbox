import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/dig_site_controller.dart';
import 'package:playbox/controllers/dig_site_tuning.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';

class _FakeAudioPort implements AudioPort {
  final List<({SoundCue cue, SoundIntensity intensity, double volume})> played =
      [];

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {
    played.add((cue: cue, intensity: intensity, volume: volume));
  }
}

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }

  @override
  DateTime now() => _now;
}

({
  DigSiteController controller,
  _FakeAudioPort audio,
  _FakeClock clock,
  ParentSettingsController settings,
  List<DigSiteEffectEvent> effects,
})
_createController({int seed = 1}) {
  final audio = _FakeAudioPort();
  final clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));
  final settings = ParentSettingsController(
    settings: InMemorySettingsStore(),
    clock: clock,
  );
  final controller = DigSiteController(
    audio: audio,
    clock: clock,
    parentSettings: settings,
    random: math.Random(seed),
  );
  final effects = <DigSiteEffectEvent>[];
  final sub = controller.effects.listen(effects.add);
  addTearDown(() async {
    await sub.cancel();
    controller.dispose();
  });
  return (
    controller: controller,
    audio: audio,
    clock: clock,
    settings: settings,
    effects: effects,
  );
}

void main() {
  test('starts a filling Load within configured size bounds', () {
    final harness = _createController();
    final controller = harness.controller;

    expect(controller.phase, equals(DigLoadPhase.filling));
    expect(
      controller.loadSize,
      inInclusiveRange(DigSiteTuning.smallestLoad, DigSiteTuning.largestLoad),
    );
    expect(controller.rockCount, equals(0));
    expect(controller.completedLoads, equals(0));
    expect(controller.boulders, isEmpty);
  });

  test('rolls in all boulders for the Load and bounces them at edges', () {
    final harness = _createController(seed: 3);
    final controller = harness.controller;

    for (var i = 0; i < 60; i++) {
      controller.tick(0.1);
    }

    expect(controller.boulders.length, equals(controller.loadSize));
    final first = controller.boulders.first;
    final initialX = first.x;
    controller.tick(0.5);
    expect(first.x, isNot(equals(initialX)));

    // Keep ticking and ensure boulders stay bounded inside the stage.
    for (var i = 0; i < 200; i++) {
      controller.tick(0.1);
    }
    for (final boulder in controller.boulders) {
      expect(boulder.x, greaterThanOrEqualTo(boulder.radius - 25));
      expect(
        boulder.x,
        lessThanOrEqualTo(DigSiteController.defaultViewportWidth),
      );
    }
  });

  test('tapping a normal boulder smashes it and sends rubble to the truck', () {
    final harness = _createController(seed: 2);
    final controller = harness.controller;

    controller.tick(0.1);
    controller.tick(0.5);
    final target = controller.boulders.firstWhere((b) => !b.isBig);

    controller.handlePointerDown(1, target.center);
    controller.handlePointerEnd(1);

    expect(controller.boulders, isNot(contains(target)));
    expect(
      harness.audio.played.any((e) => e.cue == SoundCue.blockKnock),
      isTrue,
    );
    expect(
      harness.effects.any((e) => e.type == DigSiteEffectType.boulderSmash),
      isTrue,
    );
    expect(
      harness.effects.any((e) => e.type == DigSiteEffectType.rubbleFlight),
      isTrue,
    );
  });

  test('completing a Load swaps the truck, rotates hue, and starts next Load',
      () {
    final harness = _createController(seed: 4);
    final controller = harness.controller;
    final loadSize = controller.loadSize;
    final initialHue = controller.truckHueDegrees;

    for (var i = 0; i < loadSize; i++) {
      controller.landRubble();
    }

    expect(controller.phase, equals(DigLoadPhase.truckSwap));
    expect(controller.completedLoads, equals(1));
    expect(
      harness.audio.played.any((e) => e.cue == SoundCue.celebrationFanfare),
      isTrue,
    );
    expect(
      harness.effects.any((e) => e.type == DigSiteEffectType.loadCelebration),
      isTrue,
    );

    // Advance past leave + return.
    for (var i = 0; i < 40; i++) {
      controller.tick(0.1);
    }

    expect(controller.phase, equals(DigLoadPhase.filling));
    expect(controller.rockCount, equals(0));
    expect(controller.truckHueDegrees, isNot(equals(initialHue)));
    expect(
      controller.truckX,
      equals(DigSiteTuning.parkedTruckGroundPoint.dx),
    );
  });

  test('big boulder takes multiple touches before breaking', () {
    // Find a seed whose first Load includes a big boulder.
    int? bigSeed;
    for (var s = 0; s < 50; s++) {
      final settings = ParentSettingsController(
        settings: InMemorySettingsStore(),
        clock: _FakeClock(DateTime(2026, 12, 22, 10, 0)),
      );
      final probe = DigSiteController(
        audio: _FakeAudioPort(),
        clock: _FakeClock(DateTime(2026, 12, 22, 10, 0)),
        parentSettings: settings,
        random: math.Random(s),
      );
      for (var i = 0; i < 50; i++) {
        probe.tick(0.1);
      }
      if (probe.boulders.any((b) => b.isBig)) {
        bigSeed = s;
        probe.dispose();
        break;
      }
      probe.dispose();
    }
    expect(bigSeed, isNotNull);

    final harness = _createController(seed: bigSeed!);
    final controller = harness.controller;
    for (var i = 0; i < 50; i++) {
      controller.tick(0.1);
    }
    final big = controller.boulders.firstWhere((b) => b.isBig);

    for (var touch = 0; touch < DigSiteTuning.bigBoulderTouches - 1; touch++) {
      controller.handlePointerDown(1, big.center);
      controller.handlePointerEnd(1);
      expect(controller.boulders, contains(big));
      expect(big.touchesTaken, equals(touch + 1));
    }

    controller.handlePointerDown(1, big.center);
    controller.handlePointerEnd(1);
    expect(controller.boulders, isNot(contains(big)));
    expect(
      harness.audio.played.any((e) => e.cue == SoundCue.dumpTruckRumble),
      isTrue,
    );
  });

  test('Quiet Mode mutes celebration fanfare and subdues sparkles', () {
    final harness = _createController(seed: 5);
    harness.settings.setQuietMode(true);
    final controller = harness.controller;

    for (var i = 0; i < controller.loadSize; i++) {
      controller.landRubble();
    }

    expect(
      harness.audio.played.any((e) => e.cue == SoundCue.celebrationFanfare),
      isFalse,
    );
    final celebration = harness.effects.singleWhere(
      (e) => e.type == DigSiteEffectType.loadCelebration,
    );
    expect(celebration.subdued, isTrue);
  });

  test('Wind-Down clears boulders, emits sleepy Zzz, and restarts on wake', () {
    final harness = _createController(seed: 6);
    final controller = harness.controller;

    for (var i = 0; i < 30; i++) {
      controller.tick(0.1);
    }
    expect(controller.boulders, isNotEmpty);

    harness.settings.triggerWindDownNow();
    expect(controller.isSleeping, isTrue);
    expect(controller.boulders, isEmpty);

    controller.handlePointerDown(1, const Offset(400, 400));
    expect(
      harness.effects.any((e) => e.type == DigSiteEffectType.sleepyZzz),
      isTrue,
    );
    expect(harness.audio.played.last.volume, equals(0.4));

    harness.settings.wakeUp();
    expect(controller.isSleeping, isFalse);
    expect(controller.phase, equals(DigLoadPhase.filling));
    controller.tick(0.1);
    expect(controller.boulders, isNotEmpty);
  });

  test('drag slop keeps a wobbling tap from smashing neighbouring boulders', () {
    final harness = _createController(seed: 7);
    final controller = harness.controller;

    for (var i = 0; i < 50; i++) {
      controller.tick(0.1);
    }
    final bareStart = const Offset(683, 300);
    controller.handlePointerDown(1, bareStart);
    harness.effects.clear();

    // Small wobble under dragSlop does not register as a drag sweep.
    controller.handlePointerMove(
      1,
      bareStart + const Offset(DigSiteTuning.dragSlop - 4, 0),
    );
    controller.handlePointerEnd(1);

    expect(harness.effects, isEmpty);
  });

  test('tapping the truck honks without puffing bare ground', () {
    final harness = _createController();
    final controller = harness.controller;

    controller.handlePointerDown(1, controller.truckBodyRect.center);
    controller.handlePointerEnd(1);

    expect(
      harness.audio.played.single.cue,
      equals(SoundCue.trafficConeBeep),
    );
    expect(
      harness.effects.single.type,
      equals(DigSiteEffectType.truckHonk),
    );
  });
}
