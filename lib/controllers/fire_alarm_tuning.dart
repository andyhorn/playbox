/// Starting values for the Fire Station Alarm, none of them tuned with the child.
abstract final class FireAlarmTuning {
  /// Most fires burning on screen at once.
  static const int maxConcurrentFires = 3;

  /// Touches a big fire takes before it is out.
  static const int bigFireTouches = 4;

  /// Sprite scale of a big fire at full size.
  static const double bigFireScale = 1.6;

  /// Reach of a big fire in stage units.
  static const double bigFireHitRadius = 190;

  /// Share of its starting size a big fire loses with each touch.
  static const double bigFireShrinkPerTouch = 0.1;

  /// Reach of a normal fire in stage units.
  static const double fireHitRadius = 130;

  /// Shortest wait before a replacement fire appears.
  static const Duration replacementDelayMin = Duration(milliseconds: 600);

  /// Longest wait before a replacement fire appears.
  static const Duration replacementDelayMax = Duration(milliseconds: 1800);

  /// How far a finger must slide from where it landed before it counts as a
  /// drag, in stage units.
  static const double dragSlop = 24;

  /// Shortest gap between two siren cues.
  static const Duration sirenGuard = Duration(milliseconds: 2200);

  /// Shortest gap between two spray cues.
  static const Duration sprayAudioInterval = Duration(milliseconds: 250);

  /// Pins on the map at any time.
  static const int mapPinCount = 3;

  /// Chance a new pin is small.
  static const double pinSmallChance = 0.4;

  /// Chance a new pin is medium; the rest are big.
  static const double pinMediumChance = 0.4;

  /// Fires in a small alarm.
  static const int smallAlarmSize = 3;

  /// Fewest fires in a medium alarm.
  static const int mediumAlarmSizeMin = 4;

  /// Most fires in a medium alarm.
  static const int mediumAlarmSizeMax = 5;

  /// Chance a medium alarm has a big fire.
  static const double mediumBigFireChance = 0.3;

  /// Fires in a big alarm, which always has a big fire.
  static const int bigAlarmSize = 6;

  /// How long the Fire Truck takes to drive from the station to a pin.
  static const Duration mapDrive = Duration(milliseconds: 3500);

  /// Reach of a pin tap in stage units, for every severity.
  static const double pinHitRadius = 130;
}
