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
    'initializes cruising Airplane inside safe sky margins with scrolling sky and active clouds, stars, and rainbow rings',
    () {
      final subject = createSubject(seed: 11);
      final controller = subject.controller;

      expect(controller.viewportSize, equals(const Size(1366, 1024)));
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
    },
  );

  test(
    'touching and dragging steers Airplane smoothly toward finger with nose-pitch tilt, clamps inside safe corners, and keeps gliding on lift',
    () {
      final subject = createSubject(seed: 13);
      final controller = subject.controller;
      final startPos = controller.airplanePosition;

      // Steer up and right toward upper-middle sky.
      const climbTarget = Offset(760, 260);
      controller.handlePointerDown(1, climbTarget);
      controller.update(0.12);

      expect(controller.airplanePosition.dx, greaterThan(startPos.dx));
      expect(controller.airplanePosition.dy, lessThan(startPos.dy));
      // Moving upward tilts the Airplane nose upward (negative radians).
      expect(controller.airplanePitchRadians, lessThan(-0.05));

      for (var i = 0; i < 20; i++) {
        controller.update(0.05);
      }
      expect(
        (controller.airplanePosition - climbTarget).distance,
        lessThan(40),
      );

      // Drag downward to verify downward nose-pitch tilt.
      const diveTarget = Offset(760, 780);
      controller.handlePointerMove(1, diveTarget);
      controller.update(0.12);
      expect(controller.airplanePitchRadians, greaterThan(0.05));

      // Lift finger: Airplane keeps gliding smoothly at its current altitude instead of falling.
      controller.handlePointerUp(1);
      final releaseAltitude = controller.airplanePosition.dy;
      final scrollAtLift = controller.skyScrollOffset;

      for (var i = 0; i < 20; i++) {
        controller.update(0.05);
      }
      expect(controller.skyScrollOffset, greaterThan(scrollAtLift));
      expect(
        (controller.airplanePosition.dy - releaseAltitude).abs(),
        lessThan(60),
      );
      expect(controller.airplanePitchRadians.abs(), lessThan(0.12));

      // Attempt to steer into top-left Home corner and top-right Parent Gate corner.
      controller.handlePointerDown(2, const Offset(20, 20));
      for (var i = 0; i < 30; i++) {
        controller.update(0.05);
      }
      final topLeftRect = Rect.fromCenter(
        center: controller.airplanePosition,
        width: controller.airplaneSize.width,
        height: controller.airplaneSize.height,
      );
      expect(topLeftRect.top, greaterThanOrEqualTo(110));
      expect(topLeftRect.left, greaterThanOrEqualTo(0));

      controller.handlePointerMove(2, const Offset(1350, 20));
      for (var i = 0; i < 40; i++) {
        controller.update(0.05);
      }
      final topRightRect = Rect.fromCenter(
        center: controller.airplanePosition,
        width: controller.airplaneSize.width,
        height: controller.airplaneSize.height,
      );
      expect(topRightRect.top, greaterThanOrEqualTo(110));
      expect(topRightRect.right, lessThanOrEqualTo(1366));
      controller.handlePointerUp(2);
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
    'flying through a cloud puffs it with cloudPuff audio and particles without incrementing collectible count',
    () {
      final subject = createSubject(seed: 19, masterVolume: 0.7);
      final controller = subject.controller;
      final effects = <AirplaneSkyEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      final cloud = controller.targets.firstWhere(
        (t) => t.kind == AirplaneSkyTargetKind.cloud,
      );
      controller.handlePointerDown(1, cloud.position);

      for (var i = 0; i < 30; i++) {
        if (!controller.targets.any((t) => t.id == cloud.id)) break;
        final currentCloud = controller.targets.firstWhere(
          (t) => t.id == cloud.id,
        );
        controller.handlePointerMove(1, currentCloud.position);
        controller.update(0.05);
      }
      controller.handlePointerUp(1);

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
    'flying through stars and rainbow rings plays chimes, emits bursts, and triggers 5-collectible sky celebration',
    () {
      final subject = createSubject(seed: 23);
      final controller = subject.controller;
      final effects = <AirplaneSkyEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      var sawStarChime = false;
      var sawRingChime = false;
      var collected = 0;
      var steps = 0;

      while (collected < 5 && steps < 400) {
        steps += 1;
        final collectibles =
            controller.targets.where((t) => t.isCollectible).toList();
        if (collectibles.isEmpty) {
          controller.update(0.05);
          continue;
        }
        // Prefer whichever collectible type we haven't collected yet so both star & ring are covered.
        SkyTarget chosen = collectibles.first;
        if (!sawRingChime &&
            collectibles.any(
              (t) => t.kind == AirplaneSkyTargetKind.rainbowRing,
            )) {
          chosen = collectibles.firstWhere(
            (t) => t.kind == AirplaneSkyTargetKind.rainbowRing,
          );
        } else if (!sawStarChime &&
            collectibles.any((t) => t.kind == AirplaneSkyTargetKind.star)) {
          chosen = collectibles.firstWhere(
            (t) => t.kind == AirplaneSkyTargetKind.star,
          );
        }

        controller.handlePointerDown(1, chosen.position);
        controller.update(0.05);
        controller.handlePointerUp(1);

        if (subject.audio.played.any((e) => e.cue == SoundCue.skyStarChime)) {
          sawStarChime = true;
        }
        if (subject.audio.played
            .any((e) => e.cue == SoundCue.rainbowRingChime)) {
          sawRingChime = true;
        }
        collected = controller.collectedCount;
        if (controller.isCelebrating) break;
      }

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
      while (!controller.isCelebrating && steps < 400) {
        steps += 1;
        final collectibles =
            controller.targets.where((t) => t.isCollectible).toList();
        if (collectibles.isNotEmpty) {
          controller.handlePointerDown(1, collectibles.first.position);
        }
        controller.update(0.05);
        controller.handlePointerUp(1);
      }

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
    'tapping directly on Airplane triggers barrel roll spin with sparkle trail and airplaneBarrelRoll sound',
    () {
      final subject = createSubject(seed: 31, masterVolume: 0.8);
      final controller = subject.controller;
      final effects = <AirplaneSkyEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      expect(controller.isBarrelRolling, isFalse);
      expect(controller.barrelRollProgress, equals(0.0));

      controller.handlePointerDown(1, controller.airplanePosition);
      controller.handlePointerUp(1);

      expect(controller.isBarrelRolling, isTrue);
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

      controller.update(0.5);
      expect(controller.isBarrelRolling, isFalse);
      expect(controller.barrelRollProgress, equals(0.0));
    },
  );

  test(
    'resting palm elsewhere on screen never disrupts steering or tapping the Airplane',
    () {
      final subject = createSubject(seed: 37);
      final controller = subject.controller;

      // Palm rests near bottom-left and jitters slightly.
      controller.handlePointerDown(1, const Offset(200, 820));
      controller.update(0.05);

      // Active finger steers smoothly to upper-right sky.
      const fingerTarget = Offset(980, 280);
      controller.handlePointerDown(2, const Offset(760, 360));
      controller.handlePointerMove(1, const Offset(204, 823)); // palm jitter
      controller.handlePointerMove(2, fingerTarget);

      for (var i = 0; i < 24; i++) {
        controller.handlePointerMove(1, Offset(200 + (i % 3), 820 + (i % 2)));
        controller.update(0.05);
      }

      expect(
        (controller.airplanePosition - fingerTarget).distance,
        lessThan(45),
      );

      // Lifting active finger while palm stays resting does NOT yank plane back to palm.
      controller.handlePointerUp(2);
      final altitudeOnLift = controller.airplanePosition.dy;
      for (var i = 0; i < 12; i++) {
        controller.update(0.05);
      }
      expect(
        (controller.airplanePosition.dy - altitudeOnLift).abs(),
        lessThan(45),
      );

      // While palm is still down, tapping directly on Airplane triggers barrel roll.
      subject.audio.played.clear();
      controller.handlePointerDown(3, controller.airplanePosition);
      controller.handlePointerUp(3);
      expect(controller.isBarrelRolling, isTrue);
      expect(
        subject.audio.played.any((e) => e.cue == SoundCue.airplaneBarrelRoll),
        isTrue,
      );

      // Active finger dragging continues steering even if a new palm lands elsewhere.
      controller.handlePointerDown(4, const Offset(820, 420));
      controller.handlePointerDown(5, const Offset(220, 800)); // sudden palm
      controller.handlePointerMove(4, const Offset(600, 320));
      for (var i = 0; i < 24; i++) {
        controller.update(0.05);
      }
      expect(
        (controller.airplanePosition - const Offset(600, 320)).distance,
        lessThan(45),
      );
      controller.handlePointerUp(4);
      controller.handlePointerUp(5);
      controller.handlePointerUp(1);
    },
  );

  test(
    'palm landing during active steering does not yank Airplane and lifting palm keeps active finger steering smoothly',
    () {
      final subject = createSubject(seed: 39);
      final controller = subject.controller;

      // Active finger begins steering Airplane to upper-right sky.
      const firstTarget = Offset(940, 260);
      controller.handlePointerDown(1, const Offset(720, 340));
      controller.handlePointerMove(1, firstTarget);
      for (var i = 0; i < 24; i++) {
        controller.update(0.05);
      }
      expect(
        (controller.airplanePosition - firstTarget).distance,
        lessThan(45),
      );

      // A resting palm lands near bottom-left while finger 1 is still steering.
      controller.handlePointerDown(2, const Offset(200, 820));
      for (var i = 0; i < 12; i++) {
        controller.handlePointerMove(2, Offset(200 + (i % 4), 820 + (i % 3)));
        controller.update(0.05);
      }
      // Plane must NOT be yanked down-left toward the resting palm.
      expect(
        (controller.airplanePosition - firstTarget).distance,
        lessThan(45),
      );

      // Lifting the resting palm must NOT cancel finger 1's active steering.
      controller.handlePointerUp(2);
      // Finger 1 steers in small smooth increments (each < 12px) to a new target.
      var cursor = firstTarget;
      for (var i = 0; i < 12; i++) {
        cursor = cursor.translate(10, 0);
        controller.handlePointerMove(1, cursor);
        controller.update(0.05);
      }
      for (var i = 0; i < 16; i++) {
        controller.update(0.05);
      }
      expect(
        (controller.airplanePosition - cursor).distance,
        lessThan(45),
      );
      controller.handlePointerUp(1);
    },
  );

  test(
    'slow cumulative finger drag reclaims steering cleanly from a stationary resting palm',
    () {
      final subject = createSubject(seed: 40);
      final controller = subject.controller;

      // Palm rests near bottom-left first.
      controller.handlePointerDown(1, const Offset(200, 820));
      controller.update(0.05);

      // Steering finger touches down and moves in small 5px increments (>12px total).
      var fingerPos = const Offset(860, 280);
      controller.handlePointerDown(2, fingerPos);
      for (var i = 0; i < 4; i++) {
        fingerPos = fingerPos.translate(5, 0);
        controller.handlePointerMove(2, fingerPos);
        controller.update(0.05);
      }
      for (var i = 0; i < 24; i++) {
        controller.update(0.05);
      }
      expect(
        (controller.airplanePosition - fingerPos).distance,
        lessThan(45),
      );
      controller.handlePointerUp(2);
      controller.handlePointerUp(1);
    },
  );

  test(
    'Wind-Down clears targets, slows glide, turns taps into alternating yawns/chimes with Zzz, and Wake Up or new day restores daytime play',
    () {
      final subject = createSubject(seed: 41);
      final controller = subject.controller;
      final effects = <AirplaneSkyEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      // Measure daytime scroll speed.
      final dayStart = controller.skyScrollOffset;
      controller.update(1.0);
      final dayScrollDelta = controller.skyScrollOffset - dayStart;

      // Trigger Wind-Down.
      subject.audio.played.clear();
      effects.clear();
      subject.parentSettings.triggerWindDownNow();

      expect(controller.isSleeping, isTrue);
      expect(controller.targets, isEmpty);
      expect(controller.isBarrelRolling, isFalse);
      expect(controller.isCelebrating, isFalse);

      // Sleepy scroll is noticeably slower and does not respawn targets.
      final sleepStart = controller.skyScrollOffset;
      controller.update(1.0);
      controller.update(1.0);
      final sleepScrollPerSec = (controller.skyScrollOffset - sleepStart) / 2.0;
      expect(sleepScrollPerSec, greaterThan(0));
      expect(sleepScrollPerSec, lessThan(dayScrollDelta * 0.5));
      expect(controller.targets, isEmpty);

      // Tapping anywhere (including on Airplane) plays alternating yawn/chime + rising Zzzs.
      controller.handlePointerDown(1, controller.airplanePosition);
      controller.handlePointerUp(1);
      controller.handlePointerDown(2, const Offset(800, 420));
      controller.handlePointerMove(2, const Offset(950, 260));
      controller.handlePointerUp(2);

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

      // Wake Up cleanly restores daytime sky and drifting targets.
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
