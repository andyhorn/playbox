import 'dart:math' as math;
import 'dart:ui';

/// Gentle storybook curve lean that keeps the train upright on bends.
double _trackTiltAngle(bool facingRight, double tangentDy) =>
    (facingRight ? 1.0 : -1.0) * tangentDy * 0.22;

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
    final tiltAngle = _trackTiltAngle(facingRight, tan.dy);

    return TrainTrackSample(
      position: pos,
      tangent: tan,
      normal: norm,
      facingRight: facingRight,
      tiltAngle: tiltAngle,
    );
  }
}

/// A siding off the Train Yard main line, in clockwise travel order.
enum TrainSiding {
  /// Cozy stone hill tunnel, upper-left bend.
  tunnel,

  /// Sunny wooden train station, upper-right bend.
  station,

  /// Cheerful red countryside barn shed, lower-right bend.
  barn,

  /// Leafy flowering meadow bush, lower-left bend.
  bush,
}

/// A straight spur path branching outward from a main-line junction to a
/// siding's prop position. Travel direction is junction -> stop.
class TrainSpur {
  /// Creates a spur for [siding] ending at [stopPosition].
  const TrainSpur({
    required this.siding,
    required this.junctionDistance,
    required this.junctionPosition,
    required this.stopPosition,
    required this.length,
    required this.tangent,
  });

  /// Siding this spur serves.
  final TrainSiding siding;

  /// Arc length along the main loop at the junction where this spur branches.
  final double junctionDistance;

  /// Centerline position of the junction on the main loop.
  final Offset junctionPosition;

  /// Centerline position of the spur stop at the siding prop.
  final Offset stopPosition;

  /// Arc length of the spur, from junction to stop.
  final double length;

  /// Unit forward tangent (junction -> stop).
  final Offset tangent;

  /// Unit normal, [tangent] rotated clockwise in screen coordinates
  /// (`(tangent.dy, -tangent.dx)`), matching [TrainTrackLoop] sampling.
  Offset get normal => Offset(tangent.dy, -tangent.dx);

  /// Samples the spur at arc-length [offset] from the junction, clamped to
  /// `[0, length]` so callers never overshoot the stop.
  TrainTrackSample sampleAtOffset(double offset) {
    final clamped = offset.clamp(0.0, length);
    final facingRight = tangent.dx >= 0;
    return TrainTrackSample(
      position: junctionPosition + tangent * clamped,
      tangent: tangent,
      normal: normal,
      facingRight: facingRight,
      tiltAngle: _trackTiltAngle(facingRight, tangent.dy),
    );
  }
}

/// A position on the track graph: either an arc length on the main loop or
/// an arc-length offset along one siding's spur.
class TrainTrackLocation {
  /// Creates a main-line location at arc length [distance].
  const TrainTrackLocation.main(this.distance) : isMain = true, siding = null;

  /// Creates a spur location [offset] units along [siding]'s spur from its junction.
  const TrainTrackLocation.spur(this.siding, double offset)
    : isMain = false,
      distance = offset;

  /// Whether this location is on the main loop.
  final bool isMain;

  /// Siding when on a spur, or `null` on the main loop.
  final TrainSiding? siding;

  /// Arc length on the main loop, or spur offset from the junction.
  final double distance;

  /// Spur offset when on a spur; throws on the main loop.
  double get spurOffset {
    assert(!isMain, 'spurOffset only valid on a spur');
    return distance;
  }

  @override
  bool operator ==(Object other) =>
      other is TrainTrackLocation &&
      other.isMain == isMain &&
      other.siding == siding &&
      other.distance == distance;

  @override
  int get hashCode => Object.hash(isMain, siding, distance);

  @override
  String toString() => isMain
      ? 'TrainTrackLocation.main($distance)'
      : 'TrainTrackLocation.spur($siding, $distance)';
}

/// The Train Yard track graph: the closed stadium main line plus one spur
/// per siding, branching outward from junctions in clockwise order
/// tunnel -> station -> barn -> bush.
///
/// Main-line sampling delegates to [TrainTrackLoop] (exact arc length);
/// spur sampling is exact along each straight spur. Cars trail the engine
/// by arc length via [locationBehind]/[sampleBehind], crossing junctions
/// onto whichever segment lies behind.
class TrainTrackGraph {
  /// Creates a graph from the main-line [loop] and its [spurs].
  const TrainTrackGraph({required this.mainLoop, required this.spurs});

