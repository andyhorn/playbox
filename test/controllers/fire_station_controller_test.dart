import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/controllers/fire_station_hotspots.dart';
import 'package:playbox/controllers/fire_station_road_stops.dart';
import 'package:playbox/controllers/hotspot.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/routed_audio_port.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/worlds/world_definition.dart';

import '../helpers/fire_station_points.dart';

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

class _FixedRandom implements math.Random {
  _FixedRandom(this.value, {this.boolValue = false});

  double value;

  // Only the first Rescue Site of a visit is drawn with nextBool, so a test
  // can pick it without moving the waits and Road Stops drawn from [value].
  bool boolValue;

  @override
  double nextDouble() => value;

  @override
  int nextInt(int max) => (value * max).floor().clamp(0, max - 1);

  @override
  bool nextBool() => boolValue;
}

extension on FireStationController {
  void tapAt(Offset position) {
    handlePointerDown(1, position);
    handlePointerUp(1, position);
  }

  void tapRoadStopsOnScreen() {
    for (final stop in roadStops) {
      if (!stop.isCleared && cameraView.contains(stop.position)) {
        tapAt(stop.position);
      }
    }
  }
}

void _runTappingRoadStops(
  _FakeClock clock,
  FireStationController controller,
  Duration duration,
) {
  const step = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < duration; t += step) {
    controller.tapRoadStopsOnScreen();
    _runFor(clock, controller, step);
  }
}

void _runFor(
  _FakeClock clock,
  FireStationController controller,
  Duration duration, {
  Duration step = const Duration(milliseconds: 100),
}) {
  var remaining = duration;
  while (remaining > Duration.zero) {
    final delta = remaining < step ? remaining : step;
    clock.advance(delta);
    controller.tick();
    remaining -= delta;
  }
}

final Duration _rescueeGoodbye =
    FireStationController.rescueeWaveDuration +
    FireStationController.rescueeWalkDuration;

