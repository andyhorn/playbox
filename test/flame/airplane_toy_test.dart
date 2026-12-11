import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/airplane_toy.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';

import '../helpers/raster.dart';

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

  test('the contrail fades out as Wind-Down deepens', () async {
    final controller = AirplaneSkyController(
      audio: const SilentAudioPort(),
      clock: const SystemClock(),
      parentSettings: ParentSettingsController(
        settings: InMemorySettingsStore(),
        clock: const SystemClock(),
      ),
    );
    addTearDown(controller.dispose);
    var nightness = 0.0;
    final toy = AirplaneToyComponent(
      controller: controller,
      nightness: () => nightness,
    );
    const toyOffset = 100.0;
    final nearestWisp = Offset(toyOffset - 18, toy.size.y * 0.54);

    Future<double> wispAlpha() async {
      final pixels = await rasterize(
        (canvas) {
          canvas.translate(toyOffset, 0);
          toy.render(canvas);
        },
        width: 400,
        height: 200,
      );
      return pixelAt(pixels, 400, nearestWisp).a;
    }

    final day = await wispAlpha();
    nightness = 0.5;
    final dusk = await wispAlpha();
    nightness = 1;
    final night = await wispAlpha();

    expect(day, closeTo(0.6, 0.02));
    expect(dusk, lessThan(day));
    expect(dusk, greaterThan(night));
    expect(night, equals(0));
  });
}
