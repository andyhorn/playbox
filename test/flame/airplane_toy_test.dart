import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/airplane_toy.dart';

void main() {
  test('the propeller slows and opens as Wind-Down deepens', () {
    const quarterTurnSeconds = 1 / 6;
    var nightness = 0.0;
    final propeller = AirplanePropellerComponent(
      size: Vector2(216, 128),
      nightness: () => nightness,
    )..update(quarterTurnSeconds);
    expect(propeller.scale.y, closeTo(0.1, 0.001));

    nightness = 0.5;
    propeller.update(quarterTurnSeconds);
    expect(propeller.scale.y, closeTo(0.854, 0.001));

    nightness = 1;
    propeller.update(quarterTurnSeconds);
    expect(propeller.scale.y, equals(1));
  });
}
