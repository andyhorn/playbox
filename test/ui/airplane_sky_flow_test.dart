import 'package:flame/components.dart' show ParticleSystemComponent;
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/flame/airplane_sky_game.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/airplane_sky_stage.dart';
import 'package:playbox/ui/home_hold_button.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/worlds/world_assets.dart';

import '../helpers/storybook_fade.dart';

class _FakeAudioPort implements AudioPort {
  final List<({SoundCue cue, SoundIntensity intensity, double volume})> played =
      [];

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {
    played.add((cue: cue, intensity: intensity, volume: volume));
  }
}

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }

  @override
  DateTime now() => _now;
}

Future<void> _holdAndAdvance(
  WidgetTester tester,
  _FakeClock clock,
  Finder target,
  Duration duration,
) async {
  final gesture = await tester.startGesture(tester.getCenter(target));
  await tester.pump();
  clock.advance(duration);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
  await tester.pump();
}

Future<AirplaneSkyGame> _enterAirplaneSky(
  WidgetTester tester, {
  required _FakeAudioPort audio,
  required _FakeClock clock,
  SettingsStore? settings,
  Size surfaceSize = const Size(1366, 1024),
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    PlayboxApp(
      audio: audio,
      clock: clock,
      settings: settings ?? InMemorySettingsStore(),
    ),
  );
  await tester.pump();

  await tester.tap(find.bySemanticsLabel('Airplane Sky'));
  await tester.pump();
  await tester.pump();
  await pumpStorybookFade(tester);
  await tester.pump(const Duration(milliseconds: 50));

  return tester
      .widget<GameWidget<AirplaneSkyGame>>(
        find.byType(GameWidget<AirplaneSkyGame>),
      )
      .game!;
}

Offset _virtualToScreen(
  WidgetTester tester,
  AirplaneSkyGame game,
  Offset worldPoint,
) {
  final origin = tester.getTopLeft(find.byType(GameWidget<AirplaneSkyGame>));
  final local = game.camera.localToGlobal(
    Vector2(worldPoint.dx, worldPoint.dy),
  );
  return origin + Offset(local.x, local.y);
}

Future<void> _dragSkyToPosition(
  WidgetTester tester,
  AirplaneSkyGame game,
  Offset targetWorld,
) async {
  final from = _virtualToScreen(
    tester,
    game,
    Offset(targetWorld.dx, game.controller.airplanePosition.dy),
  );
  final to = _virtualToScreen(tester, game, targetWorld);

  final gesture = await tester.startGesture(from);
  await gesture.moveTo(to);
  await tester.pump(const Duration(milliseconds: 50));
  await gesture.up();
}

