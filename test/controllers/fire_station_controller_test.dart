import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/controllers/fire_station_hotspots.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/routed_audio_port.dart';
import 'package:playbox/ports/settings_store.dart';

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
}