  /// The closed stadium main line.
  final TrainTrackLoop mainLoop;

  /// One spur per siding, in clockwise travel order.
  final List<TrainSpur> spurs;

  /// Total arc length of the main loop.
  double get perimeter => mainLoop.perimeter;

  /// Wraps a signed main-line arc length into `[0, perimeter)`.
  double wrapMainDistance(double distance) => mainLoop.wrapDistance(distance);

  /// The spur serving [siding].
  TrainSpur spur(TrainSiding siding) =>
      spurs.firstWhere((s) => s.siding == siding);

  /// Main-loop arc length of [siding]'s junction.
  double junctionDistance(TrainSiding siding) => spur(siding).junctionDistance;

  /// Main-loop position of [siding]'s junction.
  Offset junctionPosition(TrainSiding siding) => spur(siding).junctionPosition;

  /// Spur-stop position at [siding]'s prop.
  Offset spurStopPosition(TrainSiding siding) => spur(siding).stopPosition;

  /// Arc length of [siding]'s spur.
  double spurLength(TrainSiding siding) => spur(siding).length;

  /// Samples the main line at arc length [distance].
  TrainTrackSample sampleMain(double distance) =>
      mainLoop.sampleAtDistance(distance);

  /// Samples [siding]'s spur [offset] units from its junction.
  TrainTrackSample sampleSpur(TrainSiding siding, double offset) =>
      spur(siding).sampleAtOffset(offset);

  /// Samples the graph at [location].
  TrainTrackSample sampleAtLocation(TrainTrackLocation location) =>
      location.isMain
      ? sampleMain(location.distance)
      : sampleSpur(location.siding!, location.distance);

  /// The location [offsetBehind] units of arc length behind [from] along
  /// travel direction.
  ///
  /// Inbound ([exiting] false, main line -> spur): on a spur, cars first
  /// travel back toward the junction and then continue behind it on the
  /// main line.
  ///
  /// Exiting ([exiting] true, spur -> main line): cars trail at higher spur
  /// offsets (toward the stop) than the engine, then onto the main line
  /// behind the junction once they pass the stop offset.
  TrainTrackLocation locationBehind(
    TrainTrackLocation from,
    double offsetBehind, {
    bool exiting = false,
  }) {
    if (!exiting) {
      if (from.isMain) {
        return TrainTrackLocation.main(
          wrapMainDistance(from.distance - offsetBehind),
        );
      }
      final junction = junctionDistance(from.siding!);
      if (offsetBehind <= from.distance) {
        return TrainTrackLocation.spur(
          from.siding!,
          from.distance - offsetBehind,
        );
      }
      return TrainTrackLocation.main(
        wrapMainDistance(junction - (offsetBehind - from.distance)),
      );
    }
    // Exiting: behind runs toward the stop, then onto the main line.
    if (!from.isMain) {
      final siding = from.siding!;
      final length = spurLength(siding);
      final junction = junctionDistance(siding);
      if (offsetBehind <= length - from.distance) {
        return TrainTrackLocation.spur(siding, from.distance + offsetBehind);
      }
      return TrainTrackLocation.main(
        wrapMainDistance(junction - (offsetBehind - (length - from.distance))),
      );
    }
    // Use the junction nearest behind on the main line, walking back first
    // to that junction, then up its spur, then behind it on the main.
    TrainSpur? nearest;
    var nearestBack = double.infinity;
    for (final spur in spurs) {
      final back = (from.distance - spur.junctionDistance) % perimeter;
      if (back < nearestBack) {
        nearestBack = back;
        nearest = spur;
      }
    }
    final spur = nearest!;
    if (offsetBehind <= nearestBack) {
      return TrainTrackLocation.main(
        wrapMainDistance(from.distance - offsetBehind),
      );
    }
    if (offsetBehind <= nearestBack + spur.length) {
      return TrainTrackLocation.spur(spur.siding, offsetBehind - nearestBack);
    }
    return TrainTrackLocation.main(
      wrapMainDistance(
        spur.junctionDistance - (offsetBehind - nearestBack - spur.length),
      ),
    );
  }

  /// Samples the pose [offsetBehind] units of arc length behind [from].
  TrainTrackSample sampleBehind(
    TrainTrackLocation from,
    double offsetBehind, {
    bool exiting = false,
  }) => sampleAtLocation(locationBehind(from, offsetBehind, exiting: exiting));

