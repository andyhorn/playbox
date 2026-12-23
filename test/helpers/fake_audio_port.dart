import 'package:playbox/ports/audio_port.dart';

/// Recording [AudioPort] fake for unit and widget tests.
class FakeAudioPort implements AudioPort {
  /// Recorded sound cue calls in playback order.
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
