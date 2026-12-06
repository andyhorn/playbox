import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/routed_audio_port.dart';
import 'package:playbox/ports/settings_store.dart';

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
  test('RoutedAudioPort scales volume by masterVolume and suppresses loudAlert in Quiet Mode', () {
    final store = InMemorySettingsStore();
    final clock = _FakeClock(DateTime(2026, 12, 6, 19, 0));
    final settings = ParentSettingsController(settings: store, clock: clock);
    final recorder = _RecordingAudioPort();
    final router = RoutedAudioPort(delegate: recorder, settings: settings);

    settings.setMasterVolume(0.5);
    router.play(SoundCue.fireStationEntry, intensity: SoundIntensity.loudAlert);
    router.play(SoundCue.digSiteEntry, intensity: SoundIntensity.standard);

    expect(recorder.played.length, equals(2));
    expect(recorder.played[0].cue, equals(SoundCue.fireStationEntry));
    expect(recorder.played[0].volume, closeTo(0.5, 0.001));
    expect(recorder.played[1].cue, equals(SoundCue.digSiteEntry));
    expect(recorder.played[1].volume, closeTo(0.5, 0.001));

    settings.setQuietMode(true);
    settings.setMasterVolume(0.8);
    router.play(SoundCue.fireStationEntry, intensity: SoundIntensity.loudAlert);
    router.play(SoundCue.windDownChime, intensity: SoundIntensity.standard, volume: 0.5);

    expect(recorder.played.length, equals(3));
    expect(recorder.played.last.cue, equals(SoundCue.windDownChime));
    expect(recorder.played.last.volume, closeTo(0.4, 0.001));
  });
}