  /// Approximate smokestack tip coordinate above a train at [sample].
  Offset smokestackPosition(TrainTrackSample sample) {
    final dx = sample.facingRight ? 34.0 : -34.0;
    return sample.position.translate(dx, -54);
  }
}

/// Tuning constants for the Train Yard switch-driven yard.
abstract final class TrainYardTuning {
  /// Distance before the tunnel junction at which the train starts, moving.
  static const double entryApproachDistance = 120;

  /// Distance before a junction at which a looping train stops on the main line.
  static const double mainStopMargin = 70;

  /// Closed looping wooden track centered cleanly inside the 1366x1024 stage.
  static const TrainTrackLoop track = TrainTrackLoop(
    center: Offset(683, 555),
    rx: 460,
    ry: 235,
  );

  /// Track graph: the main loop plus the four siding spurs, in clockwise
  /// travel order tunnel -> station -> barn -> bush. Junctions sit on the
  /// stadium bends; each straight spur runs outward to its prop position.
  static const TrainTrackGraph trackGraph = TrainTrackGraph(
    mainLoop: track,
    spurs: [
      TrainSpur(
        siding: TrainSiding.tunnel,
        junctionDistance: 2191.979979,
        junctionPosition: Offset(291.829906, 388.829906),
        stopPosition: Offset(255, 290),
        length: 105.469391,
        tangent: Offset(-0.349199954, -0.937048234),
      ),
      TrainSpur(
        siding: TrainSiding.station,
        junctionDistance: 634.568568,
        junctionPosition: Offset(1074.170094, 388.829906),
        stopPosition: Offset(1100, 285),
        length: 106.994549,
        tangent: Offset(0.241413293, -0.970422394),
      ),
      TrainSpur(
        siding: TrainSiding.barn,
        junctionDistance: 1003.705705,
        junctionPosition: Offset(1074.170094, 721.170094),
        stopPosition: Offset(1110, 815),
        length: 100.438208,
        tangent: Offset(0.356735821, 0.934205306),
      ),
      TrainSpur(
        siding: TrainSiding.bush,
        junctionDistance: 1822.842842,
        junctionPosition: Offset(291.829906, 721.170094),
        stopPosition: Offset(255, 820),
        length: 105.469391,
        tangent: Offset(-0.349199954, 0.937048234),
      ),
    ],
  );

  /// Generous hit radius around each switch lever at a junction, in stage
  /// units; at least the siding hit radius.
  static const double switchHitRadius = sidingHitRadius;

  /// Half-distance between the inner and outer steel rails in stage units.
  static const double railHalfGauge = 14;

  /// Number of wooden crossties evenly spaced around the track loop.
  static const int tieCount = 68;

  /// Starting distance of the steam engine on the top straight.
  static const double initialEngineDistance = 120;

  /// Steady cruising speed of the steam engine in stage units per second.
  static const double baseTrainSpeed = 155;

  /// Speed multiplier during the All Aboard Whistle Parade celebration.
  static const double paradeSpeedMultiplier = 1.85;

  /// Duration of the engine's joyful bounce animation after a tap.
  static const double engineBounceSeconds = 0.45;

  /// Duration of a siding's bounce/rustle animation.
  static const double sidingBounceSeconds = 0.45;

  /// Duration of a coupled passenger car's hop animation after a tap.
  static const double carHopSeconds = 0.55;

  /// Duration of the parabolic hop arc when an animal boards its new car.
  static const double boardingHopSeconds = 0.48;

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

  /// Generous hit radius around each siding prop, in stage units.
  static const double sidingHitRadius = 98;

  /// Minimum interval between open-meadow/sky chug sound cues.
  static const Duration meadowChugCooldown = Duration(milliseconds: 220);

  /// Distance a pointer must drag in open sky/meadow before spawning a puff.
  static const double meadowTrailSpacing = 76;

  /// Display size of the painted steam engine in stage units.
  static const Size engineSize = Size(164, 128);

  /// Display size of each coupled open passenger car in stage units.
  static const Size carSize = Size(124, 96);

  /// Base display size of each siding prop in stage units.
  static const Size sidingSize = Size(176, 160);

  /// Display size of an animal passenger waiting or riding in stage units.
  static const Size animalSize = Size(92, 92);

  /// Subtle depth scale per siding (farther top sidings slightly smaller,
  /// closer foreground sidings slightly larger).
  static const List<double> sidingDepthScales = [0.94, 0.94, 1.04, 1.04];
}
