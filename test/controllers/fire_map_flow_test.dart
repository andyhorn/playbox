import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_alarm_controller.dart';
import 'package:playbox/controllers/fire_alarm_tuning.dart';
import 'package:playbox/controllers/fire_map_flow.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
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

  List<SoundCue> get cues => [for (final p in played) p.cue];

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

typedef _Finished = ({int alarm, int size, bool big, FireSeverity severity});

typedef _Subject = ({
  FireMapFlow flow,
  _RecordingAudioPort audio,
  _FakeClock clock,
  ParentSettingsController parentSettings,
  List<_Finished> finished,
  List<FireAlarmEffectEvent> effects,
});

_Subject _createSubject({
  int seed = 1,
  bool quietMode = false,
  double masterVolume = 1.0,
  bool startSleeping = false,
  FireMapLayout layout = FireMapLayout.standard,
  bool Function(FireMapFlow flow)? accept,
}) {
  var attempt = seed;
  while (true) {
    final clock = _FakeClock(DateTime(2026, 12, 17, 10));
    final parentSettings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    parentSettings.setMasterVolume(masterVolume);
    parentSettings.setQuietMode(quietMode);
    if (startSleeping) parentSettings.triggerWindDownNow();
    final audio = _RecordingAudioPort();
    final finished = <_Finished>[];
    final flow = FireMapFlow(
      audio: RoutedAudioPort(delegate: audio, settings: parentSettings),
      clock: clock,
      parentSettings: parentSettings,
      random: math.Random(attempt),
      layout: layout,
      onAlarmCompleted: (alarm, size, big, severity) => finished.add((
        alarm: alarm,
        size: size,
        big: big,
        severity: severity,
      )),
    );
    if (accept != null && !accept(flow)) {
      flow.dispose();
      parentSettings.dispose();
      attempt += 1;
      continue;
    }
    final effects = <FireAlarmEffectEvent>[];
    final subscription = flow.controller.effects.listen(effects.add);
    addTearDown(() {
      subscription.cancel();
      flow.dispose();
      parentSettings.dispose();
    });
    return (
      flow: flow,
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
      finished: finished,
      effects: effects,
    );
  }
}

_Subject _subjectWith(
  FireSeverity severity, {
  bool quietMode = false,
  double masterVolume = 1.0,
}) => _createSubject(
  quietMode: quietMode,
  masterVolume: masterVolume,
  accept: (flow) => flow.pins.any((pin) => pin.severity == severity),
);

FirePin _pinOf(FireMapFlow flow, FireSeverity severity) =>
    flow.pins.firstWhere((pin) => pin.severity == severity);

var _nextPointer = 1000;

int _down(FireMapFlow flow, Offset at) {
  final id = _nextPointer++;
  flow.handlePointerDown(id, at);
  return id;
}

void _tap(FireMapFlow flow, Offset at) {
  flow.handlePointerUp(_down(flow, at));
}

void _step(_Subject subject, [int millis = 100]) {
  subject.clock.advance(Duration(milliseconds: millis));
  subject.flow.tick();
}

void _driveAndSkip(_Subject subject, FirePin pin) {
  _tap(subject.flow, pin.position);
  expect(subject.flow.phase, FireMapPhase.driving);
  _step(subject, 500);
  _tap(subject.flow, const Offset(683, 100));
  expect(subject.flow.phase, FireMapPhase.alarm);
}

void _putOutAlarm(_Subject subject) {
  var guard = 0;
  while (subject.flow.phase == FireMapPhase.alarm) {
    for (final fire in subject.flow.controller.activeFires) {
      for (var i = 0; i < fire.touchesNeeded; i++) {
        _tap(subject.flow, fire.position);
      }
    }
    _step(subject, 200);
    expect(guard++, lessThan(5000), reason: 'alarm never finished');
  }
}

