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
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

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

Future<void> _stepTowardAltitude(
  WidgetTester tester,
  AirplaneSkyGame game,
  double targetY, {
  required Offset flyUpCenter,
  required Offset flyDownCenter,
}) async {
  final deltaY = targetY - game.controller.airplanePosition.dy;
  if (deltaY < -20) {
    final hold = await tester.startGesture(flyUpCenter);
    await tester.pump(const Duration(milliseconds: 50));
    await hold.up();
  } else if (deltaY > 20) {
    final hold = await tester.startGesture(flyDownCenter);
    await tester.pump(const Duration(milliseconds: 50));
    await hold.up();
  } else {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets(
    'opening Airplane Sky shows scrolling daytime sky, preloaded Airplane sprite, Fly Up and Fly Down buttons clear of Home and Parent Gate, and zero Text',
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
      expect(find.byType(AltitudeHoldButton), findsNWidgets(2));
      expect(find.bySemanticsLabel('Fly Up'), findsOneWidget);
      expect(find.bySemanticsLabel('Fly Down'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
      expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);
      expect(find.byType(Text), findsNothing);
      expect(audio.played.last.cue, equals(SoundCue.airplaneSkyEntry));

      // Verify clean bottom-right stacking and clearance from Home & Parent Gate on 1366x1024.
      final homeRect = tester.getRect(find.byType(HomeHoldButton));
      final parentGateRect = tester.getRect(
        find.bySemanticsLabel('Parent Gate'),
      );
      final flyUpRect = tester.getRect(find.bySemanticsLabel('Fly Up'));
      final flyDownRect = tester.getRect(find.bySemanticsLabel('Fly Down'));

      expect(flyUpRect.bottom, lessThan(flyDownRect.top));
      expect(flyUpRect.top, greaterThan(parentGateRect.bottom + 24));
      expect(flyUpRect.left, greaterThan(homeRect.right + 100));
      expect(flyUpRect.overlaps(parentGateRect), isFalse);
      expect(flyDownRect.overlaps(parentGateRect), isFalse);
      expect(flyUpRect.overlaps(homeRect), isFalse);
      expect(flyDownRect.overlaps(homeRect), isFalse);
      expect(flyUpRect.right, lessThanOrEqualTo(1366));
      expect(flyDownRect.bottom, lessThanOrEqualTo(1024));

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
        equals(AirplaneSkyController.fixedAirplaneX),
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
    'holding Fly Up and Fly Down flies vertically with nose-pitch tilt, keeps fixed X, cruises level on release or opposing hold, and ignores empty sky taps',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );

      final flyUpCenter = tester.getCenter(find.bySemanticsLabel('Fly Up'));
      final flyDownCenter = tester.getCenter(find.bySemanticsLabel('Fly Down'));
      final startY = game.controller.airplanePosition.dy;

      // Tapping empty daytime sky does not move or yank the Airplane.
      await tester.tapAt(const Offset(960, 260));
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        game.controller.airplanePosition.dx,
        equals(AirplaneSkyController.fixedAirplaneX),
      );
      expect(
        (game.controller.airplanePosition.dy - startY).abs(),
        lessThan(20),
      );

      // Hold Fly Up: climbs smoothly with negative pitch and fixed X.
      final upHold = await tester.startGesture(flyUpCenter);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          game.controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
        );
      }
      expect(game.controller.airplanePosition.dy, lessThan(startY - 60));
      expect(game.controller.airplanePitchRadians, lessThan(-0.15));

      // Hold Fly Up to top ceiling: clamps clear of top corners.
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(
        game.controller.airplanePosition.dy,
        equals(AirplaneSkyController.safeFlightBounds.top),
      );
      expect(
        game.controller.airplanePosition.dx,
        equals(AirplaneSkyController.fixedAirplaneX),
      );
      await upHold.up();
      await tester.pump(const Duration(milliseconds: 50));

      // Hold Fly Down: descends smoothly with positive pitch and fixed X.
      final downHold = await tester.startGesture(flyDownCenter);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          game.controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
        );
      }
      expect(
        game.controller.airplanePosition.dy,
        greaterThan(AirplaneSkyController.safeFlightBounds.top + 140),
      );
      expect(game.controller.airplanePitchRadians, greaterThan(0.15));

      // Holding both Fly Up and Fly Down simultaneously levels pitch and cruises steadily.
      final opposingUpHold = await tester.startGesture(flyUpCenter);
      final bothAltitude = game.controller.airplanePosition.dy;
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          game.controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
        );
      }
      expect(
        (game.controller.airplanePosition.dy - bothAltitude).abs(),
        lessThan(30),
      );
      expect(game.controller.airplanePitchRadians.abs(), lessThan(0.08));

      await opposingUpHold.up();
      await downHold.up();
      final releaseAltitude = game.controller.airplanePosition.dy;
      final scrollOnRelease = game.controller.skyScrollOffset;
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(game.controller.skyScrollOffset, greaterThan(scrollOnRelease));
      expect(
        (game.controller.airplanePosition.dy - releaseAltitude).abs(),
        lessThan(30),
      );
      expect(
        game.controller.airplanePosition.dx,
        equals(AirplaneSkyController.fixedAirplaneX),
      );
    },
  );

  testWidgets(
    'flying vertically via Up/Down buttons through clouds, stars, and rainbow rings emits particles and audio, and 5 collectibles trigger celebration',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

      final flyUpCenter = tester.getCenter(find.bySemanticsLabel('Fly Up'));
      final flyDownCenter = tester.getCenter(find.bySemanticsLabel('Fly Down'));

      // Line up vertically with the first approaching cloud.
      final cloud = game.controller.targets.firstWhere(
        (t) => t.kind == AirplaneSkyTargetKind.cloud,
      );
      for (var i = 0; i < 80; i++) {
        if (!game.controller.targets.any((t) => t.id == cloud.id)) break;
        final current = game.controller.targets.firstWhere(
          (t) => t.id == cloud.id,
        );
        await _stepTowardAltitude(
          tester,
          game,
          current.position.dy,
          flyUpCenter: flyUpCenter,
          flyDownCenter: flyDownCenter,
        );
        expect(
          game.controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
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
                  t.position.dx >= AirplaneSkyController.fixedAirplaneX - 80,
            )
            .toList()
          ..sort((a, b) => a.position.dx.compareTo(b.position.dx));
        if (approaching.isNotEmpty) {
          await _stepTowardAltitude(
            tester,
            game,
            approaching.first.position.dy,
            flyUpCenter: flyUpCenter,
            flyDownCenter: flyDownCenter,
          );
        } else {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(
          game.controller.airplanePosition.dx,
          equals(AirplaneSkyController.fixedAirplaneX),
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

      // Collect 5 collectibles via Up/Down buttons: celebration runs without loudAlert fanfare.
      final flyUpCenter = tester.getCenter(find.bySemanticsLabel('Fly Up'));
      final flyDownCenter = tester.getCenter(find.bySemanticsLabel('Fly Down'));
      var iterations = 0;
      while (!game.controller.isCelebrating && iterations < 500) {
        iterations += 1;
        final approaching = game.controller.targets
            .where(
              (t) =>
                  t.isCollectible &&
                  t.position.dx >= AirplaneSkyController.fixedAirplaneX - 80,
            )
            .toList()
          ..sort((a, b) => a.position.dx.compareTo(b.position.dx));
        if (approaching.isNotEmpty) {
          await _stepTowardAltitude(
            tester,
            game,
            approaching.first.position.dy,
            flyUpCenter: flyUpCenter,
            flyDownCenter: flyDownCenter,
          );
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
    'resting palm elsewhere on screen never blocks pressing/holding Fly Up or Fly Down or tapping Airplane, and 0.8s Home hold exits cleanly',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

      final flyUpCenter = tester.getCenter(find.bySemanticsLabel('Fly Up'));
      final flyDownCenter = tester.getCenter(find.bySemanticsLabel('Fly Down'));

      // Palm rests near bottom-left of the iPad screen.
      final palm = await tester.startGesture(const Offset(200, 820));
      await tester.pump(const Duration(milliseconds: 20));
      await palm.moveBy(const Offset(6, 4));
      await tester.pump(const Duration(milliseconds: 20));

      // While palm rests, holding Fly Up climbs smoothly.
      final startY = game.controller.airplanePosition.dy;
      final upHold = await tester.startGesture(flyUpCenter);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final midClimbY = game.controller.airplanePosition.dy;
      expect(midClimbY, lessThan(startY - 60));
      expect(
        game.controller.airplanePosition.dx,
        equals(AirplaneSkyController.fixedAirplaneX),
      );

      // Lifting palm while Fly Up is still held does NOT cancel the active climb.
      await palm.up();
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(game.controller.airplanePosition.dy, lessThan(midClimbY - 20));
      await upHold.up();
      await tester.pump(const Duration(milliseconds: 30));

      // A new palm rests elsewhere while holding Fly Down and tapping Airplane for barrel roll.
      final secondPalm = await tester.startGesture(const Offset(720, 820));
      final beforeDownY = game.controller.airplanePosition.dy;
      final downHold = await tester.startGesture(flyDownCenter);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(game.controller.airplanePosition.dy, greaterThan(beforeDownY + 60));

      final tapAirplane = await tester.startGesture(
        game.controller.airplanePosition,
      );
      await tester.pump(const Duration(milliseconds: 30));
      await tapAirplane.up();
      await downHold.up();
      await secondPalm.up();
      await tester.pump(const Duration(milliseconds: 30));

      expect(game.controller.isBarrelRolling, isTrue);
      expect(
        audio.played.any((e) => e.cue == SoundCue.airplaneBarrelRoll),
        isTrue,
      );
      expect(
        game.controller.airplanePosition.dx,
        equals(AirplaneSkyController.fixedAirplaneX),
      );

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
    'Wind-Down hides Fly Up and Fly Down buttons, switches to starry night, plays yawns/chimes with Zzz on taps, and Wake Up or new day restores buttons and daytime flight',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

      expect(find.byType(AltitudeHoldButton), findsNWidgets(2));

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
      expect(find.byType(AltitudeHoldButton), findsNothing);
      expect(find.bySemanticsLabel('Fly Up'), findsNothing);
      expect(find.bySemanticsLabel('Fly Down'), findsNothing);

      await tester.tapAt(const Offset(683, 512));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(game.controller.airplanePosition);
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        audio.played.map((e) => e.cue),
        equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
      );
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );

      // Wake Up via Parent Corner restores daytime sky, drifting targets, and Up/Down buttons.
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
      expect(find.byType(AltitudeHoldButton), findsNWidgets(2));
      expect(find.bySemanticsLabel('Fly Up'), findsOneWidget);
      expect(find.bySemanticsLabel('Fly Down'), findsOneWidget);
      expect(
        game.backgroundColor(),
        isNot(equals(AirplaneSkyGame.nightSkyColor)),
      );

      final beforeClimbY = game.controller.airplanePosition.dy;
      final upHold = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Fly Up')),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await upHold.up();
      expect(game.controller.airplanePosition.dy, lessThan(beforeClimbY - 40));

      // Starting a new calendar day while sleeping also restores daytime flight and buttons.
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
      expect(find.byType(AltitudeHoldButton), findsNothing);

      clock.advance(const Duration(hours: 12));
      await tester.pump(const Duration(seconds: 1));
      expect(game.controller.isSleeping, isFalse);
      expect(game.controller.targets, isNotEmpty);
      expect(find.byType(AltitudeHoldButton), findsNWidgets(2));
    },
  );

  testWidgets(
    'compact landscape viewport (667x375) places Fly Up and Fly Down buttons clear of Home and Parent Gate with zero Text and responsive barrel roll',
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
      expect(find.byType(AltitudeHoldButton), findsNWidgets(2));

      final homeRect = tester.getRect(find.byType(HomeHoldButton));
      final parentGateRect = tester.getRect(
        find.bySemanticsLabel('Parent Gate'),
      );
      final flyUpRect = tester.getRect(find.bySemanticsLabel('Fly Up'));
      final flyDownRect = tester.getRect(find.bySemanticsLabel('Fly Down'));

      expect(flyUpRect.bottom, lessThan(flyDownRect.top));
      expect(flyUpRect.top, greaterThan(parentGateRect.bottom + 24));
      expect(flyUpRect.left, greaterThan(homeRect.right + 100));
      expect(flyUpRect.overlaps(parentGateRect), isFalse);
      expect(flyDownRect.overlaps(parentGateRect), isFalse);
      expect(flyUpRect.overlaps(homeRect), isFalse);
      expect(flyDownRect.overlaps(homeRect), isFalse);
      expect(flyUpRect.right, lessThanOrEqualTo(667));
      expect(flyDownRect.bottom, lessThanOrEqualTo(375));

      // Verify Fly Up works on compact viewport while keeping fixed X.
      final startY = game.controller.airplanePosition.dy;
      final upHold = await tester.startGesture(flyUpRect.center);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await upHold.up();
      expect(game.controller.airplanePosition.dy, lessThan(startY - 40));
      expect(
        game.controller.airplanePosition.dx,
        equals(AirplaneSkyController.fixedAirplaneX),
      );

      // Verify direct Airplane tap still triggers barrel roll on compact viewport.
      audio.played.clear();
      final planePos = game.controller.airplanePosition;
      final planeScreen = game.camera.localToGlobal(
        Vector2(planePos.dx, planePos.dy),
      );
      await tester.tapAt(Offset(planeScreen.x, planeScreen.y));
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isBarrelRolling, isTrue);
      expect(
        audio.played.any((e) => e.cue == SoundCue.airplaneBarrelRoll),
        isTrue,
      );
    },
  );
}
