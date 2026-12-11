import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/construction_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/routed_audio_port.dart';
import 'package:playbox/ports/settings_store.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }

  @override
  DateTime now() => _now;
}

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

({
  ConstructionController controller,
  _RecordingAudioPort audio,
  _FakeClock clock,
  ParentSettingsController parentSettings,
}) _createHarness({DateTime? now}) {
  final clock = _FakeClock(now ?? DateTime(2026, 12, 7, 10, 0));
  final audio = _RecordingAudioPort();
  final parentSettings = ParentSettingsController(
    settings: InMemorySettingsStore(),
    clock: clock,
  );
  final controller = ConstructionController(
    audio: audio,
    clock: clock,
    parentSettings: parentSettings,
  );
  addTearDown(() {
    controller.dispose();
    parentSettings.dispose();
  });
  return (
    controller: controller,
    audio: audio,
    clock: clock,
    parentSettings: parentSettings,
  );
}

void main() {
  test('starts with Excavator centered, facing right, and two active dirt mounds', () {
    final harness = _createHarness();
    final controller = harness.controller;

    expect(controller.viewportSize, equals(const Size(1366, 1024)));
    expect(controller.activeVehicle, equals(ConstructionVehicle.excavator));
    expect(controller.vehicleX, equals(683.0));
    expect(controller.facingRight, isTrue);
    expect(controller.facingLeft, isFalse);
    expect(controller.isDriving, isFalse);
    expect(controller.isDumpTruckLoaded, isFalse);
    expect(controller.craneStackHeight, equals(0));
    expect(controller.craneStackPosition, isNull);
    expect(controller.isSleeping, isFalse);
    expect(controller.dirtMounds.length, equals(2));
    expect(controller.dirtMounds.every((m) => m.isActive), isTrue);
  });

  test('switching vehicles updates active vehicle and plays welcoming audio', () {
    final harness = _createHarness();
    final controller = harness.controller;
    var notifications = 0;
    controller.addListener(() => notifications++);

    controller.selectVehicle(ConstructionVehicle.dumpTruck);
    expect(controller.activeVehicle, equals(ConstructionVehicle.dumpTruck));
    expect(harness.audio.played.length, equals(1));
    expect(harness.audio.played.last.cue, equals(SoundCue.digSiteEntry));
    expect(notifications, equals(1));

    controller.selectVehicle(ConstructionVehicle.dumpTruck);
    expect(harness.audio.played.length, equals(1));
    expect(notifications, equals(1));

    controller.selectVehicle(ConstructionVehicle.crane);
    expect(controller.activeVehicle, equals(ConstructionVehicle.crane));
    expect(harness.audio.played.length, equals(2));
    expect(harness.audio.played.last.cue, equals(SoundCue.digSiteEntry));
  });

  test('holding left or right drives smoothly, flips facing, clamps bounds, and stops on release', () {
    final harness = _createHarness();
    final controller = harness.controller;

    controller.setDriving(DriveDirection.left, active: true);
    expect(controller.isDriving, isTrue);
    expect(controller.facingLeft, isTrue);
    expect(controller.facingRight, isFalse);

    controller.update(0.5);
    final movedLeftX = controller.vehicleX;
    expect(movedLeftX, lessThan(683.0));

    controller.update(5.0);
    expect(controller.vehicleX, equals(ConstructionController.minVehicleX));

    controller.setDriving(DriveDirection.left, active: false);
    expect(controller.isDriving, isFalse);
    controller.update(0.5);
    expect(controller.vehicleX, equals(ConstructionController.minVehicleX));

    controller.setDriving(DriveDirection.right, active: true);
    expect(controller.facingRight, isTrue);
    expect(controller.facingLeft, isFalse);
    controller.update(0.5);
    expect(controller.vehicleX, greaterThan(ConstructionController.minVehicleX));

    controller.update(10.0);
    expect(controller.vehicleX, equals(ConstructionController.maxVehicleX));

    controller.setDriving(DriveDirection.left, active: true);
    expect(controller.isDriving, isFalse);
    final pausedX = controller.vehicleX;
    controller.update(0.5);
    expect(controller.vehicleX, equals(pausedX));

    controller.setDriving(DriveDirection.right, active: false);
    expect(controller.isDriving, isTrue);
    expect(controller.facingLeft, isTrue);
    controller.update(0.5);
    expect(controller.vehicleX, lessThan(pausedX));
  });

  test('Excavator scoops anywhere and flattens nearby dirt mound Hotspot before regrowing after 3s', () {
    final harness = _createHarness();
    final controller = harness.controller;
    final events = <ConstructionEffectEvent>[];
    final sub = controller.effects.listen(events.add);
    addTearDown(sub.cancel);

    controller.triggerAction();
    expect(controller.isReacting, isTrue);
    expect(harness.audio.played.last.cue, equals(SoundCue.excavatorScoop));
    expect(events.last.type, equals(ConstructionEffectType.excavatorScoop));
    expect(events.last.position.dx, greaterThan(controller.vehicleX));
    expect(controller.dirtMounds.every((m) => m.isActive), isTrue);

    harness.clock.advance(const Duration(seconds: 1));
    controller.tick();
    expect(controller.isReacting, isFalse);

    controller.setDriving(DriveDirection.left, active: true);
    controller.update(0.9);
    controller.setDriving(DriveDirection.left, active: false);
    expect(
      (controller.vehicleX - controller.dirtMounds[0].position.dx).abs(),
      lessThanOrEqualTo(ConstructionController.moundScoopRange),
    );

    controller.triggerAction();
    expect(harness.audio.played.last.cue, equals(SoundCue.excavatorScoop));
    expect(events.last.type, equals(ConstructionEffectType.excavatorMoundBurst));
    expect(events.last.position, equals(controller.dirtMounds[0].position));
    expect(controller.dirtMounds[0].isActive, isFalse);
    expect(controller.dirtMounds[1].isActive, isTrue);

    controller.triggerAction();
    expect(events.last.type, equals(ConstructionEffectType.excavatorScoop));
    expect(events.last.position.dx, lessThan(controller.vehicleX));

    harness.clock.advance(const Duration(seconds: 2));
    controller.tick();
    expect(controller.dirtMounds[0].isActive, isFalse);

    harness.clock.advance(const Duration(seconds: 1));
    controller.tick();
    expect(controller.dirtMounds[0].isActive, isTrue);
  });

  test('Dump Truck alternates load and dump on each Action press', () {
    final harness = _createHarness();
    final controller = harness.controller;
    final events = <ConstructionEffectEvent>[];
    final sub = controller.effects.listen(events.add);
    addTearDown(sub.cancel);

    controller.selectVehicle(ConstructionVehicle.dumpTruck);
    expect(controller.isDumpTruckLoaded, isFalse);

    controller.triggerAction();
    expect(controller.isDumpTruckLoaded, isTrue);
    expect(controller.isReacting, isTrue);
    expect(harness.audio.played.last.cue, equals(SoundCue.dumpTruckLoad));
    expect(events.last.type, equals(ConstructionEffectType.dumpTruckLoad));

    controller.triggerAction();
    expect(controller.isDumpTruckLoaded, isFalse);
    expect(controller.isReacting, isTrue);
    expect(harness.audio.played.last.cue, equals(SoundCue.dumpTruckRumble));
    expect(events.last.type, equals(ConstructionEffectType.dumpTruckDump));
  });

  test('Crane stacks blocks 1..4 beneath hook, smashes at 4 or on stack tap, and resets on vehicle switch', () {
    final harness = _createHarness();
    final controller = harness.controller;
    final events = <ConstructionEffectEvent>[];
    final sub = controller.effects.listen(events.add);
    addTearDown(sub.cancel);

    controller.selectVehicle(ConstructionVehicle.crane);
    final initialDropX = controller.craneHookX;

    for (var height = 1; height <= 4; height++) {
      controller.triggerAction();
      expect(controller.craneStackHeight, equals(height));
      expect(controller.craneStackPosition?.dx, equals(initialDropX));
      expect(harness.audio.played.last.cue, equals(SoundCue.craneStack));
      expect(events.last.type, equals(ConstructionEffectType.craneStack));
    }

    controller.triggerAction();
    expect(controller.craneStackHeight, equals(0));
    expect(controller.craneStackPosition, isNull);
    expect(harness.audio.played.last.cue, equals(SoundCue.blockKnock));
    expect(events.last.type, equals(ConstructionEffectType.craneSmash));
    expect(events.last.count, equals(4));

    controller.setDriving(DriveDirection.left, active: true);
    controller.update(0.6);
    controller.setDriving(DriveDirection.left, active: false);
    final movedDropX = controller.craneHookX;
    expect(movedDropX, isNot(equals(initialDropX)));

    controller.triggerAction();
    expect(controller.craneStackHeight, equals(1));
    expect(controller.craneStackPosition?.dx, equals(movedDropX));

    controller.triggerAction();
    expect(controller.craneStackHeight, equals(2));

    controller.tapCraneStack();
    expect(controller.craneStackHeight, equals(0));
    expect(controller.craneStackPosition, isNull);
    expect(harness.audio.played.last.cue, equals(SoundCue.blockKnock));
    expect(events.last.type, equals(ConstructionEffectType.craneSmash));
    expect(events.last.count, equals(2));

    controller.triggerAction();
    expect(controller.craneStackHeight, equals(1));
    controller.selectVehicle(ConstructionVehicle.excavator);
    expect(controller.craneStackHeight, equals(0));
    expect(controller.craneStackPosition, isNull);
  });

  test('tapping the active vehicle directly triggers its signature action', () {
    final harness = _createHarness();
    final controller = harness.controller;

    controller.tapVehicle();
    expect(harness.audio.played.last.cue, equals(SoundCue.excavatorScoop));

    controller.selectVehicle(ConstructionVehicle.dumpTruck);
    controller.tapVehicle();
    expect(controller.isDumpTruckLoaded, isTrue);
    expect(harness.audio.played.last.cue, equals(SoundCue.dumpTruckLoad));

    controller.selectVehicle(ConstructionVehicle.crane);
    controller.tapVehicle();
    expect(controller.craneStackHeight, equals(1));
    expect(harness.audio.played.last.cue, equals(SoundCue.craneStack));
  });

  test('Wind-Down stops driving, turns taps into alternating yawn/chime + sleepyZzz, and Wake Up restores play', () {
    final harness = _createHarness();
    final controller = harness.controller;
    final events = <ConstructionEffectEvent>[];
    final sub = controller.effects.listen(events.add);
    addTearDown(sub.cancel);

    controller.setDriving(DriveDirection.right, active: true);
    expect(controller.isDriving, isTrue);

    var notifications = 0;
    controller.addListener(() => notifications++);

    harness.parentSettings.triggerWindDownNow();
    expect(controller.isSleeping, isTrue);
    expect(controller.isDriving, isFalse);
    expect(notifications, greaterThan(0));

    final sleepingX = controller.vehicleX;
    controller.setDriving(DriveDirection.left, active: true);
    controller.update(0.5);
    expect(controller.vehicleX, equals(sleepingX));

    controller.selectVehicle(ConstructionVehicle.dumpTruck);
    expect(controller.activeVehicle, equals(ConstructionVehicle.excavator));

    harness.audio.played.clear();
    events.clear();

    controller.interactDuringSleep(position: const Offset(400, 300));
    controller.tapVehicle();
    controller.tapCraneStack();
    expect(
      harness.audio.played.map((e) => e.cue),
      equals([
        SoundCue.windDownYawn,
        SoundCue.windDownChime,
        SoundCue.windDownYawn,
      ]),
    );
    expect(events.length, equals(3));
    expect(
      events.every((e) => e.type == ConstructionEffectType.sleepyZzz),
      isTrue,
    );
    expect(events.first.position, equals(const Offset(400, 300)));

    harness.parentSettings.wakeUp();
    expect(controller.isSleeping, isFalse);

    controller.setDriving(DriveDirection.right, active: true);
    controller.update(0.5);
    expect(controller.vehicleX, greaterThan(sleepingX));
  });

  test('sleep interaction is ignored while awake and Quiet Mode scales Dig Site cues via RoutedAudioPort', () {
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final delegate = _RecordingAudioPort();
    final parentSettings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    parentSettings.setQuietMode(true);
    parentSettings.setMasterVolume(0.4);
    final routedAudio = RoutedAudioPort(
      delegate: delegate,
      settings: parentSettings,
    );
    final controller = ConstructionController(
      audio: routedAudio,
      clock: clock,
      parentSettings: parentSettings,
    );
    addTearDown(() {
      controller.dispose();
      parentSettings.dispose();
    });

    controller.interactDuringSleep();
    expect(delegate.played, isEmpty);

    controller.triggerAction();
    expect(delegate.played.length, equals(1));
    expect(delegate.played.single.cue, equals(SoundCue.excavatorScoop));
    expect(delegate.played.single.volume, closeTo(0.26, 0.001));
  });
}
