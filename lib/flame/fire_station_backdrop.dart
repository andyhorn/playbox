import 'dart:ui';

import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/painted_backdrop.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Region of the Fire Station backdrop that is open sky, in stage pixels.
const Rect fireStationOpenSky = Rect.fromLTRB(0, 0, 960, 180);

/// Colour the Fire Station backdrop is modulated toward at full Wind-Down.
const Color fireStationNightTint = Color(0xFF4A5A7A);

/// Top-left of the tree layer `fire_station_tree.png`, in stage pixels.
const Offset fireStationTreeOffset = Offset(959, 206);

/// Trunk base the tree layer rocks about, relative to the layer's top-left.
const Offset fireStationTreePivot = Offset(253, 589);

/// A drifting cloud layer cut from the Fire Station backdrop: its image, its
/// top-left in stage pixels, and its drift cycle in seconds and radians.
typedef FireStationCloudLayer = ({
  String imageFile,
  Offset offset,
  double period,
  double phase,
});

/// The four drifting cloud layers, one per entry in
/// [WorldAssets.fireStationClouds]. Each rests where its cloud Hotspot sits
/// in `fireStationCloudArt`.
const List<FireStationCloudLayer> fireStationCloudLayers = [
  (
    imageFile: WorldAssets.fireStationCloud1,
    offset: Offset(300, 40),
    period: 11,
    phase: 0,
  ),
  (
    imageFile: WorldAssets.fireStationCloud2,
    offset: Offset(60, 300),
    period: 13,
    phase: 1.6,
  ),
  (
    imageFile: WorldAssets.fireStationCloud3,
    offset: Offset(700, 50),
    period: 10,
    phase: 3.2,
  ),
  (
    imageFile: WorldAssets.fireStationCloud4,
    offset: Offset(650, 218),
    period: 14,
    phase: 4.8,
  ),
];

/// Returns the [Paint] that dims the Fire Station backdrop by [nightness].
Paint fireStationBackdropPaint(double nightness) =>
    nightTintPaint(nightness, fireStationNightTint);

/// Painted Fire Station scene that fills the stage behind every other layer.
class FireStationBackdrop extends PaintedBackdrop {
  /// Creates a backdrop covering [size], dimmed by [nightness] (0 day, 1 night).
  FireStationBackdrop({required super.size, required super.nightness});

  @override
  String get spriteAssetFile => WorldAssets.fireStationBackdrop;

  @override
  Paint paintFor(double nightness) => fireStationBackdropPaint(nightness);
}
