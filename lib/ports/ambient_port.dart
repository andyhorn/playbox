/// Looping ambient soundscape beds, one per destination plus the Wind-Down lullaby.
enum AmbientBed {
  /// Soft neighborhood breeze and distant birds for the Fire Station.
  fireStation,

  /// Warm outdoor breeze for the Dig Site.
  digSite,

  /// Airy sky wind with a soft chime pad for Airplane Sky.
  airplaneSky,

  /// Gentle underwater ocean swell and soft shimmer for Ocean Reef.
  oceanReef,

  /// Cozy sunny craft-room hum with soft playful chimes for Slime Lab.
  slimeLab,

  /// Gentle sunny countryside breeze and distant rhythm for Train Yard.
  trainYard,

  /// Warm sunny garden meadow breeze and soft chirps for Bug Garden.
  bugGarden,

  /// Cozy quiet playroom tone for Shape Sorter.
  shapeSorter,

  /// Gentle forest breeze and soft town hum for Move & Go.
  moveAndGo,

  /// Slow lullaby music-box bed played during Wind-Down.
  windDown,
}

/// Edge port for the looping ambient bed that plays under a destination.
///
/// Only one bed plays at a time; starting another cross-fades into it.
abstract interface class AmbientPort {
  /// Starts [bed] at [volume] (`0.0–1.0`), cross-fading from any current bed.
  void playAmbient(AmbientBed bed, {required double volume});

  /// Ramps the current bed to [volume] (`0.0–1.0`) without restarting it.
  void setAmbientVolume(double volume);

  /// Fades out and stops the current bed, if any.
  void stopAmbient();
}

/// Default no-op [AmbientPort] for hosts without native audio.
class SilentAmbientPort implements AmbientPort {
  /// Creates a no-op [AmbientPort].
  const SilentAmbientPort();

  @override
  void playAmbient(AmbientBed bed, {required double volume}) {}

  @override
  void setAmbientVolume(double volume) {}

  @override
  void stopAmbient() {}
}
