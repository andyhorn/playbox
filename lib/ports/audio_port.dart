/// Intensity category for sound effects so Quiet Mode can filter loud alerts.
enum SoundIntensity {
  standard,
  loudAlert,
}

/// Sound cues routed through [AudioPort].
enum SoundCue {
  fireStationEntry,
  digSiteEntry,
}

/// Edge port for playing bundled offline sound effects.
abstract interface class AudioPort {
  /// Plays [cue] tagged with [intensity].
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
  });
}

/// Default no-op [AudioPort] used until bundled audio playback is wired.
class SilentAudioPort implements AudioPort {
  const SilentAudioPort();

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
  }) {}
}
