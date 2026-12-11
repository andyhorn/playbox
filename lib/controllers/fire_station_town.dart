import 'dart:math' as math;
import 'dart:ui';

import 'package:playbox/controllers/hotspot.dart';

/// The kinds of Hotspot that live in the Fire Station town.
enum TownHotspotKind {
  /// A drifting cloud that puffs when tapped.
  cloud,

  /// A walking person who waves when tapped.
  person,

  /// A passing car that beeps when tapped.
  car,
}

/// The street across the bottom of the Fire Station, in virtual World units.
/// Traffic keeps to its lower half.
const Rect fireStationStreetBand = Rect.fromLTRB(0, 782, 1366, 1024);

/// Where each drifting cloud image rests, in the order of
/// `WorldAssets.fireStationClouds`. Each size matches its image.
const List<Rect> fireStationCloudArt = [
  Rect.fromLTWH(300, 40, 307, 117),
  Rect.fromLTWH(60, 300, 146, 70),
  Rect.fromLTWH(700, 50, 297, 122),
  Rect.fromLTWH(650, 218, 159, 84),
];

/// How far each cloud drifts to either side of its resting place.
const double fireStationCloudDrift = 12;

/// Smallest Hotspot hit area a toddler's finger can reliably land on.
const double minimumHotspotExtent = 120;

/// Hit area of a walking person.
const Size townPersonSize = Size(120, 160);

/// Hit area of a car.
const Size townCarSize = Size(200, 120);

/// Height of the line people walk along, at their centre.
const double townSidewalkY = 795;

/// Height of the traffic lane, at a car's centre.
const double townLaneY = 963;

/// Cruising speed of the traffic, in virtual units per second.
const double townTrafficSpeed = 110;

/// How long a car waits once it has stopped near the Fire Truck.
const Duration townTrafficStopDuration = Duration(milliseconds: 1500);

const double _walkSpeed = 36;
const double _laneStartX = -160;
const double _laneEndX = 1526;
const double _stopGap = 40;
const double _brakeDistance = 260;
const double _rampDistance = 220;
const double _minHeadway = 240;
const List<({double minX, double maxX, double startX})> _walkPaths = [
  (minX: 90, maxX: 400, startX: 160),
  (minX: 1035, maxX: 1300, startX: 1200),
];
const List<double> _carStartXs = [700, -143];

/// Builds the Fire Station town's Hotspots: still clouds whose hit areas
/// cover their drift, people pacing the sidewalk, and cars that ease to a
/// stop near the Fire Truck before driving on.
///
/// [onReact] runs whenever any of them is touched. [truckRect] is read every
/// step, so traffic follows the Fire Truck if it moves.
List<Hotspot<TownHotspotKind>> buildTownHotspots({
  required void Function(Hotspot<TownHotspotKind> hotspot) onReact,
  required Rect Function() truckRect,
}) {
  final clouds = [
    for (final art in fireStationCloudArt)
      Hotspot(
        kind: TownHotspotKind.cloud,
        position: art.center,
        size: _cloudHitSize(art),
        reactionDuration: const Duration(milliseconds: 700),
        onReact: onReact,
      ),
  ];
  final people = [
    for (final path in _walkPaths)
      Hotspot(
        kind: TownHotspotKind.person,
        position: Offset(path.startX, townSidewalkY),
        size: townPersonSize,
        reactionDuration: const Duration(milliseconds: 1200),
        onReact: onReact,
        motion: PacingMotion(
          minX: path.minX,
          maxX: path.maxX,
          speed: _walkSpeed,
        ),
      ),
  ];
  final cars = <Hotspot<TownHotspotKind>>[];
  for (final startX in _carStartXs) {
    final index = cars.length;
    cars.add(
      Hotspot(
        kind: TownHotspotKind.car,
        position: Offset(startX, townLaneY),
        size: townCarSize,
        reactionDuration: const Duration(milliseconds: 600),
        onReact: onReact,
        motion: StreetLaneMotion(
          startX: startX,
          truckRect: truckRect,
          otherCars: () => [
            for (final (i, car) in cars.indexed)
              if (i != index) car.position.dx,
          ],
        ),
      ),
    );
  }
  return [...clouds, ...people, ...cars];
}

