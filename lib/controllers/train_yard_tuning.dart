import 'dart:math' as math;
import 'dart:ui';

/// A sampled point along the closed Train Yard wooden track loop.
class TrainTrackSample {
  /// Creates a sampled track pose at [position] with unit [tangent] and [normal].
  const TrainTrackSample({
    required this.position,
    required this.tangent,
    required this.normal,
    required this.facingRight,
    required this.tiltAngle,
  });

  /// Centerline position on the track in virtual stage units.
  final Offset position;

  /// Unit forward tangent vector along the direction of travel.
  final Offset tangent;

  /// Unit outward normal vector perpendicular to [tangent].
  final Offset normal;

  /// Whether a side-view train at this point faces right (`true`) or left.
  final bool facingRight;

  /// Gentle visual tilt angle in radians for curving sections.
  final double tiltAngle;
}

/// Closed stadium-shaped looping track parameterized by exact arc length.
///
/// Consists of a top horizontal straight (moving right), right semicircle,
/// bottom horizontal straight (moving left), and left semicircle so that the
/// engine and every coupled car travel at uniform speed with exact spacing.
class TrainTrackLoop {
  /// Creates a closed stadium track centered at [center] with half-extents
  /// [rx] (horizontal) and [ry] (vertical).
  const TrainTrackLoop({
    required this.center,
    required this.rx,
    required this.ry,
  }) : assert(rx > ry, 'rx must exceed ry for a horizontal stadium loop');

  /// Center of the closed loop in virtual stage units.
  final Offset center;

  /// Horizontal half-width of the loop centerline.
  final double rx;

  /// Vertical half-height of the loop centerline (also the semicircle radius).
  final double ry;

  /// Length of each horizontal straight section (top and bottom).
  double get straightLength => 2 * (rx - ry);

  /// Radius of the left and right semicircular bends.
  double get curveRadius => ry;

  /// Arc length of each semicircular bend.
  double get curveArcLength => math.pi * curveRadius;

  /// Total arc length of one complete lap around the loop.
  double get perimeter => 2 * straightLength + 2 * curveArcLength;

  /// X coordinate of the left curve center.
  double get leftCurveCenterX => center.dx - (rx - ry);

  /// X coordinate of the right curve center.
  double get rightCurveCenterX => center.dx + (rx - ry);

  /// Wraps any signed arc-length [distance] cleanly into `[0, perimeter)`.
  double wrapDistance(double distance) {
    final len = perimeter;
    final wrapped = distance % len;
    return wrapped < 0 ? wrapped + len : wrapped;
  }

  /// Samples the centerline position, tangent, outward normal, facing
  /// direction, and gentle curve tilt at arc-length [distance].
  TrainTrackSample sampleAtDistance(double distance) {
    final d = wrapDistance(distance);
    final sLen = straightLength;
    final cLen = curveArcLength;
    final r = curveRadius;

    late final Offset pos;
    late final Offset tan;
    late final Offset norm;

    if (d < sLen) {
      // Top straight, travelling right.
      pos = Offset(leftCurveCenterX + d, center.dy - r);
      tan = const Offset(1, 0);
      norm = const Offset(0, -1);
    } else if (d < sLen + cLen) {
      // Right semicircle, travelling clockwise from top (-pi/2) to bottom (+pi/2).
      final theta = -math.pi / 2 + (d - sLen) / r;
      final cosT = math.cos(theta);
      final sinT = math.sin(theta);
      pos = Offset(rightCurveCenterX + r * cosT, center.dy + r * sinT);
      tan = Offset(-sinT, cosT);
      norm = Offset(cosT, sinT);
    } else if (d < 2 * sLen + cLen) {
      // Bottom straight, travelling left.
      final seg = d - sLen - cLen;
      pos = Offset(rightCurveCenterX - seg, center.dy + r);
      tan = const Offset(-1, 0);
      norm = const Offset(0, 1);
    } else {
      // Left semicircle, travelling clockwise from bottom (+pi/2) to top (+3*pi/2).
      final theta = math.pi / 2 + (d - 2 * sLen - cLen) / r;
      final cosT = math.cos(theta);
      final sinT = math.sin(theta);
      pos = Offset(leftCurveCenterX + r * cosT, center.dy + r * sinT);
      tan = Offset(-sinT, cosT);
      norm = Offset(cosT, sinT);
    }

    final facingRight = tan.dx >= 0;
    // Gentle storybook curve lean that keeps the train upright on bends.
    final tiltAngle = (facingRight ? 1.0 : -1.0) * tan.dy * 0.22;

    return TrainTrackSample(
      position: pos,
      tangent: tan,
      normal: norm,
      facingRight: facingRight,
      tiltAngle: tiltAngle,
    );
  }

