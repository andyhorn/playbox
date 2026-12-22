import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/controllers/fire_map_flow.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/shape_sorter_controller.dart';
import 'package:playbox/flame/airplane_sky_game.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/fire_alarm_game.dart';
import 'package:playbox/flame/move_and_go_game.dart';
import 'package:playbox/flame/playbox_activity_game.dart';
import 'package:playbox/flame/shape_sorter_game.dart';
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

  testWidgets('fromCoverStageOffset round-trips toWorldStageOffset', (
    tester,
  ) async {
    const widgetSize = Size(1210, 834);
    tester.view.physicalSize = widgetSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final clock = _Clock();
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);
    final controller = MoveAndGoController(
      audio: _Audio(),
      clock: clock,
      parentSettings: settings,
      random: math.Random(1),
    );
    addTearDown(controller.dispose);
    final game = MoveAndGoGame(controller: controller);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GameWidget(game: game),
      ),
    );
    await tester.pump();

    for (final point in const [
      Offset(683, 512),
      Offset(340, 200),
      Offset(1020, 740),
    ]) {
      final widgetPoint = fromCoverStageOffset(widgetSize, point);
      final roundTripped = stage.toWorldStageOffset(game.camera, widgetPoint);
      expect(roundTripped.dx, closeTo(point.dx, 1e-3));
      expect(roundTripped.dy, closeTo(point.dy, 1e-3));
    }
  });

  testWidgets('all remaining games fill a wide screen with cover zoom', (
    tester,
  ) async {
    const widgetSize = Size(1210, 834);
    final expectedZoom = coverStageZoom(widgetSize);
    tester.view.physicalSize = widgetSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final clock = _Clock();
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);
    final audio = _Audio();

    final airplaneController = AirplaneSkyController(
      audio: audio,
      clock: clock,
      parentSettings: settings,
      random: math.Random(1),
    );
    addTearDown(airplaneController.dispose);
    final airplaneGame = AirplaneSkyGame(controller: airplaneController);

    final shapeController = ShapeSorterController(
      audio: audio,
      clock: clock,
      parentSettings: settings,
      random: math.Random(1),
    );
    addTearDown(shapeController.dispose);
    final shapeGame = ShapeSorterGame(controller: shapeController);

    final moveController = MoveAndGoController(
      audio: audio,
      clock: clock,
      parentSettings: settings,
      random: math.Random(1),
    );
    addTearDown(moveController.dispose);
    final moveGame = MoveAndGoGame(controller: moveController);

    final activityGame = PlayboxActivityGame(
      activity: ActivityRegistry.byId(ActivityId.letterFind),
      parentSettings: settings,
      audio: audio,
    );

    for (final game in [airplaneGame, shapeGame, moveGame, activityGame]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: GameWidget(game: game),
        ),
      );
      await tester.pump();
      expect(
        game.camera.viewfinder.zoom,
        closeTo(expectedZoom, 1e-6),
        reason: '${game.runtimeType} should use cover zoom',
      );
    }
  });
}
