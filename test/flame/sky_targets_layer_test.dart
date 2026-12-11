import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flame/game.dart';
import 'package:flutter/material.dart' hide Image;
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/airplane_sky_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';

import '../helpers/raster.dart';

const int _width = 1366;
const int _height = 1024;

Rect _litBoundsWithin(ByteData pixels, Rect window) {
  var left = _width, top = _height, right = -1, bottom = -1;
  for (var y = window.top.floor(); y < window.bottom.ceil(); y++) {
    for (var x = window.left.floor(); x < window.right.ceil(); x++) {
      if (pixels.getUint8((y * _width + x) * 4 + 3) == 0) continue;
      left = math.min(left, x);
      right = math.max(right, x);
      top = math.min(top, y);
      bottom = math.max(bottom, y);
    }
  }
  return Rect.fromLTRB(
    left.toDouble(),
    top.toDouble(),
    right + 1.0,
    bottom + 1.0,
  );
}

(double, double) _plan(AirplaneSkyTargetKind kind) => switch (kind) {
  AirplaneSkyTargetKind.cloud => (2.32, 1.56),
  AirplaneSkyTargetKind.star => (2.0, 2.0),
  AirplaneSkyTargetKind.rainbowRing => (1.62, 2.51),
};

void main() {
  testWidgets('each Hotspot image fits the box the plan gives its kind', (
    tester,
  ) async {
    final controller = AirplaneSkyController(
      audio: const SilentAudioPort(),
      clock: const SystemClock(),
      parentSettings: ParentSettingsController(
        settings: InMemorySettingsStore(),
        clock: const SystemClock(),
      ),
      random: math.Random(1),
    );
    addTearDown(controller.dispose);
    final layer = SkyTargetsLayer(controller: controller, nightness: () => 0);
    final game = FlameGame();
    await tester.pumpWidget(
      MaterialApp(home: GameWidget<FlameGame>(game: game)),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await game.world.add(layer);
      await game.ready();
      await layer.ensureSpritesLoaded();
    });
    layer.syncTargets();
    final pixels = (await tester.runAsync(
      () => rasterize(layer.render, width: _width, height: _height),
    ))!;

    expect(controller.targets.map((t) => t.kind).toSet(), hasLength(3));
    for (final target in controller.targets) {
      final (widthFactor, heightFactor) = _plan(target.kind);
      final window = Rect.fromCenter(
        center: target.position,
        width: target.radius * 4,
        height: target.radius * 4,
      );
      final bounds = _litBoundsWithin(pixels, window);
      final pulseAllowance = 1.1;
      final boxWidth = target.radius * widthFactor * pulseAllowance;
      final boxHeight = target.radius * heightFactor * pulseAllowance;
      final reason = '${target.kind.name} at ${target.position}';

      expect(bounds.width, lessThanOrEqualTo(boxWidth), reason: reason);
      expect(bounds.height, lessThanOrEqualTo(boxHeight), reason: reason);
      expect(
        math.max(bounds.width / boxWidth, bounds.height / boxHeight),
        greaterThan(0.8),
        reason: reason,
      );
      expect((bounds.center - target.position).distance, lessThan(10));
    }
  });
}
