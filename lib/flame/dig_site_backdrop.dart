import 'dart:ui';

import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/painted_backdrop.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Region of the Dig Site backdrop that is open sky, in stage pixels.
///
/// It ends above the clouds, and clear of the Home button and the Parent Gate.
const Rect digSiteOpenSky = Rect.fromLTRB(150, 20, 1216, 230);

/// Region of the Dig Site yard that daytime dust drifts over, in stage pixels.
const Rect digSiteDustRegion = Rect.fromLTRB(0, 600, 1366, 900);

/// Colour the Dig Site backdrop, tree and clouds are modulated toward at full
/// Wind-Down.
const Color digSiteNightTint = Color(0xFF4A5A7A);

/// Top-left of the tree layer `dig_site_tree.png`, in stage pixels.
const Offset digSiteTreeOffset = Offset(790, 376);

/// Width the tree layer is drawn at, in stage pixels.
const double digSiteTreeWidth = 300;

/// Trunk base the tree layer rocks about, relative to the layer's top-left.
const Offset digSiteTreePivot = Offset(150, 323);

/// A drifting Dig Site cloud: its top-left and width in stage pixels, and its
/// drift cycle in seconds and radians.
typedef DigSiteCloudLayer = ({
  Offset offset,
  double width,
  double period,
  double phase,
});

/// The three drifting clouds, all drawn from [WorldAssets.digSiteCloud].
const List<DigSiteCloudLayer> digSiteCloudLayers = [
  (offset: Offset(150, 240), width: 260, period: 14, phase: 0),
  (offset: Offset(590, 292), width: 200, period: 12, phase: 2.1),
  (offset: Offset(1080, 240), width: 150, period: 10, phase: 4.2),
];

/// Painted Dig Site scene that fills the stage behind every other layer.
class DigSiteBackdrop extends PaintedBackdrop {
  /// Creates a backdrop covering [size], dimmed by [nightness] (0 day, 1 night).
  DigSiteBackdrop({required super.size, required super.nightness});

  @override
  String get spriteAssetFile => WorldAssets.digSiteBackdrop;

  @override
  Paint paintFor(double nightness) =>
      nightTintPaint(nightness, digSiteNightTint);
}
