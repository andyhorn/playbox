import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_map_flow.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/fire_alarm_game.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';

class _Clock implements Clock {
  @override
  DateTime now() => DateTime(2026, 12, 20, 10);
}

class _Audio implements AudioPort {
  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1,
  }) {}
}

void main() {
  group('coverStageZoom', () {
    test('is 1 when the widget is exactly the stage', () {
      expect(coverStageZoom(const Size(1366, 1024)), 1);
    });

    test('fills the width of a wider widget and crops top and bottom', () {
      const size = Size(1210, 834);
      final zoom = coverStageZoom(size);

      expect(zoom, closeTo(1210 / 1366, 1e-6));
      expect(1024 * zoom, greaterThanOrEqualTo(size.height));
    });

    test('fills the height of a narrower widget', () {
      const size = Size(1000, 1024);

      expect(coverStageZoom(size), 1);
    });

    test('always covers the widget on both sides', () {
      for (final size in const [
        Size(1210, 834),
        Size(1194, 834),
        Size(1366, 1024),
        Size(2752, 2064),
        Size(1112, 834),
      ]) {
        final zoom = coverStageZoom(size);
        expect(1366 * zoom, greaterThanOrEqualTo(size.width - 1e-9));
        expect(1024 * zoom, greaterThanOrEqualTo(size.height - 1e-9));
      }
    });
  });

  testWidgets('the Fire Station fills a wide screen and maps taps back', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1210, 834);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final clock = _Clock();
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);
    final flow = FireMapFlow(
      audio: _Audio(),
      clock: clock,
      parentSettings: settings,
      random: math.Random(3),
    );
    addTearDown(flow.dispose);
    final game = FireAlarmGame(flow: flow);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GameWidget(game: game),
      ),
    );
    await tester.pump();

    final zoom = game.camera.viewfinder.zoom;
    expect(zoom, closeTo(1210 / 1366, 1e-6));

    final center = stage.toWorldStageOffset(
      game.camera,
      const Offset(605, 417),
    );
    expect(center.dx, closeTo(683, 1e-3));
    expect(center.dy, closeTo(512, 1e-3));

    final topLeft = stage.toWorldStageOffset(game.camera, Offset.zero);
    expect(topLeft.dx, closeTo(0, 1e-3));
    expect(topLeft.dy, closeTo(512 - 417 / zoom, 1e-3));
    expect(topLeft.dy, greaterThan(0));
  });
}