void main() {
  ({
    FireStationController controller,
    _RecordingAudioPort audio,
    _FakeClock clock,
    ParentSettingsController parentSettings,
  })
  createSubject({
    bool quietMode = false,
    double masterVolume = 1.0,
    bool startSleeping = false,
    double randomValue = 0.5,
    RescueSiteKind firstSite = RescueSiteKind.houseFire,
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
    final controller = FireStationController(
      audio: routedAudio,
      clock: clock,
      parentSettings: parentSettings,
      random: _FixedRandom(
        randomValue,
        boolValue: firstSite == RescueSiteKind.catTree,
      ),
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

  group('Station Time and Dispatch', () {
    test('the World opens in Station Time with no Rescue Site, and the first alarm rings about 10 s after entering', () {
      final subject = createSubject();
      final controller = subject.controller;

      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      expect(controller.activeSite, isNull);
      expect(controller.needBubble, isNull);

      _runFor(subject.clock, controller, const Duration(milliseconds: 9900));
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      expect(subject.audio.played, isEmpty);

      _runFor(subject.clock, controller, const Duration(milliseconds: 100));
      expect(controller.rescuePhase, equals(RescuePhase.dispatch));
      expect(controller.activeSite, equals(RescueSiteKind.houseFire));
    });

    test('Dispatch rings the loud alarm bell, turns the siren on and shows the need bubble over the bay door with a softened crackle', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      _runFor(subject.clock, controller, const Duration(seconds: 10));

      expect(controller.isSirenOn, isTrue);
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        containsAll([
          (SoundCue.stationAlarmBell, SoundIntensity.loudAlert),
          (SoundCue.fireCrackle, SoundIntensity.standard),
        ]),
      );
      final bubble = controller.needBubble!;
      expect(bubble.site, equals(RescueSiteKind.houseFire));
      final bay = FireStationController.bayRect;
      expect(bubble.position.dx, inInclusiveRange(bay.left, bay.right));
      expect(bubble.position.dy, lessThan(bay.top));
      expect(
        effects.map((e) => e.type),
        contains(FireStationEffectType.needBubbleShow),
      );
    });

    test(
      'the alarm keeps waiting in Dispatch after a long time with no tap',
      () {
        final subject = createSubject();
        final controller = subject.controller;

        _runFor(subject.clock, controller, const Duration(seconds: 10));
        _runFor(
          subject.clock,
          controller,
          const Duration(minutes: 10),
          step: const Duration(seconds: 1),
        );

        expect(controller.rescuePhase, equals(RescuePhase.dispatch));
        expect(controller.isSirenOn, isTrue);
        expect(
          controller.truckPosition,
          equals(FireStationController.defaultTruckPosition),
        );
        expect(controller.needBubble, isNotNull);
      },
    );

    test(
      'in Quiet Mode the alarm bell is muted and the beacon lights still flash',
      () {
        final subject = createSubject(quietMode: true);
        final controller = subject.controller;

        _runFor(subject.clock, controller, const Duration(seconds: 10));

        expect(controller.isSirenOn, isTrue);
        expect(
          subject.audio.played.map((e) => e.cue),
          isNot(contains(SoundCue.stationAlarmBell)),
        );
        expect(
          subject.audio.played.map((e) => e.cue),
          contains(SoundCue.fireCrackle),
        );
      },
    );

    test('a Quiet Mode Dispatch rings the soft bell tap instead of the alarm bell, pulses the bubble with each ring, and flashes the alarm light', () {
      final subject = createSubject(quietMode: true);
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      List<FireStationEffectType> bubbleCues() => [
        for (final e in effects)
          if (e.type == FireStationEffectType.needBubbleShow ||
              e.type == FireStationEffectType.needBubblePulse)
            e.type,
      ];
      Iterable<(SoundCue, SoundIntensity)> bells() => subject.audio.played
          .map((e) => (e.cue, e.intensity))
          .where(
            (e) =>
                e.$1 == SoundCue.stationBellTap ||
                e.$1 == SoundCue.stationAlarmBell,
          );

      _runFor(
        subject.clock,
        controller,
        FireStationController.firstVisitAlarmDelay,
      );

      expect(controller.isAlarmLightOn, isTrue);
      expect(controller.isSirenOn, isTrue);
      expect(
        bells(),
        equals([(SoundCue.stationBellTap, SoundIntensity.standard)]),
      );
      expect(
        bubbleCues(),
        equals([
          FireStationEffectType.needBubbleShow,
          FireStationEffectType.needBubblePulse,
        ]),
      );

      _runFor(
        subject.clock,
        controller,
        FireStationController.alarmRepeatInterval,
      );
      expect(bells(), hasLength(2));
      expect(
        bubbleCues().where((t) => t == FireStationEffectType.needBubblePulse),
        hasLength(2),
      );
    });

    test('a Dispatch outside Quiet Mode flashes the alarm light and does not pulse the bubble', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      expect(controller.isAlarmLightOn, isFalse);
      _runFor(
        subject.clock,
        controller,
        FireStationController.firstVisitAlarmDelay,
      );
      _runFor(
        subject.clock,
        controller,
        FireStationController.alarmRepeatInterval,
      );

      expect(controller.isAlarmLightOn, isTrue);
      expect(
        effects.map((e) => e.type),
        isNot(contains(FireStationEffectType.needBubblePulse)),
      );

      controller.tapAt(controller.truckPosition);
      expect(controller.isAlarmLightOn, isFalse);
    });
  });

  group('Rescue Site order', () {
    for (final site in RescueSiteKind.values) {
      test(
        'the first Rescue of a visit goes to the ${site.name} drawn by the injected random',
        () {
          final subject = createSubject(firstSite: site);
          final controller = subject.controller;

          _runFor(
            subject.clock,
            controller,
            FireStationController.firstVisitAlarmDelay,
          );

          expect(controller.rescuePhase, equals(RescuePhase.dispatch));
          expect(controller.activeSite, equals(site));
          expect(controller.needBubble!.site, equals(site));
        },
      );
    }
  });

  void ringAlarm(({FireStationController controller, _FakeClock clock}) s) {
    _runFor(s.clock, s.controller, FireStationController.firstVisitAlarmDelay);
    expect(s.controller.rescuePhase, equals(RescuePhase.dispatch));
  }

  void sendTruck(({FireStationController controller, _FakeClock clock}) s) {
    ringAlarm(s);
    s.controller.tapAt(s.controller.truckPosition);
    expect(s.controller.rescuePhase, equals(RescuePhase.journey));
  }

  void driveToSite(({FireStationController controller, _FakeClock clock}) s) {
    sendTruck(s);
    for (var i = 0; i < 100; i++) {
      if (s.controller.rescuePhase == RescuePhase.rescueSite) break;
      _runTappingRoadStops(
        s.clock,
        s.controller,
        const Duration(milliseconds: 100),
      );
    }
    expect(s.controller.rescuePhase, equals(RescuePhase.rescueSite));
  }

  ({FireStationController controller, _FakeClock clock}) controllerAndClock(
    ({
      FireStationController controller,
      _RecordingAudioPort audio,
      _FakeClock clock,
      ParentSettingsController parentSettings,
    })
    subject,
  ) => (controller: subject.controller, clock: subject.clock);

  group('Journey', () {
    test(
      'a truck tap during Station Time honks and does not send the truck',
      () {
        final subject = createSubject();
        final controller = subject.controller;

        controller.tapAt(controller.truckPosition);

        expect(controller.rescuePhase, equals(RescuePhase.stationTime));
        expect(subject.audio.played.single.cue, equals(SoundCue.fireTruckHorn));
      },
    );

    test('a truck tap during Dispatch sends the truck out without honking, with the siren on and the wheels spinning', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      ringAlarm(controllerAndClock(subject));
      subject.audio.played.clear();

      controller.tapAt(controller.truckPosition);

      expect(controller.rescuePhase, equals(RescuePhase.journey));
      expect(controller.isSirenOn, isTrue);
      expect(controller.isTruckDriving, isTrue);
      expect(controller.isTruckFacingRight, isTrue);
      expect(controller.needBubble, isNull);
      expect(
        subject.audio.played.map((e) => e.cue),
        isNot(contains(SoundCue.fireTruckHorn)),
      );
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        contains((SoundCue.fireTruckSiren, SoundIntensity.loudAlert)),
      );
      expect(
        effects.map((e) => e.type),
        isNot(contains(FireStationEffectType.fireTruckHonk)),
      );
    });

    test('the truck drives itself right while the camera follows it about a third of the way in, and a truck tap honks', () {
      final subject = createSubject();
      final controller = subject.controller;
      sendTruck(controllerAndClock(subject));
      final start = controller.truckPosition;

      _runFor(subject.clock, controller, const Duration(seconds: 3));

      final moved = controller.truckPosition;
      expect(moved.dx, greaterThan(start.dx + 500));
      expect(moved.dy, equals(start.dy));
      final view = controller.cameraView;
      final fromLeft = (moved.dx - view.left) / view.width;
      expect(fromLeft, inInclusiveRange(0.3, 0.4));

      subject.audio.played.clear();
      controller.tapAt(controller.truckPosition);
      expect(controller.rescuePhase, equals(RescuePhase.journey));
      expect(subject.audio.played.single.cue, equals(SoundCue.fireTruckHorn));
    });

    test('with each Road Stop tapped as soon as it is on screen, the truck never stops and reaches the house fire after about 7 s of plain driving, and the siren turns off', () {
      final subject = createSubject();
      final controller = subject.controller;
      sendTruck(controllerAndClock(subject));
      var lastX = controller.truckPosition.dx;
      for (var t = 0; t < 68; t++) {
        _runTappingRoadStops(
          subject.clock,
          controller,
          const Duration(milliseconds: 100),
        );
        expect(controller.isTruckDriving, isTrue);
        expect(controller.truckPosition.dx, greaterThan(lastX));
        lastX = controller.truckPosition.dx;
      }
      expect(
        controller.roadStops.map((s) => s.state),
        everyElement(RoadStopState.cleared),
      );
      expect(controller.rescuePhase, equals(RescuePhase.journey));
      expect(controller.isSirenOn, isTrue);

      _runFor(subject.clock, controller, const Duration(milliseconds: 400));
      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
      expect(controller.activeSite, equals(RescueSiteKind.houseFire));
      expect(controller.isSirenOn, isFalse);
      expect(controller.isTruckDriving, isFalse);
      expect(
        controller.truckPosition,
        equals(FireStationController.siteTruckPosition),
      );
    });

    test('the camera holds still on the Rescue Site, which shows the truck and the house', () {
      final subject = createSubject();
      final controller = subject.controller;
      driveToSite(controllerAndClock(subject));
      final view = controller.cameraView;

      _runFor(subject.clock, controller, const Duration(seconds: 3));

      expect(controller.cameraView, equals(view));
      expect(view.expandToInclude(controller.truckHitRect), equals(view));
      expect(
        view.expandToInclude(FireStationController.houseRect),
        equals(view),
      );
      final world = Offset.zero & FireStationController.worldSize;
      expect(world.expandToInclude(view), equals(world));
    });

    test(
      'in Quiet Mode the siren is muted and the beacon lights still flash',
      () {
        final subject = createSubject(quietMode: true);
        final controller = subject.controller;
        sendTruck(controllerAndClock(subject));
        _runFor(subject.clock, controller, const Duration(seconds: 3));

        expect(controller.isSirenOn, isTrue);
        expect(
          subject.audio.played.map((e) => e.cue),
          isNot(contains(SoundCue.fireTruckSiren)),
        );
      },
    );

    test('the stream sprays from the nozzle on the moving truck', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      sendTruck(controllerAndClock(subject));
      _runFor(subject.clock, controller, const Duration(seconds: 2));
      final nozzleBefore = controller.nozzlePosition;
      final sky = controller.cameraView.topLeft + const Offset(700, 150);

      controller.handlePointerDown(4, sky);
      final stream = effects.lastWhere(
        (e) => e.type == FireStationEffectType.waterStream,
      );
      expect(stream.position, equals(nozzleBefore));
      expect(stream.targetPosition, equals(sky));

      _runFor(subject.clock, controller, const Duration(seconds: 1));
      final cameraShift = controller.nozzlePosition.dx - nozzleBefore.dx;
      expect(cameraShift, greaterThan(100));
      expect(controller.streamTarget, equals(sky.translate(cameraShift, 0)));
      controller.handlePointerUp(4, sky);
    });
  });

  group('Road Stops', () {
    for (final (randomValue, kinds) in [
      (0.0, [RoadStopKind.car, RoadStopKind.redLight]),
      (0.5, [RoadStopKind.redLight, RoadStopKind.dog]),
      (0.99, [RoadStopKind.dog, RoadStopKind.redLight]),
    ]) {
      test(
        'the Journey puts 2 of the 3 Road Stops on the road between the station and the house, in the order ${kinds.map((k) => k.name).join(', ')} picked by the injected random',
        () {
          final subject = createSubject(randomValue: randomValue);
          final controller = subject.controller;
          expect(controller.roadStops, isEmpty);

          sendTruck(controllerAndClock(subject));

          final stops = controller.roadStops;
          expect(stops.map((s) => s.kind), equals(kinds));
          expect(
            stops.map((s) => s.state),
            everyElement(RoadStopState.blocking),
          );
          expect(stops.first.position.dx, lessThan(stops.last.position.dx));
          for (final stop in stops) {
            expect(
              stop.position.dx,
              inExclusiveRange(
                controller.cameraView.right,
                FireStationController.siteTruckPosition.dx,
              ),
            );
            expect(
              FireStationController.roadAsphalt.contains(
                stop.artRect.bottomCenter.translate(0, -1),
              ),
              isTrue,
            );
          }
        },
      );
    }
  });

  group('Road Stops hold the truck', () {
    test('the truck drives itself up to an uncleared stop and waits there with the siren on, then drives on once a tap clears it', () {
      final subject = createSubject();
      final controller = subject.controller;
      sendTruck(controllerAndClock(subject));
      final first = controller.roadStops.first;
      final second = controller.roadStops.last;

      _runFor(subject.clock, controller, const Duration(seconds: 4));
      expect(controller.rescuePhase, equals(RescuePhase.journey));
      expect(controller.isTruckDriving, isFalse);
      expect(controller.isSirenOn, isTrue);
      expect(controller.truckHitRect.right, lessThan(first.hitRect.left));
      expect(
        controller.cameraView.expandToInclude(first.hitRect),
        equals(controller.cameraView),
      );
      final waitingAt = controller.truckPosition;

      _runFor(subject.clock, controller, const Duration(seconds: 3));
      expect(controller.truckPosition, equals(waitingAt));

      controller.tapAt(first.position);
      expect(first.state, equals(RoadStopState.cleared));
      _runFor(subject.clock, controller, const Duration(milliseconds: 300));
      expect(controller.isTruckDriving, isTrue);
      expect(controller.truckPosition.dx, greaterThan(waitingAt.dx));

      _runFor(subject.clock, controller, const Duration(seconds: 4));
      expect(controller.rescuePhase, equals(RescuePhase.journey));
      expect(controller.isTruckDriving, isFalse);
      expect(controller.truckHitRect.right, lessThan(second.hitRect.left));

      controller.tapAt(second.position);
      _runFor(subject.clock, controller, const Duration(seconds: 3));
      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
      expect(controller.roadStops, isEmpty);
    });
  });

  void driveUpToFirstRoadStop(
    ({FireStationController controller, _FakeClock clock}) s,
  ) {
    sendTruck(s);
    for (var i = 0; i < 100 && s.controller.isTruckDriving; i++) {
      _runFor(s.clock, s.controller, const Duration(milliseconds: 100));
    }
    expect(s.controller.isTruckDriving, isFalse);
  }

  group('Clearing a Road Stop', () {
    for (final quietMode in [false, true]) {
      for (final (randomValue, kind, cue, reaction) in [
        (
          0.0,
          RoadStopKind.car,
          SoundCue.carHorn,
          FireStationEffectType.carPullAside,
        ),
        (
          0.5,
          RoadStopKind.redLight,
          SoundCue.lightChangeDing,
          FireStationEffectType.redLightGreen,
        ),
        (
          0.99,
          RoadStopKind.dog,
          SoundCue.roadDogBark,
          FireStationEffectType.dogTrotOff,
        ),
      ]) {
        test(
          'a tap on the ${kind.name} plays its own reaction and the ${cue.name}${quietMode ? ', softened but not muted in Quiet Mode' : ''}',
          () {
            final subject = createSubject(
              randomValue: randomValue,
              quietMode: quietMode,
              masterVolume: 0.6,
            );
            final controller = subject.controller;
            final effects = <FireStationEffectEvent>[];
            final sub = controller.effects.listen(effects.add);
            addTearDown(sub.cancel);
            driveUpToFirstRoadStop(controllerAndClock(subject));
            final stop = controller.roadStops.first;
            expect(stop.kind, equals(kind));
            subject.audio.played.clear();
            effects.clear();

            controller.tapAt(stop.position);

            expect(stop.state, equals(RoadStopState.cleared));
            final played = subject.audio.played.single;
            expect(played.cue, equals(cue));
            expect(played.intensity, equals(SoundIntensity.standard));
            final quietScale = quietMode ? RoutedAudioPort.quietModeScale : 1.0;
            expect(played.volume, closeTo(0.6 * quietScale, 0.001));
            final effect = effects.single;
            expect(effect.type, equals(reaction));
            expect(effect.position, equals(stop.position));
            expect(effect.subdued, equals(quietMode));

            controller.tapAt(stop.position);
            expect(
              subject.audio.played.map((e) => e.cue),
              equals([cue, SoundCue.waterSpray]),
            );
          },
        );
      }
    }

    test('a truck tap while the truck waits at a stop honks and leaves the stop blocking', () {
      final subject = createSubject();
      final controller = subject.controller;
      driveUpToFirstRoadStop(controllerAndClock(subject));
      final stop = controller.roadStops.first;
      subject.audio.played.clear();

      controller.tapAt(controller.truckPosition);
      _runFor(subject.clock, controller, const Duration(seconds: 1));

      expect(subject.audio.played.first.cue, equals(SoundCue.fireTruckHorn));
      expect(stop.state, equals(RoadStopState.blocking));
      expect(controller.isTruckDriving, isFalse);
    });

    test('a touch on a stop clears it at once, and a drag from it past 12 px still sprays', () {
      final subject = createSubject();
      final controller = subject.controller;
      driveUpToFirstRoadStop(controllerAndClock(subject));
      final stop = controller.roadStops.first;

      controller.handlePointerDown(2, stop.position);
      expect(stop.state, equals(RoadStopState.cleared));
      controller.handlePointerMove(2, stop.position + const Offset(12, 0));
      expect(controller.streamTarget, isNull);
      controller.handlePointerMove(2, stop.position + const Offset(13, 0));
      expect(
        controller.streamTarget,
        equals(stop.position + const Offset(13, 0)),
      );
      controller.handlePointerUp(2, stop.position);
    });
  });

  group('Road Stop nudges', () {
    test('a stop the truck waits at nudges about 5 s later with a pulse and the cone beep, keeps nudging, and never clears itself', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      driveUpToFirstRoadStop(controllerAndClock(subject));
      final stop = controller.roadStops.first;
      final waitingAt = controller.truckPosition;
      subject.audio.played.clear();
      effects.clear();
      Iterable<FireStationEffectEvent> nudges() =>
          effects.where((e) => e.type == FireStationEffectType.roadStopNudge);

      _runFor(subject.clock, controller, const Duration(milliseconds: 4800));
      expect(nudges(), isEmpty);
      expect(stop.state, equals(RoadStopState.blocking));

      _runFor(subject.clock, controller, const Duration(milliseconds: 400));
      expect(nudges(), hasLength(1));
      expect(nudges().single.position, equals(stop.position));
      expect(stop.state, equals(RoadStopState.nudging));
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        contains((SoundCue.trafficConeBeep, SoundIntensity.standard)),
      );

      _runFor(
        subject.clock,
        controller,
        const Duration(minutes: 5),
        step: const Duration(seconds: 1),
      );
      expect(nudges().length, greaterThanOrEqualTo(3));
      expect(stop.state, equals(RoadStopState.nudging));
      expect(controller.rescuePhase, equals(RescuePhase.journey));
      expect(controller.truckPosition, equals(waitingAt));

      controller.tapAt(stop.position);
      expect(stop.state, equals(RoadStopState.cleared));
      final nudgesBeforeClear = nudges().length;
      _runFor(subject.clock, controller, const Duration(seconds: 2));
      expect(nudges(), hasLength(nudgesBeforeClear));
    });

    test('while Wind-Down is on a waiting stop does not nudge, and a tap on it gives the yawn instead of clearing it', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      driveUpToFirstRoadStop(controllerAndClock(subject));
      final stop = controller.roadStops.first;
      _runFor(subject.clock, controller, const Duration(seconds: 3));

      subject.parentSettings.triggerWindDownNow();
      subject.audio.played.clear();
      effects.clear();
      _runFor(subject.clock, controller, const Duration(minutes: 1));
      controller.tapAt(stop.position);

      expect(stop.state, equals(RoadStopState.blocking));
      expect(
        subject.audio.played.map((e) => e.cue),
        equals([SoundCue.windDownYawn]),
      );
      expect(
        effects.map((e) => e.type),
        equals([FireStationEffectType.sleepyZzz]),
      );
    });
  });

  void sprayFor(
    ({FireStationController controller, _FakeClock clock}) s,
    Offset target,
    Duration duration,
  ) {
    s.controller.handlePointerDown(7, target);
    _runFor(s.clock, s.controller, duration);
    s.controller.handlePointerUp(7, target);
  }

  group('Rescue Site: the house fire', () {
    test('on arrival the need bubble shows over the house with a crackle, and three flames burn on the house', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      sendTruck(controllerAndClock(subject));
      subject.audio.played.clear();
      effects.clear();

      _runTappingRoadStops(
        subject.clock,
        controller,
        const Duration(seconds: 8),
      );

      final house = FireStationController.houseRect;
      final bubble = controller.needBubble!;
      expect(bubble.site, equals(RescueSiteKind.houseFire));
      expect(bubble.position.dx, inInclusiveRange(house.left, house.right));
      expect(bubble.position.dy, lessThan(house.top));
      expect(
        effects.map((e) => e.type),
        contains(FireStationEffectType.needBubbleShow),
      );
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        contains((SoundCue.fireCrackle, SoundIntensity.standard)),
      );
      expect(controller.houseFlames, hasLength(3));
      for (final flame in controller.houseFlames) {
        expect(flame.strength, equals(1.0));
        expect(flame.isOut, isFalse);
        expect(
          house.inflate(80).contains(flame.position),
          isTrue,
          reason: '${flame.position} is off the house',
        );
        expect(controller.cameraView.contains(flame.position), isTrue);
      }
    });

    test('there are no flames before the truck reaches the house', () {
      final subject = createSubject();
      expect(subject.controller.houseFlames, isEmpty);
      sendTruck(controllerAndClock(subject));
      expect(subject.controller.houseFlames, isEmpty);
    });

    test('a flame shrinks while the stream covers it and goes out after about 1.5 s of spraying in total', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      driveToSite(controllerAndClock(subject));
      final flame = controller.houseFlames.first;

      sprayFor(
        controllerAndClock(subject),
        flame.position,
        const Duration(milliseconds: 700),
      );
      final halfway = controller.houseFlames.first.strength;
      expect(halfway, inExclusiveRange(0.4, 0.6));

      _runFor(subject.clock, controller, const Duration(seconds: 2));
      expect(controller.houseFlames.first.strength, equals(halfway));

      sprayFor(
        controllerAndClock(subject),
        flame.position,
        const Duration(milliseconds: 700),
      );
      expect(controller.houseFlames.first.isOut, isFalse);

      sprayFor(
        controllerAndClock(subject),
        flame.position,
        const Duration(milliseconds: 200),
      );
      expect(controller.houseFlames.first.isOut, isTrue);
      expect(controller.houseFlames.first.strength, equals(0.0));
      expect(
        effects.where((e) => e.type == FireStationEffectType.flameOut),
        hasLength(1),
      );
      expect(controller.houseFlames.skip(1).every((f) => !f.isOut), isTrue);
    });

    test('after about 5 s with no helping a gentle nudge pulses with a sound and keeps repeating, and spraying resets it', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      driveToSite(controllerAndClock(subject));
      subject.audio.played.clear();
      effects.clear();
      int nudges() => effects
          .where((e) => e.type == FireStationEffectType.helpNudge)
          .length;

      _runFor(subject.clock, controller, const Duration(milliseconds: 4800));
      expect(nudges(), equals(0));
      _runFor(subject.clock, controller, const Duration(milliseconds: 400));
      expect(nudges(), equals(1));
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        contains((SoundCue.fireCrackle, SoundIntensity.standard)),
      );
      expect(
        effects
            .lastWhere((e) => e.type == FireStationEffectType.helpNudge)
            .position,
        equals(controller.needBubble!.position),
      );

      _runFor(subject.clock, controller, const Duration(seconds: 12));
      expect(nudges(), greaterThanOrEqualTo(3));

      sprayFor(
        controllerAndClock(subject),
        controller.houseFlames.first.position,
        const Duration(milliseconds: 300),
      );
      final afterHelp = nudges();
      _runFor(subject.clock, controller, const Duration(milliseconds: 4800));
      expect(nudges(), equals(afterHelp));
    });

    test('nothing finishes the job by itself', () {
      final subject = createSubject();
      final controller = subject.controller;
      driveToSite(controllerAndClock(subject));

      _runFor(
        subject.clock,
        controller,
        const Duration(minutes: 5),
        step: const Duration(seconds: 1),
      );

      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
      expect(controller.houseFlames.every((f) => f.strength == 1.0), isTrue);
      expect(controller.needBubble, isNotNull);
    });

    test('a truck tap at the Rescue Site does not honk, and a drag from the truck still sprays past 12 px', () {
      final subject = createSubject();
      final controller = subject.controller;
      driveToSite(controllerAndClock(subject));
      subject.audio.played.clear();
      final truck = controller.truckPosition;

      controller.handlePointerDown(1, truck);
      expect(subject.audio.played, isEmpty);
      controller.handlePointerMove(1, truck + const Offset(12, 0));
      expect(controller.streamTarget, isNull);
      controller.handlePointerMove(1, truck + const Offset(13, 0));
      expect(controller.streamTarget, equals(truck + const Offset(13, 0)));
      controller.handlePointerUp(1, truck + const Offset(13, 0));

      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
      expect(
        subject.audio.played.map((e) => e.cue),
        isNot(contains(SoundCue.fireTruckHorn)),
      );
    });

    test('a tap on empty sky at the Rescue Site sprays from the nozzle, as at the station', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      driveToSite(controllerAndClock(subject));
      final sky = controller.cameraView.topLeft + const Offset(500, 150);

      controller.tapAt(sky);

      final stream = effects.lastWhere(
        (e) => e.type == FireStationEffectType.waterStream,
      );
      expect(stream.position, equals(controller.nozzlePosition));
      expect(stream.targetPosition, equals(sky));
      expect(subject.audio.played.last.cue, equals(SoundCue.waterSpray));
    });

    test('when the last flame goes out the bubble pops and the truck turns for home', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      driveToSite(controllerAndClock(subject));
      final bubble = controller.needBubble!;
      final flames = controller.houseFlames.map((f) => f.position).toList();

      for (final flame in flames.take(2)) {
        sprayFor(
          controllerAndClock(subject),
          flame,
          const Duration(milliseconds: 1600),
        );
      }
      expect(controller.needBubble, isNotNull);
      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));

      sprayFor(
        controllerAndClock(subject),
        flames.last,
        const Duration(milliseconds: 1600),
      );

      expect(controller.needBubble, isNull);
      final pop = effects.singleWhere(
        (e) => e.type == FireStationEffectType.needBubblePop,
      );
      expect(pop.position, equals(bubble.position));
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
    });
  });

  void finishRescueSite(
    ({FireStationController controller, _FakeClock clock}) s,
  ) {
    driveToSite(s);
    switch (s.controller.activeSite!) {
      case RescueSiteKind.houseFire:
        final flames = s.controller.houseFlames.map((f) => f.position);
        for (final flame in flames.toList()) {
          sprayFor(s, flame, const Duration(milliseconds: 1600));
        }
      case RescueSiteKind.catTree:
        for (var tap = 0; tap < FireStationController.ladderSteps; tap++) {
          s.controller.tapAt(s.controller.ladderHitRect.center);
        }
        _runFor(
          s.clock,
          s.controller,
          FireStationController.kittenClimbDownDuration,
        );
    }
    expect(s.controller.rescuePhase, equals(RescuePhase.returnHome));
    _runFor(s.clock, s.controller, FireStationController.rescueeCheerDuration);
    expect(s.controller.isTruckDriving, isTrue);
  }

  void putOutHouseFire(
    ({FireStationController controller, _FakeClock clock}) s,
  ) {
    finishRescueSite(s);
    expect(s.controller.activeSite, equals(RescueSiteKind.houseFire));
  }

  group('Return', () {
    test('the truck faces left and drives itself home with the siren off, the nozzle mirrored and the camera following', () {
      final subject = createSubject();
      final controller = subject.controller;
      putOutHouseFire(controllerAndClock(subject));
      final truck = controller.truckPosition;

      expect(controller.isTruckFacingRight, isFalse);
      expect(controller.isTruckDriving, isTrue);
      expect(controller.isSirenOn, isFalse);
      expect(controller.nozzlePosition.dx, lessThan(truck.dx));

      _runFor(subject.clock, controller, const Duration(seconds: 2));

      final moved = controller.truckPosition;
      expect(moved.dx, lessThan(truck.dx - 500));
      expect(controller.cameraView.contains(moved), isTrue);
      expect(controller.nozzlePosition.dx, lessThan(moved.dx));
    });

    test('the truck parks dusty in about 5 to 10 s, a short celebration plays, and Station Time starts again', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      putOutHouseFire(controllerAndClock(subject));
      subject.audio.played.clear();

      _runFor(subject.clock, controller, const Duration(seconds: 5));
      expect(controller.isTruckDriving, isTrue);

      _runFor(subject.clock, controller, const Duration(seconds: 5));
      expect(
        controller.truckPosition,
        equals(FireStationController.defaultTruckPosition),
      );
      expect(controller.isTruckDriving, isFalse);
      expect(controller.isTruckFacingRight, isTrue);
      expect(controller.truckDirt, equals(1.0));
      expect(controller.cameraView.center, equals(controller.cameraTarget));
      expect(
        controller.cameraTarget,
        equals(FireStationController.stationCameraTarget),
      );
      expect(
        effects.where(
          (e) => e.type == FireStationEffectType.parkingCelebration,
        ),
        hasLength(1),
      );
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        contains((SoundCue.celebrationFanfare, SoundIntensity.standard)),
      );

      _runFor(
        subject.clock,
        controller,
        FireStationController.parkingCelebrationDuration + _rescueeGoodbye,
      );
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      expect(controller.activeSite, isNull);
      expect(controller.houseFlames, isEmpty);
    });

    test('a tap anywhere skips the drive home and parks the truck at once, without spraying or honking', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      putOutHouseFire(controllerAndClock(subject));
      _runFor(subject.clock, controller, const Duration(seconds: 1));
      subject.audio.played.clear();
      effects.clear();
      final sky = controller.cameraView.topLeft + const Offset(700, 150);

      controller.handlePointerDown(3, sky);
      expect(
        controller.truckPosition,
        equals(FireStationController.defaultTruckPosition),
      );
      expect(controller.truckDirt, equals(1.0));
      controller.handlePointerMove(3, sky + const Offset(80, 40));
      controller.handlePointerUp(3, sky + const Offset(80, 40));

      expect(controller.streamTarget, isNull);
      expect(
        effects.map((e) => e.type),
        equals([FireStationEffectType.parkingCelebration]),
      );
      expect(
        subject.audio.played.map((e) => e.cue),
        equals([SoundCue.celebrationFanfare]),
      );
    });

    test('a truck tap skips the drive without honking, and the celebration cannot be skipped', () {
      final subject = createSubject();
      final controller = subject.controller;
      putOutHouseFire(controllerAndClock(subject));
      subject.audio.played.clear();

      controller.tapAt(controller.truckPosition);
      controller.tapAt(controller.truckPosition);
      controller.tapAt(fireStationEmptyGrass);

      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      expect(
        subject.audio.played.map((e) => e.cue),
        isNot(contains(SoundCue.fireTruckHorn)),
      );
      expect(
        subject.audio.played.where((e) => e.cue == SoundCue.celebrationFanfare),
        hasLength(1),
      );

      _runFor(
        subject.clock,
        controller,
        FireStationController.parkingCelebrationDuration -
            const Duration(milliseconds: 100),
      );
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      expect(controller.rescuee, isNull);
      _runFor(subject.clock, controller, const Duration(milliseconds: 100));
      expect(controller.rescuee!.pose, equals(RescueePose.wave));
    });

    for (final (randomValue, wait) in [(0.0, 20), (0.5, 30), (0.99, 40)]) {
      test(
        'the next alarm rings about $wait s after Station Time starts, picked by the injected random',
        () {
          final subject = createSubject(randomValue: randomValue);
          final controller = subject.controller;
          putOutHouseFire(controllerAndClock(subject));
          controller.tapAt(fireStationEmptyGrass);
          _runFor(
            subject.clock,
            controller,
            FireStationController.parkingCelebrationDuration + _rescueeGoodbye,
          );
          expect(controller.rescuePhase, equals(RescuePhase.stationTime));

          _runFor(
            subject.clock,
            controller,
            Duration(seconds: wait) - const Duration(milliseconds: 500),
          );
          expect(controller.rescuePhase, equals(RescuePhase.stationTime));
          _runFor(subject.clock, controller, const Duration(seconds: 1));
          expect(controller.rescuePhase, equals(RescuePhase.dispatch));
        },
      );
    }
  });

  group('The road', () {
    const asphaltMargin = 16.0;

    void expectOnAsphalt(double groundY, String what) {
      final asphalt = FireStationController.roadAsphalt;
      expect(
        groundY,
        inInclusiveRange(asphalt.top + asphaltMargin, asphalt.bottom),
        reason: '$what stands at y $groundY, off the asphalt $asphalt',
      );
    }

    for (final site in RescueSiteKind.values) {
      test(
        'on the way to the ${site.name}, the truck and every Road Stop stand on the asphalt, level with each other',
        () {
          final subject = createSubject(firstSite: site);
          final controller = subject.controller;
          sendTruck(controllerAndClock(subject));

          for (var i = 0; i < 200; i++) {
            if (controller.rescuePhase != RescuePhase.journey) break;
            expectOnAsphalt(controller.truckGroundY, 'the driving truck');
            for (final stop in controller.roadStops) {
              expectOnAsphalt(stop.artRect.bottom, 'the ${stop.kind.name}');
              expect(stop.artRect.bottom, closeTo(controller.truckGroundY, 2));
            }
            _runTappingRoadStops(
              subject.clock,
              controller,
              const Duration(milliseconds: 100),
            );
          }

          expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
          expectOnAsphalt(controller.truckGroundY, 'the truck at the site');
        },
      );

      test(
        'on the way home from the ${site.name}, the truck stands on the asphalt',
        () {
          final subject = createSubject(firstSite: site);
          final controller = subject.controller;
          finishRescueSite(controllerAndClock(subject));

          while (controller.isTruckDriving) {
            expectOnAsphalt(controller.truckGroundY, 'the truck driving home');
            _runFor(
              subject.clock,
              controller,
              const Duration(milliseconds: 100),
            );
          }
          expectOnAsphalt(controller.truckGroundY, 'the parked truck');
        },
      );
    }

    test('a cleared car pulls aside along the asphalt, short of the road\'s near edge', () {
      final cleared = roadStopArt(
        RoadStopKind.car,
        FireStationController.siteTruckPosition.dx,
      ).shift(roadStopCarPullAside);

      expectOnAsphalt(cleared.bottom, 'the pulled-aside car');
      expect(
        cleared.bottom,
        lessThanOrEqualTo(
          FireStationController.roadAsphalt.bottom - asphaltMargin,
        ),
      );
    });
  });

  group('Station Time play', () {
    void parkDusty(({FireStationController controller, _FakeClock clock}) s) {
      finishRescueSite(s);
      s.controller.tapAt(fireStationEmptyGrass);
      _runFor(
        s.clock,
        s.controller,
        FireStationController.parkingCelebrationDuration + _rescueeGoodbye,
      );
      expect(s.controller.rescuePhase, equals(RescuePhase.stationTime));
      expect(s.controller.truckDirt, equals(1.0));
    }

    void holdStreamOn(FireStationController controller, Offset target) {
      controller.handlePointerDown(8, fireStationEmptyGrass);
      controller.handlePointerMove(8, target);
    }

    test('spraying the parked, dusty truck washes it clean step by step, and the sparkle and chime fire once at 0', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      parkDusty(controllerAndClock(subject));
      subject.audio.played.clear();
      effects.clear();
      List<SoundCue> chimes() => [
        for (final played in subject.audio.played)
          if (played.cue == SoundCue.washSparkleChime) played.cue,
      ];

      holdStreamOn(controller, controller.truckPosition);
      _runFor(subject.clock, controller, const Duration(milliseconds: 800));
      expect(controller.truckDirt, equals(0.75));
      _runFor(subject.clock, controller, const Duration(milliseconds: 1500));
      expect(controller.truckDirt, equals(0.25));
      expect(chimes(), isEmpty);

      _runFor(subject.clock, controller, const Duration(milliseconds: 800));
      expect(controller.truckDirt, equals(0.0));
      _runFor(subject.clock, controller, const Duration(seconds: 3));
      controller.handlePointerUp(8, controller.truckPosition);

      expect(controller.truckDirt, equals(0.0));
      expect(chimes(), hasLength(1));
      expect(
        subject.audio.played
            .firstWhere((e) => e.cue == SoundCue.washSparkleChime)
            .intensity,
        equals(SoundIntensity.standard),
      );
      final sparkles = effects.where(
        (e) => e.type == FireStationEffectType.washSparkle,
      );
      expect(sparkles, hasLength(1));
      expect(sparkles.single.position, equals(controller.truckPosition));
    });

    test(
      'spray elsewhere does not wash the truck, and washing is never required',
      () {
        final subject = createSubject();
        final controller = subject.controller;
        parkDusty(controllerAndClock(subject));

        holdStreamOn(controller, fireStationEmptySky);
        _runFor(subject.clock, controller, const Duration(seconds: 5));
        controller.handlePointerUp(8, fireStationEmptySky);
        expect(controller.truckDirt, equals(1.0));

        _runFor(subject.clock, controller, const Duration(seconds: 40));
        expect(controller.rescuePhase, equals(RescuePhase.dispatch));
      },
    );

    test('spraying the truck while it is already clean plays no sparkle', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      holdStreamOn(controller, controller.truckPosition);
      _runFor(subject.clock, controller, const Duration(seconds: 4));

      expect(controller.truckDirt, equals(0.0));
      expect(
        effects.map((e) => e.type),
        isNot(contains(FireStationEffectType.washSparkle)),
      );
      expect(
        subject.audio.played.map((e) => e.cue),
        isNot(contains(SoundCue.washSparkleChime)),
      );
    });

    test('the next Rescue parks the washed truck with its dirt at 1 again', () {
      final subject = createSubject(randomValue: 0.0);
      final controller = subject.controller;
      parkDusty(controllerAndClock(subject));
      holdStreamOn(controller, controller.truckPosition);
      _runFor(subject.clock, controller, const Duration(seconds: 2));
      controller.handlePointerUp(8, controller.truckPosition);
      expect(controller.truckDirt, equals(0.5));

      _runFor(subject.clock, controller, const Duration(seconds: 20));
      parkDusty(controllerAndClock(subject));
      holdStreamOn(controller, controller.truckPosition);
      _runFor(subject.clock, controller, const Duration(milliseconds: 700));
      controller.handlePointerUp(8, controller.truckPosition);

      expect(controller.truckDirt, equals(1.0));
    });

    Hotspot<StationHotspotKind> hotspotOf(
      FireStationController controller,
      StationHotspotKind kind,
    ) => controller.hotspots.singleWhere((hotspot) => hotspot.kind == kind);

    test('a tap on the station dog makes it bark and wag, with no stream', () {
      final subject = createSubject();
      final controller = subject.controller;
      final dog = hotspotOf(controller, StationHotspotKind.stationDog);

      controller.tapAt(dog.position);

      expect(controller.streamTarget, isNull);
      expect(dog.isReacting, isTrue);
      expect(dog.reactionCount, equals(1));
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        equals([(SoundCue.dogBark, SoundIntensity.standard)]),
      );
    });

    test('spraying the station dog makes it bark and wag', () {
      final subject = createSubject();
      final controller = subject.controller;
      final dog = hotspotOf(controller, StationHotspotKind.stationDog);

      holdStreamOn(controller, dog.position);

      expect(dog.isReacting, isTrue);
      expect(
        subject.audio.played.map((e) => e.cue),
        contains(SoundCue.dogBark),
      );
    });

    test('a tap on the bay door rolls it down, and the next tap rolls it up, each with the roll sound', () {
      final subject = createSubject();
      final controller = subject.controller;
      final door = hotspotOf(controller, StationHotspotKind.bayDoor);
      expect(controller.isBayDoorOpen, isTrue);

      controller.tapAt(door.position);
      expect(controller.isBayDoorOpen, isFalse);
      expect(door.isReacting, isTrue);
      expect(controller.streamTarget, isNull);

      _runFor(subject.clock, controller, const Duration(seconds: 2));
      controller.tapAt(door.position);
      expect(controller.isBayDoorOpen, isTrue);
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        equals([
          (SoundCue.bayDoorRoll, SoundIntensity.standard),
          (SoundCue.bayDoorRoll, SoundIntensity.standard),
        ]),
      );
    });

    test('spraying the bay door rolls it', () {
      final subject = createSubject();
      final controller = subject.controller;
      final door = hotspotOf(controller, StationHotspotKind.bayDoor);

      holdStreamOn(controller, door.position);

      expect(controller.isBayDoorOpen, isFalse);
      expect(
        subject.audio.played.map((e) => e.cue),
        contains(SoundCue.bayDoorRoll),
      );
    });

    test('a tap on the bell swings it with the soft bell tap', () {
      final subject = createSubject();
      final controller = subject.controller;
      final bell = hotspotOf(controller, StationHotspotKind.bell);

      controller.tapAt(bell.position);

      expect(bell.isReacting, isTrue);
      expect(controller.streamTarget, isNull);
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        equals([(SoundCue.stationBellTap, SoundIntensity.standard)]),
      );
    });

    test('spraying the bell does not swing it or ring it', () {
      final subject = createSubject();
      final controller = subject.controller;
      final bell = hotspotOf(controller, StationHotspotKind.bell);
      _runFor(subject.clock, controller, const Duration(seconds: 9));

      holdStreamOn(controller, bell.position);
      controller.handlePointerMove(8, bell.position + const Offset(4, 4));

      expect(bell.isReacting, isFalse);
      expect(bell.reactionCount, equals(0));
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      expect(
        subject.audio.played.map((e) => e.cue),
        isNot(contains(SoundCue.stationBellTap)),
      );
    });

    test(
      'the dog bark, the roll and the bell tap play softened in Quiet Mode',
      () {
        final subject = createSubject(quietMode: true);
        final controller = subject.controller;

        for (final kind in [
          StationHotspotKind.stationDog,
          StationHotspotKind.bayDoor,
          StationHotspotKind.bell,
        ]) {
          controller.tapAt(hotspotOf(controller, kind).position);
        }

        expect(
          subject.audio.played.map((e) => e.cue),
          equals([
            SoundCue.dogBark,
            SoundCue.bayDoorRoll,
            SoundCue.stationBellTap,
          ]),
        );
        for (final played in subject.audio.played) {
          expect(played.volume, closeTo(RoutedAudioPort.quietModeScale, 0.001));
        }
      },
    );

    test('a bell tap before about 8 s of Station Time only swings the bell, and after it calls the alarm early', () {
      final subject = createSubject();
      final controller = subject.controller;
      final bell = hotspotOf(controller, StationHotspotKind.bell);
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      _runFor(subject.clock, controller, const Duration(milliseconds: 7900));
      controller.tapAt(bell.position);
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      expect(controller.needBubble, isNull);
      expect(
        subject.audio.played.map((e) => e.cue),
        equals([SoundCue.stationBellTap]),
      );

      _runFor(subject.clock, controller, const Duration(milliseconds: 1000));
      subject.audio.played.clear();
      controller.tapAt(bell.position);

      expect(controller.rescuePhase, equals(RescuePhase.dispatch));
      expect(controller.isSirenOn, isTrue);
      expect(controller.needBubble, isNotNull);
      expect(bell.isReacting, isTrue);
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        containsAll([
          (SoundCue.stationBellTap, SoundIntensity.standard),
          (SoundCue.stationAlarmBell, SoundIntensity.loudAlert),
        ]),
      );
      expect(
        effects.map((e) => e.type),
        contains(FireStationEffectType.needBubbleShow),
      );
    });

    test('the bell lockout counts from the start of each Station Time, not from entering the World', () {
      final subject = createSubject(randomValue: 0.99);
      final controller = subject.controller;
      final bell = hotspotOf(controller, StationHotspotKind.bell);
      parkDusty(controllerAndClock(subject));

      _runFor(subject.clock, controller, const Duration(milliseconds: 7900));
      controller.tapAt(bell.position);
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));

      _runFor(subject.clock, controller, const Duration(milliseconds: 1000));
      controller.tapAt(bell.position);
      expect(controller.rescuePhase, equals(RescuePhase.dispatch));
    });

    test('a bell tap while the alarm rings, or during the Rescue, only swings the bell', () {
      final subject = createSubject();
      final controller = subject.controller;
      final bell = hotspotOf(controller, StationHotspotKind.bell);
      ringAlarm(controllerAndClock(subject));
      subject.audio.played.clear();

      controller.tapAt(bell.position);
      expect(controller.rescuePhase, equals(RescuePhase.dispatch));
      expect(bell.reactionCount, equals(1));
      expect(
        subject.audio.played.map((e) => e.cue),
        equals([SoundCue.stationBellTap]),
      );

      controller.tapAt(controller.truckPosition);
      _runFor(subject.clock, controller, const Duration(milliseconds: 300));
      controller.tapAt(bell.position);
      expect(controller.rescuePhase, equals(RescuePhase.journey));
      expect(bell.reactionCount, equals(2));
    });

    test('when the alarm rings, Hotspot sounds duck under it and Hotspots stay live', () {
      final subject = createSubject();
      final controller = subject.controller;
      final dog = hotspotOf(controller, StationHotspotKind.stationDog);
      final hydrant = hotspotOf(controller, StationHotspotKind.hydrant);

      controller.tapAt(dog.position);
      expect(subject.audio.played.single.volume, equals(1.0));

      ringAlarm(controllerAndClock(subject));
      subject.audio.played.clear();
      _runFor(subject.clock, controller, const Duration(seconds: 1));
      controller.tapAt(dog.position);
      controller.tapAt(hydrant.position);

      expect(dog.isReacting, isTrue);
      expect(hydrant.isReacting, isTrue);
      expect(
        subject.audio.played.map((e) => (e.cue, e.volume)),
        equals([
          (SoundCue.dogBark, FireStationController.alarmDuckVolume),
          (SoundCue.hydrantSplash, FireStationController.alarmDuckVolume),
        ]),
      );
      expect(FireStationController.alarmDuckVolume, lessThan(1.0));
    });

    test('when the alarm rings, a held stream keeps spraying and a playing reaction finishes', () {
      final subject = createSubject();
      final controller = subject.controller;
      final door = hotspotOf(controller, StationHotspotKind.bayDoor);
      _runFor(subject.clock, controller, const Duration(milliseconds: 9500));
      controller.tapAt(door.position);
      holdStreamOn(controller, fireStationEmptySky);

      _runFor(subject.clock, controller, const Duration(milliseconds: 600));
      expect(controller.rescuePhase, equals(RescuePhase.dispatch));
      expect(controller.streamTarget, equals(fireStationEmptySky));
      expect(door.isReacting, isTrue);
      expect(controller.isBayDoorOpen, isFalse);

      _runFor(subject.clock, controller, const Duration(seconds: 2));
      expect(controller.streamTarget, equals(fireStationEmptySky));
      controller.handlePointerUp(8, fireStationEmptySky);
      expect(controller.streamTarget, isNull);
      expect(door.isReacting, isFalse);
    });

    test('a bell tap that calls the alarm keeps another finger spraying', () {
      final subject = createSubject();
      final controller = subject.controller;
      final bell = hotspotOf(controller, StationHotspotKind.bell);
      _runFor(subject.clock, controller, const Duration(seconds: 9));
      holdStreamOn(controller, fireStationEmptySky);

      controller.tapAt(bell.position);

      expect(controller.rescuePhase, equals(RescuePhase.dispatch));
      expect(controller.streamTarget, equals(fireStationEmptySky));
    });

    test('the wash sparkle chime plays softened in Quiet Mode', () {
      final subject = createSubject(quietMode: true);
      final controller = subject.controller;
      parkDusty(controllerAndClock(subject));
      subject.audio.played.clear();

      holdStreamOn(controller, controller.truckPosition);
      _runFor(subject.clock, controller, const Duration(seconds: 4));

      final chime = subject.audio.played.singleWhere(
        (e) => e.cue == SoundCue.washSparkleChime,
      );
      expect(chime.volume, closeTo(RoutedAudioPort.quietModeScale, 0.001));
    });
  });

  void startTimedWindDown(
    ({
      FireStationController controller,
      _RecordingAudioPort audio,
      _FakeClock clock,
      ParentSettingsController parentSettings,
    })
    subject,
  ) {
    subject.parentSettings.startWindDown(const Duration(seconds: 1));
    subject.clock.advance(const Duration(seconds: 1));
    subject.parentSettings.tick();
    expect(subject.parentSettings.windDownActive, isTrue);
    expect(subject.parentSettings.windDownTriggeredImmediately, isFalse);
  }

  group('Wind-Down', () {
    Hotspot<StationHotspotKind> hotspotOf(
      FireStationController controller,
      StationHotspotKind kind,
    ) => controller.hotspots.singleWhere((hotspot) => hotspot.kind == kind);

    Iterable<SoundCue> alarmBells(_RecordingAudioPort audio) => audio.played
        .map((e) => e.cue)
        .where((cue) => cue == SoundCue.stationAlarmBell);

    test('a timed Wind-Down during Station Time goes to Night at once', () {
      final subject = createSubject();
      final controller = subject.controller;
      _runFor(subject.clock, controller, const Duration(seconds: 3));

      startTimedWindDown(subject);

      expect(controller.rescuePhase, equals(RescuePhase.night));
      expect(controller.isSleeping, isTrue);
      _runFor(subject.clock, controller, const Duration(minutes: 5));
      expect(controller.rescuePhase, equals(RescuePhase.night));
      expect(subject.audio.played, isEmpty);
    });

    test('a timed Wind-Down during Dispatch stops the alarm, removes the bubble and goes to Night', () {
      final subject = createSubject();
      final controller = subject.controller;
      ringAlarm(controllerAndClock(subject));
      expect(controller.isAlarmLightOn, isTrue);

      startTimedWindDown(subject);
      subject.audio.played.clear();
      _runFor(subject.clock, controller, const Duration(minutes: 1));

      expect(controller.rescuePhase, equals(RescuePhase.night));
      expect(controller.isSleeping, isTrue);
      expect(controller.needBubble, isNull);
      expect(controller.activeSite, isNull);
      expect(controller.isSirenOn, isFalse);
      expect(controller.isAlarmLightOn, isFalse);
      expect(subject.audio.played, isEmpty);

      controller.tapAt(controller.truckPosition);
      expect(controller.rescuePhase, equals(RescuePhase.night));
      expect(
        controller.truckPosition,
        equals(FireStationController.defaultTruckPosition),
      );
    });

    test('a timed Wind-Down during a started Rescue plays on with no time cap, keeps the World awake through the Return and the goodbye, and only then goes to Night', () {
      final subject = createSubject();
      final controller = subject.controller;
      driveUpToFirstRoadStop(controllerAndClock(subject));

      startTimedWindDown(subject);
      _runFor(
        subject.clock,
        controller,
        const Duration(minutes: 10),
        step: const Duration(seconds: 1),
      );
      expect(controller.rescuePhase, equals(RescuePhase.journey));
      expect(controller.isSleeping, isFalse);
      expect(controller.isSirenOn, isTrue);

      for (var i = 0; i < 100; i++) {
        if (controller.rescuePhase == RescuePhase.rescueSite) break;
        _runTappingRoadStops(
          subject.clock,
          controller,
          const Duration(milliseconds: 100),
        );
      }
      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
      for (final flame in controller.houseFlames.map((f) => f.position)) {
        sprayFor(
          controllerAndClock(subject),
          flame,
          const Duration(milliseconds: 1600),
        );
      }
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      expect(controller.isSleeping, isFalse);

      for (var i = 0; i < 200; i++) {
        if (controller.rescuee?.pose == RescueePose.walk) break;
        _runFor(subject.clock, controller, const Duration(milliseconds: 100));
      }
      expect(controller.rescuee!.pose, equals(RescueePose.walk));
      _runFor(
        subject.clock,
        controller,
        FireStationController.rescueeWalkDuration -
            const Duration(milliseconds: 200),
      );
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      expect(controller.rescuee!.pose, equals(RescueePose.walk));
      expect(controller.isSleeping, isFalse);

      _runFor(subject.clock, controller, const Duration(milliseconds: 200));
      expect(controller.rescuePhase, equals(RescuePhase.night));
      expect(controller.isSleeping, isTrue);
      expect(controller.rescuee, isNull);
      expect(
        controller.truckPosition,
        equals(FireStationController.defaultTruckPosition),
      );
    });

    test('while a timed Wind-Down waits for the Rescue, the bell calls no alarm, and none rings once the goodbye ends', () {
      final subject = createSubject();
      final controller = subject.controller;
      final bell = hotspotOf(controller, StationHotspotKind.bell);
      putOutHouseFire(controllerAndClock(subject));
      startTimedWindDown(subject);
      controller.tapAt(fireStationEmptyGrass);
      _runFor(
        subject.clock,
        controller,
        FireStationController.parkingCelebrationDuration,
      );
      expect(controller.rescuee!.pose, equals(RescueePose.wave));
      subject.audio.played.clear();

      controller.tapAt(bell.position);
      expect(bell.reactionCount, equals(1));
      expect(
        subject.audio.played.map((e) => e.cue),
        equals([SoundCue.stationBellTap]),
      );
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));

      _runFor(subject.clock, controller, _rescueeGoodbye);
      expect(controller.rescuePhase, equals(RescuePhase.night));
      _runFor(
        subject.clock,
        controller,
        const Duration(minutes: 5),
        step: const Duration(seconds: 1),
      );
      expect(controller.rescuePhase, equals(RescuePhase.night));
      expect(alarmBells(subject.audio), isEmpty);
      expect(controller.needBubble, isNull);
    });

    test('a timed Wind-Down that a parent cancels with Wake Up while it waits lets the Rescue end in Station Time', () {
      final subject = createSubject();
      final controller = subject.controller;
      putOutHouseFire(controllerAndClock(subject));
      startTimedWindDown(subject);

      subject.parentSettings.wakeUp();
      controller.tapAt(fireStationEmptyGrass);
      _runFor(
        subject.clock,
        controller,
        FireStationController.parkingCelebrationDuration + _rescueeGoodbye,
      );

      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      expect(controller.isSleeping, isFalse);
    });

    test('"Wind-Down now" during the Journey goes to Night in place: the truck stops where it is, its siren and wheels stop, and nothing advances', () {
      final subject = createSubject();
      final controller = subject.controller;
      sendTruck(controllerAndClock(subject));
      _runFor(subject.clock, controller, const Duration(seconds: 1));
      final stoppedAt = controller.truckPosition;
      final stops = controller.roadStops;

      subject.parentSettings.triggerWindDownNow();
      subject.audio.played.clear();
      _runFor(subject.clock, controller, const Duration(minutes: 1));

      expect(controller.rescuePhase, equals(RescuePhase.night));
      expect(controller.isSleeping, isTrue);
      expect(controller.truckPosition, equals(stoppedAt));
      expect(controller.roadStops, equals(stops));
      expect(controller.isSirenOn, isFalse);
      expect(controller.isTruckDriving, isFalse);
      expect(subject.audio.played, isEmpty);
    });

    test('"Wind-Down now" while a timed Wind-Down waits for the Rescue goes to Night in place', () {
      final subject = createSubject();
      final controller = subject.controller;
      driveToSite(controllerAndClock(subject));
      startTimedWindDown(subject);
      expect(controller.isSleeping, isFalse);

      subject.parentSettings.triggerWindDownNow();

      expect(controller.rescuePhase, equals(RescuePhase.night));
      expect(controller.isSleeping, isTrue);
      expect(controller.activeSite, equals(RescueSiteKind.houseFire));
      expect(controller.houseFlames, hasLength(3));
      expect(controller.rescuee!.pose, equals(RescueePose.sleeping));
      expect(
        controller.rescuee!.position,
        equals(FireStationController.houseWindowRescueePosition),
      );
    });

    test('"Wind-Down now" on the drive home keeps the rider asleep in the cab where the truck stopped, and taps do not skip the drive', () {
      final subject = createSubject();
      final controller = subject.controller;
      putOutHouseFire(controllerAndClock(subject));
      _runFor(subject.clock, controller, const Duration(seconds: 1));
      final stoppedAt = controller.truckPosition;

      subject.parentSettings.triggerWindDownNow();
      controller.tapAt(fireStationEmptyGrass);
      _runFor(subject.clock, controller, const Duration(minutes: 1));

      expect(controller.truckPosition, equals(stoppedAt));
      expect(controller.truckRider, equals(TruckRider.bearCub));
      expect(controller.isTruckDriving, isFalse);
      expect(controller.isSleeping, isTrue);
    });

    test('Wake Up from Night drops the Rescue and returns to Station Time at the station, with the first-visit wait', () {
      final subject = createSubject();
      final controller = subject.controller;
      driveToSite(controllerAndClock(subject));
      sprayFor(
        controllerAndClock(subject),
        controller.houseFlames.first.position,
        const Duration(milliseconds: 600),
      );
      subject.parentSettings.triggerWindDownNow();
      _runFor(subject.clock, controller, const Duration(minutes: 1));

      subject.parentSettings.wakeUp();

      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      expect(controller.isSleeping, isFalse);
      expect(controller.activeSite, isNull);
      expect(controller.needBubble, isNull);
      expect(controller.rescuee, isNull);
      expect(controller.houseFlames, isEmpty);
      expect(controller.roadStops, isEmpty);
      expect(controller.truckRider, equals(TruckRider.none));
      expect(
        controller.truckPosition,
        equals(FireStationController.defaultTruckPosition),
      );
      expect(controller.isTruckFacingRight, isTrue);
      expect(controller.ladderLift, equals(0.0));
      expect(
        controller.cameraTarget,
        equals(FireStationController.stationCameraTarget),
      );

      _runFor(subject.clock, controller, const Duration(milliseconds: 9900));
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      _runFor(subject.clock, controller, const Duration(milliseconds: 100));
      expect(controller.rescuePhase, equals(RescuePhase.dispatch));
    });

    test('a World entered during Wind-Down opens at Night', () {
      final subject = createSubject(startSleeping: true);

      expect(subject.controller.rescuePhase, equals(RescuePhase.night));
      expect(subject.controller.isSleeping, isTrue);
    });

    test('at Night the Hotspots, the bell, a Road Stop, a truck tap and the stream do not react, and each tap alternates the yawn and the chime with a Zzz', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      driveUpToFirstRoadStop(controllerAndClock(subject));
      final stop = controller.roadStops.first;
      final hotspots = controller.hotspots;
      final doorOpen = controller.isBayDoorOpen;

      subject.parentSettings.triggerWindDownNow();
      subject.audio.played.clear();
      effects.clear();
      final taps = [
        for (final hotspot in hotspots) hotspot.position,
        stop.position,
        controller.truckPosition,
        fireStationEmptySky,
      ];
      for (final tap in taps) {
        controller.tapAt(tap);
      }
      controller.handlePointerDown(4, fireStationEmptyGrass);
      controller.handlePointerMove(
        4,
        fireStationEmptyGrass + const Offset(80, 0),
      );
      _runFor(subject.clock, controller, const Duration(seconds: 1));

      expect(hotspots.every((hotspot) => hotspot.reactionCount == 0), isTrue);
      expect(controller.isBayDoorOpen, equals(doorOpen));
      expect(stop.state, equals(RoadStopState.blocking));
      expect(controller.rescuePhase, equals(RescuePhase.night));
      expect(controller.streamTarget, isNull);
      final tapCount = taps.length + 1;
      expect(
        subject.audio.played.map((e) => e.cue),
        equals([
          for (var i = 0; i < tapCount; i++)
            i.isEven ? SoundCue.windDownYawn : SoundCue.windDownChime,
        ]),
      );
      expect(
        effects.map((e) => e.type),
        equals(List.filled(tapCount, FireStationEffectType.sleepyZzz)),
      );
    });

    test('a finger held on the stream when the goodbye ends stops spraying at Night', () {
      final subject = createSubject();
      final controller = subject.controller;
      putOutHouseFire(controllerAndClock(subject));
      startTimedWindDown(subject);
      controller.tapAt(fireStationEmptyGrass);
      _runFor(
        subject.clock,
        controller,
        FireStationController.parkingCelebrationDuration,
      );
      controller.handlePointerDown(5, fireStationEmptySky);
      expect(controller.streamTarget, isNotNull);

      _runFor(subject.clock, controller, _rescueeGoodbye);

      expect(controller.rescuePhase, equals(RescuePhase.night));
      expect(controller.streamTarget, isNull);
      controller.handlePointerMove(
        5,
        fireStationEmptySky + const Offset(60, 0),
      );
      expect(controller.streamTarget, isNull);
    });
  });

  test('a whole Rescue runs Station Time, Dispatch, Journey, house fire, Return and back to Station Time', () {
    final subject = createSubject(randomValue: 0.0);
    final controller = subject.controller;
    final phases = <RescuePhase>[controller.rescuePhase];
    controller.addListener(() {
      if (phases.last != controller.rescuePhase) {
        phases.add(controller.rescuePhase);
      }
    });

    putOutHouseFire(controllerAndClock(subject));
    _runFor(subject.clock, controller, const Duration(seconds: 12));
    _runFor(subject.clock, controller, _rescueeGoodbye);
    _runFor(subject.clock, controller, const Duration(seconds: 20));

    expect(
      phases,
      equals([
        RescuePhase.stationTime,
        RescuePhase.dispatch,
        RescuePhase.journey,
        RescuePhase.rescueSite,
        RescuePhase.returnHome,
        RescuePhase.stationTime,
        RescuePhase.dispatch,
      ]),
    );
    expect(controller.truckDirt, equals(1.0));
    expect(controller.isSirenOn, isTrue);
  });

  test('tapping the parked Fire Truck honks once with the horn, softened but not muted in Quiet Mode', () {
    final subject = createSubject(masterVolume: 0.6);
    final effects = <FireStationEffectEvent>[];
    final sub = subject.controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    subject.controller.tapAt(subject.controller.truckPosition);

    expect(subject.audio.played, hasLength(1));
    expect(subject.audio.played.single.cue, equals(SoundCue.fireTruckHorn));
    expect(
      subject.audio.played.single.intensity,
      equals(SoundIntensity.standard),
    );
    expect(subject.audio.played.single.volume, closeTo(0.6, 0.001));
    expect(
      effects.map((e) => e.type),
      equals([FireStationEffectType.fireTruckHonk]),
    );

    subject.audio.played.clear();
    subject.parentSettings.setQuietMode(true);
    subject.controller.tapAt(subject.controller.truckPosition);

    expect(subject.audio.played.single.cue, equals(SoundCue.fireTruckHorn));
    expect(
      subject.audio.played.single.volume,
      closeTo(0.6 * RoutedAudioPort.quietModeScale, 0.001),
    );
  });

  test('the parked Fire Truck holds its parked look: siren off, not driving, facing right, ladder down, clean, no rider', () {
    final controller = createSubject().controller;

    expect(controller.isSirenOn, isFalse);
    expect(controller.isTruckDriving, isFalse);
    expect(controller.isTruckFacingRight, isTrue);
    expect(controller.ladderLift, equals(0.0));
    expect(controller.truckDirt, equals(0.0));
    expect(controller.truckRider, equals(TruckRider.none));
  });

  test('the water nozzle sits on the nozzle tip of the Rive truck art at its world position', () {
    final controller = createSubject().controller;
    final truck = Rect.fromCenter(
      center: controller.truckPosition,
      width: controller.truckSize.width,
      height: controller.truckSize.height,
    );

    final nozzle = controller.nozzlePosition;

    expect((nozzle.dx - truck.left) / truck.width, closeTo(0.89, 0.01));
    expect((nozzle.dy - truck.top) / truck.height, closeTo(0.07, 0.01));
  });

  test('tapping empty space sprays water stream and splash burst with waterSpray audio', () {
    final subject = createSubject();
    final controller = subject.controller;
    final effects = <FireStationEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    const emptyPoint = Offset(900, 180);
    controller.handlePointerDown(1, emptyPoint);
    expect(controller.streamTarget, equals(emptyPoint));
    controller.handlePointerUp(1, emptyPoint);
    expect(controller.streamTarget, isNull);

    expect(subject.audio.played.length, equals(1));
    expect(subject.audio.played.first.cue, equals(SoundCue.waterSpray));
    expect(
      effects.map((e) => e.type),
      equals([
        FireStationEffectType.waterStream,
        FireStationEffectType.waterSplash,
      ]),
    );
    expect(effects.first.position, equals(controller.nozzlePosition));
    expect(effects.first.targetPosition, equals(emptyPoint));
    expect(effects.last.position, equals(emptyPoint));
  });

  test(
    'dragging bends the water stream and rate-limits waterSpray audio to 250ms',
    () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      controller.handlePointerDown(1, const Offset(600, 380));
      expect(subject.audio.played.length, equals(1));

      subject.clock.advance(const Duration(milliseconds: 100));
      controller.handlePointerMove(1, const Offset(700, 380));
      expect(controller.streamTarget, equals(const Offset(700, 380)));
      expect(subject.audio.played.length, equals(1));

      subject.clock.advance(const Duration(milliseconds: 100));
      controller.handlePointerMove(1, const Offset(800, 380));
      expect(controller.streamTarget, equals(const Offset(800, 380)));
      expect(subject.audio.played.length, equals(1));

      subject.clock.advance(const Duration(milliseconds: 50));
      controller.handlePointerMove(1, const Offset(850, 380));
      controller.handlePointerUp(1, const Offset(850, 380));
      expect(controller.streamTarget, isNull);
      expect(subject.audio.played.length, equals(2));
      expect(
        subject.audio.played.every((e) => e.cue == SoundCue.waterSpray),
        isTrue,
      );
      expect(
        effects.map((e) => e.type),
        equals([
          FireStationEffectType.waterStream,
          FireStationEffectType.waterSplash,
        ]),
      );
    },
  );

  test('a Fire Truck touch honks at once, stays a tap within 12 px and turns into a stream past it', () {
    final subject = createSubject();
    final controller = subject.controller;
    final truck = controller.truckPosition;
    final effects = <FireStationEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    controller.handlePointerDown(1, truck);
    expect(subject.audio.played.single.cue, equals(SoundCue.fireTruckHorn));

    controller.handlePointerMove(1, truck + const Offset(12, 0));
    expect(controller.streamTarget, isNull);

    final pastThreshold = truck + const Offset(13, 0);
    controller.handlePointerMove(1, pastThreshold);
    expect(controller.streamTarget, equals(pastThreshold));
    expect(subject.audio.played.last.cue, equals(SoundCue.waterSpray));
    expect(
      effects.where((e) => e.type == FireStationEffectType.fireTruckHonk),
      hasLength(1),
    );

    controller.handlePointerUp(1, pastThreshold);
    expect(controller.streamTarget, isNull);
  });

  test('tapping the hydrant splashes a fountain with no water stream', () {
    final subject = createSubject(masterVolume: 0.5);
    final controller = subject.controller;
    final effects = <FireStationEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);
    final hydrant = controller.hotspots.singleWhere(
      (hotspot) => hotspot.kind == StationHotspotKind.hydrant,
    );

    controller.handlePointerDown(1, hydrant.position);
    expect(controller.streamTarget, isNull);
    controller.handlePointerUp(1, hydrant.position);

    expect(hydrant.isReacting, isTrue);
    expect(subject.audio.played.single.cue, equals(SoundCue.hydrantSplash));
    expect(
      subject.audio.played.single.intensity,
      equals(SoundIntensity.standard),
    );
    expect(subject.audio.played.single.volume, closeTo(0.5, 0.001));
    expect(effects.single.type, equals(FireStationEffectType.hydrantFountain));
    expect(effects.single.position, equals(hydrant.position));
  });

  test('a hydrant touch stays a tap within 12 px and turns into a stream past it, cancelling its reaction', () {
    final subject = createSubject();
    final controller = subject.controller;
    final hydrant = controller.hotspots.singleWhere(
      (hotspot) => hotspot.kind == StationHotspotKind.hydrant,
    );
    final start = hydrant.position;

    controller.handlePointerDown(1, start);
    controller.handlePointerMove(1, start + const Offset(0, 12));
    expect(controller.streamTarget, isNull);
    expect(hydrant.isReacting, isTrue);

    final pastThreshold = start + const Offset(0, 13);
    controller.handlePointerMove(1, pastThreshold);
    expect(controller.streamTarget, equals(pastThreshold));
    expect(hydrant.isReacting, isFalse);
    expect(subject.audio.played.last.cue, equals(SoundCue.waterSpray));
  });

  test('spraying the hydrant and a cloud makes each react once while the stream stays on it', () {
    final subject = createSubject();
    final controller = subject.controller;
    final effects = <FireStationEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);
    final hydrant = controller.hotspots.singleWhere(
      (hotspot) => hotspot.kind == StationHotspotKind.hydrant,
    );
    final cloud = controller.hotspots.firstWhere(
      (hotspot) => hotspot.kind == StationHotspotKind.cloud,
    );
    List<SoundCue> hotspotCues() => [
      for (final played in subject.audio.played)
        if (played.cue != SoundCue.waterSpray) played.cue,
    ];

    controller.handlePointerDown(1, fireStationEmptySky);
    controller.handlePointerMove(1, hydrant.position);
    controller.handlePointerMove(1, hydrant.position + const Offset(4, 4));

    expect(controller.streamTarget, isNotNull);
    expect(hydrant.isReacting, isTrue);
    expect(hotspotCues(), equals([SoundCue.hydrantSplash]));

    controller.handlePointerMove(1, cloud.position);
    expect(cloud.isReacting, isTrue);
    expect(hotspotCues(), equals([SoundCue.hydrantSplash, SoundCue.cloudPuff]));
    expect(
      effects.map((e) => e.type),
      containsAllInOrder([
        FireStationEffectType.hydrantFountain,
        FireStationEffectType.cloudPuff,
      ]),
    );
  });

  test('a cloud held under the stream reacts again once its reaction ends', () {
    final subject = createSubject();
    final controller = subject.controller;
    final cloud = controller.hotspots.firstWhere(
      (hotspot) => hotspot.kind == StationHotspotKind.cloud,
    );
    int puffs() => subject.audio.played
        .where((played) => played.cue == SoundCue.cloudPuff)
        .length;

    controller.handlePointerDown(1, fireStationEmptySky);
    controller.handlePointerMove(1, cloud.position);
    expect(puffs(), equals(1));

    subject.clock.advance(const Duration(seconds: 1));
    controller.tick();
    expect(cloud.isReacting, isFalse);
    controller.handlePointerMove(1, cloud.position + const Offset(2, 0));
    expect(puffs(), equals(2));
  });

  test('a drag that starts on a Hotspot does not spray that Hotspot until the stream leaves it', () {
    final subject = createSubject();
    final controller = subject.controller;
    final hydrant = controller.hotspots.singleWhere(
      (hotspot) => hotspot.kind == StationHotspotKind.hydrant,
    );
    int splashes() => subject.audio.played
        .where((played) => played.cue == SoundCue.hydrantSplash)
        .length;

    controller.handlePointerDown(1, hydrant.position);
    controller.handlePointerMove(1, hydrant.position + const Offset(0, 30));
    expect(hydrant.isReacting, isFalse);
    expect(splashes(), equals(1));

    controller.handlePointerMove(1, fireStationEmptyGrass);
    controller.handlePointerMove(1, hydrant.position);
    expect(hydrant.isReacting, isTrue);
    expect(splashes(), equals(2));
  });

  test('the finger that last started or bent the stream owns it, and lifting another finger keeps it', () {
    final subject = createSubject();
    final controller = subject.controller;
    const palm = Offset(900, 180);
    const finger = Offset(1250, 960);

    controller.handlePointerDown(1, palm);
    controller.handlePointerDown(2, finger);
    expect(controller.streamTarget, equals(finger));

    controller.handlePointerUp(1, palm);
    expect(controller.streamTarget, equals(finger));

    controller.handlePointerUp(2, finger);
    expect(controller.streamTarget, isNull);
  });

  test('Wind-Down stops the stream, and turns taps into alternating yawns/chimes with Zzz', () {
    final subject = createSubject();
    final controller = subject.controller;
    final effects = <FireStationEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    controller.handlePointerDown(2, const Offset(900, 180));
    expect(controller.streamTarget, isNotNull);

    subject.audio.played.clear();
    effects.clear();

    subject.parentSettings.triggerWindDownNow();

    expect(controller.isSleeping, isTrue);
    expect(controller.streamTarget, isNull);
    controller.handlePointerMove(2, const Offset(950, 200));
    expect(controller.streamTarget, isNull);

    controller.tapAt(controller.truckPosition);
    controller.handlePointerDown(3, const Offset(700, 500));
    controller.handlePointerMove(3, const Offset(800, 500));
    controller.handlePointerUp(3, const Offset(800, 500));
    expect(controller.streamTarget, isNull);

    expect(
      subject.audio.played.map((e) => e.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
    expect(
      effects.map((e) => e.type),
      equals([
        FireStationEffectType.sleepyZzz,
        FireStationEffectType.sleepyZzz,
      ]),
    );
    expect(effects.first.position, equals(controller.truckPosition));
    expect(effects.last.position, equals(const Offset(700, 500)));
  });

  group('The bear cub rescuee', () {
    test('the bear cub waits in the house window at the house fire, and calls with its voice when the truck arrives', () {
      final subject = createSubject();
      final controller = subject.controller;
      expect(controller.rescuee, isNull);

      driveToSite(controllerAndClock(subject));

      final cub = controller.rescuee!;
      expect(cub.kind, equals(RescueeKind.bearCub));
      expect(cub.pose, equals(RescueePose.waiting));
      expect(FireStationController.houseRect.contains(cub.position), isTrue);
      final cubHead = Offset(
        cub.position.dx,
        cub.position.dy - FireStationController.rescueeSize.height / 2,
      );
      expect(FireStationController.houseWindowRect.contains(cubHead), isTrue);
      expect(controller.isRescueeInHouseWindow, isTrue);
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        contains((SoundCue.bearCubVoice, SoundIntensity.standard)),
      );
    });

    void sprayOutLastFlame(
      ({FireStationController controller, _FakeClock clock}) s,
    ) {
      driveToSite(s);
      final flames = s.controller.houseFlames.map((f) => f.position).toList();
      for (final flame in flames.take(2)) {
        sprayFor(s, flame, const Duration(milliseconds: 1600));
      }
      s.controller.handlePointerDown(7, flames.last);
      for (var i = 0; i < 20; i++) {
        if (s.controller.rescuePhase == RescuePhase.returnHome) break;
        _runFor(s.clock, s.controller, const Duration(milliseconds: 100));
      }
      s.controller.handlePointerUp(7, flames.last);
      expect(s.controller.rescuePhase, equals(RescuePhase.returnHome));
    }

    test('when the last flame goes out the cub cheers in the window with the cheer sound and a burst of hearts, while the truck waits', () {
      final subject = createSubject();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      sprayOutLastFlame(controllerAndClock(subject));

      final cub = controller.rescuee!;
      expect(cub.pose, equals(RescueePose.cheer));
      expect(
        cub.position,
        equals(FireStationController.houseWindowRescueePosition),
      );
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        contains((SoundCue.bearCubCheer, SoundIntensity.standard)),
      );
      final hearts = effects.singleWhere(
        (e) => e.type == FireStationEffectType.rescueeHearts,
      );
      expect(hearts.position, equals(cub.position));
      expect(hearts.subdued, isFalse);
      expect(controller.isTruckDriving, isFalse);
      expect(controller.truckRider, equals(TruckRider.none));
      expect(
        controller.truckPosition,
        equals(
          Offset(
            FireStationController.siteTruckPosition.dx,
            controller.truckPosition.dy,
          ),
        ),
      );
    });

    test(
      'after the cheer the cub rides home in the cab as the truck drives off',
      () {
        final subject = createSubject();
        final controller = subject.controller;
        sprayOutLastFlame(controllerAndClock(subject));

        _runFor(
          subject.clock,
          controller,
          FireStationController.rescueeCheerDuration,
        );

        expect(controller.rescuee, isNull);
        expect(controller.truckRider, equals(TruckRider.bearCub));
        expect(controller.isTruckDriving, isTrue);
        _runFor(subject.clock, controller, const Duration(seconds: 1));
        expect(
          controller.truckPosition.dx,
          lessThan(FireStationController.siteTruckPosition.dx),
        );
        expect(controller.truckRider, equals(TruckRider.bearCub));
      },
    );

    test('a tap during the cheer neither skips it nor honks, and the hearts are fainter in Quiet Mode', () {
      final subject = createSubject(quietMode: true);
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      sprayOutLastFlame(controllerAndClock(subject));
      subject.audio.played.clear();

      controller.tapAt(controller.truckPosition);
      controller.tapAt(controller.cameraView.topLeft + const Offset(700, 150));

      expect(controller.rescuee!.pose, equals(RescueePose.cheer));
      expect(controller.isTruckDriving, isFalse);
      expect(
        subject.audio.played.map((e) => e.cue),
        isNot(contains(SoundCue.fireTruckHorn)),
      );
      expect(
        effects
            .singleWhere((e) => e.type == FireStationEffectType.rescueeHearts)
            .subdued,
        isTrue,
      );
    });

    void parkAndCelebrateFromSite(
      ({FireStationController controller, _FakeClock clock}) s,
    ) {
      final flames = s.controller.houseFlames.map((f) => f.position).toList();
      for (final flame in flames) {
        sprayFor(s, flame, const Duration(milliseconds: 1600));
      }
      _runFor(
        s.clock,
        s.controller,
        FireStationController.rescueeCheerDuration,
      );
      _runFor(s.clock, s.controller, FireStationController.returnDriveDuration);
      expect(s.controller.isTruckDriving, isFalse);
      expect(s.controller.truckRider, equals(TruckRider.bearCub));
      expect(s.controller.rescuee, isNull);
      _runFor(
        s.clock,
        s.controller,
        FireStationController.parkingCelebrationDuration,
      );
    }

    void parkAndCelebrate(
      ({FireStationController controller, _FakeClock clock}) s,
    ) {
      driveToSite(s);
      parkAndCelebrateFromSite(s);
    }

    test('after the parking celebration the cub hops off beside the truck and waves goodbye with its voice', () {
      final subject = createSubject();
      final controller = subject.controller;
      putOutHouseFire(controllerAndClock(subject));
      _runFor(
        subject.clock,
        controller,
        FireStationController.returnDriveDuration,
      );
      subject.audio.played.clear();
      _runFor(
        subject.clock,
        controller,
        FireStationController.parkingCelebrationDuration,
      );

      final cub = controller.rescuee!;
      expect(cub.pose, equals(RescueePose.wave));
      expect(controller.truckRider, equals(TruckRider.none));
      expect(cub.position.dx, greaterThan(controller.truckHitRect.right));
      expect(controller.cameraView.contains(cub.position), isTrue);
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        equals([(SoundCue.bearCubGoodbye, SoundIntensity.standard)]),
      );
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
    });

    test('after waving the cub walks home off the screen, and only then Station Time and its 20–40 s timer start', () {
      final subject = createSubject(randomValue: 0.0);
      final controller = subject.controller;
      parkAndCelebrate(controllerAndClock(subject));
      final waveSpot = controller.rescuee!.position;

      _runFor(
        subject.clock,
        controller,
        FireStationController.rescueeWaveDuration,
      );
      expect(controller.rescuee!.pose, equals(RescueePose.walk));
      _runFor(subject.clock, controller, const Duration(seconds: 1));
      final walking = controller.rescuee!;
      expect(walking.pose, equals(RescueePose.walk));
      expect(walking.position.dx, greaterThan(waveSpot.dx));
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));

      _runFor(
        subject.clock,
        controller,
        FireStationController.rescueeWalkDuration -
            const Duration(seconds: 1) -
            const Duration(milliseconds: 300),
      );
      final lastStep = controller.rescuee!;
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      _runFor(subject.clock, controller, const Duration(milliseconds: 300));

      expect(
        lastStep.position.dx - FireStationController.rescueeSize.width / 2,
        greaterThan(controller.cameraView.right - 60),
      );
      expect(controller.rescuee, isNull);
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      _runFor(
        subject.clock,
        controller,
        FireStationController.betweenRescuesMinWait -
            const Duration(milliseconds: 500),
      );
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      _runFor(subject.clock, controller, const Duration(seconds: 1));
      expect(controller.rescuePhase, equals(RescuePhase.dispatch));
    });

    test('after a Return skip the goodbye still plays in full', () {
      final subject = createSubject();
      final controller = subject.controller;
      putOutHouseFire(controllerAndClock(subject));
      controller.tapAt(fireStationEmptyGrass);
      _runFor(
        subject.clock,
        controller,
        FireStationController.parkingCelebrationDuration,
      );
      expect(controller.rescuee!.pose, equals(RescueePose.wave));

      controller.tapAt(fireStationEmptyGrass);
      _runFor(
        subject.clock,
        controller,
        FireStationController.rescueeWaveDuration,
      );
      expect(controller.rescuee!.pose, equals(RescueePose.walk));
      controller.tapAt(fireStationEmptyGrass);
      _runFor(
        subject.clock,
        controller,
        FireStationController.rescueeWalkDuration -
            const Duration(milliseconds: 100),
      );
      expect(controller.rescuee!.pose, equals(RescueePose.walk));
      _runFor(subject.clock, controller, const Duration(milliseconds: 100));
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
    });

    test(
      'at Night the cub sleeps in the window, or at its goodbye where it stood',
      () {
        final atWindow = createSubject();
        driveToSite(controllerAndClock(atWindow));

        atWindow.parentSettings.triggerWindDownNow();
        expect(atWindow.controller.rescuee!.pose, equals(RescueePose.sleeping));

        final atGoodbye = createSubject();
        final controller = atGoodbye.controller;
        driveToSite(controllerAndClock(atGoodbye));
        parkAndCelebrateFromSite(controllerAndClock(atGoodbye));
        expect(controller.rescuee!.pose, equals(RescueePose.wave));
        atGoodbye.parentSettings.triggerWindDownNow();
        _runFor(atGoodbye.clock, controller, const Duration(seconds: 30));
        expect(controller.rescuee!.pose, equals(RescueePose.sleeping));
        expect(
          controller.rescuee!.position,
          equals(FireStationController.rescueeGoodbyePosition),
        );
        expect(controller.rescuePhase, equals(RescuePhase.night));
      },
    );
  });

  group('Rescue Site: the cat tree', () {
    var arrivalCues =
        <({SoundCue cue, SoundIntensity intensity, double volume})>[];

    ({
      FireStationController controller,
      _RecordingAudioPort audio,
      _FakeClock clock,
      ParentSettingsController parentSettings,
    })
    arriveAtCatTree({bool quietMode = false}) {
      final subject = createSubject(
        firstSite: RescueSiteKind.catTree,
        quietMode: quietMode,
      );
      sendTruck(controllerAndClock(subject));
      subject.audio.played.clear();
      for (var i = 0; i < 100; i++) {
        if (subject.controller.rescuePhase == RescuePhase.rescueSite) break;
        _runTappingRoadStops(
          subject.clock,
          subject.controller,
          const Duration(milliseconds: 100),
        );
      }
      expect(subject.controller.rescuePhase, equals(RescuePhase.rescueSite));
      expect(subject.controller.activeSite, equals(RescueSiteKind.catTree));
      arrivalCues = subject.audio.played
          .where((e) => e.cue != SoundCue.fireTruckSiren)
          .toList();
      subject.audio.played.clear();
      return subject;
    }

    test('at Dispatch the bubble over the bay door shows the cat tree and plays the meow, not the crackle', () {
      final subject = createSubject(firstSite: RescueSiteKind.catTree);
      final controller = subject.controller;

      ringAlarm(controllerAndClock(subject));

      final bubble = controller.needBubble!;
      expect(bubble.site, equals(RescueSiteKind.catTree));
      expect(
        bubble.position,
        equals(FireStationController.bayNeedBubblePosition),
      );
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        contains((SoundCue.catMeow, SoundIntensity.standard)),
      );
      expect(
        subject.audio.played.map((e) => e.cue),
        isNot(contains(SoundCue.fireCrackle)),
      );
    });

    test('on arrival the kitten waits on the branch under the need bubble, which meows, with the ladder down and no flames', () {
      final subject = arriveAtCatTree();
      final controller = subject.controller;

      final kitten = controller.rescuee!;
      expect(kitten.kind, equals(RescueeKind.kitten));
      expect(kitten.pose, equals(RescueePose.waiting));
      expect(
        kitten.position,
        equals(FireStationController.catTreeBranchRescueePosition),
      );
      final branch = FireStationController.catTreeBranchRect;
      expect(kitten.position.dy, lessThan(branch.top));
      expect(kitten.position.dx, inInclusiveRange(branch.left, branch.right));
      expect(controller.isRescueeInHouseWindow, isFalse);
      final bubble = controller.needBubble!;
      expect(bubble.site, equals(RescueSiteKind.catTree));
      expect(bubble.position.dx, closeTo(kitten.position.dx, 40));
      expect(bubble.position.dy, lessThan(kitten.position.dy - 100));
      expect(controller.cameraView.contains(bubble.position), isTrue);
      expect(
        arrivalCues.map((e) => (e.cue, e.intensity)),
        contains((SoundCue.catMeow, SoundIntensity.standard)),
      );
      expect(
        arrivalCues.map((e) => e.cue),
        isNot(contains(SoundCue.bearCubVoice)),
      );
      expect(controller.ladderLift, equals(0.0));
      expect(controller.houseFlames, isEmpty);
    });

    test('each tap on the ladder raises it one step with the ladder sound, and never sprays', () {
      final subject = arriveAtCatTree();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      final ladder = controller.ladderHitRect.center;

      controller.tapAt(ladder);

      expect(controller.ladderLift, closeTo(1 / 3, 1e-9));
      expect(controller.streamTarget, isNull);
      expect(
        effects.map((e) => e.type),
        isNot(contains(FireStationEffectType.waterStream)),
      );
      expect(
        subject.audio.played.map((e) => (e.cue, e.intensity)),
        equals([(SoundCue.fireTruckLadder, SoundIntensity.standard)]),
      );

      controller.tapAt(controller.ladderHitRect.center);
      expect(controller.ladderLift, closeTo(2 / 3, 1e-9));
      expect(
        subject.audio.played.map((e) => e.cue),
        equals([SoundCue.fireTruckLadder, SoundCue.fireTruckLadder]),
      );
      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
      expect(controller.needBubble, isNotNull);
    });

    test(
      'about three taps reach the branch, and only then is the site done',
      () {
        final subject = arriveAtCatTree();
        final controller = subject.controller;
        expect(FireStationController.ladderSteps, equals(3));

        for (var tap = 1; tap <= 2; tap++) {
          controller.tapAt(controller.ladderHitRect.center);
          _runFor(subject.clock, controller, const Duration(seconds: 1));
          expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
          expect(
            FireStationController.catTreeBranchRect.contains(
              controller.ladderTip,
            ),
            isFalse,
          );
        }

        controller.tapAt(controller.ladderHitRect.center);

        expect(controller.ladderLift, equals(1.0));
        expect(
          FireStationController.catTreeBranchRect.contains(
            controller.ladderTip,
          ),
          isTrue,
        );
        expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      },
    );

    test('a drag that starts on the ladder raises it with the finger, plays the ladder sound as it rises, and never sprays', () {
      final subject = arriveAtCatTree();
      final controller = subject.controller;
      final start = controller.ladderHitRect.center;
      final travel = FireStationController.ladderDragTravel;

      controller.handlePointerDown(3, start);
      final afterTouch = controller.ladderLift;
      controller.handlePointerMove(3, start.translate(0, -travel * 0.5));
      expect(controller.ladderLift, closeTo(0.5, 1e-9));
      expect(controller.ladderLift, greaterThan(afterTouch));
      controller.handlePointerMove(3, start.translate(0, -travel * 0.4));
      expect(controller.ladderLift, closeTo(0.5, 1e-9));
      controller.handlePointerMove(3, start.translate(80, -travel * 0.9));
      expect(controller.ladderLift, closeTo(0.9, 1e-9));
      expect(controller.streamTarget, isNull);
      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
      expect(
        subject.audio.played.map((e) => e.cue),
        equals([SoundCue.fireTruckLadder, SoundCue.fireTruckLadder]),
      );

      controller.handlePointerMove(3, start.translate(0, -travel * 1.5));
      controller.handlePointerUp(3, start.translate(0, -travel * 1.5));

      expect(controller.ladderLift, equals(1.0));
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      expect(
        subject.audio.played.map((e) => e.cue),
        isNot(contains(SoundCue.waterSpray)),
      );
    });

    test('a drag that starts off the ladder sprays as usual, from the sky or from the truck body', () {
      final subject = arriveAtCatTree();
      final controller = subject.controller;
      final sky = controller.cameraView.topLeft + const Offset(300, 150);

      controller.tapAt(sky);
      expect(subject.audio.played.last.cue, equals(SoundCue.waterSpray));

      final body = controller.truckPosition.translate(0, 60);
      expect(controller.ladderHitRect.contains(body), isFalse);
      controller.handlePointerDown(4, body);
      controller.handlePointerMove(4, body.translate(0, -60));
      expect(controller.streamTarget, equals(body.translate(0, -60)));
      controller.handlePointerUp(4, body.translate(0, -60));

      expect(controller.ladderLift, equals(0.0));
      expect(
        subject.audio.played.map((e) => e.cue),
        isNot(contains(SoundCue.fireTruckLadder)),
      );
    });

    test('after about 5 s with no helping the bubble pulses with a meow and keeps repeating, raising the ladder resets it, and nothing finishes the job', () {
      final subject = arriveAtCatTree();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      int nudges() => effects
          .where((e) => e.type == FireStationEffectType.helpNudge)
          .length;

      _runFor(subject.clock, controller, const Duration(milliseconds: 4800));
      expect(nudges(), equals(0));
      _runFor(subject.clock, controller, const Duration(milliseconds: 400));
      expect(nudges(), equals(1));
      expect(
        effects
            .lastWhere((e) => e.type == FireStationEffectType.helpNudge)
            .position,
        equals(controller.needBubble!.position),
      );
      expect(subject.audio.played.last.cue, equals(SoundCue.catMeow));
      _runFor(subject.clock, controller, const Duration(seconds: 12));
      expect(nudges(), greaterThanOrEqualTo(3));

      controller.tapAt(controller.ladderHitRect.center);
      final afterHelp = nudges();
      _runFor(subject.clock, controller, const Duration(milliseconds: 4800));
      expect(nudges(), equals(afterHelp));

      _runFor(
        subject.clock,
        controller,
        const Duration(minutes: 5),
        step: const Duration(seconds: 1),
      );
      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
      expect(controller.ladderLift, closeTo(1 / 3, 1e-9));
      expect(controller.needBubble, isNotNull);
    });

    test('at the house fire a touch where the ladder is does not raise it', () {
      final subject = createSubject();
      final controller = subject.controller;
      driveToSite(controllerAndClock(subject));

      controller.tapAt(controller.ladderHitRect.center);

      expect(controller.ladderLift, equals(0.0));
      expect(
        subject.audio.played.map((e) => e.cue),
        isNot(contains(SoundCue.fireTruckLadder)),
      );
    });

    test('when the ladder touches the branch the kitten slides down it by itself, then the bubble pops and the kitten cheers with hearts, with no second job', () {
      final subject = arriveAtCatTree();
      final controller = subject.controller;
      final effects = <FireStationEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);
      final bubble = controller.needBubble!;

      for (var tap = 0; tap < FireStationController.ladderSteps; tap++) {
        controller.tapAt(controller.ladderHitRect.center);
      }
      subject.audio.played.clear();

      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      expect(controller.rescuee!.kind, equals(RescueeKind.kitten));
      expect(
        controller.rescuee!.position,
        equals(FireStationController.catTreeBranchRescueePosition),
      );
      _runFor(
        subject.clock,
        controller,
        FireStationController.kittenClimbDownDuration ~/ 2,
      );
      final sliding = controller.rescuee!.position;
      expect(
        sliding.dx,
        inExclusiveRange(
          FireStationController.catTreeLadderFootRescueePosition.dx,
          FireStationController.catTreeBranchRescueePosition.dx,
        ),
      );
      expect(
        sliding.dy,
        inExclusiveRange(
          FireStationController.catTreeBranchRescueePosition.dy,
          FireStationController.catTreeLadderFootRescueePosition.dy,
        ),
      );
      controller.tapAt(controller.ladderHitRect.center);
      expect(controller.ladderLift, equals(1.0));
      expect(controller.needBubble, isNotNull);
      expect(subject.audio.played, isEmpty);

      _runFor(
        subject.clock,
        controller,
        FireStationController.kittenClimbDownDuration ~/ 2,
      );

      final kitten = controller.rescuee!;
      expect(kitten.pose, equals(RescueePose.cheer));
      expect(
        kitten.position,
        equals(FireStationController.catTreeLadderFootRescueePosition),
      );
      expect(controller.needBubble, isNull);
      final pop = effects.singleWhere(
        (e) => e.type == FireStationEffectType.needBubblePop,
      );
      expect(pop.position, equals(bubble.position));
      final hearts = effects.singleWhere(
        (e) => e.type == FireStationEffectType.rescueeHearts,
      );
      expect(hearts.position, equals(kitten.position));
      expect(
        subject.audio.played.map((e) => e.cue),
        containsAll([SoundCue.shapeHintPop, SoundCue.kittenCheer]),
      );
      expect(
        effects.map((e) => e.type),
        isNot(contains(FireStationEffectType.helpNudge)),
      );
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      expect(controller.isTruckDriving, isFalse);
    });

    test('after the cheer the kitten rides home as the kitten rider with the ladder lowered, then waves goodbye with a meow and walks home', () {
      final subject = createSubject(firstSite: RescueSiteKind.catTree);
      final controller = subject.controller;
      final riders = <TruckRider>{};
      controller.addListener(() => riders.add(controller.truckRider));

      finishRescueSite(controllerAndClock(subject));

      expect(controller.truckRider, equals(TruckRider.kitten));
      expect(controller.rescuee, isNull);
      expect(controller.ladderLift, equals(0.0));
      expect(controller.isTruckFacingRight, isFalse);

      subject.audio.played.clear();
      controller.tapAt(fireStationEmptyGrass);
      expect(controller.truckRider, equals(TruckRider.kitten));
      _runFor(
        subject.clock,
        controller,
        FireStationController.parkingCelebrationDuration,
      );
      final kitten = controller.rescuee!;
      expect(kitten.kind, equals(RescueeKind.kitten));
      expect(kitten.pose, equals(RescueePose.wave));
      expect(
        subject.audio.played.map((e) => e.cue),
        contains(SoundCue.catMeow),
      );
      expect(controller.truckRider, equals(TruckRider.none));

      _runFor(
        subject.clock,
        controller,
        FireStationController.rescueeWaveDuration,
      );
      expect(controller.rescuee!.pose, equals(RescueePose.walk));
      _runFor(
        subject.clock,
        controller,
        FireStationController.rescueeWalkDuration,
      );
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      expect(riders, equals({TruckRider.none, TruckRider.kitten}));
    });

    test('during Wind-Down the kitten sleeps on the branch', () {
      final subject = arriveAtCatTree();
      final controller = subject.controller;

      subject.parentSettings.triggerWindDownNow();

      expect(controller.rescuee!.pose, equals(RescueePose.sleeping));
      controller.tapAt(controller.ladderHitRect.center);
      expect(controller.ladderLift, equals(0.0));
    });
  });

  for (final site in RescueSiteKind.values) {
    test(
      'among the cues of a whole Rescue to the ${site.name}, only the siren and the station alarm bell are loud alerts',
      () {
        final subject = createSubject(firstSite: site);
        final controller = subject.controller;
        controller.tapAt(controller.truckPosition);
        controller.tapAt(fireStationEmptySky);

        finishRescueSite(controllerAndClock(subject));
        _runFor(
          subject.clock,
          controller,
          FireStationController.returnDriveDuration +
              FireStationController.parkingCelebrationDuration +
              _rescueeGoodbye,
        );
        expect(controller.rescuePhase, equals(RescuePhase.stationTime));

        final loudCues = {
          for (final played in subject.audio.played)
            if (played.intensity == SoundIntensity.loudAlert) played.cue,
        };
        final cues = subject.audio.played.map((e) => e.cue).toSet();
        expect(
          loudCues,
          equals({SoundCue.fireTruckSiren, SoundCue.stationAlarmBell}),
        );
        expect(
          cues,
          containsAll([
            SoundCue.fireTruckHorn,
            SoundCue.waterSpray,
            SoundCue.celebrationFanfare,
            switch (site) {
              RescueSiteKind.houseFire => SoundCue.bearCubCheer,
              RescueSiteKind.catTree => SoundCue.kittenCheer,
            },
          ]),
        );
      },
    );
  }

  test('the World entry sound keeps its loud-alert tag', () {
    final fireStation = WorldRegistry.allWorlds.singleWhere(
      (world) => world.id == WorldId.fireStation,
    );

    expect(fireStation.entrySound, equals(SoundCue.fireStationEntry));
    expect(fireStation.entrySoundIntensity, equals(SoundIntensity.loudAlert));
  });

  test('the Rescue Sites take turns through a visit', () {
    final subject = createSubject(firstSite: RescueSiteKind.catTree);
    final controller = subject.controller;
    final sites = <RescueSiteKind>[];

    for (var rescue = 0; rescue < 3; rescue++) {
      finishRescueSite(controllerAndClock(subject));
      sites.add(controller.activeSite!);
      controller.tapAt(fireStationEmptyGrass);
      _runFor(
        subject.clock,
        controller,
        FireStationController.parkingCelebrationDuration + _rescueeGoodbye,
      );
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      _runFor(
        subject.clock,
        controller,
        FireStationController.betweenRescuesMaxWait -
            FireStationController.firstVisitAlarmDelay,
      );
    }

    expect(
      sites,
      equals([
        RescueSiteKind.catTree,
        RescueSiteKind.houseFire,
        RescueSiteKind.catTree,
      ]),
    );
  });

  test('a Dispatch that a timed Wind-Down cancels keeps its turn, so the same Rescue Site comes up after Wake Up', () {
    final subject = createSubject(firstSite: RescueSiteKind.catTree);
    final controller = subject.controller;
    ringAlarm(controllerAndClock(subject));
    expect(controller.activeSite, equals(RescueSiteKind.catTree));

    startTimedWindDown(subject);
    expect(controller.rescuePhase, equals(RescuePhase.night));
    subject.parentSettings.wakeUp();
    ringAlarm(controllerAndClock(subject));

    expect(controller.activeSite, equals(RescueSiteKind.catTree));
  });

  test('a Rescue that reached its site has had its turn, even when Wind-Down now ends it there', () {
    final subject = createSubject(firstSite: RescueSiteKind.catTree);
    final controller = subject.controller;
    driveToSite(controllerAndClock(subject));

    subject.parentSettings.triggerWindDownNow();
    subject.parentSettings.wakeUp();
    ringAlarm(controllerAndClock(subject));

    expect(controller.activeSite, equals(RescueSiteKind.houseFire));
  });
}
