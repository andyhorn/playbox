import 'dart:typed_data';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';

import '../helpers/raster.dart';

void main() {
  test('DigSiteBackdrop is untinted by day and night-tinted in Wind-Down', () {
    final backdrop = DigSiteBackdrop(
      size: const Size(1366, 1024),
      nightness: () => 0,
    );

    expect(backdrop.paintFor(0).colorFilter, isNull);
    expect(
      backdrop.paintFor(1).colorFilter,
      equals(const ColorFilter.mode(digSiteNightTint, BlendMode.modulate)),
    );
  });

  testWidgets('DigSiteBackdrop fills the stage and dims once its image loads', (
    tester,
  ) async {
    const size = Size(480, 360);
    var night = 0.0;
    final backdrop = DigSiteBackdrop(size: size, nightness: () => night);
    final game = FlameGame();
    Future<ByteData> drawn() async => (await tester.runAsync(
      () => rasterize(backdrop.render, width: 480, height: 360),
    ))!;

    final beforeLoading = await drawn();
    expect(pixelAt(beforeLoading, 480, const Offset(240, 60)).a, equals(0));

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<FlameGame>(game: game)),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await game.world.add(backdrop);
      await game.ready();
      await backdrop.ensureSpriteLoaded();
    });

    final day = await drawn();
    expect(litBounds(day, 480), equals(Offset.zero & size));

    night = 1;
    final asleep = await drawn();
    for (final point in const [Offset(240, 60), Offset(240, 320)]) {
      final dayColor = pixelAt(day, 480, point);
      final dimmed = Color.from(
        alpha: 1,
        red: dayColor.r * digSiteNightTint.r,
        green: dayColor.g * digSiteNightTint.g,
        blue: dayColor.b * digSiteNightTint.b,
      );
      expect(
        pixelAt(asleep, 480, point),
        isSameColorAs(dimmed, threshold: 0.01),
      );
    }
  });

  test('drifting clouds stay below the open sky', () {
    expect(digSiteCloudLayers, hasLength(3));
    for (final cloud in digSiteCloudLayers) {
      expect(cloud.offset.dy, greaterThanOrEqualTo(digSiteOpenSky.bottom));
    }
  });
}
