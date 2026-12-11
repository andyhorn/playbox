import 'dart:typed_data';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/airplane_sky_backdrop.dart';
import 'package:playbox/flame/airplane_sky_game.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/worlds/world_assets.dart';

import '../helpers/raster.dart';

const Size _stage = Size(1366, 1024);
const int _stageWidth = 1366;
const int _stageHeight = 1024;

ScrollingHillsComponent _hills({
  required String imageFile,
  required double top,
  required double factor,
  required double Function() scroll,
}) {
  return ScrollingHillsComponent(
    imageFile: imageFile,
    size: _stage,
    top: top,
    factor: factor,
    scroll: scroll,
    nightness: () => 0,
  );
}

Future<void> _load(
  WidgetTester tester,
  FlameGame game,
  List<SpriteLoader> components,
) async {
  await tester.pumpWidget(MaterialApp(home: GameWidget<FlameGame>(game: game)));
  await tester.pump();
  await tester.runAsync(() async {
    await game.world.addAll(components);
    await game.ready();
    for (final component in components) {
      await component.ensureSpriteLoaded();
    }
  });
}

Future<ByteData> _draw(WidgetTester tester, PositionComponent component) async {
  void drawAtPosition(Canvas canvas) {
    canvas.translate(component.position.x, component.position.y);
    component.render(canvas);
  }

  return (await tester.runAsync(
    () => rasterize(drawAtPosition, width: _stageWidth, height: _stageHeight),
  ))!;
}

List<int> _skyline(ByteData pixels) {
  final skyline = <int>[];
  for (var x = 0; x < _stageWidth; x++) {
    var y = 0;
    while (y < _stageHeight &&
        pixels.getUint8((y * _stageWidth + x) * 4 + 3) < 128) {
      y++;
    }
    skyline.add(y);
  }
  return skyline;
}

int _shiftBetween(List<int> before, List<int> after) {
  var bestShift = 0;
  var fewestMismatches = _stageWidth;
  for (var shift = 0; shift <= 120; shift++) {
    var mismatches = 0;
    for (var x = 0; x < _stageWidth - 120; x++) {
      if (after[x] != before[x + shift]) mismatches++;
    }
    if (mismatches < fewestMismatches) {
      fewestMismatches = mismatches;
      bestShift = shift;
    }
  }
  return bestShift;
}

int _maxAlpha(ByteData pixels) {
  var highest = 0;
  for (var i = 3; i < pixels.lengthInBytes; i += 4) {
    if (pixels.getUint8(i) > highest) highest = pixels.getUint8(i);
  }
  return highest;
}

AirplaneSkyController _controller() {
  final settings = ParentSettingsController(
    settings: InMemorySettingsStore(),
    clock: const SystemClock(),
  );
  return AirplaneSkyController(
    audio: const SilentAudioPort(),
    clock: const SystemClock(),
    parentSettings: settings,
  );
}

