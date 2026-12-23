import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flame/components.dart'
    show Anchor, ParticleSystemComponent, PositionComponent;
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flame/particles.dart' show ComposedParticle;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/flame/airplane_sky_backdrop.dart';
import 'package:playbox/flame/airplane_sky_game.dart';
import 'package:playbox/flame/airplane_toy.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/airplane_sky_stage.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/worlds/world_assets.dart';

import '../helpers/fake_rive_actor_port.dart';
import '../helpers/home_button.dart';
import '../helpers/raster.dart';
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
  RiveActorPort riveActors = const NoRiveActorPort(),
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
      riveActors: riveActors,
    ),
  );
  await tester.pump();
  return _openAirplaneSky(tester);
}

Future<AirplaneSkyGame> _openAirplaneSky(WidgetTester tester) async {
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

Future<void> _settleSprites(WidgetTester tester, AirplaneSkyGame game) async {
  await tester.runAsync(() => game.preloadSprites());
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

Future<void> _flyUntilCelebrating(
  WidgetTester tester,
  AirplaneSkyGame game,
) async {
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
}

List<int> _starsPerOrigin(AirplaneSkyGame game) => [
      for (final system
          in game.world.children.whereType<stage.FloatingStarParticles>())
        (system.particle! as ComposedParticle).children.length,
    ];

Future<Color> _drawnColor(
  WidgetTester tester,
  PositionComponent component,
  Offset point,
) async {
  final width = component.size.x.toInt();
  final pixels = await tester.runAsync(
    () => rasterize(
      component.render,
      width: width,
      height: component.size.y.toInt(),
    ),
  );
  return pixelAt(pixels!, width, point);
}

Matcher _isDimmedFrom(Color day) {
  final night = nightTintColor(day, 1);
  const tolerance = 0.02;
  return isA<Color>()
      .having((c) => c.a, 'alpha', closeTo(1, tolerance))
      .having((c) => c.r, 'red', closeTo(night.r, tolerance))
      .having((c) => c.g, 'green', closeTo(night.g, tolerance))
      .having((c) => c.b, 'blue', closeTo(night.b, tolerance));
}

Future<void> _setWindDown(
  WidgetTester tester,
  _FakeClock clock, {
  required bool asleep,
}) async {
  await _holdAndAdvance(
    tester,
    clock,
    find.bySemanticsLabel('Parent Gate'),
    const Duration(seconds: 3),
  );
  await tester.tap(find.text(asleep ? 'Sleep Now' : 'Wake Up'));
  await tester.pump();
  await tester.tap(find.byTooltip('Close Parent Corner'));
  await tester.pump();
}

Future<void> _pumpSeconds(WidgetTester tester, double seconds) async {
  final steps = (seconds * 10).round();
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<ByteData> _drawnHotspots(WidgetTester tester, AirplaneSkyGame game) async {
  final layer = game.world.children.whereType<SkyTargetsLayer>().single;
  return (await tester.runAsync(() => rasterize(layer.render)))!;
}

int _maxAlpha(ByteData pixels) {
  var highest = 0;
  for (var i = 3; i < pixels.lengthInBytes; i += 4) {
    highest = math.max(highest, pixels.getUint8(i));
  }
  return highest;
}

Future<void> _sleepNow(WidgetTester tester, _FakeClock clock) =>
    _setWindDown(tester, clock, asleep: true);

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

      final game = await _enterAirplaneSky(tester, audio: audio, clock: clock);

      expect(find.byType(AirplaneSkyStage), findsOneWidget);
      expect(find.byType(GameWidget<AirplaneSkyGame>), findsOneWidget);
      expect(find.byType(HomeButton), findsOneWidget);
      expect(find.bySemanticsLabel('Fly the Plane'), findsOneWidget);
      expect(find.bySemanticsLabel('Fly Up'), findsNothing);
      expect(find.bySemanticsLabel('Fly Down'), findsNothing);
      expect(find.byType(Text), findsNothing);
      expect(audio.played.first.cue, equals(SoundCue.airplaneSkyEntry));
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
        game.world.children.whereType<RiveActorSlot<AirplaneToyComponent>>(),
        hasLength(1),
      );
      expect(game.airplaneSlot.fallback.isMounted, isTrue);
      expect(game.controller.targets, isNotEmpty);
      expect(
        game.controller.airplanePosition.dx,
        equals(AirplaneSkyController.defaultAirplanePosition.dx),
      );

      await tester.runAsync(() => game.preloadSprites());
      await tester.pump();

      final airplane = game.airplaneSlot.fallback;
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
      final game = await _enterAirplaneSky(tester, audio: audio, clock: clock);
      final airplane = game.airplaneSlot.fallback;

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
      final game = await _enterAirplaneSky(tester, audio: audio, clock: clock);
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

      expect(audio.played.any((e) => e.cue == SoundCue.cloudPuff), isTrue);
      await tester.pump(const Duration(milliseconds: 16));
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
      await tester.pump(const Duration(milliseconds: 16));
      expect(_starsPerOrigin(game), equals([7, 7, 7, 7, 7]));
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
      final airplane = game.airplaneSlot.fallback;
      expect(airplane.children.whereType<ScaleEffect>(), isNotEmpty);

      // Collect 5 collectibles by dragging the sky: celebration runs without loudAlert fanfare.
      await _flyUntilCelebrating(tester, game);

      expect(game.controller.isCelebrating, isTrue);
      await tester.pump(const Duration(milliseconds: 16));
      expect(_starsPerOrigin(game), equals([3, 3, 3, 3, 3]));
      expect(
        audio.played.where((e) => e.cue == SoundCue.celebrationFanfare),
        isEmpty,
      );
    },
  );

  testWidgets('resting palm never freezes or fights a dragging finger', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterAirplaneSky(tester, audio: audio, clock: clock);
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

    // Two-tap Home returns cleanly to Home Hub.
    await tapHomeToReturn(tester);
    await pumpStorybookFade(tester);
    expect(find.byType(AirplaneSkyStage), findsNothing);
    expect(find.bySemanticsLabel('Airplane Sky'), findsOneWidget);
  });

  testWidgets('a cancelled pointer never rolls the plane and frees steering', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterAirplaneSky(tester, audio: audio, clock: clock);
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
  });

  testWidgets('touching Home does not steer the plane', (tester) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterAirplaneSky(tester, audio: audio, clock: clock);
    final startY = game.controller.airplanePosition.dy;

    final hold = await tester.startGesture(
      tester.getCenter(find.byType(HomeButton)),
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
      final game = await _enterAirplaneSky(tester, audio: audio, clock: clock);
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
      expect(game.controller.touchSlop, closeTo(18.0 / (667 / 1366), 0.01));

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

  testWidgets(
    'the Airplane shows its sprite and follows the controller without a Rive file',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(tester, audio: audio, clock: clock);
      await _settleSprites(tester, game);

      final slot = game.airplaneSlot;
      expect(slot.isShowingRive, isFalse);
      expect(slot.fallback.isMounted, isTrue);
      expect(slot.fallback.hasSprite, isTrue);
      expect(slot.fallback.size, equals(Vector2(216, 128)));

      void expectCentredOnController() {
        final expected = game.controller.airplanePosition;
        expect(slot.fallback.absoluteCenter.x, closeTo(expected.dx, 0.01));
        expect(slot.fallback.absoluteCenter.y, closeTo(expected.dy, 0.01));
      }

      expectCentredOnController();
      final startPosition = game.controller.airplanePosition;

      await tester.tapAt(const Offset(960, 260));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expectCentredOnController();
      }
      expect(game.controller.airplanePosition.dx, closeTo(960, 2));
      expect(
        game.controller.airplanePosition.dx,
        isNot(closeTo(startPosition.dx, 100)),
      );

      final finger = await tester.startGesture(const Offset(960, 260));
      await finger.moveTo(const Offset(960, 800));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 16));
      expect(slot.fallback.angle, greaterThan(0.1));
      await finger.up();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      await tester.tapAt(game.controller.airplanePosition);
      var steepestAngle = 0.0;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        steepestAngle = math.max(steepestAngle, slot.fallback.angle.abs());
        expectCentredOnController();
      }
      expect(steepestAngle, greaterThan(2.5));
      expect(slot.fallback.angle.abs(), lessThan(0.1));
      expect(slot.angle, equals(0));
    },
  );

  testWidgets('the propeller spins by day and rests open in Wind-Down', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterAirplaneSky(tester, audio: audio, clock: clock);
    await _settleSprites(tester, game);
    final toy = game.airplaneSlot.fallback;
    final propeller = toy.propeller;

    expect(propeller.hasSprite, isTrue);
    expect(
      propeller.spriteAssetFile,
      equals(WorldAssets.airplanePropellerSprite),
    );
    expect(propeller.parent, same(toy));
    expect(propeller.size, equals(toy.size));
    expect(propeller.anchor, equals(const Anchor(0.5, 0.53)));
    expect(propeller.position.x, closeTo(toy.size.x * 0.5, 0.001));
    expect(propeller.position.y, closeTo(toy.size.y * 0.53, 0.001));

    final daySamples = <double>[];
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      daySamples.add(propeller.scale.y);
    }
    expect(daySamples.every((y) => y >= 0.1 && y <= 1), isTrue);
    final daySwing = daySamples.reduce(math.max) - daySamples.reduce(math.min);
    expect(daySwing, greaterThan(0.5));
    expect(daySamples.toSet().length, greaterThan(10));
    const noseCone = Offset(190, 70);
    const upperBlade = Offset(206, 45);
    final dayNose = await _drawnColor(tester, toy, noseCone);
    final dayBlade = await _drawnColor(tester, propeller, upperBlade);
    expect(dayNose.a, closeTo(1, 0.01));
    expect(dayBlade.a, closeTo(1, 0.01));

    await _sleepNow(tester, clock);
    expect(game.controller.isSleeping, isTrue);
    await _pumpSeconds(tester, 3);

    final nightSamples = <double>[];
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      nightSamples.add(propeller.scale.y);
    }
    expect(nightSamples, everyElement(equals(1.0)));

    expect(
      await _drawnColor(tester, toy, noseCone),
      _isDimmedFrom(dayNose),
    );
    expect(
      await _drawnColor(tester, propeller, upperBlade),
      _isDimmedFrom(dayBlade),
    );
  });

  testWidgets(
    'Airplane Sky layers stack sky, sun, hills, night sky, atmosphere, Hotspots, then the Airplane',
    (tester) async {
      final game = await _enterAirplaneSky(
        tester,
        audio: _FakeAudioPort(),
        clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
      );
      await _settleSprites(tester, game);

      final layers = game.world.children.toList();
      expect(layers, [
        isA<AirplaneSkyBackdrop>(),
        isA<SkySunComponent>(),
        isA<ScrollingHillsComponent>(),
        isA<ScrollingHillsComponent>(),
        isA<stage.NightSkyComponent>(),
        isA<stage.SleepAtmosphereComponent>(),
        isA<SkyTargetsLayer>(),
        isA<RiveActorSlot<AirplaneToyComponent>>(),
      ]);
      expect(
        [
          for (final hills in layers.whereType<ScrollingHillsComponent>())
            hills.imageFile,
        ],
        equals([
          WorldAssets.airplaneSkyHillsFar,
          WorldAssets.airplaneSkyHillsNear,
        ]),
      );
    },
  );

  testWidgets('Airplane Sky eases into Wind-Down and back out', (tester) async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
    final game = await _enterAirplaneSky(
      tester,
      audio: _FakeAudioPort(),
      clock: clock,
    );

    void expectEveryLayerReadsTheFade() {
      final night = game.fade.nightness;
      final layers = game.world.children;
      final nightSky = layers.whereType<stage.NightSkyComponent>().single;
      final atmosphere =
          layers.whereType<stage.SleepAtmosphereComponent>().single;
      final toy = game.airplaneSlot.fallback;
      expect(nightSky.opacity!(), equals(night));
      expect(nightSky.isVisible(), isTrue);
      expect(atmosphere.level(), equals(night));
      expect(layers.whereType<AirplaneSkyBackdrop>().single.nightness(),
          equals(night));
      expect(layers.whereType<SkySunComponent>().single.nightness(),
          equals(night));
      for (final hills in layers.whereType<ScrollingHillsComponent>()) {
        expect(hills.nightness(), equals(night), reason: hills.imageFile);
      }
      expect(layers.whereType<SkyTargetsLayer>().single.nightness(),
          equals(night));
      expect(toy.nightness(), equals(night));
      expect(toy.propeller.nightness(), equals(night));
    }

    expect(game.fade.nightness, equals(0));
    expectEveryLayerReadsTheFade();

    await _setWindDown(tester, clock, asleep: true);
    await _pumpSeconds(tester, 1.25);
    expect(game.fade.nightness, inExclusiveRange(0, 1));
    expectEveryLayerReadsTheFade();

    await _pumpSeconds(tester, 3);
    expect(game.fade.nightness, equals(1));
    expectEveryLayerReadsTheFade();

    await _setWindDown(tester, clock, asleep: false);
    await _pumpSeconds(tester, 1.25);
    expect(game.fade.nightness, inExclusiveRange(0, 1));
    expectEveryLayerReadsTheFade();

    await _pumpSeconds(tester, 3);
    expect(game.fade.nightness, equals(0));
  });

  testWidgets('an Airplane Sky opened during Wind-Down is fully night', (
    tester,
  ) async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      PlayboxApp(
        audio: _FakeAudioPort(),
        clock: clock,
        settings: InMemorySettingsStore(),
      ),
    );
    await tester.pump();
    await _setWindDown(tester, clock, asleep: true);

    final game = await _openAirplaneSky(tester);
    await _settleSprites(tester, game);

    expect(game.controller.isSleeping, isTrue);
    expect(game.fade.nightness, equals(1));
    expect(_maxAlpha(await _drawnHotspots(tester, game)), equals(0));
  });

  testWidgets('Airplane Sky stars and moon sit inside the open sky', (
    tester,
  ) async {
    final game = await _enterAirplaneSky(
      tester,
      audio: _FakeAudioPort(),
      clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
    );
    final layers = game.world.children;
    final nightSky = layers.whereType<stage.NightSkyComponent>().single;
    final atmosphere =
        layers.whereType<stage.SleepAtmosphereComponent>().single;

    void expectInOpenSky(Rect bounds, String name) {
      expect(
        airplaneSkyOpenSky.contains(bounds.topLeft) &&
            airplaneSkyOpenSky.contains(bounds.bottomRight),
        isTrue,
        reason: '$name at $bounds leaves the open sky',
      );
    }

    expect(nightSky.starCenters, hasLength(10));
    for (var i = 0; i < nightSky.starCenters.length; i++) {
      final star = Rect.fromCircle(
        center: nightSky.starCenters[i],
        radius: nightSky.starRadii[i],
      );
      expectInOpenSky(star, 'star $i');
    }
    final moon = Rect.fromCircle(
      center: nightSky.moonCenterPixels,
      radius: nightSky.moonRadius,
    );
    expectInOpenSky(moon, 'moon');
    expect(atmosphere.starlightBounds, hasLength(6));
    for (final glint in atmosphere.starlightBounds) {
      expectInOpenSky(glint, 'starlight');
    }
  });

  testWidgets(
    'sky Hotspots fade out where they are when Wind-Down starts',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
      );
      await _settleSprites(tester, game);

      final day = await _drawnHotspots(tester, game);
      expect(_maxAlpha(day), equals(255));

      await _setWindDown(tester, clock, asleep: true);
      expect(game.controller.targets, isEmpty);
      final start = await _drawnHotspots(tester, game);
      expect(_maxAlpha(start), equals(255));

      await _pumpSeconds(tester, 0.5);
      final early = await _drawnHotspots(tester, game);
      expect(game.controller.targets, isEmpty);
      expect(_maxAlpha(early), lessThan(255));

      await _pumpSeconds(tester, 0.75);
      final half = await _drawnHotspots(tester, game);
      expect(game.controller.targets, isEmpty);
      expect(game.fade.nightness, inExclusiveRange(0, 1));
      expect(_maxAlpha(half), lessThan(_maxAlpha(early)));
      expect(
        _maxAlpha(half) / 255,
        closeTo(1 - game.fade.nightness, 0.02),
      );

      final startBounds = litBounds(start, 1366);
      final halfBounds = litBounds(half, 1366);
      expect((halfBounds.center - startBounds.center).distance, lessThan(8));
      expect((halfBounds.width - startBounds.width).abs(), lessThan(10));
      expect((halfBounds.height - startBounds.height).abs(), lessThan(10));

      await _pumpSeconds(tester, 3);
      expect(game.fade.nightness, equals(1));
      expect(game.controller.targets, isEmpty);
      expect(_maxAlpha(await _drawnHotspots(tester, game)), equals(0));
    },
  );

  testWidgets('waking mid-fade shows the new Hotspots at full strength', (
    tester,
  ) async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterAirplaneSky(
      tester,
      audio: _FakeAudioPort(),
      clock: clock,
    );
    await _settleSprites(tester, game);
    await _setWindDown(tester, clock, asleep: true);
    await _pumpSeconds(tester, 1);
    final dimming = game.fade.nightness;
    expect(dimming, inExclusiveRange(0, 1));

    await _setWindDown(tester, clock, asleep: false);
    await _pumpSeconds(tester, 0.2);

    expect(game.fade.nightness, inExclusiveRange(0, 1));
    expect(game.controller.isSleeping, isFalse);
    expect(game.controller.targets, isNotEmpty);
    expect(_maxAlpha(await _drawnHotspots(tester, game)), equals(255));
  });

  testWidgets('a Rive Airplane receives sleep, pitch and celebration', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final rive = FakeRiveActorPort();
    final game = await _enterAirplaneSky(
      tester,
      audio: audio,
      clock: clock,
      riveActors: rive,
    );
    await _settleSprites(tester, game);

    expect(rive.bindings, hasLength(1));
    expect(game.airplaneSlot.isShowingRive, isTrue);
    final calls = rive.bindings.single.calls;
    expect(
      calls,
      containsAllInOrder([
        'bool:isSleeping:false',
        startsWith('number:pitch:'),
        'bool:isCelebrating:false',
        'apply',
      ]),
    );

    List<double> pitches() => [
          for (final call in calls)
            if (call.startsWith('number:pitch:'))
              double.parse(call.substring('number:pitch:'.length)),
        ];
    final pitchCountAtRest = pitches().length;

    final finger = await tester.startGesture(const Offset(960, 300));
    await finger.moveTo(const Offset(400, 800));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await finger.up();
    final dragPitches = pitches().skip(pitchCountAtRest);
    expect(dragPitches, isNotEmpty);
    expect(dragPitches.any((pitch) => pitch > 0.1), isTrue);

    await _flyUntilCelebrating(tester, game);
    expect(game.controller.isCelebrating, isTrue);
    await tester.pump(const Duration(milliseconds: 16));
    expect(calls, contains('bool:isCelebrating:true'));

    clock.advance(const Duration(milliseconds: 1300));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(game.controller.isCelebrating, isFalse);
    expect(
      calls.lastWhere((c) => c.startsWith('bool:isCelebrating:')),
      equals('bool:isCelebrating:false'),
    );

    await _sleepNow(tester, clock);
    expect(game.controller.isSleeping, isTrue);
    await tester.pump();
    expect(calls, contains('bool:isSleeping:true'));
  });

  testWidgets(
    'a Rive Airplane rolls and bounces once per tap without Flame effects',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final rive = FakeRiveActorPort();
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
        riveActors: rive,
      );
      await _settleSprites(tester, game);
      final calls = rive.bindings.single.calls;
      int count(String call) => calls.where((c) => c == call).length;

      int sparkles() =>
          game.world.children.whereType<ParticleSystemComponent>().length;

      for (var tap = 1; tap <= 2; tap++) {
        final sparklesBefore = sparkles();
        await tester.tapAt(game.controller.airplanePosition);
        await tester.pump(const Duration(milliseconds: 50));

        expect(sparkles(), greaterThan(sparklesBefore));

        expect(game.controller.isBarrelRolling, isTrue);
        expect(count('fire:barrelRoll'), equals(tap));
        expect(count('fire:bounce'), equals(tap));
        expect(game.airplaneSlot.children.whereType<ScaleEffect>(), isEmpty);
        expect(
          game.airplaneSlot.fallback.children.whereType<ScaleEffect>(),
          isEmpty,
        );

        for (var i = 0; i < 20 && game.controller.isBarrelRolling; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(game.controller.isBarrelRolling, isFalse);
        clock.advance(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 50));
      }
    },
  );

  testWidgets('leaving Airplane Sky disposes the Rive Airplane', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final rive = FakeRiveActorPort();
    final game = await _enterAirplaneSky(
      tester,
      audio: audio,
      clock: clock,
      riveActors: rive,
    );
    await _settleSprites(tester, game);
    expect(rive.bindings, hasLength(1));
    expect(rive.bindings.first.disposeCount, equals(0));

    await tapHomeToReturn(tester);
    await pumpStorybookFade(tester);
    expect(find.byType(AirplaneSkyStage), findsNothing);
    expect(rive.bindings.first.disposeCount, equals(1));

    final reentered = await _openAirplaneSky(tester);
    await _settleSprites(tester, reentered);
    expect(rive.bindings, hasLength(2));
    expect(rive.bindings.last.disposeCount, equals(0));
    expect(reentered.airplaneSlot.isShowingRive, isTrue);
  });
}
