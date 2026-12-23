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

  test('starts in chugging phase with four spots and three peeking animals', () {
    expect(controller.phase, equals(TrainYardPhase.chugging));
    expect(controller.spots, hasLength(4));
    expect(
      controller.spots.map((s) => s.kind),
      equals(TrainSpotKind.values),
    );
    expect(
      controller.spots.where((s) => s.isOccupied),
      hasLength(TrainYardTuning.activeHiddenCount),
    );
    expect(controller.coupledCars, isEmpty);
    expect(controller.passengersBoarded, equals(0));
    expect(
      controller.roundTarget,
      inInclusiveRange(
        TrainYardTuning.smallestRoundTarget,
        TrainYardTuning.largestRoundTarget,
      ),
    );
    expect(controller.engineFacingRight, isTrue);
  });

  test('engine loops around the track, flipping direction and puffing steam', () {
    final startDistance = controller.engineDistance;
    expect(controller.engineFacingRight, isTrue);

    // Advance onto the right curve -> tilts slightly downward and emits steam.
    for (var i = 0; i < 40; i++) {
      controller.tick(0.1);
    }
    expect(controller.engineDistance, greaterThan(startDistance));
    expect(controller.steamPuffs, isNotEmpty);

    // Advance until the bottom straight -> engine faces left.
    var sawLeftFacing = false;
    var sawCurveTilt = false;
    for (var i = 0; i < 120; i++) {
      controller.tick(0.1);
      if (!controller.engineFacingRight) sawLeftFacing = true;
      if (controller.engineTiltAngle.abs() > 0.05) sawCurveTilt = true;
    }
    expect(sawLeftFacing, isTrue);
    expect(sawCurveTilt, isTrue);
  });

  test('tapping the steam engine blows whistle, bounces, puffs steam, and boosts speed', () {
    final events = <TrainYardEffectEvent>[];
    controller.effects.listen(events.add);

    final baseSpeed = controller.currentTrainSpeed;
    audio.played.clear();

    controller.handlePointerDown(1, controller.enginePosition);
    controller.handlePointerEnd(1);

    expect(audio.played.map((c) => c.cue), contains(SoundCue.trainWhistle));
    expect(controller.isBoosted, isTrue);
    expect(controller.engineBounceTimer, greaterThan(0));
    expect(controller.currentTrainSpeed, greaterThan(baseSpeed));
    expect(controller.steamPuffs.length, greaterThanOrEqualTo(4));
    expect(
      events.map((e) => e.type),
      contains(TrainYardEffectType.engineWhistle),
    );

    // Boost expires after speedBoostSeconds.
    controller.tick(TrainYardTuning.speedBoostSeconds + 0.1);
    expect(controller.isBoosted, isFalse);
  });

  test('tapping an occupied hiding spot boards the animal onto a coupled car', () {
    final events = <TrainYardEffectEvent>[];
    controller.effects.listen(events.add);

    // Force the station spot to be occupied so we also check trainBell cue.
    final station = controller.spots.firstWhere(
      (s) => s.kind == TrainSpotKind.station,
    );
    station.hiddenAnimal = TrainAnimalKind.puppy;
    audio.played.clear();

    controller.handlePointerDown(1, station.position);
    controller.handlePointerEnd(1);

    expect(controller.passengersBoarded, equals(1));
    expect(controller.coupledCars, hasLength(1));
    expect(controller.coupledCars.first.animal, equals(TrainAnimalKind.puppy));
    expect(
      audio.played.map((c) => c.cue),
      containsAll([SoundCue.trainAnimalHop, SoundCue.trainBell]),
    );
    expect(
      events.map((e) => e.type),
      contains(TrainYardEffectType.animalBoarded),
    );

    // Non-station occupied spot plays trainAnimalHop + trainChug.
    final barn = controller.spots.firstWhere(
      (s) => s.kind == TrainSpotKind.barn,
    );
    barn.hiddenAnimal = TrainAnimalKind.bear;
    audio.played.clear();

    controller.handlePointerDown(2, barn.position);
    controller.handlePointerEnd(2);

    expect(controller.passengersBoarded, equals(2));
    expect(controller.coupledCars, hasLength(2));
    expect(
      audio.played.map((c) => c.cue),
      containsAll([SoundCue.trainAnimalHop, SoundCue.trainChug]),
    );
  });

  test('tapping a coupled train car makes it hop with trainAnimalHop', () {
    final events = <TrainYardEffectEvent>[];
    controller.effects.listen(events.add);

    final occupied = controller.spots.firstWhere((s) => s.isOccupied);
    controller.handlePointerDown(1, occupied.position);
    controller.handlePointerEnd(1);
    expect(controller.coupledCars, hasLength(1));

    // Wait for boarding hop to settle, then tap the coupled car directly.
    controller.tick(TrainYardTuning.boardingHopSeconds + 0.1);
    final carPos = controller.sampleForCar(0).position;
    audio.played.clear();
    events.clear();

    controller.handlePointerDown(2, carPos);
    controller.handlePointerEnd(2);

    expect(controller.coupledCars.first.hopCount, equals(1));
    expect(controller.coupledCars.first.hopTimer, greaterThan(0));
    expect(audio.played.map((c) => c.cue), contains(SoundCue.trainAnimalHop));
    expect(events.map((e) => e.type), contains(TrainYardEffectType.carHop));
  });

  test('tapping an empty hiding spot rustles or rings it without a dead tap', () {
    final tunnel = controller.spots.firstWhere(
      (s) => s.kind == TrainSpotKind.tunnel,
    );
    tunnel.hiddenAnimal = null;
    audio.played.clear();

    controller.handlePointerDown(1, tunnel.position);
    controller.handlePointerEnd(1);

    expect(tunnel.bounceTimer, greaterThan(0));
    expect(audio.played.map((c) => c.cue), contains(SoundCue.trainBell));
    expect(controller.steamPuffs, isNotEmpty);

    final bush = controller.spots.firstWhere(
      (s) => s.kind == TrainSpotKind.bush,
    );
    bush.hiddenAnimal = null;
    audio.played.clear();

    controller.handlePointerDown(2, bush.position);
    controller.handlePointerEnd(2);

    expect(audio.played.map((c) => c.cue), contains(SoundCue.trainChug));
  });

  test('tapping open meadow spawns a puff cloud and respects chug cooldown', () {
    const meadowCenter = Offset(683, 555);
    audio.played.clear();

    controller.handlePointerDown(1, meadowCenter);
    controller.handlePointerEnd(1);

    expect(controller.steamPuffs, isNotEmpty);
    expect(audio.played.map((c) => c.cue), equals([SoundCue.trainChug]));

    // Immediate second tap spawns another puff while throttling audio.
    controller.handlePointerDown(2, meadowCenter.translate(40, 0));
    controller.handlePointerEnd(2);
    expect(audio.played, hasLength(1));

    // After cooldown elapses, audio plays again.
    clock.advance(TrainYardTuning.meadowChugCooldown);
    controller.handlePointerDown(3, meadowCenter.translate(-40, 0));
    controller.handlePointerEnd(3);
    expect(audio.played, hasLength(2));
  });

  test('boarding roundTarget animals starts Whistle Parade then begins a fresh round', () {
    final target = controller.roundTarget;
    for (var i = 0; i < target; i++) {
      final spot = controller.spots.firstWhere((s) => s.isOccupied);
      controller.handlePointerDown(10 + i, spot.position);
      controller.handlePointerEnd(10 + i);
    }

    expect(controller.phase, equals(TrainYardPhase.parade));
    expect(controller.completedRounds, equals(1));
    expect(controller.coupledCars, hasLength(target));
    expect(
      controller.currentTrainSpeed,
      greaterThan(TrainYardTuning.baseTrainSpeed),
    );
    expect(
      audio.played.map((c) => c.cue),
      containsAll([SoundCue.trainWhistle, SoundCue.celebrationFanfare]),
    );

    // Advance past the full parade duration.
    for (var i = 0; i < 42; i++) {
      controller.tick(0.1);
    }

    expect(controller.phase, equals(TrainYardPhase.chugging));
    expect(controller.passengersBoarded, equals(0));
    expect(controller.coupledCars, isEmpty);
    expect(
      controller.spots.where((s) => s.isOccupied),
      hasLength(TrainYardTuning.activeHiddenCount),
    );
  });

  test('Quiet Mode suppresses celebrationFanfare during Parade but keeps whistle', () {
    settings.setQuietMode(true);
    audio.played.clear();

    final target = controller.roundTarget;
    for (var i = 0; i < target; i++) {
      final spot = controller.spots.firstWhere((s) => s.isOccupied);
      controller.handlePointerDown(20 + i, spot.position);
      controller.handlePointerEnd(20 + i);
    }

    expect(controller.phase, equals(TrainYardPhase.parade));
    expect(
      audio.played.map((c) => c.cue),
      isNot(contains(SoundCue.celebrationFanfare)),
    );
    expect(audio.played.map((c) => c.cue), contains(SoundCue.trainWhistle));
  });

  test('Wind-Down parks the train, clears peeking animals, and emits sleepy cues on tap', () {
    final events = <TrainYardEffectEvent>[];
    controller.effects.listen(events.add);

    settings.triggerWindDownNow();

    expect(controller.isSleeping, isTrue);
    expect(controller.currentTrainSpeed, equals(0));
    expect(controller.spots.every((s) => !s.isOccupied), isTrue);
    expect(controller.coupledCars, isEmpty);
    expect(controller.steamPuffs, isEmpty);

    final parkedDistance = controller.engineDistance;
    controller.tick(0.5);
    expect(controller.engineDistance, equals(parkedDistance));

    audio.played.clear();
    events.clear();

    controller.handlePointerDown(1, const Offset(683, 555));
    controller.handlePointerDown(2, const Offset(683, 555));

    expect(
      audio.played.map((c) => c.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
    expect(
      events.map((e) => e.type),
      equals([TrainYardEffectType.sleepyZzz, TrainYardEffectType.sleepyZzz]),
    );
  });
}
