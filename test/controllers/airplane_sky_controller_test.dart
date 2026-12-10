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

const double _skyX = 900.0;

void _dragTowardPosition(
  AirplaneSkyController controller,
  Offset target, {
  int pointer = 1,
}) {
  controller.handlePointerDown(
    pointer,
    Offset(target.dx, controller.airplanePosition.dy),
  );
  controller.handlePointerMove(pointer, target);
  controller.update(0.05);
  controller.handlePointerUp(pointer, target);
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
    bool autoDispose = true,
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
      if (autoDispose) controller.dispose();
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
    'initializes cruising Airplane at default position inside safe sky margins with scrolling sky and active clouds, stars, and rainbow rings',
    () {
      final subject = createSubject(seed: 11);
      final controller = subject.controller;

      expect(controller.viewportSize, equals(const Size(1366, 1024)));
      expect(
        controller.airplanePosition,
        equals(AirplaneSkyController.defaultAirplanePosition),
      );
      expect(controller.touchSlop, equals(18.0));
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
        equals(AirplaneSkyController.defaultAirplanePosition.dx),
      );
    },
  );

  test(
    'drag sets target, clamps to safe bounds, pitches nose vertically',
    () {
      final subject = createSubject(seed: 13);
      final controller = subject.controller;
      final startX = controller.airplanePosition.dx;
      final startY = controller.airplanePosition.dy;

      controller.handlePointerDown(1, Offset(startX, startY));
      controller.handlePointerMove(1, Offset(startX, 300));
      for (var i = 0; i < 2; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dy, lessThan(startY - 40));
      expect(controller.airplanePitchRadians, lessThan(-0.25));
      expect(
        controller.airplanePitchRadians,
        greaterThanOrEqualTo(-AirplaneSkyController.maxNosePitchRadians - 0.01),
      );

      for (var i = 0; i < 40; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dy, closeTo(300, 1));
      expect(controller.airplanePitchRadians.abs(), lessThan(0.05));

      controller.handlePointerMove(1, Offset(startX, 700));
      for (var i = 0; i < 2; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePitchRadians, greaterThan(0.25));
      expect(
        controller.airplanePitchRadians,
        lessThanOrEqualTo(AirplaneSkyController.maxNosePitchRadians + 0.01),
      );

      controller.handlePointerMove(1, const Offset(-500, -500));
      for (var i = 0; i < 60; i++) {
        controller.update(0.05);
        expect(
          controller.airplanePosition.dx,
          greaterThanOrEqualTo(AirplaneSkyController.safeFlightBounds.left),
        );
        expect(
          controller.airplanePosition.dy,
          greaterThanOrEqualTo(AirplaneSkyController.safeFlightBounds.top),
        );
      }
      expect(
        controller.airplanePosition.dx,
        closeTo(AirplaneSkyController.safeFlightBounds.left, 1),
      );
      expect(
        controller.airplanePosition.dy,
        closeTo(AirplaneSkyController.safeFlightBounds.top, 1),
      );
      final topRect = Rect.fromCenter(
        center: controller.airplanePosition,
        width: controller.airplaneSize.width,
        height: controller.airplaneSize.height,
      );
      expect(topRect.top, greaterThanOrEqualTo(110));

      controller.handlePointerMove(1, const Offset(5000, 5000));
      for (var i = 0; i < 80; i++) {
        controller.update(0.05);
        expect(
          controller.airplanePosition.dx,
          lessThanOrEqualTo(AirplaneSkyController.safeFlightBounds.right),
        );
        expect(
          controller.airplanePosition.dy,
          lessThanOrEqualTo(AirplaneSkyController.safeFlightBounds.bottom),
        );
      }
      expect(
        controller.airplanePosition.dx,
        closeTo(AirplaneSkyController.safeFlightBounds.right, 1),
      );
      expect(
        controller.airplanePosition.dy,
        closeTo(AirplaneSkyController.safeFlightBounds.bottom, 1),
      );

      controller.handlePointerUp(1, const Offset(5000, 5000));
      final cruisePos = controller.airplanePosition;
      for (var i = 0; i < 20; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dx, closeTo(cruisePos.dx, 2));
      expect((controller.airplanePosition.dy - cruisePos.dy).abs(), lessThan(25));
      expect(controller.airplanePitchRadians.abs(), lessThan(0.05));
    },
  );

  test(
    'tap in empty sky flies to that 2D spot and cruises there',
    () {
      final subject = createSubject(seed: 15);
      final controller = subject.controller;

      controller.handlePointerDown(1, const Offset(960, 240));
      for (var i = 0; i < 2; i++) {
        controller.update(0.05);
      }
      final pitchBeforeLift = controller.airplanePitchRadians;
      expect(pitchBeforeLift, lessThan(-0.1));

      controller.handlePointerUp(1, const Offset(960, 240));
      controller.update(0.05);
      expect(controller.airplanePitchRadians, lessThan(-0.1));
      expect(controller.airplanePosition.dy, greaterThan(240));
      expect(controller.isBarrelRolling, isFalse);

      for (var i = 0; i < 40; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dx, closeTo(960, 1));
      expect(controller.airplanePosition.dy, closeTo(240, 12));
      expect(controller.airplanePitchRadians.abs(), lessThan(0.05));

      final cruiseSamples = <Offset>[];
      for (var i = 0; i < 40; i++) {
        controller.update(0.05);
        cruiseSamples.add(controller.airplanePosition);
      }
      for (final pos in cruiseSamples) {
        expect(pos.dx, closeTo(960, 1));
        expect(pos.dy, closeTo(240, 12));
      }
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
        _dragTowardPosition(controller, currentCloud.position);
        expect(
          AirplaneSkyController.safeFlightBounds.contains(
            controller.airplanePosition,
          ),
          isTrue,
        );
      }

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
                  t.position.dx >= controller.airplanePosition.dx - 80,
            )
            .toList()
          ..sort((a, b) => a.position.dx.compareTo(b.position.dx));

        if (approaching.isNotEmpty) {
          _dragTowardPosition(controller, approaching.first.position);
        } else {
          controller.update(0.05);
        }
        expect(
          AirplaneSkyController.safeFlightBounds.contains(
            controller.airplanePosition,
          ),
          isTrue,
        );

        if (subject.audio.played.any((e) => e.cue == SoundCue.skyStarChime)) {
          sawStarChime = true;
        }
        if (subject.audio.played
            .any((e) => e.cue == SoundCue.rainbowRingChime)) {
          sawRingChime = true;
        }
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
      while (!controller.isCelebrating && steps < 600) {
        steps += 1;
        final approaching = controller.targets
            .where(
              (t) =>
                  t.isCollectible &&
                  t.position.dx >= controller.airplanePosition.dx - 80,
            )
            .toList()
          ..sort((a, b) => a.position.dx.compareTo(b.position.dx));
        if (approaching.isNotEmpty) {
          _dragTowardPosition(controller, approaching.first.position);
        } else {
          controller.update(0.05);
        }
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
    'barrel roll fires on tap-up on the plane, not on down, drag, slow hold or cancel',
    () {
      final subject = createSubject(seed: 31, masterVolume: 0.8);
      final controller = subject.controller;
      final effects = <AirplaneSkyEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      final planeCenter = controller.airplanePosition;

      expect(controller.isBarrelRolling, isFalse);
      expect(controller.barrelRollProgress, equals(0.0));

      controller.handlePointerDown(1, planeCenter);
      expect(controller.isBarrelRolling, isFalse);
      expect(subject.audio.played, isEmpty);
      for (var i = 0; i < 6; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dy, closeTo(planeCenter.dy, 12));
      expect(controller.airplanePitchRadians.abs(), lessThan(0.05));

      subject.clock.advance(const Duration(milliseconds: 150));
      controller.handlePointerUp(1, planeCenter.translate(8, 6));

      expect(controller.isBarrelRolling, isTrue);
      expect(controller.airplanePosition.dx, equals(planeCenter.dx));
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
      expect(controller.airplanePosition.dx, equals(planeCenter.dx));

      controller.update(0.5);
      expect(controller.isBarrelRolling, isFalse);
      expect(controller.barrelRollProgress, equals(0.0));
    },
  );

  test(
    'a pointer landing on the plane does not steer, so a later finger does',
    () {
      final subject = createSubject(seed: 32);
      final controller = subject.controller;
      final planeCenter = controller.airplanePosition;
      final skyY = planeCenter.dy + 200;

      controller.handlePointerDown(1, planeCenter);
      controller.handlePointerDown(2, Offset(_skyX, skyY));
      for (var i = 0; i < 40; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dy, closeTo(skyY, 1));

      subject.clock.advance(const Duration(milliseconds: 150));
      controller.handlePointerUp(1, planeCenter.translate(8, 6));
      expect(controller.isBarrelRolling, isTrue);
    },
  );

  group('barrel roll tap rejections', () {
    void expectNoRoll(
      void Function(
        AirplaneSkyController controller,
        _FakeClock clock,
        Offset planeCenter,
      ) gesture,
    ) {
      final subject = createSubject(seed: 31);
      final controller = subject.controller;
      gesture(controller, subject.clock, controller.airplanePosition);
      expect(controller.isBarrelRolling, isFalse);
      expect(subject.audio.played, isEmpty);
    }

    test('dragging off the plane then lifting never rolls', () {
      expectNoRoll((controller, clock, planeCenter) {
        controller.handlePointerDown(1, planeCenter);
        controller.handlePointerMove(1, planeCenter.translate(0, 60));
        controller.handlePointerUp(1, planeCenter.translate(0, 60));
      });
    });

    test('dragging off the plane and back to the start never rolls', () {
      expectNoRoll((controller, clock, planeCenter) {
        controller.handlePointerDown(1, planeCenter);
        controller.handlePointerMove(1, planeCenter.translate(0, 60));
        controller.handlePointerMove(1, planeCenter);
        controller.handlePointerUp(1, planeCenter);
      });
    });

    test('a hold longer than the tap window never rolls', () {
      expectNoRoll((controller, clock, planeCenter) {
        controller.handlePointerDown(1, planeCenter);
        clock.advance(
          AirplaneSkyController.barrelRollTapWindow +
              const Duration(milliseconds: 1),
        );
        controller.handlePointerUp(1, planeCenter);
      });
    });

    test('a cancelled press never rolls', () {
      expectNoRoll((controller, clock, planeCenter) {
        controller.handlePointerDown(1, planeCenter);
        controller.handlePointerCancel(1);
        controller.handlePointerUp(1, planeCenter);
      });
    });

    test('a pointer that landed in empty sky never rolls', () {
      expectNoRoll((controller, clock, planeCenter) {
        controller.handlePointerDown(1, const Offset(900, 300));
        controller.handlePointerUp(1, const Offset(900, 300));
      });
    });

    test('a hold exactly at the tap window still rolls', () {
      final subject = createSubject(seed: 31);
      final controller = subject.controller;
      final planeCenter = controller.airplanePosition;

      controller.handlePointerDown(1, planeCenter);
      subject.clock.advance(AirplaneSkyController.barrelRollTapWindow);
      controller.handlePointerUp(1, planeCenter);

      expect(controller.isBarrelRolling, isTrue);
    });
  });

  test(
    'later pointer steers only after moving past slop; a lost steerer cannot reclaim',
    () {
      final subject = createSubject(seed: 47);
      final controller = subject.controller;
      void settle() {
        for (var i = 0; i < 40; i++) {
          controller.update(0.05);
        }
      }

      controller.handlePointerDown(1, const Offset(900, 300));
      settle();
      expect(controller.airplanePosition.dy, closeTo(300, 1));

      controller.handlePointerDown(2, const Offset(1000, 700));
      controller.handlePointerMove(2, const Offset(1008, 710));
      settle();
      expect(controller.airplanePosition.dy, closeTo(300, 1));

      controller.handlePointerMove(2, const Offset(1000, 740));
      settle();
      expect(controller.airplanePosition.dy, closeTo(740, 1));

      controller.handlePointerMove(1, const Offset(900, 200));
      controller.handlePointerMove(1, const Offset(900, 250));
      settle();
      expect(controller.airplanePosition.dy, closeTo(740, 1));

      controller.handlePointerUp(2, const Offset(1000, 740));
      controller.handlePointerMove(1, const Offset(900, 230));
      settle();
      expect(controller.airplanePosition.dy, closeTo(740, 12));

      controller.handlePointerUp(1, const Offset(900, 230));
      controller.handlePointerDown(3, const Offset(900, 400));
      settle();
      expect(controller.airplanePosition.dy, closeTo(400, 1));
    },
  );

  test(
    'a pointer that landed on the plane takes steering once it moves past slop while another pointer steers',
    () {
      final subject = createSubject(seed: 49);
      final controller = subject.controller;
      final planeCenter = controller.airplanePosition;
      void settle() {
        for (var i = 0; i < 40; i++) {
          controller.update(0.05);
        }
      }

      controller.handlePointerDown(1, const Offset(900, 300));
      controller.handlePointerDown(2, planeCenter);
      settle();
      expect(controller.airplanePosition.dy, closeTo(300, 1));

      controller.handlePointerMove(2, planeCenter.translate(0, 8));
      settle();
      expect(controller.airplanePosition.dy, closeTo(300, 1));

      controller.handlePointerMove(2, const Offset(340, 700));
      settle();
      expect(controller.airplanePosition.dy, closeTo(700, 1));

      controller.handlePointerUp(2, const Offset(340, 700));
      expect(controller.isBarrelRolling, isFalse);
    },
  );

  test(
    'resting palm that lands second never steers',
    () {
      final subject = createSubject(seed: 51);
      final controller = subject.controller;

      controller.handlePointerDown(1, const Offset(900, 300));
      controller.handlePointerDown(2, const Offset(700, 800));
      controller.handlePointerMove(2, const Offset(706, 804));
      for (var i = 0; i < 30; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dy, closeTo(300, 1));

      controller.handlePointerUp(1, const Offset(900, 300));
      controller.handlePointerMove(2, const Offset(698, 796));
      controller.handlePointerMove(2, const Offset(710, 808));
      final samples = <double>[];
      for (var i = 0; i < 60; i++) {
        controller.update(0.05);
        samples.add(controller.airplanePosition.dy);
      }
      for (final y in samples) {
        expect(y, closeTo(300, 12));
      }
      expect(controller.isBarrelRolling, isFalse);
    },
  );

  test(
    'palm that lands first pins altitude until a moving finger takes over',
    () {
      final subject = createSubject(seed: 53);
      final controller = subject.controller;
      void settle() {
        for (var i = 0; i < 40; i++) {
          controller.update(0.05);
        }
      }

      controller.handlePointerDown(1, const Offset(700, 800));
      settle();
      expect(controller.airplanePosition.dy, closeTo(800, 1));

      controller.handlePointerDown(2, const Offset(900, 250));
      controller.handlePointerMove(2, const Offset(902, 252));
      settle();
      expect(controller.airplanePosition.dy, closeTo(800, 1));

      controller.handlePointerMove(2, const Offset(900, 225));
      settle();
      expect(controller.airplanePosition.dy, closeTo(225, 1));

      controller.handlePointerMove(1, const Offset(700, 820));
      settle();
      expect(controller.airplanePosition.dy, closeTo(225, 1));
    },
  );

  test(
    'unknown pointers are ignored',
    () {
      final subject = createSubject(seed: 55);
      final controller = subject.controller;
      final startY = controller.airplanePosition.dy;

      controller.handlePointerMove(9, const Offset(900, 300));
      controller.handlePointerUp(9, controller.airplanePosition);
      controller.handlePointerCancel(9);
      for (var i = 0; i < 20; i++) {
        controller.update(0.05);
      }

      expect(controller.airplanePosition.dy, closeTo(startY, 12));
      expect(controller.isBarrelRolling, isFalse);
      expect(subject.audio.played, isEmpty);
    },
  );

  test(
    'pointer events after dispose are ignored',
    () {
      final subject = createSubject(seed: 57, autoDispose: false);
      final controller = subject.controller;
      final planeCenter = controller.airplanePosition;
      var effectCount = 0;
      final sub = controller.effects.listen((_) => effectCount += 1);
      addTearDown(sub.cancel);

      controller.handlePointerDown(1, planeCenter);
      controller.handlePointerDown(2, const Offset(900, 300));
      controller.dispose();

      expect(() {
        controller.handlePointerMove(2, const Offset(900, 600));
        controller.handlePointerUp(1, planeCenter);
        controller.handlePointerCancel(2);
        controller.handlePointerDown(3, planeCenter);
      }, returnsNormally);
      expect(effectCount, equals(0));
      expect(subject.audio.played, isEmpty);
    },
  );

  test(
    'Wind-Down clears drag steering and targets, slows glide, turns taps into alternating yawns/chimes with Zzz, and Wake Up or new day restores daytime play',
    () {
      final subject = createSubject(seed: 41);
      final controller = subject.controller;
      final effects = <AirplaneSkyEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      controller.handlePointerDown(1, const Offset(900, 600));
      controller.handlePointerMove(1, const Offset(900, 700));

      // Measure daytime scroll speed.
      final dayStart = controller.skyScrollOffset;
      for (var i = 0; i < 20; i++) {
        controller.update(0.05);
      }
      final dayScrollDelta = controller.skyScrollOffset - dayStart;
      expect(controller.airplanePosition.dy, closeTo(700, 5));

      // Trigger Wind-Down.
      subject.audio.played.clear();
      effects.clear();
      subject.parentSettings.triggerWindDownNow();

      expect(controller.isSleeping, isTrue);
      expect(controller.targets, isEmpty);
      expect(controller.isBarrelRolling, isFalse);
      expect(controller.isCelebrating, isFalse);

      final sleepPos = controller.airplanePosition;
      controller.handlePointerMove(1, const Offset(400, 250));
      controller.handlePointerUp(1, const Offset(400, 250));
      controller.update(1.0);
      controller.update(1.0);
      expect(controller.airplanePosition.dx, closeTo(sleepPos.dx, 2));
      expect((controller.airplanePosition.dy - sleepPos.dy).abs(), lessThan(25));
      expect(effects, isEmpty);
      expect(subject.audio.played, isEmpty);

      // Sleepy scroll is noticeably slower and does not respawn targets.
      final sleepStart = controller.skyScrollOffset;
      controller.update(1.0);
      controller.update(1.0);
      final sleepScrollPerSec = (controller.skyScrollOffset - sleepStart) / 2.0;
      expect(sleepScrollPerSec, greaterThan(0));
      expect(sleepScrollPerSec, lessThan(dayScrollDelta * 0.5));
      expect(controller.targets, isEmpty);
      expect(controller.airplanePosition.dx, closeTo(sleepPos.dx, 2));

      // Tapping anywhere (including on Airplane) plays alternating yawn/chime + rising Zzzs.
      controller.handlePointerDown(2, controller.airplanePosition);
      controller.handlePointerUp(2, controller.airplanePosition);
      controller.handlePointerDown(3, const Offset(800, 420));
      controller.handlePointerUp(3, const Offset(800, 420));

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

      // Wake Up cleanly restores daytime sky, drifting targets, and drag flight.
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
      controller.handlePointerDown(4, const Offset(900, 300));
      for (var i = 0; i < 40; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dy, closeTo(300, 1));
      controller.handlePointerUp(4, const Offset(900, 300));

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
    'a pointer that went down asleep does nothing after Wake Up',
    () {
      final subject = createSubject(seed: 45, startSleeping: true);
      final controller = subject.controller;
      final planeCenter = controller.airplanePosition;

      controller.handlePointerDown(1, planeCenter);
      controller.handlePointerDown(2, const Offset(900, 700));
      subject.audio.played.clear();

      subject.parentSettings.wakeUp();
      expect(controller.isSleeping, isFalse);

      controller.handlePointerMove(2, const Offset(900, 760));
      for (var i = 0; i < 40; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dy, closeTo(planeCenter.dy, 12));

      controller.handlePointerUp(1, planeCenter);
      controller.handlePointerUp(2, const Offset(900, 760));
      expect(controller.isBarrelRolling, isFalse);
      expect(subject.audio.played, isEmpty);

      controller.handlePointerDown(3, const Offset(900, 700));
      for (var i = 0; i < 40; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dy, closeTo(700, 1));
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

  test(
    'follows finger in 2D within safeFlightBounds, holds 2D spot after lift, and keeps pitch vertical-only',
    () {
      final subject = createSubject(seed: 44);
      final controller = subject.controller;
      final bounds = AirplaneSkyController.safeFlightBounds;

      // Clamps both X and Y to safeFlightBounds.
      expect(
        controller.clampFlightPosition(const Offset(-100, -50)),
        equals(bounds.topLeft),
      );
      expect(
        controller.clampFlightPosition(const Offset(5000, 5000)),
        equals(bounds.bottomRight),
      );

      // Drag right and up to (820, 300).
      controller.handlePointerDown(1, const Offset(820, 480));
      controller.handlePointerMove(1, const Offset(820, 300));
      for (var i = 0; i < 4; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dx, greaterThan(340));
      expect(controller.airplanePosition.dy, lessThan(480));
      expect(controller.airplaneHorizontalVelocity, greaterThan(0));
      expect(controller.airplanePitchRadians, lessThan(-0.1));

      for (var i = 0; i < 40; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dx, closeTo(820, 1));
      expect(controller.airplanePosition.dy, closeTo(300, 1));

      // Pure horizontal glide left keeps nose pitch level and horizontal velocity negative.
      controller.handlePointerMove(1, const Offset(420, 300));
      for (var i = 0; i < 3; i++) {
        controller.update(0.05);
      }
      expect(controller.airplaneHorizontalVelocity, lessThan(0));
      expect(controller.airplanePitchRadians.abs(), lessThan(0.05));

      // Lift finger and let it finish gliding to (420, 300), then bob in place.
      controller.handlePointerUp(1, const Offset(420, 300));
      for (var i = 0; i < 40; i++) {
        controller.update(0.05);
      }
      expect(controller.airplanePosition.dx, closeTo(420, 1));
      expect(controller.airplanePosition.dy, closeTo(300, 12));

      // Bobbing in place keeps dx steady at 420.
      for (var i = 0; i < 20; i++) {
        controller.update(0.05);
        expect(controller.airplanePosition.dx, closeTo(420, 1));
      }
    },
  );
}
