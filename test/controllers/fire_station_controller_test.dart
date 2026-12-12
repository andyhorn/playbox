import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/controllers/fire_station_town.dart';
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

extension on FireStationController {
  void tapAt(Offset position) {
    handlePointerDown(1, position);
    handlePointerUp(1, position);
  }
}

void main() {
  ({
    FireStationController controller,
    _RecordingAudioPort audio,
    _FakeClock clock,
    ParentSettingsController parentSettings,
  })
  createSubject({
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
    final controller = FireStationController(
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

  test('initializes 2 active fires across 6 scenic slots clear of Home, Parent Gate, and Fire Truck', () {
    final subject = createSubject(seed: 11);
    final controller = subject.controller;

    expect(controller.fireSlots.length, equals(6));
    expect(controller.activeFires, hasLength(2));
    expect(
      controller.activeFires.map((f) => f.slotIndex).toSet().length,
      equals(controller.activeFires.length),
    );
    expect(controller.waveExtinguishedCount, equals(0));
    expect(controller.isCelebrating, isFalse);
    expect(controller.isSleeping, isFalse);

    final truckRect = Rect.fromCenter(
      center: controller.truckPosition,
      width: controller.truckSize.width,
      height: controller.truckSize.height,
    );
    expect(truckRect.left, greaterThanOrEqualTo(0));
    expect(truckRect.bottom, lessThanOrEqualTo(1024));
    expect(truckRect.right, lessThanOrEqualTo(1366));
    expect(controller.truckPosition.dy, greaterThan(650));

    for (final slot in controller.fireSlots) {
      final overlapsHome = slot.dx < 120 && slot.dy < 120;
      final overlapsParentGate = slot.dx > 1240 && slot.dy < 120;
      expect(overlapsHome, isFalse, reason: 'slot $slot overlaps Home');
      expect(
        overlapsParentGate,
        isFalse,
        reason: 'slot $slot overlaps Parent Gate',
      );
      expect(
        truckRect.inflate(60).contains(slot),
        isFalse,
        reason: 'slot $slot overlaps Fire Truck',
      );
    }
  });

  test('a car eases to a stop near the Fire Truck, waits, then speeds back up and drives past', () {
    final subject = createSubject();
    final controller = subject.controller;
    final car = controller.townHotspots.lastWhere(
      (hotspot) => hotspot.kind == TownHotspotKind.car,
    );
    const step = Duration(milliseconds: 50);
    final speeds = <double>[];
    final xs = <double>[];
    controller.tick();
    for (var i = 0; i < 600; i++) {
      final before = car.position.dx;
      subject.clock.advance(step);
      controller.tick();
      speeds.add((car.position.dx - before) / 0.05);
      xs.add(car.position.dx);
    }

    final firstStop = speeds.indexWhere((speed) => speed == 0);
    expect(firstStop, greaterThan(0), reason: 'the car never stopped');
    final stopRect = Rect.fromCenter(
      center: Offset(xs[firstStop], car.position.dy),
      width: car.size.width,
      height: car.size.height,
    );
    final gapToTruck = controller.truckHitRect.left - stopRect.right;
    expect(gapToTruck, inInclusiveRange(0, 120));

    final cruise = speeds.reduce(math.max);
    expect(cruise, closeTo(townTrafficSpeed, 1));
    final approach = speeds.sublist(firstStop - 20, firstStop);
    expect(approach.first, greaterThan(approach.last));
    expect(approach.last, lessThan(cruise / 2));

    final resume = speeds.indexWhere((speed) => speed > 0, firstStop);
    final waited = step * (resume - firstStop);
    expect(waited, greaterThanOrEqualTo(const Duration(seconds: 1)));
    final departure = speeds.sublist(resume, resume + 20);
    expect(departure.first, lessThan(cruise / 2));
    expect(departure.last, greaterThan(departure.first));
    expect(
      xs.sublist(resume).any((x) => x > controller.truckHitRect.right),
      isTrue,
      reason: 'the car never drove on past the Fire Truck',
    );
  });

  test('town traffic and walkers stay still while the clock stands still', () {
    final subject = createSubject();
    final controller = subject.controller;
    final before = [for (final h in controller.townHotspots) h.position];
    for (var i = 0; i < 20; i++) {
      controller.tick();
    }
    expect([for (final h in controller.townHotspots) h.position], before);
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

  test('the water nozzle sits on the nozzle tip of the Rive truck art', () {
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

  test('tapping within 130 virtual units extinguishes fire with stream, steam/sparkle, waterSpray audio, and 1.0s replacement spawn', () {
    final subject = createSubject(seed: 3, masterVolume: 0.5);
    final controller = subject.controller;
    final effects = <FireStationEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    final initialCount = controller.activeFires.length;
    final targetFire = controller.activeFires.first;
    final coarseTouch = targetFire.position + const Offset(120, 0);

    controller.handlePointerDown(1, coarseTouch);
    expect(controller.streamTarget, equals(coarseTouch));
    controller.handlePointerUp(1, coarseTouch);
    expect(controller.streamTarget, isNull);

    expect(controller.isSlotActive(targetFire.slotIndex), isFalse);
    expect(controller.activeFires.length, equals(initialCount - 1));
    expect(controller.waveExtinguishedCount, equals(1));
    expect(subject.audio.played.length, equals(1));
    expect(subject.audio.played.first.cue, equals(SoundCue.waterSpray));
    expect(
      subject.audio.played.first.intensity,
      equals(SoundIntensity.standard),
    );
    expect(subject.audio.played.first.volume, closeTo(0.5, 0.001));

    expect(
      effects.map((e) => e.type),
      equals([
        FireStationEffectType.waterStream,
        FireStationEffectType.fireExtinguished,
      ]),
    );
    expect(effects.first.position, equals(controller.nozzlePosition));
    expect(effects.first.targetPosition, equals(coarseTouch));
    expect(effects.last.position, equals(targetFire.position));

    subject.clock.advance(const Duration(milliseconds: 900));
    controller.tick();
    expect(controller.activeFires.length, equals(initialCount - 1));

    subject.clock.advance(const Duration(milliseconds: 100));
    controller.tick();
    expect(controller.activeFires.length, equals(initialCount));
    expect(
      controller.activeFires.map((f) => f.slotIndex).toSet().length,
      equals(initialCount),
    );
  });

  test('tapping empty space sprays water stream and splash burst with waterSpray audio', () {
    final subject = createSubject(seed: 5);
    final controller = subject.controller;
    final effects = <FireStationEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    const emptyPoint = Offset(900, 180);
    final initialFires = controller.activeFires.map((f) => f.slotIndex).toSet();

    controller.handlePointerDown(1, emptyPoint);
    expect(controller.streamTarget, equals(emptyPoint));
    controller.handlePointerUp(1, emptyPoint);
    expect(controller.streamTarget, isNull);

    expect(
      controller.activeFires.map((f) => f.slotIndex).toSet(),
      equals(initialFires),
    );
    expect(controller.waveExtinguishedCount, equals(0));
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

  test('dragging sweeps water stream, extinguishes crossed fires, and rate-limits waterSpray audio to 250ms', () {
    final subject = createSubject(seed: 13);
    final controller = subject.controller;
    final effects = <FireStationEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    final fires = controller.activeFires.toList();
    expect(fires.length, greaterThanOrEqualTo(2));

    controller.handlePointerDown(1, const Offset(600, 220));
    expect(subject.audio.played.length, equals(1));

    subject.clock.advance(const Duration(milliseconds: 100));
    final firstSweep = fires[0].position + const Offset(90, 0);
    controller.handlePointerMove(1, firstSweep);
    expect(controller.streamTarget, equals(firstSweep));
    expect(controller.isSlotActive(fires[0].slotIndex), isFalse);
    expect(subject.audio.played.length, equals(1));

    subject.clock.advance(const Duration(milliseconds: 100));
    controller.handlePointerMove(1, const Offset(800, 250));
    expect(controller.streamTarget, equals(const Offset(800, 250)));
    expect(subject.audio.played.length, equals(1));

    subject.clock.advance(const Duration(milliseconds: 50));
    final lastSweep = fires[1].position + const Offset(-80, 30);
    controller.handlePointerMove(1, lastSweep);
    controller.handlePointerUp(1, lastSweep);
    expect(controller.streamTarget, isNull);
    expect(controller.isSlotActive(fires[1].slotIndex), isFalse);
    expect(subject.audio.played.length, equals(2));
    expect(
      subject.audio.played.every((e) => e.cue == SoundCue.waterSpray),
      isTrue,
    );
    expect(controller.waveExtinguishedCount, equals(2));
    expect(
      effects.map((e) => e.type),
      equals([
        FireStationEffectType.waterStream,
        FireStationEffectType.waterSplash,
        FireStationEffectType.fireExtinguished,
        FireStationEffectType.fireExtinguished,
      ]),
    );
  });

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

  test('extinguishing 5 fires clears remaining fires, runs 1.2s wave celebration, resets count, and spawns fresh wave', () {
    final subject = createSubject(seed: 19);
    final controller = subject.controller;
    final effects = <FireStationEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    for (var i = 0; i < 4; i++) {
      final fire = controller.activeFires.first;
      controller.tapAt(fire.position);
      subject.clock.advance(const Duration(seconds: 1));
      controller.tick();
    }

    expect(controller.waveExtinguishedCount, equals(4));
    expect(controller.isCelebrating, isFalse);
    expect(controller.activeFires, hasLength(2));

    subject.audio.played.clear();
    effects.clear();

    final fifthFire = controller.activeFires.first;
    controller.tapAt(fifthFire.position);

    expect(controller.isCelebrating, isTrue);
    expect(controller.activeFires, isEmpty);
    expect(controller.waveExtinguishedCount, equals(5));
    expect(
      effects.map((e) => e.type),
      contains(FireStationEffectType.waveCelebration),
    );
    expect(
      effects
          .firstWhere((e) => e.type == FireStationEffectType.waveCelebration)
          .subdued,
      isFalse,
    );
    expect(
      subject.audio.played.map((e) => e.cue),
      containsAll([
        SoundCue.waterSpray,
        SoundCue.windDownChime,
        SoundCue.fireStationEntry,
      ]),
    );

    subject.clock.advance(const Duration(milliseconds: 1100));
    controller.tick();
    expect(controller.isCelebrating, isTrue);
    expect(controller.activeFires, isEmpty);

    subject.clock.advance(const Duration(milliseconds: 100));
    controller.tick();
    expect(controller.isCelebrating, isFalse);
    expect(controller.waveExtinguishedCount, equals(0));
    expect(controller.activeFires, hasLength(2));
  });

  test('wave celebration respects Quiet Mode by silencing loudAlert horn and subduing visual burst', () {
    final subject = createSubject(seed: 23, quietMode: true);
    final controller = subject.controller;
    final effects = <FireStationEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    for (var i = 0; i < 4; i++) {
      controller.tapAt(controller.activeFires.first.position);
      subject.clock.advance(const Duration(seconds: 1));
      controller.tick();
    }
    subject.audio.played.clear();
    effects.clear();

    controller.tapAt(controller.activeFires.first.position);

    expect(controller.isCelebrating, isTrue);
    expect(
      subject.audio.played.where(
        (e) => e.intensity == SoundIntensity.loudAlert,
      ),
      isEmpty,
    );
    expect(
      subject.audio.played.map((e) => e.cue),
      contains(SoundCue.windDownChime),
    );
    final celebration = effects.firstWhere(
      (e) => e.type == FireStationEffectType.waveCelebration,
    );
    expect(celebration.subdued, isTrue);
  });

  test('Wind-Down clears active fires, turns taps into alternating yawns/chimes with Zzz, and Wake Up restores fires', () {
    final subject = createSubject(seed: 29);
    final controller = subject.controller;
    final effects = <FireStationEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    controller.tapAt(controller.activeFires.first.position);
    controller.handlePointerDown(2, const Offset(900, 180));
    expect(controller.streamTarget, isNotNull);

    subject.audio.played.clear();
    effects.clear();

    subject.parentSettings.triggerWindDownNow();

    expect(controller.isSleeping, isTrue);
    expect(controller.activeFires, isEmpty);
    expect(controller.streamTarget, isNull);
    controller.handlePointerMove(2, const Offset(950, 200));
    expect(controller.streamTarget, isNull);

    subject.clock.advance(const Duration(seconds: 2));
    controller.tick();
    expect(controller.activeFires, isEmpty);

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

    subject.parentSettings.wakeUp();
    expect(controller.isSleeping, isFalse);
    expect(controller.waveExtinguishedCount, equals(0));
    expect(controller.activeFires, hasLength(2));
  });

  test('starting already in Wind-Down keeps fires hidden until Wake Up', () {
    final subject = createSubject(seed: 31, startSleeping: true);
    final controller = subject.controller;

    expect(controller.isSleeping, isTrue);
    expect(controller.activeFires, isEmpty);

    subject.parentSettings.wakeUp();
    expect(controller.isSleeping, isFalse);
    expect(controller.activeFires, hasLength(2));
  });
}
