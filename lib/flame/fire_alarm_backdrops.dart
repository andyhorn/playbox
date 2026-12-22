import 'dart:ui';

import 'package:playbox/flame/fire_station_backdrop.dart';
import 'package:playbox/flame/painted_backdrop.dart';
import 'package:playbox/worlds/fire_alarm_scenes.dart';
import 'package:playbox/worlds/world_assets.dart';

/// A painted Fire Station image that draws only while [isShown] says so.
abstract class FireAlarmBackdrop extends PaintedBackdrop {
  /// Creates a backdrop covering [size], dimmed by [nightness] and drawn only
  /// while [isShown] returns true.
  FireAlarmBackdrop({
    required super.size,
    required super.nightness,
    required this.isShown,
  });

  /// Returns whether this image is the one the current phase shows.
  final bool Function() isShown;

  @override
  Paint paintFor(double nightness) => fireStationBackdropPaint(nightness);

  @override
  void render(Canvas canvas) {
    if (!isShown()) return;
    super.render(canvas);
  }
}

/// The painted town map the Fire Truck drives across.
class FireMapBackdrop extends FireAlarmBackdrop {
  /// Creates the map backdrop covering [size].
  FireMapBackdrop({
    required super.size,
    required super.nightness,
    required super.isShown,
  });

  @override
  String get spriteAssetFile => WorldAssets.fireStationMap;
}

/// The painted backdrop of one Alarm [scene].
class FireSceneBackdrop extends FireAlarmBackdrop {
  /// Creates the backdrop for [scene] covering [size].
  FireSceneBackdrop({
    required this.scene,
    required super.size,
    required super.nightness,
    required super.isShown,
  });

  /// The scene this backdrop paints.
  final FireAlarmScene scene;

  @override
  String get spriteAssetFile => switch (scene) {
    FireAlarmScene.cottage => WorldAssets.fireStationSceneCottage,
    FireAlarmScene.bakery => WorldAssets.fireStationSceneBakery,
    FireAlarmScene.barn => WorldAssets.fireStationSceneBarn,
  };
}
