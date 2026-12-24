import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/controllers/ambient_soundscape_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/playbox_controller.dart';
import 'package:playbox/ports/ambient_port.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/worlds/world_definition.dart';

class _FakeClock implements Clock {
  @override
  DateTime now() => DateTime(2026, 12, 11, 10);
}

class _RecordingAmbientPort implements AmbientPort {
  final List<String> calls = [];

  @override
  void playAmbient(AmbientBed bed, {required double volume}) =>
      calls.add('play ${bed.name} ${volume.toStringAsFixed(2)}');

  @override
  void setAmbientVolume(double volume) =>
      calls.add('volume ${volume.toStringAsFixed(2)}');

  @override
  void stopAmbient() => calls.add('stop');
}

void main() {
  late ParentSettingsController settings;
  late PlayboxController playbox;
  late _RecordingAmbientPort port;
  late AmbientSoundscapeController soundscape;

  setUp(() {
    settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: _FakeClock(),
    );
    playbox = PlayboxController(
      audio: const SilentAudioPort(),
      parentSettings: settings,
    );
    port = _RecordingAmbientPort();
    soundscape = AmbientSoundscapeController(
      port: port,
      settings: settings,
      playbox: playbox,
    );
  });

  tearDown(() {
    soundscape.dispose();
    playbox.dispose();
    settings.dispose();
  });

  test('stays silent on the Home Hub and in Activities', () {
    expect(port.calls, isEmpty);

    playbox.enterActivity(ActivityId.letterFind);
    expect(port.calls, isEmpty);
  });

  test('each World plays its own bed at 20% of Master Volume', () {
    final expected = {
      WorldId.fireStation: AmbientBed.fireStation,
      WorldId.digSite: AmbientBed.digSite,
      WorldId.airplaneSky: AmbientBed.airplaneSky,
      WorldId.oceanReef: AmbientBed.oceanReef,
      WorldId.slimeLab: AmbientBed.slimeLab,
      WorldId.trainYard: AmbientBed.trainYard,
      WorldId.bugGarden: AmbientBed.bugGarden,
      WorldId.shapeSorter: AmbientBed.shapeSorter,
      WorldId.moveAndGo: AmbientBed.moveAndGo,
      WorldId.colorSort: AmbientBed.shapeSorter,
    };
    for (final entry in expected.entries) {
      port.calls.clear();
      playbox.enterWorld(entry.key);
      expect(port.calls, equals(['play ${entry.value.name} 0.20']));
      playbox.returnToHomeHub();
      expect(port.calls.last, equals('stop'));
    }
  });

  test('Master Volume scales the bed and updates it without restarting', () {
    playbox.enterWorld(WorldId.digSite);
    port.calls.clear();

    settings.setMasterVolume(0.5);

    expect(port.calls, equals(['volume 0.10']));
  });

  test(
    'Quiet Mode and the Parent Corner toggle silence and restore the bed',
    () {
      playbox.enterWorld(WorldId.digSite);
      port.calls.clear();

      settings.setQuietMode(true);
      expect(port.calls, equals(['stop']));

      settings.setQuietMode(false);
      expect(port.calls, equals(['stop', 'play digSite 0.20']));

      port.calls.clear();
      settings.setAmbientSoundscapesEnabled(false);
      expect(port.calls, equals(['stop']));

      settings.setAmbientSoundscapesEnabled(true);
      expect(port.calls, equals(['stop', 'play digSite 0.20']));
    },
  );

  test('entering a World while disabled never starts a bed', () {
    settings.setAmbientSoundscapesEnabled(false);
    port.calls.clear();

    playbox.enterWorld(WorldId.fireStation);

    expect(port.calls, isEmpty);
  });

  test(
    'Wind-Down swaps in the lullaby bed and Wake Up restores the World bed',
    () {
      playbox.enterWorld(WorldId.fireStation);
      port.calls.clear();

      settings.triggerWindDownNow();
      expect(port.calls, equals(['play windDown 0.20']));

      port.calls.clear();
      settings.wakeUp();
      expect(port.calls, equals(['play fireStation 0.20']));
    },
  );

  test('unrelated settings changes do not retrigger playback', () {
    playbox.enterWorld(WorldId.digSite);
    port.calls.clear();

    settings.setQuietMode(false);
    settings.tick();

    expect(port.calls, isEmpty);
  });

  test('dispose stops listening', () {
    soundscape.dispose();
    port.calls.clear();

    playbox.enterWorld(WorldId.digSite);

    expect(port.calls, isEmpty);
    soundscape = AmbientSoundscapeController(
      port: port,
      settings: settings,
      playbox: playbox,
    );
  });
}
