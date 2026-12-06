/// Intensity category for sound effects so Quiet Mode can filter loud alerts.
enum SoundIntensity {
  standard,
  loudAlert,
}

/// Sound cues routed through [AudioPort].
enum SoundCue {
  fireStationEntry,
  digSiteEntry,
  windDownYawn,
  windDownChime,
  fireTruckSiren,
  waterSpray,
  catMeow,
  hydrantSplash,
  excavatorScoop,
  dumpTruckLoad,
  dumpTruckRumble,
  craneStack,
  blockKnock,
  trafficConeBeep,
}

/// Edge port for playing bundled offline sound effects.
abstract interface class AudioPort {
  /// Plays [cue] tagged with [intensity] scaled by [volume] (`0.0–1.0`).
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  });
}

/// Default no-op [AudioPort] used until bundled audio playback is wired.
class SilentAudioPort implements AudioPort {
  const SilentAudioPort();

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {}
}