  /// Approximate smokestack tip coordinate above an engine at [sample].
  Offset smokestackPosition(TrainTrackSample sample) {
    final dx = sample.facingRight ? 34.0 : -34.0;
    return sample.position.translate(dx, -54);
  }
}

/// Tuning constants for the Train Yard looping train & peek-a-boo World.
abstract final class TrainYardTuning {
  /// Fewest animal passengers to board before the Whistle Parade celebration.
  static const int smallestRoundTarget = 4;

  /// Most animal passengers to board before the Whistle Parade celebration.
  static const int largestRoundTarget = 5;

  /// Number of the four hiding spots occupied at any time during play.
  static const int activeHiddenCount = 3;

  /// Closed looping wooden track centered cleanly inside the 1366x1024 stage.
  static const TrainTrackLoop track = TrainTrackLoop(
    center: Offset(683, 555),
    rx: 460,
    ry: 235,
  );

  /// Half-distance between the inner and outer steel rails in stage units.
  static const double railHalfGauge = 14;

  /// Number of wooden crossties evenly spaced around the track loop.
  static const int tieCount = 68;

  /// Starting distance of the steam engine on the top straight.
  static const double initialEngineDistance = 120;

  /// Steady cruising speed of the steam engine in stage units per second.
  static const double baseTrainSpeed = 155;

  /// Speed multiplier during a cheerful whistle tap boost.
  static const double boostSpeedMultiplier = 1.65;

  /// Speed multiplier during the All Aboard Whistle Parade celebration.
  static const double paradeSpeedMultiplier = 1.85;

  /// Duration of the temporary speed boost after tapping the engine.
  static const double speedBoostSeconds = 1.8;

  /// Duration of the engine's joyful bounce animation after a tap.
  static const double engineBounceSeconds = 0.45;

  /// Duration of a trackside hiding spot's bounce/rustle animation.
  static const double spotBounceSeconds = 0.45;

  /// Duration of a coupled passenger car's hop animation after a tap.
  static const double carHopSeconds = 0.55;

  /// Duration of the parabolic hop arc when an animal boards its new car.
  static const double boardingHopSeconds = 0.48;

  /// Duration of the All Aboard Whistle Parade celebration in seconds.
  static const double paradeDurationSeconds = 3.8;

  /// Seconds between rainbow star/steam celebration bursts during the parade.
  static const double paradeBurstIntervalSeconds = 0.42;

  /// Seconds between rhythmic smokestack steam puffs while cruising.
  static const double steamPuffIntervalSeconds = 0.44;

  /// Arc-length spacing from the engine center to the first coupled car.
  static const double firstCarSpacing = 132;

  /// Arc-length spacing between consecutive coupled passenger cars.
  static const double carSpacing = 114;

  /// Maximum concurrent watercolor steam/meadow puff clouds on stage.
  static const int maxSteamPuffs = 26;

  /// Generous hit radius around the moving steam engine, in stage units.
  static const double engineHitRadius = 92;

  /// Generous hit radius around each coupled passenger car, in stage units.
  static const double carHitRadius = 78;

  /// Generous hit radius around each trackside hiding spot, in stage units.
  static const double spotHitRadius = 98;

  /// Minimum interval between open-meadow/sky chug sound cues.
  static const Duration meadowChugCooldown = Duration(milliseconds: 220);

  /// Distance a pointer must drag in open sky/meadow before spawning a puff.
  static const double meadowTrailSpacing = 76;

  /// Display size of the painted steam engine in stage units.
  static const Size engineSize = Size(164, 128);

  /// Display size of each coupled open passenger car in stage units.
  static const Size carSize = Size(124, 96);

  /// Base display size of each trackside hiding spot prop in stage units.
  static const Size spotSize = Size(176, 160);

  /// Display size of an animal passenger peeking or riding in stage units.
  static const Size animalSize = Size(92, 92);

  /// Grounded centers of the four trackside hiding spots (tunnel, station,
  /// bush, barn), clear of the Home button, Parent Gate, track rails, and
  /// bottom iPad home indicator safe area.
  static const List<Offset> spotPositions = [
    Offset(255, 290), // tunnel (upper-left)
    Offset(1100, 285), // station (upper-right)
    Offset(255, 820), // bush (lower-left)
    Offset(1110, 815), // barn (lower-right)
  ];

  /// Subtle depth scale per hiding spot (farther top spots slightly smaller,
  /// closer foreground spots slightly larger).
  static const List<double> spotDepthScales = [
    0.94,
    0.94,
    1.04,
    1.04,
  ];
}