void main() {
  testWidgets(
    'opening Airplane Sky shows scrolling daytime sky, preloaded Airplane sprite, a labelled drag-to-fly sky with no Fly Up or Fly Down buttons, and zero Text',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));

      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );

      expect(find.byType(AirplaneSkyStage), findsOneWidget);
      expect(find.byType(GameWidget<AirplaneSkyGame>), findsOneWidget);
      expect(find.byType(HomeHoldButton), findsOneWidget);
      expect(find.bySemanticsLabel('Fly the Plane'), findsOneWidget);
      expect(find.bySemanticsLabel('Fly Up'), findsNothing);
      expect(find.bySemanticsLabel('Fly Down'), findsNothing);
      expect(find.byType(Text), findsNothing);
      expect(audio.played.last.cue, equals(SoundCue.airplaneSkyEntry));
      expect(game.controller.touchSlop, closeTo(18.0, 0.01));

      expect(
        game.world.children.whereType<AirplaneSkyBackdrop>(),
        hasLength(1),
      );
      expect(
        game.world.children.whereType<stage.NightSkyComponent>(),
        hasLength(1),
      );
      expect(
        game.world.children.whereType<AirplaneToyComponent>(),
        hasLength(1),
      );
      expect(game.controller.targets, isNotEmpty);
      expect(
        game.controller.airplanePosition.dx,
        equals(AirplaneSkyController.defaultAirplanePosition.dx),
      );

      await tester.runAsync(() => game.preloadSprites());
      await tester.pump();

      final airplane =
          game.world.children.whereType<AirplaneToyComponent>().single;
      expect(airplane.hasSprite, isTrue);
      expect(airplane.spriteAssetFile, equals(WorldAssets.airplaneSprite));
      expect(game.hasAllSpritesLoaded, isTrue);

      final scrollBefore = game.controller.skyScrollOffset;
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.controller.skyScrollOffset, greaterThan(scrollBefore));
    },
  );

  testWidgets(
    'dragging in the sky flies the plane to the finger in 2D with vertical nose-pitch tilt, always faces right, cruises level after lift, and a tap in empty sky flies there too',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );
      final airplane =
          game.world.children.whereType<AirplaneToyComponent>().single;

      Future<void> pumpFrames(int frames) async {
        for (var i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          expect(
            AirplaneSkyController.safeFlightBounds.contains(
              game.controller.airplanePosition,
            ),
            isTrue,
          );
          expect(airplane.scale.x, greaterThan(0));
        }
      }

      await tester.tapAt(const Offset(960, 260));
      await pumpFrames(30);
      expect(game.controller.airplanePosition.dx, closeTo(960, 2));
      expect(game.controller.airplanePosition.dy, closeTo(260, 14));
      expect(game.controller.airplanePitchRadians.abs(), lessThan(0.08));
      expect(game.controller.isBarrelRolling, isFalse);

      final finger = await tester.startGesture(const Offset(960, 300));
      await finger.moveTo(const Offset(400, 800));
      await pumpFrames(2);
      expect(game.controller.airplanePosition.dx, lessThan(960 - 40));
      expect(game.controller.airplanePosition.dy, greaterThan(260 + 40));
      expect(game.controller.airplanePitchRadians, greaterThan(0.1));
      await pumpFrames(35);
      expect(game.controller.airplanePosition.dx, closeTo(400, 2));
      expect(game.controller.airplanePosition.dy, closeTo(800, 2));
      expect(game.controller.airplanePitchRadians.abs(), lessThan(0.08));

      await finger.moveTo(const Offset(20, 20));
      await pumpFrames(2);
      expect(game.controller.airplanePitchRadians, lessThan(-0.15));
      await pumpFrames(40);
      expect(
        game.controller.airplanePosition.dx,
        closeTo(AirplaneSkyController.safeFlightBounds.left, 2),
      );
      expect(
        game.controller.airplanePosition.dy,
        closeTo(AirplaneSkyController.safeFlightBounds.top, 2),
      );

      await finger.up();
      final releasePosition = game.controller.airplanePosition;
      final scrollOnRelease = game.controller.skyScrollOffset;
      await pumpFrames(10);
      expect(game.controller.skyScrollOffset, greaterThan(scrollOnRelease));
      expect(
        game.controller.airplanePosition.dx,
        closeTo(releasePosition.dx, 2),
      );
      expect(
        (game.controller.airplanePosition.dy - releasePosition.dy).abs(),
        lessThan(30),
      );
    },
  );

  testWidgets(
    'flying vertically by dragging the sky through clouds, stars, and rainbow rings emits particles and audio, and 5 collectibles trigger celebration',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

      // Line up vertically with the first approaching cloud.
      final cloud = game.controller.targets.firstWhere(
        (t) => t.kind == AirplaneSkyTargetKind.cloud,
      );
      for (var i = 0; i < 80; i++) {
        if (!game.controller.targets.any((t) => t.id == cloud.id)) break;
        final current = game.controller.targets.firstWhere(
          (t) => t.id == cloud.id,
        );
        await _dragSkyToPosition(tester, game, current.position);
        expect(
          AirplaneSkyController.safeFlightBounds.contains(
            game.controller.airplanePosition,
          ),
          isTrue,
        );
      }

      expect(
        audio.played.any((e) => e.cue == SoundCue.cloudPuff),
        isTrue,
      );
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );

      // Line up vertically with 5 drifting stars / rainbow rings for celebration.
      var iterations = 0;
      while (!game.controller.isCelebrating && iterations < 500) {
        iterations += 1;
        final approaching = game.controller.targets
            .where(
              (t) =>
                  t.isCollectible &&
                  t.position.dx >= game.controller.airplanePosition.dx - 80,
            )
            .toList()
          ..sort((a, b) => a.position.dx.compareTo(b.position.dx));
        if (approaching.isNotEmpty) {
          await _dragSkyToPosition(tester, game, approaching.first.position);
        } else {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(
          AirplaneSkyController.safeFlightBounds.contains(
            game.controller.airplanePosition,
          ),
          isTrue,
        );
      }

      expect(game.controller.isCelebrating, isTrue);
      expect(
        audio.played.any(
          (e) =>
              e.cue == SoundCue.skyStarChime ||
              e.cue == SoundCue.rainbowRingChime,
        ),
        isTrue,
      );
      expect(
        audio.played.any(
          (e) =>
              e.cue == SoundCue.celebrationFanfare &&
              e.intensity == SoundIntensity.loudAlert,
        ),
        isTrue,
      );

      // Celebration finishes cleanly and play continues without menus or scores.
      clock.advance(const Duration(milliseconds: 1300));
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isCelebrating, isFalse);
      expect(game.controller.collectedCount, equals(0));
      expect(find.byType(Text), findsNothing);
    },
  );

  testWidgets(
    'Quiet Mode silences loudAlert celebration fanfare while preserving chimes and direct Airplane barrel roll',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));

      await tester.pumpWidget(
        PlayboxApp(
          audio: audio,
          clock: clock,
          settings: InMemorySettingsStore(),
        ),
      );
      await tester.pump();

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.byKey(const ValueKey('quietModeSwitch')));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Airplane Sky'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));

      final game = tester
          .widget<GameWidget<AirplaneSkyGame>>(
            find.byType(GameWidget<AirplaneSkyGame>),
          )
          .game!;
      expect(game.controller.isQuietMode, isTrue);
      audio.played.clear();

      // Direct tap on Airplane triggers barrel roll spin + bounce + airplaneBarrelRoll sound.
      await tester.tapAt(game.controller.airplanePosition);
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isBarrelRolling, isTrue);
      expect(
        audio.played.any((e) => e.cue == SoundCue.airplaneBarrelRoll),
        isTrue,
      );
      final airplane =
          game.world.children.whereType<AirplaneToyComponent>().single;
      expect(airplane.children.whereType<ScaleEffect>(), isNotEmpty);

      // Collect 5 collectibles by dragging the sky: celebration runs without loudAlert fanfare.
      var iterations = 0;
      while (!game.controller.isCelebrating && iterations < 500) {
        iterations += 1;
        final approaching = game.controller.targets
            .where(
              (t) =>
                  t.isCollectible &&
                  t.position.dx >= game.controller.airplanePosition.dx - 80,
            )
            .toList()
          ..sort((a, b) => a.position.dx.compareTo(b.position.dx));
        if (approaching.isNotEmpty) {
          await _dragSkyToPosition(tester, game, approaching.first.position);
        } else {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      expect(game.controller.isCelebrating, isTrue);
      expect(
        audio.played.where((e) => e.cue == SoundCue.celebrationFanfare),
        isEmpty,
      );
    },
  );

  testWidgets(
    'resting palm never freezes or fights a dragging finger',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

      Future<void> pumpFrames(int frames) async {
        for (var i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          expect(
            AirplaneSkyController.safeFlightBounds.contains(
              game.controller.airplanePosition,
            ),
            isTrue,
          );
        }
      }

      const palmStartY = 820.0;
      const palmMoveDy = 4.0;
      const palmRestY = palmStartY + palmMoveDy;
      final palm = await tester.startGesture(const Offset(200, palmStartY));
      await tester.pump(const Duration(milliseconds: 20));
      await palm.moveBy(const Offset(6, palmMoveDy));
      await pumpFrames(30);
      expect(game.controller.airplanePosition.dy, closeTo(palmRestY, 2));

      final finger = await tester.startGesture(const Offset(960, 500));
      await pumpFrames(4);
      expect(game.controller.airplanePosition.dy, closeTo(palmRestY, 2));
      await finger.moveTo(const Offset(960, 300));
      await pumpFrames(40);
      expect(game.controller.airplanePosition.dy, closeTo(300, 2));

      await palm.moveBy(const Offset(0, -200));
      await pumpFrames(10);
      expect(game.controller.airplanePosition.dy, closeTo(300, 2));

      await finger.up();
      await pumpFrames(20);
      expect(game.controller.airplanePosition.dy, closeTo(300, 14));

      final heightBeforeTap = game.controller.airplanePosition.dy;
      final tapAirplane = await tester.startGesture(
        _virtualToScreen(tester, game, game.controller.airplanePosition),
      );
      await tester.pump(const Duration(milliseconds: 30));
      await tapAirplane.up();
      await tester.pump(const Duration(milliseconds: 30));
      expect(game.controller.isBarrelRolling, isTrue);
      expect(
        audio.played.any((e) => e.cue == SoundCue.airplaneBarrelRoll),
        isTrue,
      );
      expect(
        (game.controller.airplanePosition.dy - heightBeforeTap).abs(),
        lessThan(20),
      );
      await palm.up();
      await pumpFrames(2);

      final steeringFinger = await tester.startGesture(const Offset(960, 650));
      final secondPalm = await tester.startGesture(const Offset(720, 820));
      await secondPalm.moveBy(const Offset(5, 3));
      await pumpFrames(30);
      expect(game.controller.airplanePosition.dy, closeTo(650, 2));
      await steeringFinger.up();
      await pumpFrames(20);
      expect(game.controller.airplanePosition.dy, closeTo(650, 14));
      await secondPalm.up();
      await tester.pump(const Duration(milliseconds: 30));

      // 0.8s Home hold returns cleanly to Home Hub.
      await _holdAndAdvance(
        tester,
        clock,
        find.byType(HomeHoldButton),
        const Duration(milliseconds: 800),
      );
      await pumpStorybookFade(tester);
      expect(find.byType(AirplaneSkyStage), findsNothing);
      expect(find.bySemanticsLabel('Airplane Sky'), findsOneWidget);
    },
  );

  testWidgets(
    'a cancelled pointer never rolls the plane and frees steering',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

      final planeScreen = _virtualToScreen(
        tester,
        game,
        game.controller.airplanePosition,
      );
      final planeGesture = await tester.startGesture(planeScreen);
      await tester.pump(const Duration(milliseconds: 30));
      await planeGesture.cancel();
      await tester.pump(const Duration(milliseconds: 30));
      expect(game.controller.isBarrelRolling, isFalse);
      expect(
        audio.played.any((e) => e.cue == SoundCue.airplaneBarrelRoll),
        isFalse,
      );

      final steerer = await tester.startGesture(const Offset(960, 500));
      await steerer.moveTo(const Offset(960, 300));
      await tester.pump(const Duration(milliseconds: 50));
      await steerer.cancel();
      await tester.pump(const Duration(milliseconds: 50));

      final newFinger = await tester.startGesture(const Offset(960, 750));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(game.controller.airplanePosition.dy, closeTo(750, 2));
      await newFinger.up();
      await tester.pump(const Duration(milliseconds: 30));
    },
  );

  testWidgets('holding Home does not steer the plane', (tester) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterAirplaneSky(
      tester,
      audio: audio,
      clock: clock,
    );
    final startY = game.controller.airplanePosition.dy;

    final hold = await tester.startGesture(
      tester.getCenter(find.byType(HomeHoldButton)),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect((game.controller.airplanePosition.dy - startY).abs(), lessThan(20));
    expect(game.controller.airplanePitchRadians.abs(), lessThan(0.08));
    await hold.up();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(AirplaneSkyStage), findsOneWidget);
    expect((game.controller.airplanePosition.dy - startY).abs(), lessThan(20));
  });

  testWidgets(
    'Wind-Down switches to starry night where sky drags do nothing, plays yawns/chimes with Zzz on touches, and Wake Up or new day restores daytime drag flight',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

      expect(find.bySemanticsLabel('Fly the Plane'), findsOneWidget);

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(game.controller.isSleeping, isTrue);
      expect(game.controller.targets, isEmpty);
      expect(game.backgroundColor(), equals(AirplaneSkyGame.nightSkyColor));
      expect(find.bySemanticsLabel('Fly the Plane'), findsOneWidget);

      final sleepY = game.controller.airplanePosition.dy;
      await tester.tapAt(const Offset(683, 512));
      await tester.pump(const Duration(milliseconds: 50));

      final dragFromPlane = await tester.startGesture(
        _virtualToScreen(tester, game, game.controller.airplanePosition),
      );
      await dragFromPlane.moveTo(const Offset(683, 200));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await dragFromPlane.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        audio.played.map((e) => e.cue),
        equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
      );
      expect(game.controller.isBarrelRolling, isFalse);
      expect(
        (game.controller.airplanePosition.dy - sleepY).abs(),
        lessThan(25),
      );
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );

      // Wake Up via Parent Corner restores daytime sky, drifting targets, and drag flight.
      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('Wake Up'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(game.controller.isSleeping, isFalse);
      expect(game.controller.targets, isNotEmpty);
      expect(find.bySemanticsLabel('Fly the Plane'), findsOneWidget);
      expect(
        game.backgroundColor(),
        isNot(equals(AirplaneSkyGame.nightSkyColor)),
      );

      final beforeClimbY = game.controller.airplanePosition.dy;
      await _dragSkyToPosition(
        tester,
        game,
        Offset(game.controller.airplanePosition.dx, 250),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(game.controller.airplanePosition.dy, lessThan(beforeClimbY - 40));

      // Starting a new calendar day while sleeping also restores daytime flight.
      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();
      expect(game.controller.isSleeping, isTrue);

      clock.advance(const Duration(hours: 12));
      await tester.pump(const Duration(seconds: 1));
      expect(game.controller.isSleeping, isFalse);
      expect(game.controller.targets, isNotEmpty);
      expect(find.bySemanticsLabel('Fly the Plane'), findsOneWidget);
      final letterboxFill = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(GameWidget<AirplaneSkyGame>),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(
        (letterboxFill.decoration as BoxDecoration).color,
        isNot(equals(AirplaneSkyGame.nightSkyColor)),
      );
    },
  );

  testWidgets(
    'compact landscape viewport (667x375) lets a sky drag fly the plane and a tap roll it, with no buttons and zero Text',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
        surfaceSize: const Size(667, 375),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(Text), findsNothing);
      expect(find.bySemanticsLabel('Fly the Plane'), findsOneWidget);
      expect(find.bySemanticsLabel('Fly Up'), findsNothing);
      expect(find.bySemanticsLabel('Fly Down'), findsNothing);
      expect(game.controller.touchSlop, closeTo(18.0 / (375 / 1024), 0.01));

      // Dragging the sky flies the plane in 2D toward the finger.
      final startPos = game.controller.airplanePosition;
      await _dragSkyToPosition(tester, game, const Offset(600, 250));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(game.controller.airplanePosition.dx, greaterThan(startPos.dx + 40));
      expect(game.controller.airplanePosition.dy, lessThan(startPos.dy - 40));

      // Verify direct Airplane tap still triggers barrel roll on compact viewport.
      audio.played.clear();
      final planeScreen = _virtualToScreen(
        tester,
        game,
        game.controller.airplanePosition,
      );
      await tester.tapAt(planeScreen);
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isBarrelRolling, isTrue);
      expect(
        audio.played.any((e) => e.cue == SoundCue.airplaneBarrelRoll),
        isTrue,
      );
    },
  );
}