void main() {
  test(
    'AirplaneSkyBackdrop is untinted by day and night-tinted in Wind-Down',
    () {
      final backdrop = AirplaneSkyBackdrop(size: _stage, nightness: () => 0);

      expect(backdrop.paintFor(0).colorFilter, isNull);
      expect(
        backdrop.paintFor(1).colorFilter,
        equals(
          const ColorFilter.mode(airplaneSkyNightTint, BlendMode.modulate),
        ),
      );
    },
  );

  testWidgets('the sun fades out as Wind-Down deepens and sits in the sky', (
    tester,
  ) async {
    var night = 0.0;
    final sun = SkySunComponent(nightness: () => night);
    await _load(tester, FlameGame(), [sun]);

    final day = await _draw(tester, sun);
    final bounds = litBounds(day, _stageWidth);
    final sunBox = Rect.fromCenter(
      center: airplaneSkySunCenter,
      width: airplaneSkySunWidth,
      height: airplaneSkySunWidth,
    );
    expect(sunBox.topLeft >= airplaneSkyOpenSky.topLeft, isTrue);
    expect(sunBox.bottomRight <= airplaneSkyOpenSky.bottomRight, isTrue);
    expect(bounds.left, greaterThanOrEqualTo(sunBox.left));
    expect(bounds.right, lessThanOrEqualTo(sunBox.right));
    expect(bounds.top, greaterThanOrEqualTo(sunBox.top));
    expect(bounds.bottom, lessThanOrEqualTo(sunBox.bottom));
    expect((bounds.center - airplaneSkySunCenter).distance, lessThan(6));
    expect(bounds.width, greaterThan(airplaneSkySunWidth * 0.5));

    for (final level in [0.0, 0.5, 1.0]) {
      night = level;
      final pixels = await _draw(tester, sun);
      expect(_maxAlpha(pixels) / 255, closeTo(1 - level, 0.01));
    }
  });

  testWidgets('scrolling hills repeat without a gap', (tester) async {
    const seamOnStage = 683.5;
    var scroll = 0.0;
    final hills = _hills(
      imageFile: WorldAssets.airplaneSkyHillsFar,
      top: airplaneSkyFarHillsTop,
      factor: airplaneSkyFarHillsFactor,
      scroll: () => scroll,
    );
    await _load(tester, FlameGame(), [hills]);
    addTearDown(hills.disposeShader);
    final tileWidth = hills.sprite!.image.width;
    scroll = (tileWidth - seamOnStage) / airplaneSkyFarHillsFactor;

    final pixels = await _draw(tester, hills);

    for (final y in [_stageHeight - 1, _stageHeight - 40]) {
      for (var x = 0; x < _stageWidth; x++) {
        final alpha = pixels.getUint8((y * _stageWidth + x) * 4 + 3);
        expect(alpha, equals(255), reason: 'column $x, row $y');
      }
    }
  });

  testWidgets('near hills scroll faster than far hills', (tester) async {
    var scroll = 0.0;
    final far = _hills(
      imageFile: WorldAssets.airplaneSkyHillsFar,
      top: airplaneSkyFarHillsTop,
      factor: airplaneSkyFarHillsFactor,
      scroll: () => scroll,
    );
    final near = _hills(
      imageFile: WorldAssets.airplaneSkyHillsNear,
      top: airplaneSkyNearHillsTop,
      factor: airplaneSkyNearHillsFactor,
      scroll: () => scroll,
    );
    await _load(tester, FlameGame(), [far, near]);
    addTearDown(far.disposeShader);
    addTearDown(near.disposeShader);
    final farBefore = _skyline(await _draw(tester, far));
    final nearBefore = _skyline(await _draw(tester, near));

    scroll = 100;
    final farAfter = _skyline(await _draw(tester, far));
    final nearAfter = _skyline(await _draw(tester, near));
    final farShift = _shiftBetween(farBefore, farAfter);
    final nearShift = _shiftBetween(nearBefore, nearAfter);

    expect(farShift, equals(25));
    expect(nearShift, equals(55));
    expect(nearShift, greaterThan(farShift));
  });

  testWidgets('leaving Airplane Sky disposes both hill shaders', (
    tester,
  ) async {
    final controller = _controller();
    addTearDown(controller.dispose);
    final game = AirplaneSkyGame(controller: controller);
    await tester.pumpWidget(
      MaterialApp(home: GameWidget<AirplaneSkyGame>(game: game)),
    );
    await tester.pump();
    await tester.runAsync(() => game.preloadSprites());
    await tester.pump();
    final hills = game.world.children.whereType<ScrollingHillsComponent>();
    expect(hills, hasLength(2));
    for (final layer in hills) {
      await _draw(tester, layer);
      expect(layer.hasShader, isTrue);
    }

    await tester.pumpWidget(const SizedBox());

    for (final layer in hills) {
      expect(layer.hasShader, isFalse);
    }
  });
}
