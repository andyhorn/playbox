import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/world_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/routed_audio_port.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/worlds/sandbox_definition.dart';
import 'package:playbox/worlds/world_definition.dart';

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

  test(
    'Fire Truck drags within clamped scene bounds and flashes lights + plays siren (muted in Quiet Mode)',
    () {
      final store = InMemorySettingsStore();
      final clock = _FakeClock(DateTime(2026, 12, 6, 10, 0));
      final parentSettings = ParentSettingsController(
        settings: store,
        clock: clock,
      );
      final rawAudio = _RecordingAudioPort();
      final routedAudio = RoutedAudioPort(
        delegate: rawAudio,
        settings: parentSettings,
      );
      final controller = WorldController(
        definition: WorldRegistry.byId(WorldId.fireStation),
        settings: store,
        parentSettings: parentSettings,
        audio: routedAudio,
        clock: clock,
      );

      final initialTruck = controller.toy(ToyId.fireTruck);
      final halfWidth = initialTruck.definition.size.width / 2;
      final halfHeight = initialTruck.definition.size.height / 2;

      controller.moveToy(ToyId.fireTruck, const Offset(500, 720));
      expect(
        controller.toy(ToyId.fireTruck).position,
        equals(const Offset(500, 720)),
      );

      controller.moveToy(ToyId.fireTruck, const Offset(-200, 2000));
      expect(
        controller.toy(ToyId.fireTruck).position,
        equals(
          Offset(
            halfWidth,
            controller.bounds.height - halfHeight,
          ),
        ),
      );

      controller.tapToy(ToyId.fireTruck);
      expect(controller.toy(ToyId.fireTruck).isReacting, isTrue);
      expect(rawAudio.played.length, equals(1));
      expect(rawAudio.played.first.cue, equals(SoundCue.fireTruckSiren));
      expect(
        rawAudio.played.first.intensity,
        equals(SoundIntensity.loudAlert),
      );

      clock.advance(const Duration(seconds: 3));
      controller.tick();
      expect(controller.toy(ToyId.fireTruck).isReacting, isFalse);

      parentSettings.setQuietMode(true);
      rawAudio.played.clear();

      controller.tapToy(ToyId.fireTruck);
      expect(controller.toy(ToyId.fireTruck).isReacting, isTrue);
      expect(rawAudio.played, isEmpty);
    },
  );

  test(
    'Water Hose sprays and extinguishes Popup Flames on forgiving proximity, then flames respawn after cooldown',
    () {
      final store = InMemorySettingsStore();
      final clock = _FakeClock(DateTime(2026, 12, 6, 10, 0));
      final audio = _RecordingAudioPort();
      final controller = WorldController(
        definition: WorldRegistry.byId(WorldId.fireStation),
        settings: store,
        audio: audio,
        clock: clock,
      );

      final emitted = <WorldEffectEvent>[];
      final sub = controller.effects.listen(emitted.add);
      addTearDown(sub.cancel);

      final flamesBefore = controller.hotspot(HotspotId.popupFlames);
      expect(flamesBefore.isActive, isTrue);

      controller.moveToy(ToyId.waterHose, const Offset(200, 840));
      expect(controller.hotspot(HotspotId.popupFlames).isActive, isTrue);
      expect(audio.played, isEmpty);

      final pairingCenter = flamesBefore.definition.position;
      controller.moveToy(
        ToyId.waterHose,
        pairingCenter + const Offset(-90, 20),
      );

      expect(controller.hotspot(HotspotId.popupFlames).isActive, isFalse);
      expect(audio.played.length, equals(1));
      expect(audio.played.first.cue, equals(SoundCue.waterSpray));
      expect(audio.played.first.intensity, equals(SoundIntensity.standard));
      expect(
        emitted.map((e) => e.type),
        containsAll([
          WorldEffectType.waterSpray,
          WorldEffectType.flamesExtinguished,
        ]),
      );

      clock.advance(const Duration(seconds: 2));
      controller.tick();
      expect(controller.hotspot(HotspotId.popupFlames).isActive, isFalse);

      clock.advance(const Duration(seconds: 3));
      controller.tick();
      expect(controller.hotspot(HotspotId.popupFlames).isActive, isTrue);
    },
  );

  test(
    'Ladder rescues Cat in Tree with happy meow and resets cat after cooldown',
    () {
      final store = InMemorySettingsStore();
      final clock = _FakeClock(DateTime(2026, 12, 6, 10, 0));
      final audio = _RecordingAudioPort();
      final controller = WorldController(
        definition: WorldRegistry.byId(WorldId.fireStation),
        settings: store,
        audio: audio,
        clock: clock,
      );

      final emitted = <WorldEffectEvent>[];
      final sub = controller.effects.listen(emitted.add);
      addTearDown(sub.cancel);

      final catBefore = controller.hotspot(HotspotId.catInTree);
      expect(catBefore.isActive, isTrue);

      controller.tapToy(ToyId.ladder);
      expect(controller.toy(ToyId.ladder).isRaised, isTrue);

      controller.moveToy(
        ToyId.ladder,
        catBefore.definition.position + const Offset(-40, 80),
      );

      expect(controller.hotspot(HotspotId.catInTree).isActive, isFalse);
      expect(audio.played.last.cue, equals(SoundCue.catMeow));
      expect(audio.played.last.intensity, equals(SoundIntensity.standard));
      expect(
        emitted.map((e) => e.type),
        contains(WorldEffectType.catRescue),
      );

      clock.advance(const Duration(seconds: 2));
      controller.tick();
      expect(controller.hotspot(HotspotId.catInTree).isActive, isFalse);

      clock.advance(const Duration(seconds: 3));
      controller.tick();
      expect(controller.hotspot(HotspotId.catInTree).isActive, isTrue);
    },
  );

  test(
    'Tapping Fire Hydrant triggers bounce reaction and playful water splash',
    () {
      final store = InMemorySettingsStore();
      final clock = _FakeClock(DateTime(2026, 12, 6, 10, 0));
      final audio = _RecordingAudioPort();
      final controller = WorldController(
        definition: WorldRegistry.byId(WorldId.fireStation),
        settings: store,
        audio: audio,
        clock: clock,
      );

      final emitted = <WorldEffectEvent>[];
      final sub = controller.effects.listen(emitted.add);
      addTearDown(sub.cancel);

      controller.tapHotspot(HotspotId.fireHydrant);

      expect(controller.hotspot(HotspotId.fireHydrant).isReacting, isTrue);
      expect(audio.played.length, equals(1));
      expect(audio.played.first.cue, equals(SoundCue.hydrantSplash));
      expect(audio.played.first.intensity, equals(SoundIntensity.standard));
      expect(
        emitted.map((e) => e.type),
        contains(WorldEffectType.hydrantSplash),
      );

      clock.advance(const Duration(seconds: 2));
      controller.tick();
      expect(controller.hotspot(HotspotId.fireHydrant).isReacting, isFalse);
    },
  );

  test(
    'During Wind-Down, tapping or dragging Toys triggers gentle sleepy feedback instead of sirens or rescues',
    () {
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
        clock: clock,
      );

      final emitted = <WorldEffectEvent>[];
      final sub = controller.effects.listen(emitted.add);
      addTearDown(sub.cancel);

      parentSettings.triggerWindDownNow();
      expect(controller.isSleeping, isTrue);

      controller.tapToy(ToyId.fireTruck);
      expect(controller.toy(ToyId.fireTruck).isReacting, isFalse);
      expect(audio.played.length, equals(1));
      expect(audio.played.first.cue, equals(SoundCue.windDownYawn));
      expect(emitted.last.type, equals(WorldEffectType.sleepyZzz));

      final flamesPos = controller.hotspot(HotspotId.popupFlames).definition.position;
      controller.moveToy(ToyId.waterHose, flamesPos);
      expect(controller.hotspot(HotspotId.popupFlames).isActive, isTrue);
      expect(audio.played.length, equals(2));
      expect(audio.played.last.cue, equals(SoundCue.windDownChime));
      expect(emitted.last.type, equals(WorldEffectType.sleepyZzz));

      clock.advance(const Duration(milliseconds: 200));
      controller.moveToy(ToyId.waterHose, flamesPos + const Offset(10, 0));
      expect(audio.played.length, equals(2));

      clock.advance(const Duration(seconds: 2));
      final catPos = controller.hotspot(HotspotId.catInTree).definition.position;
      controller.moveToy(ToyId.ladder, catPos);
      expect(controller.hotspot(HotspotId.catInTree).isActive, isTrue);
      expect(audio.played.length, equals(3));
      expect(audio.played.last.cue, equals(SoundCue.windDownYawn));
    },
  );
}
