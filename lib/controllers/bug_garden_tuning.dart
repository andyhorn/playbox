import 'dart:ui';

/// Tuning constants for the Bug Garden smash-and-splat World.
abstract final class BugGardenTuning {
  /// Number of popped bugs that triggers a Garden Party Celebration wave.
  static const int waveTarget = 8;

  /// Minimum lively bugs maintained on stage during active play.
  static const int minActiveBugs = 4;

  /// Target lively bugs maintained on stage by periodic auto-spawning.
  static const int targetActiveBugs = 6;

  /// Maximum concurrent active bugs allowed after rapid leaf shakes or parties.
  static const int maxActiveBugs = 12;

  /// Seconds between automatic garden edge/leaf bug spawns.
  static const double autoSpawnIntervalSeconds = 1.6;

  /// Generous toddler hit radius around normal scurrying bugs, in stage units.
  static const double bugHitRadius = 86;

  /// Extra-generous hit radius around the chunky big blue beetle, in stage units.
  static const double bigBeetleHitRadius = 104;

  /// Generous hit radius around each interactive hiding garden leaf.
  static const double leafHitRadius = 94;

  /// Hit radius around an existing watercolor splat puddle for squish taps.
  static const double splatHitRadius = 64;

  /// Number of touches required to pop the chunky blue beetle boss bug.
  static const int beetleTouchesToPop = 3;

  /// Number of tiny chestnut ants in a marching mini-parade.
  static const int antParadeCount = 3;

  /// Horizontal spacing between ants marching in a parade, in stage units.
  static const double antParadeSpacing = 68;

  /// Maximum concurrent watercolor splats left on the garden floor.
  static const int maxSplats = 14;

  /// Total seconds a watercolor splat stays visible before fully fading away.
  static const double splatLifetimeSeconds = 6.5;

  /// Seconds at the end of a splat's lifetime spent fading softly out.
  static const double splatFadeOutSeconds = 1.6;

  /// Duration in seconds of the playful squish-wiggle when tapping a splat.
  static const double splatSquishSeconds = 0.42;

  /// Duration in seconds of a leaf's shake/bounce animation when tapped.
  static const double leafShakeSeconds = 0.52;

  /// Average seconds between gentle hint wiggles on an idle hiding leaf.
  static const double leafWiggleIntervalSeconds = 3.2;

  /// Duration in seconds of one idle hint wiggle on a hiding leaf.
  static const double leafHintWiggleSeconds = 0.65;

  /// Minimum number of bugs scattered when tapping a hiding leaf.
  static const int leafScatterMin = 2;

  /// Maximum number of bugs scattered when tapping a hiding leaf.
  static const int leafScatterMax = 3;

  /// Duration in seconds of a beetle's shell-bonk bounce animation.
  static const double beetleBonkSeconds = 0.38;

  /// Number of friendly butterflies released during a Garden Party Celebration.
  static const int celebrationButterflyCount = 3;

  /// Maximum concurrent surprise power-ups (bombs / hearts) on stage.
  static const int maxActivePowerUps = 1;

  /// Generous toddler hit radius around a surprise bomb or heart, in stage units.
  static const double powerUpHitRadius = 96;

  /// Display size of a surprise bomb or heart, in stage units.
  static const Size powerUpSize = Size(132, 132);

  /// Seconds a surprise power-up drifts across the garden before wandering
  /// off toward the nearest edge (spawn speeds are tuned to bounce first).
  static const double powerUpLifetimeSeconds = 14.0;

  /// Earliest seconds after entering (or waking) before the first power-up appears.
  static const double powerUpFirstSpawnMinSeconds = 7.0;

  /// Latest seconds after entering (or waking) before the first power-up appears.
  static const double powerUpFirstSpawnMaxSeconds = 10.0;

  /// Earliest seconds after a power-up spawns before the next one, once the
  /// stage is free (the countdown runs even while one is active).
  static const double powerUpRespawnMinSeconds = 16.0;

  /// Latest seconds after a power-up spawns before the next one, once the
  /// stage is free (the countdown runs even while one is active).
  static const double powerUpRespawnMaxSeconds = 26.0;

  /// How far a finger must move from landing before drag-swiping activates.
  static const double dragSlop = 16;

  /// Minimum interval between bare-grass dandelion puff audio cues.
  static const Duration bareGrassAudioCooldown = Duration(milliseconds: 160);

  /// Upper vertical play boundary keeping bugs clear of Home and Parent Gate.
  static const double minBugY = 230;

  /// Lower vertical play boundary keeping bugs clear of the iPad Home Indicator.
  static const double maxBugY = 860;

  /// Base visual size for standard scurrying bugs, in stage units.
  static const Size bugBaseSize = Size(116, 104);

  /// Visual size for the chunky big blue beetle, in stage units.
  static const Size beetleSize = Size(156, 138);

  /// Visual size for tiny speedy marching ants, in stage units.
  static const Size antSize = Size(88, 76);

  /// Visual size for gentle fluttering butterflies, in stage units.
  static const Size butterflySize = Size(124, 112);

  /// Display size of each interactive hiding garden leaf, in stage units.
  static const Size leafSize = Size(176, 152);

  /// Base radius of a standard pastel watercolor splat puddle.
  static const double normalSplatRadius = 46;

  /// Base radius of a huge sky-blue rainbow beetle splat puddle.
  static const double bigSplatRadius = 82;

  /// Base radius of a tiny caramel ant splat puddle.
  static const double antSplatRadius = 32;

  /// Positions of the three interactive hiding garden leaves around the edges
  /// and mid-ground, clear of Home button, Parent Gate, and Home indicator.
  static const List<Offset> leafPositions = [
    Offset(180, 425),
    Offset(1185, 410),
    Offset(235, 775),
  ];

  /// Resting tilt angles in radians for the three hiding garden leaves.
  static const List<double> leafRestAngles = [
    -0.18,
    0.22,
    -0.12,
  ];
}
