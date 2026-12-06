import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/world_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/worlds/world_definition.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);

  final DateTime _now;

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

void main() {
  test('WorldController exposes World definition and virtual landscape viewport', () {
    final definition = WorldRegistry.byId(WorldId.fireStation);
    final settings = InMemorySettingsStore();
    final controller = WorldController(
      definition: definition,
      settings: settings,
    );

    expect(controller.definition.id, equals(WorldId.fireStation));
    expect(controller.viewportSize, equals(const Size(1366, 1024)));
    expect(
      controller.bounds,
      equals(const Rect.fromLTWH(0, 0, 1366, 1024)),
    );
  });

  test('InMemorySettingsStore persists typed key-value entries', () {
    final store = InMemorySettingsStore();

    expect(store.getDouble('volume'), isNull);
    expect(store.getBool('flag'), isNull);
    expect(store.getInt('count'), isNull);
    expect(store.getString('label'), isNull);

    store.setDouble('volume', 0.75);
    store.setBool('flag', true);
    store.setInt('count', 123456789);
    store.setString('label', '2026-12-06');

    expect(store.getDouble('volume'), equals(0.75));
    expect(store.getBool('flag'), isTrue);
    expect(store.getInt('count'), equals(123456789));
    expect(store.getString('label'), equals('2026-12-06'));
  });

  test('WorldController reflects Wind-Down sleep state and plays soft yawns/chimes', () {
    final store = InMemorySettingsStore();
    final clock = _FakeClock(DateTime(2026, 12, 6, 20, 0));
    final parentSettings = ParentSettingsController(
      settings: store,
      clock: clock,
    );
    final audio = _RecordingAudioPort();
    final controller = WorldController(
      definition: WorldRegistry.byId(WorldId.fireStation),
      settings: store,
      parentSettings: parentSettings,
      audio: audio,
    );

    expect(controller.isSleeping, isFalse);

    controller.interactDuringSleep();
    expect(audio.played, isEmpty);

    var notifications = 0;
    controller.addListener(() => notifications++);

    parentSettings.startWindDown(const Duration(minutes: 10));
    parentSettings.tick();
    expect(notifications, equals(0));

    parentSettings.triggerWindDownNow();
    expect(controller.isSleeping, isTrue);
    expect(notifications, equals(1));

    controller.interactDuringSleep();
    controller.interactDuringSleep();

    expect(audio.played.length, equals(2));
    expect(
      audio.played.map((e) => e.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
    expect(
      audio.played.every((e) => e.intensity == SoundIntensity.standard),
      isTrue,
    );

    parentSettings.wakeUp();
    expect(controller.isSleeping, isFalse);
  });
}