Size _cloudHitSize(Rect art) {
  final driftWidth = art.width + fireStationCloudDrift * 2;
  return Size(
    math.max(driftWidth, minimumHotspotExtent),
    math.max(art.height, minimumHotspotExtent),
  );
}

/// Walks a Hotspot back and forth between [minX] and [maxX].
class PacingMotion implements HotspotMotion {
  /// Creates a pacing walk at [speed] virtual units per second, heading right.
  PacingMotion({required this.minX, required this.maxX, required this.speed});

  /// Left end of the walk, at the Hotspot's centre.
  final double minX;

  /// Right end of the walk, at the Hotspot's centre.
  final double maxX;

  /// Walking speed in virtual units per second.
  final double speed;

  bool _headingRight = true;

  /// Whether the walker is currently heading right.
  bool get isHeadingRight => _headingRight;

  @override
  Offset advance(Offset position, Duration elapsed) {
    final step = speed * _seconds(elapsed);
    var x = position.dx + (_headingRight ? step : -step);
    if (x >= maxX) {
      x = maxX - (x - maxX);
      _headingRight = false;
    } else if (x <= minX) {
      x = minX + (minX - x);
      _headingRight = true;
    }
    return Offset(x, position.dy);
  }
}

enum _LanePhase { approaching, holding, leaving, cruising }

/// Drives a car left to right along the lane, easing to a stop just before
/// the Fire Truck, waiting there, then speeding back up and driving on.
///
/// Cars never close within a safe headway of the car ahead, and wrap back to
/// the left once they leave the screen.
class StreetLaneMotion implements HotspotMotion {
  /// Creates lane motion for a car starting at [startX].
  ///
  /// [truckRect] is where the Fire Truck is; [otherCars] gives the centre x
  /// of every other car in the lane.
  StreetLaneMotion({
    required double startX,
    required this.truckRect,
    required this.otherCars,
  }) : _phase = _LanePhase.approaching {
    if (startX >= _stopX) _phase = _LanePhase.cruising;
  }

  /// Returns the Fire Truck's hit area.
  final Rect Function() truckRect;

  /// Returns the centre x of every other car in the lane.
  final List<double> Function() otherCars;

  _LanePhase _phase;
  Duration _holdLeft = Duration.zero;

  double get _stopX => truckRect().left - _stopGap - townCarSize.width / 2;

  /// Whether the car is stopped and waiting near the Fire Truck.
  bool get isWaiting => _phase == _LanePhase.holding;

  @override
  Offset advance(Offset position, Duration elapsed) {
    if (_phase == _LanePhase.holding) {
      _holdLeft -= elapsed;
      if (_holdLeft > Duration.zero) return position;
      _phase = _LanePhase.leaving;
    }

    final x = position.dx;
    final stopX = _stopX;
    final wanted =
        x + townTrafficSpeed * _speedFactor(x, stopX) * _seconds(elapsed);
    var next = math.min(wanted, x + _roomAhead(x));

    if (_phase == _LanePhase.approaching && next >= stopX) {
      next = stopX;
      _phase = _LanePhase.holding;
      _holdLeft = townTrafficStopDuration;
    } else if (_phase == _LanePhase.leaving && next - stopX >= _rampDistance) {
      _phase = _LanePhase.cruising;
    }
    if (next > _laneEndX) {
      next = _laneStartX;
      _phase = _LanePhase.approaching;
    }
    return Offset(next, position.dy);
  }

  double _speedFactor(double x, double stopX) {
    return switch (_phase) {
      _LanePhase.approaching => _ease((stopX - x) / _brakeDistance, 0.12),
      _LanePhase.leaving => _ease((x - stopX) / _rampDistance, 0.15),
      _LanePhase.holding => 0,
      _LanePhase.cruising => 1,
    };
  }

  double _ease(double share, double floor) {
    return math.max(floor, math.sqrt(share.clamp(0.0, 1.0)));
  }

  double _roomAhead(double x) {
    const loop = _laneEndX - _laneStartX;
    var room = double.infinity;
    for (final other in otherCars()) {
      var forward = other - x;
      if (forward <= 0) forward += loop;
      room = math.min(room, forward - _minHeadway);
    }
    return math.max(0, room);
  }
}

double _seconds(Duration elapsed) =>
    elapsed.inMicroseconds / Duration.microsecondsPerSecond;
