import 'dart:ui';

/// Tuning constants for the Dig Site Dump Truck Load game.
abstract final class DigSiteTuning {
  /// Fewest boulders in one Load.
  static const int smallestLoad = 3;

  /// Most boulders in one Load. The Dump Truck's bed draws at most six rocks.
  static const int largestLoad = 6;

  /// Time over which a Load's boulders roll in, one at a time at even gaps.
  static const Duration batchArrivalDuration = Duration(seconds: 4);

  /// Seconds the quickest boulder takes to roll the width of the stage.
  static const double fastestCrossingSeconds = 5;

  /// Seconds the slowest boulder takes to roll the width of the stage.
  static const double slowestCrossingSeconds = 10;

  /// How far from a boulder's centre a touch or drag still smashes it, in
  /// stage units. Normal boulders are 44 to 56 units in radius.
  static const double hitRadius = 80;

  /// How much larger than its sprite's natural size the Dump Truck is drawn.
  static const double toyScale = 1.4;

  /// Time from the full Dump Truck driving off to the next Load's boulders
  /// rolling in, while an empty truck backs in.
  static const Duration loadPauseDuration = Duration(seconds: 3);

  /// Share of [loadPauseDuration] spent driving off the right edge before
  /// the empty truck backs in.
  static const double truckLeavingShare = 0.4;

  /// Chance that a Load includes one big boulder.
  static const double bigBoulderChance = 0.4;

  /// Touches a big boulder takes before it breaks.
  static const int bigBoulderTouches = 4;

  /// Radius of a big boulder in stage units.
  static const double bigBoulderRadius = 92;

  /// Smallest radius for a normal rolling boulder in stage units.
  static const double boulderMinRadius = 44;

  /// Extra random radius added on top of [boulderMinRadius].
  static const double boulderRadiusSpread = 12;

  /// How far past a boulder's outline a touch still counts, when that reaches
  /// further than [hitRadius].
  static const double outlinePadding = 30;

  /// Hue shifts, in degrees, for the Dump Truck that arrives for each Load in
  /// turn. Zero is the painted yellow and red truck.
  static const List<double> truckHueDegrees = [0, 100, 200, 290];

  /// How far a finger must slide from where it landed before the touch counts
  /// as a drag, in stage units. Below this, a wobbling tap stays a tap.
  static const double dragSlop = 24;

  /// Time it takes a smashed boulder's rubble to arc into the Dump Truck bed.
  static const Duration rubbleFlightDuration = Duration(milliseconds: 600);

  /// Ground-lane y coordinates for rolling boulders, back to front.
  /// Kept clear of the iPad Home Indicator safe area even when the cover
  /// camera crops top and bottom on wider iPads.
  static const List<double> laneYs = [840, 860, 880];

  /// Where the Dump Truck's wheels rest when parked, in stage units.
  static const Offset parkedTruckGroundPoint = Offset(1090, 845);

  /// Minimum interval between bare-ground scoop sounds while dragging/tapping.
  static const Duration bareTouchAudioCooldown = Duration(milliseconds: 120);
}
