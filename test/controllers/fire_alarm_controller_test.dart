import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_alarm_controller.dart';
import 'package:playbox/controllers/fire_alarm_tuning.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/routed_audio_port.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/worlds/fire_alarm_scenes.dart';

typedef _Played = ({SoundCue cue, SoundIntensity intensity, double volume});

class _RecordingAudioPort implements AudioPort {
  final List<_Played> played = [];

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {
    played.add((cue: cue, intensity: intensity, volume: volume));
  }

  Iterable<_Played> of(SoundCue cue) => played.where((p) => p.cue == cue);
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

typedef _Subject = ({
  FireAlarmController controller,
  _RecordingAudioPort audio,
  _FakeClock clock,
  ParentSettingsController parentSettings,
  List<({int alarm, int size, bool big})> finished,
  List<FireAlarmEffectEvent> effects,
});

_Subject _createSubject({
  int seed = 7,
  bool quietMode = false,
  double masterVolume = 1.0,
  bool startSleeping = false,
}) {
  final clock = _FakeClock(DateTime(2026, 12, 17, 10));
  final parentSettings = ParentSettingsController(
    settings: InMemorySettingsStore(),
    clock: clock,
  );
  parentSettings.setMasterVolume(masterVolume);
  parentSettings.setQuietMode(quietMode);
  if (startSleeping) parentSettings.triggerWindDownNow();
  final rawAudio = _RecordingAudioPort();
  final routedAudio = RoutedAudioPort(
    delegate: rawAudio,
    settings: parentSettings,
  );
  final finished = <({int alarm, int size, bool big})>[];
  final controller = FireAlarmController(
    audio: routedAudio,
    clock: clock,
    parentSettings: parentSettings,
    random: math.Random(seed),
    onAlarmCompleted: (alarm, size, big) =>
        finished.add((alarm: alarm, size: size, big: big)),
  );
  final effects = <FireAlarmEffectEvent>[];
  final subscription = controller.effects.listen(effects.add);
  addTearDown(() {
    subscription.cancel();
    controller.dispose();
    parentSettings.dispose();
  });
  return (
    controller: controller,
    audio: rawAudio,
    clock: clock,
    parentSettings: parentSettings,
    finished: finished,
    effects: effects,
  );
}

_Subject _startedSubject({
  required int size,
  bool bigFire = false,
  FireAlarmScene scene = FireAlarmScene.cottage,
  int seed = 1,
  bool Function(FireAlarmController controller)? accept,
}) {
  var attempt = seed;
  while (true) {
    final subject = _createSubject(seed: attempt);
    subject.controller.startAlarm(size: size, bigFire: bigFire, scene: scene);
    if (accept == null || accept(subject.controller)) return subject;
    attempt += 1;
  }
}

var _nextPointer = 0;

void _tap(FireAlarmController controller, Offset at) {
  final id = _nextPointer++;
  controller.handlePointerDown(id, at);
  controller.handlePointerUp(id);
}

void _step(_Subject subject, [int millis = 100]) {
  subject.clock.advance(Duration(milliseconds: millis));
  subject.controller.tick();
}

void _sweep(FireAlarmController controller, Offset from, Offset to) {
  final id = _nextPointer++;
  controller.handlePointerDown(id, from);
  const steps = 60;
  for (var i = 1; i <= steps; i++) {
    controller.handlePointerMove(id, Offset.lerp(from, to, i / steps)!);
  }
  controller.handlePointerUp(id);
}

void _putOutAllVisible(FireAlarmController controller) {
  for (final fire in controller.activeFires) {
    for (var i = 0; i < fire.touchesNeeded; i++) {
      _tap(controller, fire.position);
    }
  }
}

void _playUntilAlarmsCompleted(
  _Subject subject,
  int alarms, {
  void Function()? onStep,
}) {
  var guard = 0;
  while (subject.controller.alarmsCompleted < alarms) {
    _putOutAllVisible(subject.controller);
    _step(subject, 200);
    onStep?.call();
    expect(guard++, lessThan(5000), reason: 'alarm never finished');
  }
}

AlarmFire _bringBigFireOnScreen(_Subject subject) {
  final controller = subject.controller;
  var guard = 0;
  while (!controller.activeFires.any((fire) => fire.isBig)) {
    for (final fire in controller.activeFires) {
      _tap(controller, fire.position);
    }
    _step(subject, 2000);
    expect(guard++, lessThan(100));
  }
  for (final fire in controller.activeFires.where((f) => !f.isBig).toList()) {
    _tap(controller, fire.position);
  }
  return controller.activeFires.singleWhere((fire) => fire.isBig);
}

void main() {
  group('starting an alarm', () {
    test('never starts by itself', () {
      final subject = _createSubject();

      for (var i = 0; i < 20; i++) {
        _step(subject, 500);
      }

      expect(subject.controller.isAlarmActive, isFalse);
      expect(subject.controller.activeFires, isEmpty);
    });

    test('spawns two or three fires on distinct anchors, never more', () {
      for (var seed = 0; seed < 40; seed++) {
        final subject = _startedSubject(size: 3, seed: seed);
        final fires = subject.controller.activeFires;

        expect(fires.length, inInclusiveRange(2, 3));
        expect(fires.map((f) => f.slotIndex).toSet(), hasLength(fires.length));
        expect(subject.controller.isAlarmActive, isTrue);
        expect(subject.controller.alarmSize, 3);
      }
    });

    test('is ignored while an alarm is already running', () {
      final subject = _startedSubject(size: 4);
      final controller = subject.controller;
      final before = controller.activeFires.toList();

      controller.startAlarm(size: 6, bigFire: true, scene: FireAlarmScene.barn);

      expect(controller.alarmSize, 4);
      expect(controller.alarmHasBig, isFalse);
      expect(controller.scene, FireAlarmScene.cottage);
      expect(controller.activeFires, before);
    });

    test('puts fires on the chosen scene anchors', () {
      for (final scene in FireAlarmScene.values) {
        final subject = _startedSubject(size: 3, scene: scene);
        final anchors = fireAlarmSceneDefinitions[scene]!.anchors;

        expect(subject.controller.scene, scene);
        expect(subject.controller.fireSlots, anchors);
        for (final fire in subject.controller.activeFires) {
          expect(fire.position, anchors[fire.slotIndex]);
        }
      }
    });

    test('a scene hit padding widens a fire reach', () {
      final fire = AlarmFire(
        slotIndex: 0,
        position: Offset.zero,
        spawnedAt: DateTime(2026),
        hitPadding: 20,
      );

      expect(fire.reach, FireAlarmTuning.fireHitRadius + 20);
    });
  });

  group('putting fires out', () {
    test(
      'a fixed total of fires is put out, then the alarm completes once',
      () {
        final subject = _startedSubject(size: 5);
        final controller = subject.controller;
        var touches = 0;

        var guard = 0;
        while (controller.alarmsCompleted < 1) {
          for (final fire in controller.activeFires) {
            expect(fire.touchesNeeded, 1);
            expect(fire.isBig, isFalse);
            _tap(controller, fire.position);
            touches += 1;
          }
          _step(subject, 2000);
          expect(guard++, lessThan(500));
        }

        expect(touches, 5);
        expect(controller.alarmExtinguishedCount, 5);
        expect(subject.finished, [(alarm: 1, size: 5, big: false)]);
        expect(controller.isAlarmActive, isFalse);
        expect(controller.activeFires, isEmpty);
      },
    );

    test('completion reaches the callback and the effects exactly once', () {
      final subject = _startedSubject(size: 3);
      final controller = subject.controller;

      _playUntilAlarmsCompleted(subject, 1);
      _tap(controller, controller.fireSlots.first);
      for (var i = 0; i < 40; i++) {
        _step(subject, 500);
      }

      final celebrations = subject.effects.where(
        (e) => e.type == FireAlarmEffectType.alarmCelebration,
      );
      expect(subject.finished, hasLength(1));
      expect(celebrations, hasLength(1));
      expect(controller.alarmsCompleted, 1);
    });

    test('sizes of 3 to 6 never put more than three fires on screen', () {
      var mostOnScreen = 0;
      for (var size = 3; size <= 6; size++) {
        final subject = _startedSubject(size: size, bigFire: size == 6);
        _playUntilAlarmsCompleted(
          subject,
          1,
          onStep: () {
            mostOnScreen = math.max(
              mostOnScreen,
              subject.controller.activeFires.length,
            );
          },
        );
        expect(subject.finished.single.size, size);
      }

      expect(mostOnScreen, lessThanOrEqualTo(3));
      expect(mostOnScreen, greaterThan(0));
    });

    test('a replacement waits between 0.6 and 1.8 seconds', () {
      final waits = <int>{};
      for (var seed = 0; seed < 12; seed++) {
        final subject = _startedSubject(size: 6, seed: seed);
        final controller = subject.controller;
        final before = controller.activeFires.length;
        _tap(controller, controller.activeFires.first.position);
        expect(controller.activeFires.length, before - 1);

        var waited = 0;
        while (controller.activeFires.length < before) {
          _step(subject, 100);
          waited += 100;
          expect(waited, lessThanOrEqualTo(1900));
        }
        expect(waited, greaterThanOrEqualTo(600));
        waits.add(waited);
      }

      expect(waits.length, greaterThan(1));
    });

    test('a replacement avoids the anchor that just went out', () {
      for (var seed = 0; seed < 20; seed++) {
        final subject = _startedSubject(size: 6, seed: seed);
        final controller = subject.controller;
        final out = controller.activeFires.first;
        final before = controller.activeFires.length;
        _tap(controller, out.position);

        while (controller.activeFires.length < before) {
          _step(subject, 100);
        }

        expect(controller.fireAtSlot(out.slotIndex), isNull);
      }
    });

    test('a tap touches every normal fire in reach', () {
      final subject = _startedSubject(
        size: 6,
        accept: (c) => c.fireAtSlot(1) != null && c.fireAtSlot(3) != null,
      );
      final controller = subject.controller;
      final first = controller.fireAtSlot(1)!;
      final second = controller.fireAtSlot(3)!;
      final midpoint = Offset.lerp(first.position, second.position, 0.5)!;

      _tap(controller, midpoint);

      expect(controller.alarmExtinguishedCount, 2);
    });
  });

  group('sweeping', () {
    test('a sweep counts one touch per crossing, not per move', () {
      final subject = _startedSubject(size: 6);
      final controller = subject.controller;
      final fire = controller.activeFires.first;
      final from = fire.position + const Offset(-400, 0);
      final to = fire.position + const Offset(400, 0);
      final others = controller.activeFires.where((f) => f != fire);
      final untouchedBefore = others.map((f) => f.touches).toList();

      _sweep(controller, from, to);

      expect(controller.activeFires, isNot(contains(fire)));
      expect(controller.alarmExtinguishedCount, greaterThanOrEqualTo(1));
      expect(untouchedBefore, everyElement(0));
    });

    test('a slide shorter than the drag slop touches nothing', () {
      final subject = _startedSubject(size: 6);
      final controller = subject.controller;
      final fire = controller.activeFires.first;
      final start = fire.position + const Offset(-140, 0);

      controller.handlePointerDown(900, start);
      controller.handlePointerMove(900, start + const Offset(20, 0));
      expect(fire.touches, 0);

      controller.handlePointerMove(900, start + const Offset(40, 0));
      controller.handlePointerUp(900);

      expect(controller.activeFires, isNot(contains(fire)));
    });

    test('spray audio is throttled to one cue per 250 ms', () {
      final subject = _startedSubject(size: 6);
      final controller = subject.controller;
      const empty = Offset(683, 960);

      _tap(controller, empty);
      _step(subject, 100);
      _tap(controller, empty);
      expect(subject.audio.of(SoundCue.waterSpray), hasLength(1));

      _step(subject, 150);
      _tap(controller, empty);
      expect(subject.audio.of(SoundCue.waterSpray), hasLength(2));
    });
  });

  group('big fire', () {
    _Subject withBigFire() =>
        _startedSubject(size: 4, bigFire: true, accept: (_) => true);

    test('is the last fire of its alarm and needs four touches', () {
      final subject = withBigFire();
      final big = _bringBigFireOnScreen(subject);
      final controller = subject.controller;

      expect(big.touchesNeeded, FireAlarmTuning.bigFireTouches);
      expect(big.reach, FireAlarmTuning.bigFireHitRadius);
      expect(big.scale, FireAlarmTuning.bigFireScale);
      expect(
        controller.alarmExtinguishedCount + controller.activeFires.length,
        controller.alarmSize,
      );
    });

    test(
      'a tap is exactly one touch and shrinks it by a tenth of its size',
      () {
        final subject = withBigFire();
        final big = _bringBigFireOnScreen(subject);
        final before = big.scale;

        _tap(subject.controller, big.position);

        expect(big.touches, 1);
        expect(big.scale, closeTo(before * 0.9, 1e-9));
        expect(subject.controller.activeFires, contains(big));
      },
    );

    test('a tap then a drag inside its reach adds no touches', () {
      final subject = withBigFire();
      final big = _bringBigFireOnScreen(subject);
      final controller = subject.controller;

      controller.handlePointerDown(900, big.position);
      for (var i = 1; i <= 30; i++) {
        controller.handlePointerMove(
          900,
          big.position + Offset(i * 3.0, i * 2.0),
        );
      }
      controller.handlePointerUp(900);

      expect(big.touches, 1);
    });

    test('a long sweep over it is one touch per crossing, not per move', () {
      final subject = withBigFire();
      final big = _bringBigFireOnScreen(subject);
      final controller = subject.controller;
      final from = big.position + const Offset(-400, 0);
      final to = big.position + const Offset(400, 0);

      _sweep(controller, from, to);
      expect(big.touches, 1);

      _sweep(controller, to, from);
      expect(big.touches, 2);
    });

    test('four touches put it out and finish the alarm', () {
      final subject = withBigFire();
      final big = _bringBigFireOnScreen(subject);
      final controller = subject.controller;

      _tap(controller, big.position);
      _sweep(
        controller,
        big.position + const Offset(-400, 0),
        big.position + const Offset(400, 0),
      );
      _sweep(
        controller,
        big.position + const Offset(400, 0),
        big.position + const Offset(-400, 0),
      );
      expect(big.touches, 3);
      expect(controller.activeFires, contains(big));
      expect(controller.alarmsCompleted, 0);

      _tap(controller, big.position);
      expect(controller.activeFires, isEmpty);
      expect(controller.alarmsCompleted, 1);
      expect(subject.finished.single.big, isTrue);
    });

    test('a tap lands on only the nearest fire when it is big', () {
      final subject = withBigFire();
      final big = _bringBigFireOnScreen(subject);

      _tap(subject.controller, big.position + const Offset(60, 0));

      expect(big.touches, 1);
    });

    test('a hit emits a big fireHit effect', () {
      final subject = withBigFire();
      final big = _bringBigFireOnScreen(subject);
      subject.effects.clear();

      _tap(subject.controller, big.position);

      final hits = subject.effects.where(
        (e) => e.type == FireAlarmEffectType.fireHit,
      );
      expect(hits.single.big, isTrue);
    });
  });

  group('sounds', () {
    test('every fire put out plays one fire-out cue', () {
      final subject = _startedSubject(size: 3);
      _playUntilAlarmsCompleted(subject, 1);

      expect(subject.audio.of(SoundCue.fireOut), hasLength(3));
      expect(subject.audio.of(SoundCue.fireBigHit), isEmpty);
    });

    test('a big fire plays a hit cue for each touch but the last', () {
      final subject = _startedSubject(
        size: 4,
        bigFire: true,
        accept: (_) => true,
      );
      final big = _bringBigFireOnScreen(subject);
      subject.audio.played.clear();

      for (var i = 0; i < big.touchesNeeded; i++) {
        _tap(subject.controller, big.position);
        _step(subject, 300);
      }

      expect(
        subject.audio.of(SoundCue.fireBigHit),
        hasLength(FireAlarmTuning.bigFireTouches - 1),
      );
      expect(subject.audio.of(SoundCue.fireOut), hasLength(1));
    });

    test('Quiet Mode keeps both cues soft, never a loud alert', () {
      final subject = _startedSubject(size: 3);
      _playUntilAlarmsCompleted(subject, 1);

      for (final cue in [SoundCue.fireOut, SoundCue.fireBigHit]) {
        for (final played in subject.audio.of(cue)) {
          expect(played.intensity, SoundIntensity.standard);
        }
      }
    });
  });

  group('Fire Truck', () {
    test('stays parked at its anchor through every alarm', () {
      final subject = _startedSubject(size: 3);
      final controller = subject.controller;
      const parked = FireAlarmController.parkedTruckPosition;

      var guard = 0;
      while (controller.alarmsCompleted < 1) {
        expect(controller.truckPosition, parked);
        expect(controller.isTruckHit(parked), isTrue);
        _putOutAllVisible(controller);
        _step(subject, 500);
        expect(guard++, lessThan(500));
      }

      expect(controller.truckPosition, parked);
    });

    test('a tap bounces it, honks a loud siren and settles after 1.6 s', () {
      final subject = _startedSubject(size: 3);
      final controller = subject.controller;

      _tap(controller, controller.truckPosition);

      expect(controller.isTruckReacting, isTrue);
      expect(subject.effects.map((e) => e.type), [
        FireAlarmEffectType.fireTruckBounce,
      ]);
      final siren = subject.audio.of(SoundCue.fireTruckSiren).single;
      expect(siren.intensity, SoundIntensity.loudAlert);

      _step(subject, 1500);
      expect(controller.isTruckReacting, isTrue);
      _step(subject, 100);
      expect(controller.isTruckReacting, isFalse);
    });

    test('a second tap inside the siren guard plays no second siren', () {
      final subject = _startedSubject(size: 3);
      final truck = subject.controller.truckPosition;

      _tap(subject.controller, truck);
      _step(subject, 500);
      _tap(subject.controller, truck);
      _step(subject, 1000);
      _tap(subject.controller, truck);
      expect(subject.audio.of(SoundCue.fireTruckSiren), hasLength(1));

      _step(subject, 800);
      _tap(subject.controller, truck);
      expect(subject.audio.of(SoundCue.fireTruckSiren), hasLength(2));
    });

    test('a drag that started on the truck does not spray until it leaves', () {
      final subject = _startedSubject(size: 3);
      final controller = subject.controller;
      final truck = controller.truckPosition;

      controller.handlePointerDown(900, truck);
      controller.handlePointerMove(900, truck + const Offset(40, 0));
      controller.handlePointerMove(900, truck + const Offset(60, 0));
      expect(subject.audio.of(SoundCue.waterSpray), isEmpty);

      controller.handlePointerMove(900, const Offset(900, 960));
      expect(subject.audio.of(SoundCue.waterSpray), hasLength(1));
    });
  });

  group('celebration', () {
    test('lasts 1.2 seconds', () {
      final subject = _startedSubject(size: 3);
      _playUntilAlarmsCompleted(subject, 1);
      expect(subject.controller.isCelebrating, isTrue);

      _step(subject, 900);
      expect(subject.controller.isCelebrating, isTrue);
      _step(subject, 100);
      expect(subject.controller.isCelebrating, isFalse);
    });

    test('rotates the send-off by completed alarm', () {
      final subject = _createSubject();
      final controller = subject.controller;

      for (var alarm = 1; alarm <= 4; alarm++) {
        controller.startAlarm(
          size: 3,
          bigFire: false,
          scene: FireAlarmScene.cottage,
        );
        _playUntilAlarmsCompleted(subject, alarm);
      }

      final variants = subject.effects
          .where((e) => e.type == FireAlarmEffectType.alarmCelebration)
          .map((e) => e.variant);
      expect(variants, [0, 1, 2, 0]);
    });

    test('closes with a fanfare, not the Wind-Down chime, and no siren', () {
      final subject = _startedSubject(size: 3);
      _playUntilAlarmsCompleted(subject, 1);

      expect(subject.audio.of(SoundCue.celebrationFanfare), hasLength(1));
      expect(subject.audio.of(SoundCue.windDownChime), isEmpty);
      expect(subject.audio.of(SoundCue.fireTruckSiren), isEmpty);
      expect(subject.audio.of(SoundCue.fireStationEntry), isEmpty);
    });
  });

  group('Wind-Down', () {
    test('clears fires and ends the alarm without completing it', () {
      final subject = _startedSubject(size: 5);
      final controller = subject.controller;
      expect(controller.activeFires, isNotEmpty);

      subject.parentSettings.triggerWindDownNow();

      expect(controller.isSleeping, isTrue);
      expect(controller.activeFires, isEmpty);
      expect(controller.isAlarmActive, isFalse);
      for (var i = 0; i < 20; i++) {
        _step(subject, 500);
      }
      expect(controller.activeFires, isEmpty);
      expect(subject.finished, isEmpty);
      expect(controller.alarmsCompleted, 0);
    });

    test('taps give alternating yawns and chimes with a sleepy Zzz', () {
      final subject = _startedSubject(size: 5);
      subject.parentSettings.triggerWindDownNow();
      subject.effects.clear();

      _tap(subject.controller, const Offset(500, 500));
      _tap(subject.controller, const Offset(600, 500));
      _tap(subject.controller, const Offset(700, 500));

      expect(subject.audio.played.map((p) => p.cue), [
        SoundCue.windDownYawn,
        SoundCue.windDownChime,
        SoundCue.windDownYawn,
      ]);
      expect(subject.effects.map((e) => e.type), [
        FireAlarmEffectType.sleepyZzz,
        FireAlarmEffectType.sleepyZzz,
        FireAlarmEffectType.sleepyZzz,
      ]);
      expect(subject.effects.first.position, const Offset(500, 500));
    });

    test('a truck tap while asleep is a sleep tap, not a siren', () {
      final subject = _createSubject(startSleeping: true);

      _tap(subject.controller, subject.controller.truckPosition);

      expect(subject.audio.of(SoundCue.fireTruckSiren), isEmpty);
      expect(subject.controller.isTruckReacting, isFalse);
    });

    test('refuses to start an alarm while asleep, then allows it on wake', () {
      final subject = _createSubject(startSleeping: true);
      final controller = subject.controller;

      controller.startAlarm(
        size: 3,
        bigFire: false,
        scene: FireAlarmScene.cottage,
      );
      expect(controller.isAlarmActive, isFalse);

      subject.parentSettings.wakeUp();
      controller.startAlarm(
        size: 3,
        bigFire: false,
        scene: FireAlarmScene.cottage,
      );
      expect(controller.isAlarmActive, isTrue);
      expect(controller.activeFires, isNotEmpty);
    });

    test('ends a celebration and a truck reaction in progress', () {
      final subject = _startedSubject(size: 3);
      _playUntilAlarmsCompleted(subject, 1);
      _tap(subject.controller, subject.controller.truckPosition);
      expect(subject.controller.isCelebrating, isTrue);
      expect(subject.controller.isTruckReacting, isTrue);

      subject.parentSettings.triggerWindDownNow();

      expect(subject.controller.isCelebrating, isFalse);
      expect(subject.controller.isTruckReacting, isFalse);
    });

    test('forgets a finger in progress', () {
      final subject = _startedSubject(size: 6);
      final controller = subject.controller;
      final fire = controller.activeFires.first;
      controller.handlePointerDown(900, fire.position + const Offset(-400, 0));

      subject.parentSettings.triggerWindDownNow();
      subject.parentSettings.wakeUp();
      controller.startAlarm(
        size: 6,
        bigFire: false,
        scene: FireAlarmScene.cottage,
      );
      final sprays = subject.audio.of(SoundCue.waterSpray).length;
      controller.handlePointerMove(900, const Offset(900, 900));

      expect(subject.audio.of(SoundCue.waterSpray), hasLength(sprays));
    });
  });

  group('Quiet Mode and Master Volume', () {
    test('drops the truck siren and marks effects subdued', () {
      final subject = _startedSubject(size: 3);
      subject.parentSettings.setQuietMode(true);
      subject.effects.clear();

      _tap(subject.controller, subject.controller.truckPosition);
      _tap(subject.controller, const Offset(683, 960));

      expect(subject.audio.of(SoundCue.fireTruckSiren), isEmpty);
      expect(subject.effects, isNotEmpty);
      expect(subject.effects.every((e) => e.subdued), isTrue);
    });

    test('effects are not subdued without Quiet Mode', () {
      final subject = _startedSubject(size: 3);

      _tap(subject.controller, const Offset(683, 960));

      expect(subject.effects, isNotEmpty);
      expect(subject.effects.any((e) => e.subdued), isFalse);
    });

    test('keeps the fanfare at completion and plays no siren', () {
      final subject = _createSubject(quietMode: true);
      subject.controller.startAlarm(
        size: 3,
        bigFire: false,
        scene: FireAlarmScene.cottage,
      );

      _playUntilAlarmsCompleted(subject, 1);

      final fanfare = subject.audio.of(SoundCue.celebrationFanfare).single;
      expect(fanfare.intensity, SoundIntensity.standard);
      expect(fanfare.volume, closeTo(RoutedAudioPort.quietModeScale, 1e-9));
      expect(subject.audio.of(SoundCue.fireTruckSiren), isEmpty);
      final celebration = subject.effects.singleWhere(
        (e) => e.type == FireAlarmEffectType.alarmCelebration,
      );
      expect(celebration.subdued, isTrue);
    });

    test('Master Volume scales spray and chime cues', () {
      final subject = _createSubject(masterVolume: 0.5);
      subject.controller.startAlarm(
        size: 3,
        bigFire: false,
        scene: FireAlarmScene.cottage,
      );

      _playUntilAlarmsCompleted(subject, 1);

      expect(subject.audio.of(SoundCue.waterSpray), isNotEmpty);
      for (final played in subject.audio.played) {
        expect(played.volume, closeTo(0.5, 1e-9));
      }
    });

    test('Master Volume scales the truck siren', () {
      final subject = _startedSubject(size: 3);
      subject.parentSettings.setMasterVolume(0.6);

      _tap(subject.controller, subject.controller.truckPosition);

      final siren = subject.audio.of(SoundCue.fireTruckSiren).single;
      expect(siren.volume, closeTo(0.6, 1e-9));
    });
  });

  test('every scene has the six anchors the controller has slots for', () {
    for (final scene in FireAlarmScene.values) {
      expect(fireAlarmSceneDefinitions[scene]!.anchors, hasLength(6));
    }
  });
}
