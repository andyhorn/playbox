import 'dart:math' as math;
import 'dart:ui';

import 'package:playbox/controllers/fire_station_hotspots.dart';

/// The kinds of Road Stop that can block the Fire Truck on the Journey.
enum RoadStopKind {
  /// A car in the road that honks and pulls aside.
  car,

  /// A red light that turns green with a ding.
  redLight,

  /// A dog in the road that trots off with a bark.
  dog,
}

/// The top of the road surface the Road Stops stand on, at the height of the
/// bottom of the Fire Truck's wheels.
const double roadStopGroundY = 800;

/// The drawn size of each Road Stop, keeping its Move & Go sprite's
/// proportions.
const Map<RoadStopKind, Size> roadStopArtSize = {
  RoadStopKind.car: Size(280, 164),
  RoadStopKind.redLight: Size(117, 276),
  RoadStopKind.dog: Size(185, 192),
};

/// Where a Road Stop of [kind] is drawn when it stands at [centerX] on the
/// road.
Rect roadStopArt(RoadStopKind kind, double centerX) {
  final size = roadStopArtSize[kind]!;
  return Rect.fromLTWH(
    centerX - size.width / 2,
    roadStopGroundY - size.height,
    size.width,
    size.height,
  );
}

/// The touch area of a Road Stop of [kind]: its drawing, grown to at least
/// [minimumHotspotExtent] each way.
Size roadStopHitSize(RoadStopKind kind) {
  final size = roadStopArtSize[kind]!;
  return Size(
    math.max(size.width, minimumHotspotExtent),
    math.max(size.height, minimumHotspotExtent),
  );
}
