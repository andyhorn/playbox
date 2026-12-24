import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/playbox_controller.dart';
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

class _FakeAudioPort implements AudioPort {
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
  test('starts in Home Hub with all five Playbox destinations', () {
    final audio = _FakeAudioPort();
    final controller = PlayboxController(audio: audio);

    expect(controller.activeWorld, isNull);
    expect(
      controller.worlds.map((w) => w.id),
      equals([
        WorldId.fireStation,
        WorldId.digSite,
        WorldId.airplaneSky,
        WorldId.oceanReef,
        WorldId.slimeLab,
        WorldId.trainYard,
        WorldId.bugGarden,
        WorldId.shapeSorter,
        WorldId.moveAndGo,
        WorldId.colorSort,
      ]),
    );
    expect(audio.played, isEmpty);
  });

  test('entering a World plays its signature sound and sets activeWorld', () {
    final audio = _FakeAudioPort();
    final controller = PlayboxController(audio: audio);

    controller.enterWorld(WorldId.fireStation);

    expect(controller.activeWorld?.id, equals(WorldId.fireStation));
    expect(audio.played.length, equals(2));
    expect(audio.played.first.cue, equals(SoundCue.fireStationEntry));
    expect(audio.played.first.intensity, equals(SoundIntensity.loudAlert));
    expect(audio.played.last.cue, equals(SoundCue.voiceGreetingFireStation));
    expect(audio.played.last.intensity, equals(SoundIntensity.spokenPrompt));
  });

  test('every World greets the child by name with a spoken prompt', () {
    final greetings = {
      WorldId.fireStation: SoundCue.voiceGreetingFireStation,
      WorldId.digSite: SoundCue.voiceGreetingDigSite,
      WorldId.airplaneSky: SoundCue.voiceGreetingAirplaneSky,
      WorldId.oceanReef: SoundCue.voiceGreetingOceanReef,
      WorldId.slimeLab: SoundCue.voiceGreetingSlimeLab,
      WorldId.trainYard: SoundCue.voiceGreetingTrainYard,
      WorldId.bugGarden: SoundCue.voiceGreetingBugGarden,
      WorldId.shapeSorter: SoundCue.voiceGreetingShapeSorter,
      WorldId.moveAndGo: SoundCue.voiceGreetingMoveAndGo,
      WorldId.colorSort: SoundCue.voiceGreetingColorSort,
    };
    for (final entry in greetings.entries) {
      final audio = _FakeAudioPort();
      final controller = PlayboxController(audio: audio);
      controller.enterWorld(entry.key);
      expect(audio.played.last.cue, equals(entry.value));
      expect(audio.played.last.intensity, equals(SoundIntensity.spokenPrompt));
    }
  });

  test('entering each Phase 2 destination plays its entry cue and returns to Home Hub cleanly', () {
    final audio = _FakeAudioPort();
    final controller = PlayboxController(audio: audio);

    final cases = [
      (WorldId.airplaneSky, 'Airplane Sky', SoundCue.airplaneSkyEntry),
      (WorldId.oceanReef, 'Ocean Reef', SoundCue.oceanReefEntry),
      (WorldId.slimeLab, 'Slime Lab', SoundCue.slimeLabEntry),
      (WorldId.trainYard, 'Train Yard', SoundCue.trainYardEntry),
      (WorldId.bugGarden, 'Bug Garden', SoundCue.bugGardenEntry),
      (WorldId.shapeSorter, 'Shape Sorter', SoundCue.shapeSorterEntry),
      (WorldId.moveAndGo, 'Move & Go', SoundCue.moveAndGoEntry),
      (WorldId.colorSort, 'Color Sort', SoundCue.colorSortEntry),
    ];

    for (final (id, label, expectedCue) in cases) {
      audio.played.clear();
      controller.enterWorld(id);
      expect(controller.activeWorld?.id, equals(id));
      expect(controller.activeWorld?.accessibilityLabel, equals(label));
      expect(audio.played.length, equals(2));
      expect(audio.played.first.cue, equals(expectedCue));
      expect(audio.played.first.intensity, equals(SoundIntensity.standard));

      controller.returnToHomeHub();
      expect(controller.activeWorld, isNull);
    }
  });

