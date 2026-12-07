import 'package:playbox/ports/audio_port.dart';

/// [AudioPort] that forwards to [delegate] only while [isCurrent] is true.
///
/// Silences a screen that is still animating out after navigation.
class ScreenScopedAudioPort implements AudioPort {
  /// Creates a port that drops cues once [isCurrent] returns false.
  const ScreenScopedAudioPort({
    required this.delegate,
    required this.isCurrent,
  });

  /// Port that receives cues while the screen is current.
  final AudioPort delegate;

  /// Whether the owning screen is still the one the child is playing in.
  final bool Function() isCurrent;

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {
    if (!isCurrent()) return;
    delegate.play(cue, intensity: intensity, volume: volume);
  }
}
