import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/routed_audio_port.dart';
import 'package:playbox/ports/settings_store.dart';

class _RecordingAudioPort implements AudioPort {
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

void _steerVerticallyToward(AirplaneSkyController controller, double targetY) {
  final deltaY = targetY - controller.airplanePosition.dy;
  if (deltaY < -18) {
    controller.setHoldingUp(true);
    controller.setHoldingDown(false);
  } else if (deltaY > 18) {
    controller.setHoldingUp(false);
    controller.setHoldingDown(true);
  } else {
    controller.setHoldingUp(false);
    controller.setHoldingDown(false);
  }
}

void main() {
  ({
    AirplaneSkyController controller,
    _RecordingAudioPort audio,
    _FakeClock clock,
    ParentSettingsController parentSettings,
  }) createSubject({
    int seed = 7,
    bool quietMode = false,
    double masterVolume = 1.0,
    bool startSleeping = false,
  }) {
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final store = InMemorySettingsStore();
    final parentSettings = ParentSettingsController(
      settings: store,
      clock: clock,
    );
    parentSettings.setMasterVolume(masterVolume);
    parentSettings.setQuietMode(quietMode);
    if (startSleeping) {
      parentSettings.triggerWindDownNow();
    }
    final rawAudio = _RecordingAudioPort();
    final routedAudio = RoutedAudioPort(
      delegate: rawAudio,
      settings: parentSettings,
    );
    final controller = AirplaneSkyController(
      audio: routedAudio,
      clock: clock,
      parentSettings: parentSettings,
      random: math.Random(seed),
    );
    addTearDown(() {
      controller.dispose();
      parentSettings.dispose();
    });
    return (
      controller: controller,
      audio: rawAudio,
      clock: clock,
      parentSettings: parentSettings,
    );
  }

  test(
    'initializes cruising Airplane at fixed horizontal position inside safe sky margins with scrolling sky and active clouds, stars, and rainbow rings',
    () {
      final subject = createSubject(seed: 11);
      final controller = subject.controller;

      expect(controller.viewportSize, equals(const Size(1366, 1024)));
      expect(
        controller.airplanePosition.dx,
        equals(AirplaneSkyController.fixedAirplaneX),
      );
      expect(controller.isHoldingUp, isFalse);
      expect(controller.isHoldingDown, isFalse);
      expect(controller.isSleeping, isFalse);
      expect(controller.isCelebrating, isFalse);
      expect(controller.isBarrelRolling, isFalse);
      expect(controller.collectedCount, equals(0));
      expect(
        AirplaneSkyController.safeFlightBounds.contains(
          controller.airplanePosition,
        ),
        isTrue,
      );

      final kinds = controller.targets.map((t) => t.kind).toSet();
      expect(
        kinds,
        containsAll([
          AirplaneSkyTargetKind.cloud,
          AirplaneSkyTargetKind.star,
          AirplaneSkyTargetKind.rainbowRing,
        ]),
      );

      final initialScroll = controller.skyScrollOffset;
      controller.update(0.25);
      expect(controller.skyScrollOffset, greaterThan(initialScroll));
      expect(
        controller.airplanePosition.dx,
        equals(AirplaneSkyController.fixedAirplaneX),
      );
    },
  );

  test(
    'holding Up and Down flies vertically with nose-pitch tilt, keeps fixed X invariant, cruises level on release or opposing hold, and clamps inside safeFlightBounds',
    () {
      final subject = createSubject(seed: 13);
      final controller = subject.controller;
      final startY = controller.airplanePosition.dy;

      // Holding Up climbs smoothly with upward nose-pitch tilt and fixed X.
      controller.setHoldingUp(true);
      expect(controller.isHoldingUp, isTrue);
      expect(controller.isHoldingDown, isFalse);

      for (var i = 0; i < 6; i++) {
        controller.update(0.05);
        expect(
          controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
        );
      }
      expect(controller.airplanePosition.dy, lessThan(startY - 80));
      expect(controller.airplanePitchRadians, lessThan(-0.25));
      expect(
        controller.airplanePitchRadians,
        greaterThanOrEqualTo(-AirplaneSkyController.maxNosePitchRadians - 0.01),
      );

      // Releasing Up smoothly levels the nose back toward 0 and cruises near current altitude.
      controller.setHoldingUp(false);
      expect(controller.isHoldingUp, isFalse);
      final altitudeOnRelease = controller.airplanePosition.dy;
      final scrollOnRelease = controller.skyScrollOffset;

      for (var i = 0; i < 20; i++) {
        controller.update(0.05);
        expect(
          controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
        );
      }
      expect(controller.skyScrollOffset, greaterThan(scrollOnRelease));
      expect(
        (controller.airplanePosition.dy - altitudeOnRelease).abs(),
        lessThan(25),
      );
      expect(controller.airplanePitchRadians.abs(), lessThan(0.05));

      // Holding Down descends smoothly with downward nose-pitch tilt and fixed X.
      final beforeDiveY = controller.airplanePosition.dy;
      controller.setHoldingDown(true);
      expect(controller.isHoldingDown, isTrue);

      for (var i = 0; i < 8; i++) {
        controller.update(0.05);
        expect(
          controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
        );
      }
      expect(controller.airplanePosition.dy, greaterThan(beforeDiveY + 100));
      expect(controller.airplanePitchRadians, greaterThan(0.25));
      expect(
        controller.airplanePitchRadians,
        lessThanOrEqualTo(AirplaneSkyController.maxNosePitchRadians + 0.01),
      );

      // Holding both Up and Down simultaneously levels nose and cruises at current altitude.
      controller.setHoldingUp(true);
      expect(controller.isHoldingUp, isTrue);
      expect(controller.isHoldingDown, isTrue);
      final bothHeldAltitude = controller.airplanePosition.dy;

      for (var i = 0; i < 20; i++) {
        controller.update(0.05);
        expect(
          controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
        );
      }
      expect(
        (controller.airplanePosition.dy - bothHeldAltitude).abs(),
        lessThan(25),
      );
      expect(controller.airplanePitchRadians.abs(), lessThan(0.05));

      // Holding Up continuously clamps strictly at safeFlightBounds.top (clear of Home & Parent Gate).
      controller.setHoldingDown(false);
      for (var i = 0; i < 40; i++) {
        controller.update(0.05);
        expect(
          controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
        );
      }
      expect(
        controller.airplanePosition.dy,
        equals(AirplaneSkyController.safeFlightBounds.top),
      );
      final topRect = Rect.fromCenter(
        center: controller.airplanePosition,
        width: controller.airplaneSize.width,
        height: controller.airplaneSize.height,
      );
      expect(topRect.top, greaterThanOrEqualTo(110));

      // Holding Down continuously clamps strictly at safeFlightBounds.bottom.
      controller.setHoldingUp(false);
      controller.setHoldingDown(true);
      for (var i = 0; i < 50; i++) {
        controller.update(0.05);
        expect(
          controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
        );
      }
      expect(
        controller.airplanePosition.dy,
        equals(AirplaneSkyController.safeFlightBounds.bottom),
      );
      controller.setHoldingDown(false);
    },
  );

  test(
    'tapping empty daytime sky does not move or yank the Airplane',
    () {
      final subject = createSubject(seed: 15);
      final controller = subject.controller;
      final startPos = controller.airplanePosition;

      controller.handlePointerDown(const Offset(1020, 240));
      controller.handlePointerDown(const Offset(960, 780));
      for (var i = 0; i < 16; i++) {
        controller.update(0.05);
      }

      expect(
        controller.airplanePosition.dx,
        equals(AirplaneSkyController.fixedAirplaneX),
      );
      expect((controller.airplanePosition.dy - startPos.dy).abs(), lessThan(20));
      expect(controller.airplanePitchRadians.abs(), lessThan(0.05));
      expect(controller.isBarrelRolling, isFalse);
    },
  );

  test(
    'sky targets drift smoothly leftward and respawn steadily so clouds, stars, and rainbow rings stay active',
    () {
      final subject = createSubject(seed: 17);
      final controller = subject.controller;
      final initialIds = controller.targets.map((t) => t.id).toSet();
      final initialFirstX = controller.targets.first.position.dx;

      controller.update(0.5);
      final movedFirst = controller.targets.firstWhere(
        (t) => t.id == initialIds.first,
      );
      expect(movedFirst.position.dx, lessThan(initialFirstX));

      // Advance long enough for initial targets to drift off-screen and respawn.
      for (var i = 0; i < 160; i++) {
        controller.update(0.1);
      }

      expect(controller.targets, isNotEmpty);
      final currentIds = controller.targets.map((t) => t.id).toSet();
      expect(currentIds.intersection(initialIds), isEmpty);
      expect(
        controller.targets.map((t) => t.kind).toSet(),
        containsAll([
          AirplaneSkyTargetKind.cloud,
          AirplaneSkyTargetKind.star,
          AirplaneSkyTargetKind.rainbowRing,
        ]),
      );
      for (final target in controller.targets) {
        expect(target.position.dy, inInclusiveRange(195.0, 860.0));
      }
    },
  );

  test(
    'flying vertically into a drifting cloud puffs it with cloudPuff audio and particles without incrementing collectible count',
    () {
      final subject = createSubject(seed: 19, masterVolume: 0.7);
      final controller = subject.controller;
      final effects = <AirplaneSkyEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      final cloud = controller.targets.firstWhere(
        (t) => t.kind == AirplaneSkyTargetKind.cloud,
      );

      for (var i = 0; i < 80; i++) {
        if (!controller.targets.any((t) => t.id == cloud.id)) break;
        final currentCloud = controller.targets.firstWhere(
          (t) => t.id == cloud.id,
        );
        _steerVerticallyToward(controller, currentCloud.position.dy);
        controller.update(0.05);
        expect(
          controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
        );
      }
      controller.setHoldingUp(false);
      controller.setHoldingDown(false);

      expect(controller.targets.any((t) => t.id == cloud.id), isFalse);
      expect(controller.collectedCount, equals(0));
      expect(
        subject.audio.played.any(
          (e) =>
              e.cue == SoundCue.cloudPuff &&
              e.intensity == SoundIntensity.standard &&
              (e.volume - 0.7).abs() < 0.001,
        ),
        isTrue,
      );
      expect(
        effects.any((e) => e.type == AirplaneSkyEffectType.cloudPuff),
        isTrue,
      );
    },
  );

  test(
    'flying vertically into drifting stars and rainbow rings plays chimes, emits bursts, and triggers 5-collectible sky celebration',
    () {
      final subject = createSubject(seed: 23);
      final controller = subject.controller;
      final effects = <AirplaneSkyEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      var sawStarChime = false;
      var sawRingChime = false;
      var steps = 0;

      while (!controller.isCelebrating && steps < 600) {
        steps += 1;
        final approaching = controller.targets
            .where(
              (t) =>
                  t.isCollectible &&
                  t.position.dx >= AirplaneSkyController.fixedAirplaneX - 80,
            )
            .toList()
          ..sort((a, b) => a.position.dx.compareTo(b.position.dx));

        if (approaching.isNotEmpty) {
          _steerVerticallyToward(controller, approaching.first.position.dy);
        } else {
          controller.setHoldingUp(false);
          controller.setHoldingDown(false);
        }
        controller.update(0.05);
        expect(
          controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
        );

        if (subject.audio.played.any((e) => e.cue == SoundCue.skyStarChime)) {
          sawStarChime = true;
        }
        if (subject.audio.played
            .any((e) => e.cue == SoundCue.rainbowRingChime)) {
          sawRingChime = true;
        }
      }
      controller.setHoldingUp(false);
      controller.setHoldingDown(false);

      expect(sawStarChime, isTrue);
      expect(sawRingChime, isTrue);
      expect(controller.collectedCount, equals(5));
      expect(controller.isCelebrating, isTrue);
      expect(
        effects.any((e) => e.type == AirplaneSkyEffectType.starBurst),
        isTrue,
      );
      expect(
        effects.any((e) => e.type == AirplaneSkyEffectType.rainbowRingBurst),
        isTrue,
      );
      final celebrationEvent = effects.firstWhere(
        (e) => e.type == AirplaneSkyEffectType.skyCelebration,
      );
      expect(celebrationEvent.subdued, isFalse);
      expect(
        subject.audio.played.any(
          (e) =>
              e.cue == SoundCue.celebrationFanfare &&
              e.intensity == SoundIntensity.loudAlert,
        ),
        isTrue,
      );

      // Celebration ends cleanly after 1.2s and play continues seamlessly.
      subject.clock.advance(const Duration(milliseconds: 1200));
      controller.tick();
      expect(controller.isCelebrating, isFalse);
      expect(controller.collectedCount, equals(0));
      expect(controller.targets, isNotEmpty);
    },
  );

  test(
    '5-collectible celebration silences loudAlert fanfare and subdues sparkles in Quiet Mode',
    () {
      final subject = createSubject(seed: 29, quietMode: true);
      final controller = subject.controller;
      final effects = <AirplaneSkyEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      var steps = 0;
      while (!controller.isCelebrating && steps < 600) {
        steps += 1;
        final approaching = controller.targets
            .where(
              (t) =>
                  t.isCollectible &&
                  t.position.dx >= AirplaneSkyController.fixedAirplaneX - 80,
            )
            .toList()
          ..sort((a, b) => a.position.dx.compareTo(b.position.dx));
        if (approaching.isNotEmpty) {
          _steerVerticallyToward(controller, approaching.first.position.dy);
        } else {
          controller.setHoldingUp(false);
          controller.setHoldingDown(false);
        }
        controller.update(0.05);
      }
      controller.setHoldingUp(false);
      controller.setHoldingDown(false);

      expect(controller.isCelebrating, isTrue);
      expect(
        subject.audio.played
            .where((e) => e.cue == SoundCue.celebrationFanfare),
        isEmpty,
      );
      expect(
        subject.audio.played.where(
          (e) =>
              e.cue == SoundCue.skyStarChime ||
              e.cue == SoundCue.rainbowRingChime,
        ),
        isNotEmpty,
      );
      final celebration = effects.firstWhere(
        (e) => e.type == AirplaneSkyEffectType.skyCelebration,
      );
      expect(celebration.subdued, isTrue);
    },
  );

  test(
    'tapping directly on Airplane triggers barrel roll spin with sparkle trail and airplaneBarrelRoll sound without shifting horizontal position',
    () {
      final subject = createSubject(seed: 31, masterVolume: 0.8);
      final controller = subject.controller;
      final effects = <AirplaneSkyEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      expect(controller.isBarrelRolling, isFalse);
      expect(controller.barrelRollProgress, equals(0.0));

      controller.handlePointerDown(controller.airplanePosition);

      expect(controller.isBarrelRolling, isTrue);
      expect(
        controller.airplanePosition.dx,
        equals(AirplaneSkyController.fixedAirplaneX),
      );
      expect(subject.audio.played.length, equals(1));
      expect(
        subject.audio.played.first.cue,
        equals(SoundCue.airplaneBarrelRoll),
      );
      expect(
        subject.audio.played.first.intensity,
        equals(SoundIntensity.standard),
      );
      expect(subject.audio.played.first.volume, closeTo(0.8, 0.001));
      expect(
        effects.map((e) => e.type),
        equals([AirplaneSkyEffectType.barrelRoll]),
      );

      controller.update(0.3);
      expect(controller.isBarrelRolling, isTrue);
      expect(controller.barrelRollProgress, greaterThan(0.2));
      expect(controller.barrelRollProgress, lessThan(1.0));
      expect(
        controller.airplanePosition.dx,
        equals(AirplaneSkyController.fixedAirplaneX),
      );

      controller.update(0.5);
      expect(controller.isBarrelRolling, isFalse);
      expect(controller.barrelRollProgress, equals(0.0));
    },
  );

  test(
    'Wind-Down clears Up/Down holds and targets, slows glide, turns taps into alternating yawns/chimes with Zzz, and Wake Up or new day restores daytime play',
    () {
      final subject = createSubject(seed: 41);
      final controller = subject.controller;
      final effects = <AirplaneSkyEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      // Hold Up actively before Wind-Down activates.
      controller.setHoldingUp(true);
      expect(controller.isHoldingUp, isTrue);

      // Measure daytime scroll speed.
      final dayStart = controller.skyScrollOffset;
      controller.update(1.0);
      final dayScrollDelta = controller.skyScrollOffset - dayStart;

      // Trigger Wind-Down.
      subject.audio.played.clear();
      effects.clear();
      subject.parentSettings.triggerWindDownNow();

      expect(controller.isSleeping, isTrue);
      expect(controller.isHoldingUp, isFalse);
      expect(controller.isHoldingDown, isFalse);
      expect(controller.targets, isEmpty);
      expect(controller.isBarrelRolling, isFalse);
      expect(controller.isCelebrating, isFalse);

      // Attempting to hold Up/Down during Wind-Down is ignored cleanly.
      controller.setHoldingUp(true);
      controller.setHoldingDown(true);
      expect(controller.isHoldingUp, isFalse);
      expect(controller.isHoldingDown, isFalse);

      // Sleepy scroll is noticeably slower and does not respawn targets.
      final sleepStart = controller.skyScrollOffset;
      controller.update(1.0);
      controller.update(1.0);
      final sleepScrollPerSec = (controller.skyScrollOffset - sleepStart) / 2.0;
      expect(sleepScrollPerSec, greaterThan(0));
      expect(sleepScrollPerSec, lessThan(dayScrollDelta * 0.5));
      expect(controller.targets, isEmpty);
      expect(
        controller.airplanePosition.dx,
        equals(AirplaneSkyController.fixedAirplaneX),
      );

      // Tapping anywhere (including on Airplane) plays alternating yawn/chime + rising Zzzs.
      controller.handlePointerDown(controller.airplanePosition);
      controller.handlePointerDown(const Offset(800, 420));

      expect(controller.isBarrelRolling, isFalse);
      expect(
        subject.audio.played.map((e) => e.cue),
        equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
      );
      expect(
        effects.map((e) => e.type),
        equals([
          AirplaneSkyEffectType.sleepyZzz,
          AirplaneSkyEffectType.sleepyZzz,
        ]),
      );

      // Wake Up cleanly restores daytime sky, drifting targets, and vertical hold controls.
      subject.parentSettings.wakeUp();
      expect(controller.isSleeping, isFalse);
      expect(controller.targets, isNotEmpty);
      expect(
        controller.targets.map((t) => t.kind).toSet(),
        containsAll([
          AirplaneSkyTargetKind.cloud,
          AirplaneSkyTargetKind.star,
          AirplaneSkyTargetKind.rainbowRing,
        ]),
      );
      controller.setHoldingDown(true);
      expect(controller.isHoldingDown, isTrue);
      controller.setHoldingDown(false);

      // New calendar day also automatically wakes up and restores targets.
      subject.parentSettings.triggerWindDownNow();
      expect(controller.isSleeping, isTrue);
      expect(controller.targets, isEmpty);

      subject.clock.advance(const Duration(hours: 18));
      subject.parentSettings.tick();
      expect(controller.isSleeping, isFalse);
      expect(controller.targets, isNotEmpty);
    },
  );

  test(
    'starting already in Wind-Down keeps sky targets hidden until Wake Up',
    () {
      final subject = createSubject(seed: 43, startSleeping: true);
      final controller = subject.controller;

      expect(controller.isSleeping, isTrue);
      expect(controller.targets, isEmpty);

      controller.update(1.5);
      expect(controller.targets, isEmpty);

      subject.parentSettings.wakeUp();
      expect(controller.isSleeping, isFalse);
      expect(controller.targets, isNotEmpty);
    },
  );
}
