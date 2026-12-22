import 'dart:math' as math;
import 'dart:ui';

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

  test('fixed spots always pick their own scene', () {
    for (var seed = 0; seed < 20; seed++) {
      expect(pickFireAlarmScene(0, math.Random(seed)), FireAlarmScene.cottage);
      expect(pickFireAlarmScene(1, math.Random(seed)), FireAlarmScene.bakery);
      expect(pickFireAlarmScene(3, math.Random(seed)), FireAlarmScene.barn);
    }
  });

  test('spots 2 and 4 can land on every scene', () {
    for (final spot in [2, 4]) {
      final seen = <FireAlarmScene>{};
      for (var seed = 0; seed < 50; seed++) {
        seen.add(pickFireAlarmScene(spot, math.Random(seed)));
      }

      expect(seen, FireAlarmScene.values.toSet());
    }
  });

  test('every spot consumes exactly one draw', () {
    for (var spot = 0; spot < 5; spot++) {
      final used = math.Random(7);
      final reference = math.Random(7);
      pickFireAlarmScene(spot, used);
      reference.nextInt(FireAlarmScene.values.length);

      expect(used.nextInt(1 << 20), reference.nextInt(1 << 20));
    }
  });

  test('anchors are spaced apart and clear of the corner buttons', () {
    const home = Rect.fromLTWH(0, 0, 108, 108);
    const gate = Rect.fromLTWH(1366 - 108, 0, 108, 108);
    for (final entry in fireAlarmSceneDefinitions.entries) {
      final anchors = entry.value.anchors;
      for (var i = 0; i < anchors.length; i++) {
        expect(home.contains(anchors[i]), isFalse, reason: '${entry.key} $i');
        expect(gate.contains(anchors[i]), isFalse, reason: '${entry.key} $i');
        for (var j = i + 1; j < anchors.length; j++) {
          expect(
            (anchors[i] - anchors[j]).distance,
            greaterThanOrEqualTo(150),
            reason: '${entry.key} anchors $i and $j',
          );
        }
      }
    }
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
