import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/screen_scoped_audio_port.dart';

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
  test('forwards cue, intensity and volume while current', () {
    final delegate = _RecordingAudioPort();
    final port = ScreenScopedAudioPort(
      delegate: delegate,
      isCurrent: () => true,
    );

    port.play(
      SoundCue.digSiteEntry,
      intensity: SoundIntensity.loudAlert,
      volume: 0.4,
    );

    expect(delegate.played, hasLength(1));
    expect(delegate.played.single.cue, equals(SoundCue.digSiteEntry));
    expect(delegate.played.single.intensity, equals(SoundIntensity.loudAlert));
    expect(delegate.played.single.volume, equals(0.4));
  });

  test('drops cues once no longer current and resumes if current again', () {
    final delegate = _RecordingAudioPort();
    var serial = 1;
    final captured = serial;
    final port = ScreenScopedAudioPort(
      delegate: delegate,
      isCurrent: () => captured == serial,
    );

    port.play(SoundCue.digSiteEntry);
    serial = 2;
    port.play(SoundCue.digSiteEntry);
    serial = 1;
    port.play(SoundCue.digSiteEntry);

    expect(delegate.played, hasLength(2));
  });
}
