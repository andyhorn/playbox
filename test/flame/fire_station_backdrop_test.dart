import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';
import 'package:playbox/worlds/world_assets.dart';

Future<ByteData> _rasterize(
  void Function(Canvas canvas) draw, {
  int width = 960,
  int height = 720,
}) async {
  final recorder = PictureRecorder();
  draw(Canvas(recorder));
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  final byteData = await image.toByteData(format: ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  return byteData!;
}

int _litPixels(ByteData bytes) {
  var lit = 0;
  for (var i = 3; i < bytes.lengthInBytes; i += 4) {
    if (bytes.getUint8(i) > 0) lit++;
  }
  return lit;
}

void main() {
  test('fireStationCloudLayers draws each bundled cloud once, in order', () {
    expect([
      for (final cloud in fireStationCloudLayers) cloud.imageFile,
    ], equals(WorldAssets.fireStationClouds));
  });

  test('fireStationBackdropPaint leaves the backdrop untinted by day', () {
    expect(fireStationBackdropPaint(0).colorFilter, isNull);
  });

  test('fireStationBackdropPaint modulates toward the night tint at night', () {
    expect(
      fireStationBackdropPaint(1).colorFilter,
      equals(const ColorFilter.mode(fireStationNightTint, BlendMode.modulate)),
    );
  });

  testWidgets('FireStationBackdrop draws nothing until its image loads', (
    tester,
  ) async {
    final backdrop = FireStationBackdrop(
      size: const Size(960, 720),
      nightness: () => 0,
    );

    final bytes = await tester.runAsync(() => _rasterize(backdrop.render));

    expect(_litPixels(bytes!), equals(0));
  });

  testWidgets('FireStationBackdrop draws the painted scene once loaded', (
    tester,
  ) async {
    final backdrop = FireStationBackdrop(
      size: const Size(960, 720),
      nightness: () => 0,
    );
    final game = FlameGame();

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<FlameGame>(game: game)),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await game.world.add(backdrop);
      await game.ready();
      await backdrop.ensureSpriteLoaded();
    });
    await tester.pump();

    final bytes = await tester.runAsync(() => _rasterize(backdrop.render));

    expect(_litPixels(bytes!), greaterThan(0));
  });
}
