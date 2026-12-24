import 'dart:ui';

/// Tuning constants for the Slime Lab squishy sandbox & hidden-surprise World.
abstract final class SlimeLabTuning {
  /// Number of buried surprise toys hidden in the slime at a time.
  static const int activeBuriedCount = 4;

  /// Number of found toys on the display shelf needed for Rainbow Slime Mega-Celebration.
  static const int batchTarget = 5;

  /// Quick pokes (or squish-drags) needed to pop a buried toy out of the slime.
  static const int pokesToUncover = 2;

  /// Center of the big jiggly slime puddle on the craft tabletop.
  static const Offset slimeCenter = Offset(683, 555);

  /// Horizontal half-axis of the slime puddle in stage units.
  static const double slimeRadiusX = 258;

  /// Vertical half-axis of the slime puddle in stage units.
  static const double slimeRadiusY = 196;

  /// Extra touch padding around the slime contour so edge grabs feel effortless.
  static const double stretchStartMargin = 38;

  /// Maximum elastic pull distance from [slimeCenter] during a finger drag.
  static const double maxStretchDistance = 365;

  /// Maximum distance a single stretch tip extends beyond the puddle edge.
  static const double maxStretchExtension = 175;

  /// Generous hit radius around a buried surprise toy, in stage units.
  static const double buriedToyHitRadius = 70;

  /// Generous hit radius around a found toy resting on the display shelf.
  static const double foundToyHitRadius = 68;

  /// Generous hit radius around a color squeeze pot, in stage units.
  static const double potHitRadius = 74;

  /// Generous hit radius around a surface slime bubble, in stage units.
  static const double bubbleHitRadius = 52;

  /// Maximum concurrent poppable bubbles on top of the slime.
  static const int maxActiveBubbles = 18;

  /// Seconds a surface slime bubble stays before gently deflating on its own.
  static const double bubbleLifetimeSeconds = 11.0;

  /// Minimum radius of a surface slime bubble in stage units.
  static const double bubbleMinRadius = 18;

  /// Maximum radius of a surface slime bubble in stage units.
  static const double bubbleMaxRadius = 32;

  /// Seconds a squish ripple ring expands across the slime surface.
  static const double squishRippleDurationSeconds = 0.65;

  /// Seconds for the slime to smoothly swirl-blend into a newly tapped color.
  static const double colorBlendDurationSeconds = 0.75;

  /// Seconds a color squeeze pot bounces after being tapped.
  static const double potBounceSeconds = 0.48;

  /// Seconds a buried toy wiggles eagerly after its first poke.
  static const double buriedWiggleSeconds = 0.58;

  /// Seconds an uncovered toy hops along its arc into the display shelf.
  static const double foundToyHopDurationSeconds = 0.48;

  /// Seconds a found shelf toy bounces when tapped.
  static const double foundToyBounceSeconds = 0.55;

  /// Duration of the Rainbow Slime Mega-Celebration in seconds.
  static const double celebrationDurationSeconds = 3.4;

  /// Seconds between rainbow bubble bursts during Mega-Celebration.
  static const double celebrationBubbleIntervalSeconds = 0.34;

  /// Minimum interval between squishy audio cues during continuous drags.
  static const Duration dragSquishAudioCooldown = Duration(milliseconds: 220);

  /// Distance a drag pointer moves inside slime before spawning a trail bubble.
  static const double dragBubbleTrailSpacing = 105;

  /// Display size of a buried surprise toy inside the slime.
  static const Size buriedToySize = Size(106, 106);

  /// Display size of a found surprise toy resting on the shelf.
  static const Size foundToySize = Size(116, 116);

  /// Display size of each color squeeze bottle along the table edges.
  static const Size potSize = Size(116, 148);

  /// Four squeeze-bottle positions on the lower-left and lower-right table
  /// flanks, clear of the Home button, Parent Gate, and bottom safe area.
  static const List<Offset> colorPotPositions = [
    Offset(152, 605),
    Offset(178, 795),
    Offset(1214, 605),
    Offset(1188, 795),
  ];

  /// Six well-spaced offsets relative to [slimeCenter] where toys can hide
  /// inside the translucent slime without overlapping.
  static const List<Offset> buriedSlotOffsets = [
    Offset(-144, -54),
    Offset(142, -56),
    Offset(-126, 68),
    Offset(128, 66),
    Offset(0, -88),
    Offset(0, 76),
  ];

  /// Five cozy display-shelf positions arching gently above the slime puddle,
  /// clear of the top-left Home button and top-right Parent Gate.
  static const List<Offset> foundShelfPositions = [
    Offset(363, 214),
    Offset(523, 184),
    Offset(683, 174),
    Offset(843, 184),
    Offset(1003, 214),
  ];
}
