import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/move_and_go_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';

class _FixedClock implements Clock {
  @override
  DateTime now() => DateTime(2026, 12, 7, 10, 0);
}

class _SilentAudio implements AudioPort {
  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {}
}

class _ImageRectRecorder implements Canvas {
  final List<int> sourceWidths = [];

  @override
  void drawImageRect(ui.Image image, Rect src, Rect dst, Paint paint) {
    sourceWidths.add(src.width.round());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

const int _forestBackdropPx = 10;
const int _cityBackdropPx = 20;
const int _pinePx = 30;
const int _shopPx = 40;

Future<Sprite> _sprite(int px) async {
  final pixels = Uint8List(px * px * 4);
  final image = await _decode(pixels, px);
  return Sprite(image);
}

Future<ui.Image> _decode(Uint8List pixels, int px) {
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    px,
    px,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );
  return completer.future;
}

Future<List<int>> _renderedSpriteSizes(
  WidgetTester tester,
  MoveAndGoEnvironment environment,
) async {
  final parentSettings = ParentSettingsController(
    settings: InMemorySettingsStore(),
    clock: _FixedClock(),
  );
  addTearDown(parentSettings.dispose);
  final controller = MoveAndGoController(
    audio: _SilentAudio(),
    clock: _FixedClock(),
    parentSettings: parentSettings,
    initialEnvironment: environment,
  );
  addTearDown(controller.dispose);
  final backdrop = AdventurePathBackdrop(
    controller: controller,
    groundColor: const Color(0xFF66BB6A),
  );
  final sprites = await tester.runAsync(
    () => Future.wait([
      _sprite(_forestBackdropPx),
      _sprite(_cityBackdropPx),
      _sprite(_pinePx),
      _sprite(_shopPx),
    ]),
  );
  backdrop.bindSprites(
    forestBackdrop: sprites![0],
    cityBackdrop: sprites[1],
    forestPine: sprites[2],
    cityShop: sprites[3],
  );
  backdrop.update(1.0);

  final recorder = _ImageRectRecorder();
  backdrop.render(recorder);
  return recorder.sourceWidths;
}

void main() {
  testWidgets('Forest Trail draws pines beside the path and never shop fronts', (
    tester,
  ) async {
    final sizes = await _renderedSpriteSizes(
      tester,
      MoveAndGoEnvironment.forestTrail,
    );

    expect(sizes, contains(_forestBackdropPx));
    expect(sizes, contains(_pinePx));
    expect(sizes, isNot(contains(_shopPx)));
    expect(sizes, isNot(contains(_cityBackdropPx)));
  });

  testWidgets('City Street draws shop fronts beside the path and never pines', (
    tester,
  ) async {
    final sizes = await _renderedSpriteSizes(
      tester,
      MoveAndGoEnvironment.cityStreet,
    );

    expect(sizes, contains(_cityBackdropPx));
    expect(sizes, contains(_shopPx));
    expect(sizes, isNot(contains(_pinePx)));
    expect(sizes, isNot(contains(_forestBackdropPx)));
  });
}
