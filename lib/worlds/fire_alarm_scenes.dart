import 'dart:math' as math;
import 'dart:ui';

import 'package:playbox/controllers/fire_station_controller.dart';

/// The backdrop an Alarm plays in.
///
/// The names are placeholders for three scene backdrops to be painted later.
enum FireAlarmScene {
  /// Placeholder for the first backdrop.
  yard,

  /// Placeholder for the second backdrop.
  house,

  /// Placeholder for the third backdrop.
  shop,
}

/// Where fires may burn in one [FireAlarmScene].
class FireAlarmSceneDefinition {
  /// Creates a definition with fire [anchors] in the 1366x1024 stage.
  const FireAlarmSceneDefinition({required this.anchors, this.hitPadding = 0});

  /// Points in stage space where a fire can burn.
  final List<Offset> anchors;

  /// Extra reach added to every fire in this scene, in stage units.
  final double hitPadding;
}

/// Placeholder anchors shared by all three scenes: the old Fire Station's six
/// slots. Replace them per scene when the backdrop art is approved.
const FireAlarmSceneDefinition _placeholderScene = FireAlarmSceneDefinition(
  anchors: FireStationController.scenicFireSlots,
);

/// Fire anchors for every [FireAlarmScene].
const Map<FireAlarmScene, FireAlarmSceneDefinition> fireAlarmSceneDefinitions =
    {
      FireAlarmScene.yard: _placeholderScene,
      FireAlarmScene.house: _placeholderScene,
      FireAlarmScene.shop: _placeholderScene,
    };

/// Picks the scene for a pin at map spot [spot].
///
/// The spot index is offset by one draw from [random] and wrapped over the
/// scenes, so a seeded [random] always gives the same scene for the same spot
/// and neighbouring spots do not always share one.
FireAlarmScene pickFireAlarmScene(int spot, math.Random random) {
  const scenes = FireAlarmScene.values;
  final offset = random.nextInt(scenes.length);
  return scenes[(spot + offset) % scenes.length];
}
