import 'dart:ui';

/// Tuning constants for the Ocean Reef hide-and-seek World.
abstract final class OceanReefTuning {
  /// Fewest hidden sea animals to find before a Whale Parade celebration.
  static const int smallestRoundTarget = 4;

  /// Most hidden sea animals to find before a Whale Parade celebration.
  static const int largestRoundTarget = 5;

  /// Number of hiding spots occupied at the start of each round.
  static const int activeHiddenCount = 4;

  /// Generous hit radius around a hiding spot center, in stage units.
  static const double spotHitRadius = 96;

  /// Generous hit radius around a revealed sea animal, in stage units.
  static const double animalHitRadius = 82;

  /// Generous hit radius around a drifting bubble, in stage units.
  static const double bubbleHitRadius = 56;

  /// Generous hit radius around a squishy octopus ink blob, in stage units.
  static const double inkBlobHitRadius = 64;

  /// Seconds a revealed animal stays playing on screen before swimming off.
  static const double revealedLingerSeconds = 5.0;

  /// Seconds a follow-up silly reaction (puff, spin, bounce) stays active.
  static const double reactionDurationSeconds = 0.85;

  /// Seconds a hiding spot bounces/parts after a tap.
  static const double spotBounceSeconds = 0.45;

  /// Duration of the friendly Whale Parade celebration in seconds.
  static const double whaleParadeDurationSeconds = 4.2;

  /// Seconds between bubble spouts while the Whale crosses the reef.
  static const double whaleSpoutIntervalSeconds = 0.34;

  /// Seconds between subtle peek hint bubbles rising from occupied spots.
  static const double spotHintIntervalSeconds = 2.6;

  /// Maximum concurrent poppable bubbles on screen.
  static const int maxActiveBubbles = 28;

  /// Maximum concurrent squishy octopus ink blobs on screen.
  static const int maxActiveInkBlobs = 8;

  /// Squish touches an ink blob takes before popping into jelly droplets.
  static const int inkBlobTouchesToPop = 2;

  /// Maximum simultaneous active touch pointers tracked on the reef.
  static const int maxTrackedPointers = 4;

  /// Minimum interval between processed drag moves for the same pointer.
  static const Duration pointerMoveThrottle = Duration(milliseconds: 24);

  /// Minimum stage-unit travel before a pointer move triggers drag checks.
  static const double minDragStep = 10;

  /// Minimum interval between open-water bubble spawn sounds.
  static const Duration waterBubbleCooldown = Duration(milliseconds: 140);

  /// Minimum global interval between trail bubbles spawned across all fingers.
  static const Duration waterTrailSpawnCooldown = Duration(milliseconds: 90);

  /// Grace period before a drag-trail bubble can be swipe-popped by another
  /// finger, preventing multi-finger spawn-and-instant-pop cascades.
  static const Duration trailBubblePopGrace = Duration(milliseconds: 160);

  /// Minimum global interval between bubble-pop or ink-squish sounds during drags.
  static const Duration dragInteractionAudioCooldown = Duration(
    milliseconds: 70,
  );

  /// Maximum concurrent transient particle bursts rendered on stage.
  static const int maxActiveParticleEffects = 12;

  /// Distance a pointer must move before creating trail bubbles in open water.
  static const double waterTrailSpacing = 68;

  /// Vertical lane of the Whale Parade swim path in stage units.
  static const double whaleParadeY = 285;

  /// Display size of the giant friendly Whale in stage units (zoomed-out scale).
  static const Size whaleSize = Size(340, 210);

  /// Base display size of each hiding spot prop in stage units (zoomed-out scale).
  static const Size spotSize = Size(168, 160);

  /// Display size of a revealed sea animal in stage units (zoomed-out scale).
  static const Size animalSize = Size(138, 118);

  /// Grounded centers of the six reef hiding spots across a wide, multi-depth
  /// underwater basin, kept clear of Home button, Parent Gate, and bottom edge.
  static const List<Offset> spotPositions = [
    Offset(175, 735),
    Offset(365, 625),
    Offset(555, 830),
    Offset(845, 825),
    Offset(1015, 620),
    Offset(1200, 745),
  ];

  /// Per-spot depth scale (mid-ground spots slightly smaller, foreground
  /// slightly larger) to reinforce the zoomed-out reef perspective.
  static const List<double> spotDepthScales = [
    0.96,
    0.86,
    1.04,
    1.04,
    0.86,
    0.96,
  ];
}