void main() {
  group('map', () {
    test('starts with three pins on distinct spots and no alarm running', () {
      final subject = _createSubject();
      final flow = subject.flow;

      expect(flow.phase, FireMapPhase.map);
      expect(flow.pins, hasLength(3));
      expect(flow.pins.map((pin) => pin.spot).toSet(), hasLength(3));
      for (var i = 0; i < 20; i++) {
        _step(subject, 500);
      }
      expect(flow.controller.isAlarmActive, isFalse);
      expect(flow.controller.activeFires, isEmpty);
      expect(flow.phase, FireMapPhase.map);
    });

    test('pins sit on the layout spots and carry a scene', () {
      final subject = _createSubject();

      for (final pin in subject.flow.pins) {
        expect(pin.position, FireMapLayout.standard.pinSpots[pin.spot]);
        expect(FireAlarmScene.values, contains(pin.scene));
      }
    });

    test('severities appear in roughly 4/4/2 odds', () {
      final counts = {for (final s in FireSeverity.values) s: 0};
      for (var seed = 0; seed < 400; seed++) {
        final flow = _createSubject(seed: seed).flow;
        counts[flow.pins.first.severity] =
            counts[flow.pins.first.severity]! + 1;
      }

      expect(counts[FireSeverity.small]!, inInclusiveRange(120, 200));
      expect(counts[FireSeverity.medium]!, inInclusiveRange(120, 200));
      expect(counts[FireSeverity.big]!, inInclusiveRange(40, 120));
    });

    test('the same seed gives the same pins, severities and scenes', () {
      List<(int, FireSeverity, FireAlarmScene)> pinsOf(int seed) => [
        for (final p in _createSubject(seed: seed).flow.pins)
          (p.spot, p.severity, p.scene),
      ];

      expect(pinsOf(5), pinsOf(5));
    });

    test('touching bare ground only puffs and changes nothing', () {
      final subject = _createSubject();
      final flow = subject.flow;

      _tap(flow, const Offset(683, 960));

      expect(subject.effects.map((e) => e.type), [
        FireAlarmEffectType.waterSplash,
      ]);
      expect(flow.phase, FireMapPhase.map);
      expect(flow.controller.isAlarmActive, isFalse);
      expect(subject.audio.played, isEmpty);
    });

    test('a pin is hit from 130 units away but not from further', () {
      final flow = _createSubject().flow;
      final pin = flow.pins.first;

      _tap(flow, pin.position + const Offset(131, 0));
      expect(flow.phase, FireMapPhase.map);
      _tap(flow, pin.position + const Offset(129, 0));
      expect(flow.phase, FireMapPhase.driving);
    });

    test('a pin keeps its severity across ticks and taps on bare ground', () {
      final subject = _createSubject();
      final flow = subject.flow;
      final before = [for (final pin in flow.pins) (pin.spot, pin.severity)];

      for (var i = 0; i < 30; i++) {
        _step(subject, 300);
        _tap(flow, const Offset(683, 960));
      }

      final after = [for (final pin in flow.pins) (pin.spot, pin.severity)];
      expect(after, before);
    });

    test('an injected layout moves the pins and the routes', () {
      const layout = FireMapLayout(
        stationPosition: Offset(100, 900),
        pinSpots: [
          Offset(300, 300),
          Offset(600, 300),
          Offset(900, 300),
          Offset(1200, 300),
        ],
        routes: [
          [Offset(100, 900), Offset(300, 300)],
          [Offset(100, 900), Offset(600, 300)],
          [Offset(100, 900), Offset(900, 300)],
          [Offset(100, 900), Offset(1200, 300)],
        ],
      );
      final subject = _createSubject(layout: layout);
      final flow = subject.flow;

      expect(flow.truckMapPosition, layout.stationPosition);
      for (final pin in flow.pins) {
        expect(pin.position, layout.pinSpots[pin.spot]);
      }

      _tap(flow, flow.pins.first.position);
      _step(subject, 1000);
      expect(flow.truckMapPosition, isNot(layout.stationPosition));
    });

    test('the standard layout has one route per spot, station to beside the spot', () {
      const layout = FireMapLayout.standard;

      expect(layout.routes, hasLength(layout.pinSpots.length));
      for (var i = 0; i < layout.routes.length; i++) {
        expect(layout.routes[i].first, layout.stationPosition);
        expect(
          (layout.routes[i].last - layout.pinSpots[i]).distance,
          lessThan(250),
        );
      }
    });
  });

  group('layout validation', () {
    FireMapLayout layoutWith({required int spots, required int routes}) {
      const standard = FireMapLayout.standard;
      return FireMapLayout(
        stationPosition: standard.stationPosition,
        pinSpots: standard.pinSpots.take(spots).toList(),
        routes: standard.routes.take(routes).toList(),
      );
    }

    test('rejects a layout with fewer routes than spots', () {
      expect(
        () => _createSubject(layout: layoutWith(spots: 5, routes: 2)),
        throwsAssertionError,
      );
    });

    test('rejects a layout with fewer spots than pins', () {
      expect(
        () => _createSubject(layout: layoutWith(spots: 2, routes: 2)),
        throwsAssertionError,
      );
    });
  });

  group('standard layout', () {
    const buttonSize = 108.0;
    const stageSize = Size(1366, 1024);

    Rect cornerInStage(Size widget, {required bool right}) {
      final zoom = coverStageZoom(widget);
      final visibleWidth = widget.width / zoom;
      final visibleHeight = widget.height / zoom;
      final left = (stageSize.width - visibleWidth) / 2;
      final top = (stageSize.height - visibleHeight) / 2;
      final side = buttonSize / zoom;
      return Rect.fromLTWH(
        right ? left + visibleWidth - side : left,
        top,
        side,
        side,
      );
    }

    for (final widget in const [
      Size(1210, 834),
      Size(1366, 1024),
      Size(1376, 1032),
    ]) {
      test('pin spots stay clear of the Home and Parent Gate corners on '
          '${widget.width.round()}x${widget.height.round()}', () {
        final home = cornerInStage(widget, right: false);
        final gate = cornerInStage(widget, right: true);

        for (final spot in FireMapLayout.standard.pinSpots) {
          expect(home.inflate(60).contains(spot), isFalse, reason: '$spot');
          expect(gate.inflate(60).contains(spot), isFalse, reason: '$spot');
        }
      });
    }
  });

  group('drive', () {
    test('a small pin drives, then a tap skips to a three-fire alarm', () {
      final subject = _subjectWith(FireSeverity.small);
      final flow = subject.flow;
      final pin = _pinOf(flow, FireSeverity.small);

      _tap(flow, pin.position);
      expect(flow.phase, FireMapPhase.driving);
      expect(flow.controller.isAlarmActive, isFalse);
      expect(subject.audio.cues, [SoundCue.fireTruckSiren]);

      _step(subject, 1000);
      expect(flow.truckMapPosition, isNot(flow.layout.stationPosition));

      _tap(flow, const Offset(683, 100));
      final controller = flow.controller;
      expect(flow.phase, FireMapPhase.alarm);
      expect(controller.isAlarmActive, isTrue);
      expect(controller.alarmSize, FireAlarmTuning.smallAlarmSize);
      expect(controller.alarmHasBig, isFalse);
      expect(controller.activeFires, isNotEmpty);
      expect(flow.currentSeverity, FireSeverity.small);
    });

    test('a big pin starts a six-fire alarm with a big fire', () {
      final subject = _subjectWith(FireSeverity.big);
      final flow = subject.flow;

      _driveAndSkip(subject, _pinOf(flow, FireSeverity.big));

      expect(flow.controller.alarmSize, FireAlarmTuning.bigAlarmSize);
      expect(flow.controller.alarmHasBig, isTrue);
    });

    test('a medium pin starts a four or five fire alarm', () {
      final subject = _subjectWith(FireSeverity.medium);
      final flow = subject.flow;

      _driveAndSkip(subject, _pinOf(flow, FireSeverity.medium));

      expect(flow.controller.alarmSize, inInclusiveRange(4, 5));
    });

    test('the alarm plays in the scene its pin carries', () {
      final subject = _createSubject();
      final flow = subject.flow;
      final pin = flow.pins.first;

      _driveAndSkip(subject, pin);

      expect(flow.controller.scene, pin.scene);
    });

    test('ends by itself after the drive time', () {
      final subject = _createSubject();
      final flow = subject.flow;

      _tap(flow, flow.pins.first.position);
      _step(subject, 3400);
      expect(flow.phase, FireMapPhase.driving);
      _step(subject, 100);
      expect(flow.phase, FireMapPhase.alarm);
    });

    test('the truck follows the road and reaches the pin', () {
      final subject = _createSubject();
      final flow = subject.flow;
      final pin = flow.pins.first;
      final route = flow.layout.routes[pin.spot];

      _tap(flow, pin.position);
      expect(flow.truckMapPosition, flow.layout.stationPosition);
      _step(subject, 3499);
      expect((flow.truckMapPosition - route.last).distance, lessThan(5));
    });

    test('the tap that skips the drive does not act in the alarm', () {
      final subject = _subjectWith(FireSeverity.small);
      final flow = subject.flow;
      _tap(flow, _pinOf(flow, FireSeverity.small).position);
      _step(subject, 500);

      final skipper = _down(flow, const Offset(683, 100));
      expect(flow.phase, FireMapPhase.alarm);
      final fire = flow.controller.activeFires.first;
      flow.handlePointerMove(skipper, fire.position);
      flow.handlePointerMove(skipper, fire.position + const Offset(40, 0));
      flow.handlePointerUp(skipper);

      expect(fire.touches, 0);
      expect(subject.audio.cues, [SoundCue.fireTruckSiren]);
    });

    test('a drag begun on the map does not touch a fire in the alarm', () {
      final subject = _subjectWith(FireSeverity.small);
      final flow = subject.flow;

      final dragger = _down(flow, _pinOf(flow, FireSeverity.small).position);
      _step(subject, 3500);
      expect(flow.phase, FireMapPhase.alarm);
      final fire = flow.controller.activeFires.first;
      flow.handlePointerMove(dragger, fire.position + const Offset(-60, 0));
      flow.handlePointerMove(dragger, fire.position + const Offset(60, 0));

      expect(fire.touches, 0);
      expect(flow.controller.alarmExtinguishedCount, 0);
    });
  });

  group('alarm and send-off', () {
    test('a drag begun in the alarm is dropped when it completes', () {
      final subject = _subjectWith(FireSeverity.small);
      final flow = subject.flow;
      _driveAndSkip(subject, _pinOf(flow, FireSeverity.small));

      final dragger = _down(flow, const Offset(683, 960));
      _putOutAlarm(subject);
      expect(flow.phase, FireMapPhase.celebrating);
      final sprays = subject.audio.of(SoundCue.waterSpray).length;
      flow.handlePointerMove(dragger, const Offset(900, 960));
      flow.handlePointerMove(dragger, const Offset(1200, 960));

      expect(subject.audio.of(SoundCue.waterSpray), hasLength(sprays));
    });

    test('a touch during the send-off does not spray water', () {
      final subject = _subjectWith(FireSeverity.small);
      final flow = subject.flow;
      _driveAndSkip(subject, _pinOf(flow, FireSeverity.small));
      _putOutAlarm(subject);
      _step(subject, 300);
      expect(flow.phase, FireMapPhase.celebrating);
      final sprays = subject.audio.of(SoundCue.waterSpray).length;

      final pointer = _down(flow, const Offset(683, 500));
      flow.handlePointerMove(pointer, const Offset(900, 500));
      flow.handlePointerUp(pointer);

      expect(subject.audio.of(SoundCue.waterSpray), hasLength(sprays));
    });

    test('finishing an alarm celebrates, then returns to a refilled map', () {
      final subject = _subjectWith(FireSeverity.small);
      final flow = subject.flow;
      final pin = _pinOf(flow, FireSeverity.small);
      _driveAndSkip(subject, pin);

      _putOutAlarm(subject);

      expect(flow.phase, FireMapPhase.celebrating);
      expect(subject.finished, hasLength(1));
      expect(subject.finished.single.severity, FireSeverity.small);
      expect(subject.finished.single.size, FireAlarmTuning.smallAlarmSize);
      expect(subject.finished.single.big, isFalse);

      _step(subject, 900);
      expect(flow.phase, FireMapPhase.celebrating);
      _step(subject, 100);
      expect(flow.phase, FireMapPhase.map);

      expect(flow.pins, hasLength(3));
      expect(flow.pins.contains(pin), isFalse);
      expect(flow.pins.map((p) => p.spot).toSet(), hasLength(3));
      expect(flow.pins.any((p) => p.spot == pin.spot), isFalse);
      expect(flow.truckMapPosition, flow.layout.stationPosition);
      expect(flow.controller.isAlarmActive, isFalse);

      for (var i = 0; i < 20; i++) {
        _step(subject, 500);
      }
      expect(subject.finished, hasLength(1));
      expect(flow.controller.activeFires, isEmpty);
    });

    test('only one siren sounds per alarm and the fanfare closes it', () {
      final subject = _subjectWith(FireSeverity.small);
      final flow = subject.flow;
      _driveAndSkip(subject, _pinOf(flow, FireSeverity.small));
      _putOutAlarm(subject);

      expect(subject.audio.of(SoundCue.fireTruckSiren), hasLength(1));
      expect(subject.audio.of(SoundCue.celebrationFanfare), hasLength(1));
      expect(subject.audio.of(SoundCue.windDownChime), isEmpty);
      expect(subject.audio.of(SoundCue.fireStationEntry), isEmpty);
    });

    test('the loop runs through several alarms with three pins each time', () {
      final subject = _createSubject();
      final flow = subject.flow;

      for (var alarm = 1; alarm <= 4; alarm++) {
        _driveAndSkip(subject, flow.pins.first);
        _putOutAlarm(subject);
        _step(subject, 1200);
        expect(flow.phase, FireMapPhase.map);
        expect(flow.pins, hasLength(3));
        expect(subject.finished, hasLength(alarm));
      }
    });

    test('a cleared pin is replaced on a free spot, never the one cleared', () {
      for (var seed = 0; seed < 25; seed++) {
        final subject = _createSubject(seed: seed);
        final flow = subject.flow;
        final pin = flow.pins.first;
        final others = flow.pins.skip(1).map((p) => p.spot).toSet();

        _driveAndSkip(subject, pin);
        _putOutAlarm(subject);
        _step(subject, 1200);

        final spots = flow.pins.map((p) => p.spot).toList();
        expect(spots, containsAll(others));
        expect(spots, isNot(contains(pin.spot)));
        expect(spots.toSet(), hasLength(3));
      }
    });
  });

  group('Wind-Down', () {
    test('clears the pins and shows nothing on the map', () {
      final subject = _createSubject();

      subject.parentSettings.triggerWindDownNow();

      expect(subject.flow.pins, isEmpty);
      expect(subject.flow.phase, FireMapPhase.map);
    });

    test('waking restores three fresh pins', () {
      final subject = _createSubject();
      final before = subject.flow.pins.toList();
      subject.parentSettings.triggerWindDownNow();

      subject.parentSettings.wakeUp();

      final flow = subject.flow;
      expect(flow.pins, hasLength(3));
      expect(flow.pins.map((p) => p.spot).toSet(), hasLength(3));
      expect(flow.pins.any(before.contains), isFalse);
      expect(flow.phase, FireMapPhase.map);
    });

    test('starting asleep keeps the map empty until Wake Up', () {
      final subject = _createSubject(startSleeping: true);
      expect(subject.flow.pins, isEmpty);

      subject.parentSettings.wakeUp();

      expect(subject.flow.pins, hasLength(3));
    });

    test('cancels a drive in progress and does not leave the flow stuck', () {
      final subject = _createSubject();
      final flow = subject.flow;
      _tap(flow, flow.pins.first.position);
      _step(subject, 500);
      expect(flow.phase, FireMapPhase.driving);

      subject.parentSettings.triggerWindDownNow();

      expect(flow.phase, FireMapPhase.map);
      expect(flow.driveProgress, 0);
      expect(flow.truckMapPosition, flow.layout.stationPosition);
      for (var i = 0; i < 10; i++) {
        _step(subject, 500);
      }
      expect(flow.phase, FireMapPhase.map);
      expect(flow.controller.isAlarmActive, isFalse);

      subject.parentSettings.wakeUp();
      expect(flow.pins, hasLength(3));
      _driveAndSkip(subject, flow.pins.first);
      _putOutAlarm(subject);
      expect(subject.finished, hasLength(1));
    });

    test('a tap that would skip a cancelled drive does nothing', () {
      final subject = _createSubject();
      final flow = subject.flow;
      _tap(flow, flow.pins.first.position);
      subject.parentSettings.triggerWindDownNow();

      _tap(flow, const Offset(683, 100));

      expect(flow.phase, FireMapPhase.map);
      expect(flow.controller.isAlarmActive, isFalse);
    });

    test('clears an alarm in progress without finishing it', () {
      final subject = _createSubject();
      final flow = subject.flow;
      _driveAndSkip(subject, flow.pins.first);
      expect(flow.controller.activeFires, isNotEmpty);

      subject.parentSettings.triggerWindDownNow();

      expect(flow.phase, FireMapPhase.map);
      expect(flow.controller.activeFires, isEmpty);
      expect(flow.controller.isAlarmActive, isFalse);
      expect(flow.pins, isEmpty);
      for (var i = 0; i < 10; i++) {
        _step(subject, 500);
      }
      expect(subject.finished, isEmpty);
      expect(flow.pins, isEmpty);
    });

    test('ends a send-off in progress and adds no pin by itself', () {
      final subject = _createSubject();
      final flow = subject.flow;
      _driveAndSkip(subject, flow.pins.first);
      _putOutAlarm(subject);
      expect(flow.phase, FireMapPhase.celebrating);

      subject.parentSettings.triggerWindDownNow();
      for (var i = 0; i < 10; i++) {
        _step(subject, 500);
      }

      expect(flow.phase, FireMapPhase.map);
      expect(flow.pins, isEmpty);
    });

    test('taps give alternating yawns and chimes with a sleepy Zzz', () {
      final subject = _createSubject();
      final flow = subject.flow;
      subject.parentSettings.triggerWindDownNow();
      subject.effects.clear();

      _tap(flow, const Offset(240, 540));
      _tap(flow, const Offset(700, 540));
      _tap(flow, const Offset(683, 960));

      expect(subject.audio.cues, [
        SoundCue.windDownYawn,
        SoundCue.windDownChime,
        SoundCue.windDownYawn,
      ]);
      expect(
        subject.effects.map((e) => e.type),
        everyElement(FireAlarmEffectType.sleepyZzz),
      );
      expect(subject.effects, hasLength(3));
      expect(flow.phase, FireMapPhase.map);
    });
  });

  group('Quiet Mode and Master Volume', () {
    test('the siren stays silent and effects are subdued', () {
      final subject = _subjectWith(FireSeverity.small, quietMode: true);
      final flow = subject.flow;

      _driveAndSkip(subject, _pinOf(flow, FireSeverity.small));
      _putOutAlarm(subject);

      expect(subject.audio.of(SoundCue.fireTruckSiren), isEmpty);
      expect(subject.effects, isNotEmpty);
      expect(subject.effects.every((e) => e.subdued), isTrue);
      expect(subject.audio.of(SoundCue.celebrationFanfare), isEmpty);
    });

    test('the siren is a loud alert when Quiet Mode is off', () {
      final subject = _createSubject();

      _tap(subject.flow, subject.flow.pins.first.position);

      final siren = subject.audio.of(SoundCue.fireTruckSiren).single;
      expect(siren.intensity, SoundIntensity.loudAlert);
    });

    test('Master Volume reaches every cue through the routed port', () {
      final subject = _subjectWith(FireSeverity.small, masterVolume: 0.4);
      final flow = subject.flow;

      _driveAndSkip(subject, _pinOf(flow, FireSeverity.small));
      _putOutAlarm(subject);

      expect(subject.audio.played, isNotEmpty);
      for (final played in subject.audio.played) {
        expect(played.volume, closeTo(0.4, 1e-9), reason: '${played.cue}');
      }
    });
  });
}
