import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/wind_down_fade.dart';

void main() {
  const step = 1 / 60;

  void advanceFor(WindDownFade fade, double seconds) {
    final steps = (seconds / step).round();
    for (var i = 0; i < steps; i++) {
      fade.advance(step);
    }
  }

  test('starts at 0 when awake and 1 when asleep', () {
    expect(WindDownFade(isSleeping: () => false).nightness, equals(0));
    expect(WindDownFade(isSleeping: () => true).nightness, equals(1));
  });

  test('reaches 1 after the fade duration of 1/60 s steps', () {
    var sleeping = false;
    final fade = WindDownFade(isSleeping: () => sleeping);
    sleeping = true;
    advanceFor(fade, windDownFadeSeconds);
    expect(fade.nightness, closeTo(1, 1e-9));
  });

  test('is strictly between 0 and 1 halfway through', () {
    var sleeping = false;
    final fade = WindDownFade(isSleeping: () => sleeping);
    sleeping = true;
    advanceFor(fade, 1.25);
    expect(fade.nightness, greaterThan(0));
    expect(fade.nightness, lessThan(1));
  });

  test('reverses from the current value when toggled mid-fade', () {
    var sleeping = false;
    final fade = WindDownFade(isSleeping: () => sleeping);
    sleeping = true;
    advanceFor(fade, 1.0);
    final peak = fade.nightness;
    expect(peak, greaterThan(0));

    sleeping = false;
    fade.advance(step);
    expect(fade.nightness, lessThan(peak));
    expect(fade.nightness, greaterThan(0));

    advanceFor(fade, windDownFadeSeconds);
    expect(fade.nightness, equals(0));
  });

  test('clamps to 0..1 on a very large dt', () {
    var sleeping = false;
    final fade = WindDownFade(isSleeping: () => sleeping);
    sleeping = true;
    fade.advance(10);
    expect(fade.nightness, equals(1));
    sleeping = false;
    fade.advance(10);
    expect(fade.nightness, equals(0));
  });
}
