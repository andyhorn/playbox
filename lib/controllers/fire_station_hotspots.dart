import 'dart:math' as math;
import 'dart:ui';

import 'package:playbox/controllers/hotspot.dart';

/// The kinds of Hotspot at the Fire Station.
enum StationHotspotKind {
  /// A drifting cloud that puffs when tapped.
  cloud,

  /// The hydrant beside the station, which splashes a little fountain.
  hydrant,

  /// The station dog, which barks and wags.
  stationDog,

  /// The station's bay door, which rolls up or down.
  bayDoor,

  /// The station bell, which swings and can call the alarm early.
  bell,
}

/// Fire Station Hotspot kinds that react only to a tap, never to the stream.
const Set<StationHotspotKind> tapOnlyStationHotspots = {
  StationHotspotKind.bell,
};

/// Whether the held stream makes this kind of Hotspot react.
extension StationHotspotSpray on StationHotspotKind {
  /// Whether the held stream makes this kind of Hotspot react.
  bool get reactsToSpray => !tapOnlyStationHotspots.contains(this);
}

/// Where the hydrant image is drawn, in World coordinates, on the pavement
/// just past the station.
const Rect fireStationHydrantArt = Rect.fromLTWH(1000, 660, 104, 141);

/// Where the station dog is drawn, in World coordinates, on the pavement
/// past the hydrant. It keeps the proportions of the dog's sprite.
const Rect fireStationDogArt = Rect.fromLTWH(1192, 712, 116, 100);

/// Where the bell hangs, in World coordinates, on the station's front to the
/// right of the bay.
const Rect fireStationBellArt = Rect.fromLTWH(834, 470, 60, 80);

/// Where a tap or the stream rolls the bay door: the sign and the top of the
/// doorway, where the rolled-up door sits, in World coordinates. It stays
/// clear of the parked Fire Truck, which fills the doorway below it.
const Rect fireStationBayDoorTarget = Rect.fromLTRB(340, 476, 700, 596);

/// Where each drifting cloud image rests, in World coordinates, in the order
/// of `WorldAssets.fireStationClouds`. Each size matches its image.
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

/// Builds the Fire Station's Hotspots: still clouds whose hit areas cover
/// their drift, the hydrant, the station dog, the bay door and the bell.
///
/// [onReact] runs whenever any of them is touched.
List<Hotspot<StationHotspotKind>> buildStationHotspots({
  required void Function(Hotspot<StationHotspotKind> hotspot) onReact,
}) {
  return [
    for (final art in fireStationCloudArt)
      Hotspot(
        kind: StationHotspotKind.cloud,
        position: art.center,
        size: _cloudHitSize(art),
        reactionDuration: const Duration(milliseconds: 700),
        onReact: onReact,
      ),
    Hotspot(
      kind: StationHotspotKind.hydrant,
      position: fireStationHydrantArt.center,
      size: _atLeastMinimum(fireStationHydrantArt.size),
      reactionDuration: const Duration(milliseconds: 900),
      onReact: onReact,
    ),
    Hotspot(
      kind: StationHotspotKind.stationDog,
      position: fireStationDogArt.center,
      size: _atLeastMinimum(fireStationDogArt.size),
      reactionDuration: const Duration(milliseconds: 900),
      onReact: onReact,
    ),
    Hotspot(
      kind: StationHotspotKind.bayDoor,
      position: fireStationBayDoorTarget.center,
      size: _atLeastMinimum(fireStationBayDoorTarget.size),
      reactionDuration: const Duration(milliseconds: 1200),
      onReact: onReact,
    ),
    Hotspot(
      kind: StationHotspotKind.bell,
      position: fireStationBellArt.center,
      size: _atLeastMinimum(fireStationBellArt.size),
      reactionDuration: const Duration(milliseconds: 800),
      onReact: onReact,
    ),
  ];
}

Size _atLeastMinimum(Size size) => Size(
  math.max(size.width, minimumHotspotExtent),
  math.max(size.height, minimumHotspotExtent),
);

Size _cloudHitSize(Rect art) =>
    _atLeastMinimum(Size(art.width + fireStationCloudDrift * 2, art.height));
