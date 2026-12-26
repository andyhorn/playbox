import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/train_yard_controller.dart';
import 'package:playbox/controllers/train_yard_tuning.dart';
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
  late TrainYardController controller;

  setUp(() {
    clock = _FakeClock(DateTime(2026, 12, 23, 10, 0));
    audio = _FakeAudioPort();
    settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    controller = TrainYardController(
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

  void settle([int maxTicks = 400]) {
    for (var i = 0; i < maxTicks; i++) {
      if (controller.phase == TrainYardPhase.stopped) return;
      controller.tick(0.1);
    }
  }

  test('entry auto-stops at the tunnel, boards, and starts first-only', () {
    expect(controller.isSpurOpen(TrainSiding.tunnel), isTrue);
    expect(controller.isSpurOpen(TrainSiding.station), isFalse);
    expect(controller.isSpurOpen(TrainSiding.barn), isFalse);
    expect(controller.isSpurOpen(TrainSiding.bush), isFalse);
    final waiting = [
      for (final s in TrainSiding.values) controller.waitingAnimalFor(s),
    ];
    expect(waiting, everyElement(isNotNull));
    expect(waiting.toSet(), hasLength(4)); // 4 distinct initially

    settle();
    expect(controller.phase, equals(TrainYardPhase.stopped));
    expect(controller.currentSiding, equals(TrainSiding.tunnel));
    expect(controller.visitedSidings, equals([TrainSiding.tunnel]));
    expect(controller.coupledCars, hasLength(1));
    // Arrival never closes a spur.
    expect(controller.isSpurOpen(TrainSiding.tunnel), isTrue);
    // Immediate refill at the tunnel.
    expect(controller.waitingAnimalFor(TrainSiding.tunnel), isNotNull);
  });

  test('first-open-wins and spur settings persist across a stop', () {
    settle();
    controller.pullSwitch(TrainSiding.bush);
    controller.pullSwitch(TrainSiding.station);
    controller.go();
    settle();
    // From tunnel, station is encountered before bush.
    expect(controller.currentSiding, equals(TrainSiding.station));
    expect(
      controller.visitedSidings,
      containsAll([TrainSiding.tunnel, TrainSiding.station]),
    );
    // Settings persist (except the departed tunnel spur auto-closed).
    expect(controller.isSpurOpen(TrainSiding.station), isTrue);
    expect(controller.isSpurOpen(TrainSiding.bush), isTrue);
    expect(controller.isSpurOpen(TrainSiding.tunnel), isFalse);
  });

  test('departing a siding auto-closes its spur', () {
    settle();
    expect(controller.isSpurOpen(TrainSiding.tunnel), isTrue);
    controller.pullSwitch(TrainSiding.station);
    controller.go();
    settle();
    expect(controller.currentSiding, equals(TrainSiding.station));
    expect(controller.isSpurOpen(TrainSiding.tunnel), isFalse);
  });

  test('passing through a junction counts for nothing', () {
    settle(); // tunnel
    controller.pullSwitch(TrainSiding.bush);
    controller.go(); // station spur closed, passes through station junction
    settle();
    expect(controller.currentSiding, equals(TrainSiding.bush));
    expect(
      controller.visitedSidings,
      equals([TrainSiding.tunnel, TrainSiding.bush]),
    );
    expect(controller.coupledCars, hasLength(2));
  });

  test(
    'all-closed loop runs until engine tap stops just before next junction',
    () {
      settle();
      controller.pullSwitch(TrainSiding.tunnel); // close the only open spur
      controller.go();
      expect(controller.phase, equals(TrainYardPhase.looping));
      controller.tick(0.5);
      expect(controller.phase, equals(TrainYardPhase.looping));

      controller.stopOnMain();
      settle();
      expect(controller.phase, equals(TrainYardPhase.stopped));
      expect(controller.currentSiding, isNull);
      expect(controller.nextJunction, isNotNull);
      // Next junction ahead of the tunnel departure is the station; the stop
      // lands exactly one mainStopMargin before its junction.
      expect(controller.nextJunction, equals(TrainSiding.station));
      final junction = TrainYardTuning.trackGraph.junctionDistance(
        controller.nextJunction!,
      );
      expect(controller.engineLocation.isMain, isTrue);
      expect(controller.engineLocation.distance, lessThan(junction));
      expect(
        (junction -
                TrainYardTuning.mainStopMargin -
                controller.engineLocation.distance)
            .abs(),
        lessThan(0.001),
      );
      // No board, no visit.
      expect(controller.coupledCars, hasLength(1));
      expect(controller.visitedSidings, equals([TrainSiding.tunnel]));
    },
  );

  test('boarding refills immediately and the fifth animal rotates in', () {
    settle(); // boards tunnel's animal, refill uses the 5th animal
    final waiting = [
      for (final s in TrainSiding.values) controller.waitingAnimalFor(s)!,
    ];
    // All five animals now accounted for (4 waiting + 1 riding).
    final accounted = {...waiting, controller.coupledCars.first.animal};
    expect(accounted, equals(TrainAnimalKind.values.toSet()));
    expect(controller.waitingAnimalFor(TrainSiding.tunnel), isNotNull);
  });

  test(
    'visiting all four sidings triggers a parade circuit back to the start',
    () {
      settle(); // tunnel
      controller.pullSwitch(TrainSiding.station);
      controller.go();
      settle();
      controller.pullSwitch(TrainSiding.barn);
      controller.go();
      settle();
      controller.pullSwitch(TrainSiding.bush);
      controller.go();
      // Fourth visit triggers the parade: 4 forced legs, no boarding.
      for (
        var i = 0;
        i < 200 && controller.phase != TrainYardPhase.parade;
        i++
      ) {
        controller.tick(0.1);
      }
      expect(controller.phase, equals(TrainYardPhase.parade));
      final carsBefore = controller.coupledCars.length;
      expect(carsBefore, equals(4));
      settle();
      expect(controller.phase, equals(TrainYardPhase.stopped));
      expect(
        controller.currentSiding,
        equals(TrainSiding.bush),
      ); // starting siding
      expect(controller.coupledCars, isEmpty);
      expect(controller.visitedSidings, isEmpty);
      final waiting = [
        for (final s in TrainSiding.values) controller.waitingAnimalFor(s)!,
      ];
      expect(waiting.toSet(), hasLength(4)); // refilled distinct
    },
  );

  test('Wind-Down keeps spurs, clears cars/animals/visited; wake refills', () {
    settle();
    controller.pullSwitch(TrainSiding.station);
    settings.triggerWindDownNow();
    expect(controller.phase, equals(TrainYardPhase.windDown));
    expect(controller.isSpurOpen(TrainSiding.tunnel), isTrue);
    expect(controller.isSpurOpen(TrainSiding.station), isTrue);
    expect(controller.coupledCars, isEmpty);
    expect(controller.visitedSidings, isEmpty);
    expect(
      TrainSiding.values.every((s) => controller.waitingAnimalFor(s) == null),
      isTrue,
    );
    settings.wakeUp();
    expect(controller.phase, equals(TrainYardPhase.stopped));
    expect(controller.isSpurOpen(TrainSiding.station), isTrue);
    final waiting = [
      for (final s in TrainSiding.values) controller.waitingAnimalFor(s)!,
    ];
    expect(waiting.toSet(), hasLength(4));
  });

  test('tapping a waiting animal or car never boards', () {
    settle();
    final events = <TrainYardEffectEvent>[];
    controller.effects.listen(events.add);
    final carsBefore = controller.coupledCars.length;
    // Tap the non-current siding props directly (the current one is under
    // the engine, whose tap is GO by design).
    for (final s in [TrainSiding.station, TrainSiding.barn, TrainSiding.bush]) {
      controller.handlePointerDown(
        99,
        TrainYardTuning.trackGraph.spurStopPosition(s),
      );
      controller.handlePointerEnd(99);
    }
    expect(controller.coupledCars, hasLength(carsBefore));
    expect(
      events.map((e) => e.type),
      isNot(contains(TrainYardEffectType.animalBoarded)),
    );
    // Tap a car: hops, no board.
    if (controller.coupledCars.isNotEmpty) {
      controller.handlePointerDown(100, controller.sampleForCar(0).position);
      controller.handlePointerEnd(100);
      expect(controller.coupledCars.first.hopCount, equals(1));
    }
  });

  test('switch taps while moving are rejected', () {
    settle();
    controller.pullSwitch(TrainSiding.tunnel); // close only open spur
    controller.go(); // all-closed loop
    expect(controller.phase, equals(TrainYardPhase.looping));
    controller.pullSwitch(TrainSiding.station);
    expect(controller.isSpurOpen(TrainSiding.station), isFalse);
    controller.tick(0.2);
    controller.pullSwitch(TrainSiding.barn);
    expect(controller.isSpurOpen(TrainSiding.barn), isFalse);
    controller.stopOnMain();
    settle();
    controller.pullSwitch(TrainSiding.station);
    expect(controller.isSpurOpen(TrainSiding.station), isTrue);
  });

  test('tapping the engine while stopped is GO and while looping stops', () {
    settle();
    controller.pullSwitch(TrainSiding.tunnel);
    controller.handlePointerDown(1, controller.enginePosition);
    controller.handlePointerEnd(1);
    expect(controller.phase, equals(TrainYardPhase.looping));
    controller.tick(0.3);
    controller.handlePointerDown(2, controller.enginePosition);
    controller.handlePointerEnd(2);
    settle();
    expect(controller.phase, equals(TrainYardPhase.stopped));
    expect(controller.currentSiding, isNull);
  });

  test('tapping the engine during a divert does not stop mid-run', () {
    settle();
    controller.pullSwitch(TrainSiding.station);
    controller.go();
    expect(controller.phase, equals(TrainYardPhase.looping));
    controller.tick(0.2);
    controller.handlePointerDown(1, controller.enginePosition);
    controller.handlePointerEnd(1);
    settle();
    expect(controller.currentSiding, equals(TrainSiding.station));
  });

  test('Quiet Mode suppresses fanfare during Parade but keeps whistle', () {
    settings.setQuietMode(true);
    settle();
    controller.pullSwitch(TrainSiding.station);
    controller.go();
    settle();
    controller.pullSwitch(TrainSiding.barn);
    controller.go();
    settle();
    audio.played.clear();
    controller.pullSwitch(TrainSiding.bush);
    controller.go();
    for (var i = 0; i < 200 && controller.phase != TrainYardPhase.parade; i++) {
      controller.tick(0.1);
    }
    expect(controller.phase, equals(TrainYardPhase.parade));
    expect(audio.played.map((c) => c.cue), contains(SoundCue.trainWhistle));
    expect(
      audio.played.map((c) => c.cue),
      isNot(contains(SoundCue.celebrationFanfare)),
    );
  });

  test('cars trail at higher spur offsets during a spur-exit run', () {
    settle(); // tunnel, one car
    controller.pullSwitch(TrainSiding.station);
    controller.go();
    // Tick until the engine leaves the tunnel spur onto the main line, then
    // until it diverts onto the station spur (returning from tunnel).
    for (var i = 0; i < 200 && !controller.engineLocation.isMain; i++) {
      controller.tick(0.1);
    }
    expect(controller.engineLocation.isMain, isTrue);
    for (var i = 0; i < 200 && controller.engineLocation.isMain; i++) {
      controller.tick(0.1);
    }
    expect(controller.engineLocation.isMain, isFalse);
    final siding = controller.engineLocation.siding!;
    final junction = TrainYardTuning.trackGraph.junctionPosition(siding);
    final engineDist = (controller.enginePosition - junction).distance;
    final carDist = (controller.sampleForCar(0).position - junction).distance;
    expect(carDist, greaterThan(engineDist));
    settle();
    expect(controller.currentSiding, equals(TrainSiding.station));
  });

  test('paradeProgress reflects legs completed of the 4-leg circuit', () {
    settle();
    controller.pullSwitch(TrainSiding.station);
    controller.go();
    settle();
    controller.pullSwitch(TrainSiding.barn);
    controller.go();
    settle();
    controller.pullSwitch(TrainSiding.bush);
    controller.go();
    for (var i = 0; i < 200 && controller.phase != TrainYardPhase.parade; i++) {
      controller.tick(0.1);
    }
    expect(controller.phase, equals(TrainYardPhase.parade));
    expect(controller.paradeProgress, greaterThanOrEqualTo(0.0));
    expect(controller.paradeProgress, lessThan(1.0));
    var sawQuarter = false;
    for (var i = 0; i < 400 && controller.phase == TrainYardPhase.parade; i++) {
      controller.tick(0.1);
      if (controller.paradeProgress == 0.25) sawQuarter = true;
    }
    expect(sawQuarter, isTrue);
    settle();
    expect(controller.paradeProgress, equals(0.0));
  });

  test(
    'Wind-Down during a divert parks on the main line at the junction stop',
    () {
      settle();
      controller.pullSwitch(TrainSiding.station);
      controller.go();
      for (
        var i = 0;
        i < 200 && controller.engineLocation.siding != TrainSiding.station;
        i++
      ) {
        controller.tick(0.1);
      }
      expect(controller.engineLocation.isMain, isFalse);
      expect(controller.engineLocation.siding, equals(TrainSiding.station));
      settings.triggerWindDownNow();
      expect(controller.phase, equals(TrainYardPhase.windDown));
      expect(controller.engineLocation.isMain, isTrue);
      expect(
        controller.engineLocation.distance,
        closeTo(
          TrainYardTuning.trackGraph.junctionDistance(TrainSiding.station) -
              TrainYardTuning.mainStopMargin,
          0.001,
        ),
      );
      expect(controller.nextJunction, equals(TrainSiding.station));
      expect(controller.currentSiding, isNull);
      expect(controller.coupledCars, isEmpty);
      expect(controller.visitedSidings, isEmpty);
      expect(
        TrainSiding.values.every((s) => controller.waitingAnimalFor(s) == null),
        isTrue,
      );
      expect(controller.isSpurOpen(TrainSiding.station), isTrue);
      expect(controller.isSpurOpen(TrainSiding.tunnel), isFalse);
      settings.wakeUp();
      expect(controller.phase, equals(TrainYardPhase.stopped));
      expect(controller.nextJunction, equals(TrainSiding.station));
      expect(
        TrainSiding.values.every((s) => controller.waitingAnimalFor(s) != null),
        isTrue,
      );
    },
  );

  test(
    'Wind-Down during a Parade leg parks on the main line and keeps spurs',
    () {
      settle();
      controller.pullSwitch(TrainSiding.station);
      controller.go();
      settle();
      controller.pullSwitch(TrainSiding.barn);
      controller.go();
      settle();
      controller.pullSwitch(TrainSiding.bush);
      controller.go();
      for (
        var i = 0;
        i < 200 && controller.phase != TrainYardPhase.parade;
        i++
      ) {
        controller.tick(0.1);
      }
      expect(controller.phase, equals(TrainYardPhase.parade));
      // Wait for the first Parade leg's spur (leaving the starting bush spur).
      for (
        var i = 0;
        i < 200 && controller.engineLocation.siding != TrainSiding.tunnel;
        i++
      ) {
        controller.tick(0.1);
      }
      expect(controller.engineLocation.isMain, isFalse);
      final siding = controller.engineLocation.siding!;
      final spursBefore = Map<TrainSiding, bool>.of(controller.spurOpen);
      settings.triggerWindDownNow();
      expect(controller.phase, equals(TrainYardPhase.windDown));
      expect(controller.engineLocation.isMain, isTrue);
      expect(
        controller.engineLocation.distance,
        closeTo(
          TrainYardTuning.trackGraph.junctionDistance(siding) -
              TrainYardTuning.mainStopMargin,
          0.001,
        ),
      );
      expect(controller.coupledCars, isEmpty);
      expect(controller.visitedSidings, isEmpty);
      expect(controller.spurOpen, equals(spursBefore));
      settings.wakeUp();
      expect(controller.phase, equals(TrainYardPhase.stopped));
      expect(
        TrainSiding.values.every((s) => controller.waitingAnimalFor(s) != null),
        isTrue,
      );
    },
  );

  test('revisiting sidings accumulates 5+ cars with no cap', () {
    settle(); // tunnel: 1 car
    controller.pullSwitch(TrainSiding.station);
    controller.go();
    settle(); // station: 2 cars
    controller.pullSwitch(TrainSiding.tunnel);
    controller.go();
    settle(); // tunnel again: 3 cars
    controller.pullSwitch(TrainSiding.station);
    controller.go();
    settle(); // station again: 4 cars
    controller.pullSwitch(TrainSiding.barn);
    controller.go();
    settle(); // barn: 5 cars, only 3 visited so no parade
    expect(controller.coupledCars, hasLength(5));
    expect(controller.phase, equals(TrainYardPhase.stopped));
    expect(
      controller.visitedSidings,
      equals([TrainSiding.tunnel, TrainSiding.station, TrainSiding.barn]),
    );
  });

  test('stop at a siding with no waiting animal boards nobody but counts as a Visit', () {
    settle();
    final station = controller.sidings.firstWhere(
      (s) => s.kind == TrainSiding.station,
    );
    station.waitingAnimal = null;
    controller.pullSwitch(TrainSiding.station);
    controller.go();
    settle();
    expect(controller.currentSiding, equals(TrainSiding.station));
    expect(controller.visitedSidings, contains(TrainSiding.station));
    expect(controller.coupledCars, hasLength(1)); // only the entry car
    expect(controller.waitingAnimalFor(TrainSiding.station), isNull);
  });

  test('engine tap during a divert is inert: no whistle, puffs or bounce', () {
    settle();
    controller.pullSwitch(TrainSiding.station);
    controller.go();
    controller.tick(0.2);
    audio.played.clear();
    final puffsBefore = controller.steamPuffs.length;
    controller.handlePointerDown(1, controller.enginePosition);
    controller.handlePointerEnd(1);
    expect(
      audio.played.map((c) => c.cue),
      isNot(contains(SoundCue.trainWhistle)),
    );
    expect(controller.steamPuffs.length, equals(puffsBefore));
    expect(controller.engineBounceTimer, equals(0.0));
    settle();
    expect(controller.currentSiding, equals(TrainSiding.station));
  });

  test('engine tap during a Parade leg is inert', () {
    settle();
    controller.pullSwitch(TrainSiding.station);
    controller.go();
    settle();
    controller.pullSwitch(TrainSiding.barn);
    controller.go();
    settle();
    controller.pullSwitch(TrainSiding.bush);
    controller.go();
    for (var i = 0; i < 200 && controller.phase != TrainYardPhase.parade; i++) {
      controller.tick(0.1);
    }
    expect(controller.phase, equals(TrainYardPhase.parade));
    audio.played.clear();
    final puffsBefore = controller.steamPuffs.length;
    controller.handlePointerDown(1, controller.enginePosition);
    controller.handlePointerEnd(1);
    expect(
      audio.played.map((c) => c.cue),
      isNot(contains(SoundCue.trainWhistle)),
    );
    expect(controller.steamPuffs.length, equals(puffsBefore));
    expect(controller.engineBounceTimer, equals(0.0));
    expect(controller.phase, equals(TrainYardPhase.parade));
    settle();
    expect(controller.currentSiding, equals(TrainSiding.bush));
  });

  test('Wind-Down emits sleepy cues on tap and parks the train', () {
    settle();
    settings.triggerWindDownNow();
    expect(controller.isSleeping, isTrue);
    expect(controller.currentTrainSpeed, equals(0));
    expect(controller.steamPuffs, isEmpty);
    final location = controller.engineLocation;
    controller.tick(0.5);
    expect(controller.engineLocation, equals(location));
    final events = <TrainYardEffectEvent>[];
    controller.effects.listen(events.add);
    audio.played.clear();
    controller.handlePointerDown(1, const Offset(683, 555));
    controller.handlePointerDown(2, const Offset(683, 555));
    expect(
      audio.played.map((c) => c.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
    expect(events.map((e) => e.type), hasLength(2));
  });
}
