import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/worlds/fire_alarm_scenes.dart';

void main() {
  test('every scene has a definition with at least three anchors', () {
    for (final scene in FireAlarmScene.values) {
      final definition = fireAlarmSceneDefinitions[scene];

      expect(definition, isNotNull, reason: '$scene has no definition');
      expect(definition!.anchors.length, greaterThanOrEqualTo(3));
      expect(definition.hitPadding, greaterThanOrEqualTo(0));
    }
  });

  test('scene choice is deterministic for a seeded Random', () {
    for (var spot = 0; spot < 5; spot++) {
      for (var seed = 0; seed < 10; seed++) {
        final first = pickFireAlarmScene(spot, math.Random(seed));
        final second = pickFireAlarmScene(spot, math.Random(seed));

        expect(second, first);
      }
    }
  });

  test('scene choice can land on every scene', () {
    final seen = <FireAlarmScene>{};
    for (var seed = 0; seed < 50; seed++) {
      seen.add(pickFireAlarmScene(0, math.Random(seed)));
    }

    expect(seen, FireAlarmScene.values.toSet());
  });

  test('one seeded Random gives the same scenes spot by spot', () {
    List<FireAlarmScene> scenes() {
      final random = math.Random(3);
      return [
        for (var spot = 0; spot < 5; spot++) pickFireAlarmScene(spot, random),
      ];
    }

    expect(scenes(), scenes());
  });
}
