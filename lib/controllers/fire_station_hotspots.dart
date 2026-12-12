import 'dart:math' as math;
import 'dart:ui';

import 'package:playbox/controllers/hotspot.dart';

/// The kinds of Hotspot at the Fire Station.
enum StationHotspotKind {
  /// A drifting cloud that puffs when tapped.
  cloud,
}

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
/// their drift.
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
  ];
}

Size _cloudHitSize(Rect art) {
  final driftWidth = art.width + fireStationCloudDrift * 2;
  return Size(
    math.max(driftWidth, minimumHotspotExtent),
    math.max(art.height, minimumHotspotExtent),
  );
}