  test(
    'entering Dig Site plays backup beep and returnToHomeHub exits World',
    () {
      final audio = _FakeAudioPort();
      final controller = PlayboxController(audio: audio);

      controller.enterWorld(WorldId.digSite);
      expect(controller.activeWorld?.id, equals(WorldId.digSite));
      expect(audio.played.first.cue, equals(SoundCue.digSiteEntry));
      expect(audio.played.first.intensity, equals(SoundIntensity.standard));

      controller.returnToHomeHub();
      expect(controller.activeWorld, isNull);
    },
  );

  test('entering a World during Wind-Down plays a gentle chime instead of entry siren', () {
    final audio = _FakeAudioPort();
    final parentSettings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: _FakeClock(DateTime(2026, 12, 6, 20, 0)),
    );
    parentSettings.triggerWindDownNow();

    final controller = PlayboxController(
      audio: audio,
      parentSettings: parentSettings,
    );

    controller.enterWorld(WorldId.fireStation);

    expect(audio.played.length, equals(1));
    expect(audio.played.first.cue, equals(SoundCue.windDownChime));
    expect(audio.played.first.intensity, equals(SoundIntensity.standard));
    expect(
      audio.played.map((p) => p.intensity),
      isNot(contains(SoundIntensity.spokenPrompt)),
      reason: 'entry greetings are suppressed during Wind-Down',
    );
  });

  test('enterWorld is ignored while a world is active', () {
    final audio = _FakeAudioPort();
    final controller = PlayboxController(audio: audio);
    var notifications = 0;
    controller.enterWorld(WorldId.fireStation);
    controller.addListener(() => notifications++);

    controller.enterWorld(WorldId.digSite);

    expect(controller.activeWorld?.id, equals(WorldId.fireStation));
    expect(audio.played.length, equals(2));
    expect(notifications, equals(0));
  });

  test('routes to Activities via sealed ActiveDestination without breaking World navigation', () {
    final audio = _FakeAudioPort();
    final controller = PlayboxController(audio: audio);

    expect(controller.activeDestination, isNull);
    expect(controller.activeActivity, isNull);
    expect(
      controller.activities.map((a) => a.id),
      equals([
        ActivityId.coloring,
        ActivityId.letterFind,
        ActivityId.numberFind,
        ActivityId.countPlay,
      ]),
    );

    controller.enterActivity(ActivityId.letterFind);
    expect(controller.activeDestination, isA<ActiveActivity>());
    expect(controller.activeActivity?.id, equals(ActivityId.letterFind));
    expect(controller.activeWorld, isNull);
    expect(audio.played.single.cue, equals(SoundCue.activityEntryChime));
    expect(audio.played.single.intensity, equals(SoundIntensity.standard));

    // Ignored while an Activity is active.
    controller.enterWorld(WorldId.fireStation);
    controller.enterActivity(ActivityId.countPlay);
    expect(controller.activeActivity?.id, equals(ActivityId.letterFind));
    expect(audio.played, hasLength(1));

    controller.returnToHomeHub();
    expect(controller.activeDestination, isNull);
    expect(controller.activeActivity, isNull);

    // Entering a World sets ActiveWorld.
    controller.enterWorld(WorldId.digSite);
    expect(controller.activeDestination, isA<ActiveWorld>());
    expect(controller.activeWorld?.id, equals(WorldId.digSite));
    expect(controller.activeActivity, isNull);

    // Entering an Activity is ignored while a World is active.
    controller.enterActivity(ActivityId.numberFind);
    expect(controller.activeWorld?.id, equals(WorldId.digSite));
  });

  test('entering an Activity during Wind-Down plays gentle windDownChime', () {
    final audio = _FakeAudioPort();
    final parentSettings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: _FakeClock(DateTime(2026, 12, 10, 20, 0)),
    );
    parentSettings.triggerWindDownNow();

    final controller = PlayboxController(
      audio: audio,
      parentSettings: parentSettings,
    );

    controller.enterActivity(ActivityId.countPlay);
    expect(controller.activeActivity?.id, equals(ActivityId.countPlay));
    expect(audio.played.single.cue, equals(SoundCue.windDownChime));
    expect(audio.played.single.intensity, equals(SoundIntensity.standard));
  });
}
