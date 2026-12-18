import 'dart:math' as math;
import 'dart:ui';

/// The backdrop an Alarm plays in.
enum FireAlarmScene {
  /// The cream cottage with a red roof, a shed and an open yard.
  cottage,

  /// The bakery; its art is still to come.
  bakery,

  /// The barn; its art is still to come.
  barn,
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

/// Fire anchors measured from `fire_station_scene_cottage.png`: chimney, upstairs
/// window, left window, shed, bush beside the shed and the right-hand bush.
const FireAlarmSceneDefinition _cottageScene = FireAlarmSceneDefinition(
  anchors: [
    Offset(205, 400),
    Offset(385, 540),
    Offset(155, 680),
    Offset(585, 700),
    Offset(790, 760),
    Offset(1120, 740),
  ],
);

/// Fire anchors for every [FireAlarmScene].
///
/// The bakery and barn use a copy of the cottage anchors as placeholders until
/// their art is approved.
const Map<FireAlarmScene, FireAlarmSceneDefinition> fireAlarmSceneDefinitions =
    {
      FireAlarmScene.cottage: _cottageScene,
      FireAlarmScene.bakery: FireAlarmSceneDefinition(
        anchors: [
          Offset(205, 400),
          Offset(385, 540),
          Offset(155, 680),
          Offset(585, 700),
          Offset(790, 760),
          Offset(1120, 740),
        ],
      ),
      FireAlarmScene.barn: FireAlarmSceneDefinition(
        anchors: [
          Offset(205, 400),
          Offset(385, 540),
          Offset(155, 680),
          Offset(585, 700),
          Offset(790, 760),
          Offset(1120, 740),
        ],
      ),
    };

/// Picks the scene for a pin at map spot [spot].
///
/// Spot 0 (the cottage) is always [FireAlarmScene.cottage], spot 1 (the
/// bakery) is always [FireAlarmScene.bakery] and spot 3 (the barn) is always
/// [FireAlarmScene.barn]. Every other spot picks one of the three scenes with
/// [random]. One draw is consumed from [random] on every call, fixed spot or
/// not, so seeded sequences stay stable.
FireAlarmScene pickFireAlarmScene(int spot, math.Random random) {
  const scenes = FireAlarmScene.values;
  final draw = random.nextInt(scenes.length);
  switch (spot) {
    case 0:
      return FireAlarmScene.cottage;
    case 1:
      return FireAlarmScene.bakery;
    case 3:
      return FireAlarmScene.barn;
    default:
      return scenes[draw];
  }
}
