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
  await tester.pump(const Duration(milliseconds: 50));

  return tester
      .widget<GameWidget<AirplaneSkyGame>>(
        find.byType(GameWidget<AirplaneSkyGame>),
      )
      .game!;
}

void main() {
  testWidgets(
    'opening Airplane Sky shows scrolling daytime sky, preloaded Airplane sprite, drifting targets, HomeHoldButton, and zero Text',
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
      expect(find.byType(Text), findsNothing);
      expect(audio.played.last.cue, equals(SoundCue.airplaneSkyEntry));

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
    'touching and dragging steers Airplane with nose-pitch tilt, clamps clear of top corners, and glides gently after lift',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );

      final startPos = game.controller.airplanePosition;
      final drag = await tester.startGesture(const Offset(860, 250));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.airplanePosition.dx, greaterThan(startPos.dx));
      expect(game.controller.airplanePosition.dy, lessThan(startPos.dy));
      expect(game.controller.airplanePitchRadians, lessThan(-0.04));

      await drag.moveTo(const Offset(860, 800));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.airplanePitchRadians, greaterThan(0.04));

      // Try dragging behind the top-left Home hold button and top-right Parent Gate.
      await drag.moveTo(const Offset(30, 30));
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final topLeftRect = Rect.fromCenter(
        center: game.controller.airplanePosition,
        width: game.controller.airplaneSize.width,
        height: game.controller.airplaneSize.height,
      );
      expect(topLeftRect.top, greaterThanOrEqualTo(110));

      await drag.moveTo(const Offset(1340, 30));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final topRightRect = Rect.fromCenter(
        center: game.controller.airplanePosition,
        width: game.controller.airplaneSize.width,
        height: game.controller.airplaneSize.height,
      );
      expect(topRightRect.top, greaterThanOrEqualTo(110));
      expect(topRightRect.right, lessThanOrEqualTo(1366));

      await drag.up();
      final altitudeOnLift = game.controller.airplanePosition.dy;
      final scrollOnLift = game.controller.skyScrollOffset;
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(game.controller.skyScrollOffset, greaterThan(scrollOnLift));
      expect(
        (game.controller.airplanePosition.dy - altitudeOnLift).abs(),
        lessThan(60),
      );
    },
  );

  testWidgets(
    'flying through clouds, stars, and rainbow rings emits particles and audio, and 5 collectibles trigger celebration',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

      // Steer through a cloud first.
      final cloud = game.controller.targets.firstWhere(
        (t) => t.kind == AirplaneSkyTargetKind.cloud,
      );
      final cloudDrag = await tester.startGesture(cloud.position);
      for (var i = 0; i < 25; i++) {
        if (!game.controller.targets.any((t) => t.id == cloud.id)) break;
        final current = game.controller.targets.firstWhere(
          (t) => t.id == cloud.id,
        );
        await cloudDrag.moveTo(current.position);
        await tester.pump(const Duration(milliseconds: 50));
      }
      await cloudDrag.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        audio.played.any((e) => e.cue == SoundCue.cloudPuff),
        isTrue,
      );
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );

      // Steer through 5 stars / rainbow rings to trigger celebratory sky-sparkle burst.
      var drag = await tester.startGesture(const Offset(680, 480));
      var iterations = 0;
      while (!game.controller.isCelebrating && iterations < 220) {
        iterations += 1;
        final collectibles =
            game.controller.targets.where((t) => t.isCollectible).toList();
        if (collectibles.isNotEmpty) {
          await drag.moveTo(collectibles.first.position);
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      await drag.up();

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
      await tester.tap(find.byType(Switch));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Airplane Sky'));
      await tester.pump();
      await tester.pump();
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

      // Collect 5 collectibles: celebration runs without loudAlert fanfare.
      final drag = await tester.startGesture(const Offset(700, 480));
      var iterations = 0;
      while (!game.controller.isCelebrating && iterations < 220) {
        iterations += 1;
        final collectibles =
            game.controller.targets.where((t) => t.isCollectible).toList();
        if (collectibles.isNotEmpty) {
          await drag.moveTo(collectibles.first.position);
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      await drag.up();

      expect(game.controller.isCelebrating, isTrue);
      expect(
        audio.played.where((e) => e.cue == SoundCue.celebrationFanfare),
        isEmpty,
      );
    },
  );

  testWidgets(
    'resting palm elsewhere does not disrupt steering or tapping Airplane, and 0.8s Home hold exits cleanly',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

      // Resting palm near bottom-left.
      final palm = await tester.startGesture(const Offset(200, 820));
      await tester.pump(const Duration(milliseconds: 20));
      await palm.moveBy(const Offset(5, 3));
      await tester.pump(const Duration(milliseconds: 20));

      // Active finger steers Airplane to upper-right sky.
      const target = Offset(940, 300);
      final steerFinger = await tester.startGesture(const Offset(760, 380));
      await tester.pump(const Duration(milliseconds: 20));
      await steerFinger.moveTo(target);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await steerFinger.up();

      expect((game.controller.airplanePosition - target).distance, lessThan(50));

      // While palm still rests, tap directly on the Airplane for a barrel roll.
      final tapFinger = await tester.startGesture(
        game.controller.airplanePosition,
      );
      await tester.pump(const Duration(milliseconds: 30));
      await tapFinger.up();
      await palm.up();
      await tester.pump(const Duration(milliseconds: 30));

      expect(game.controller.isBarrelRolling, isTrue);
      expect(
        audio.played.any((e) => e.cue == SoundCue.airplaneBarrelRoll),
        isTrue,
      );

      // 0.8s Home hold returns cleanly to Home Hub.
      await _holdAndAdvance(
        tester,
        clock,
        find.byType(HomeHoldButton),
        const Duration(milliseconds: 800),
      );
      expect(find.byType(AirplaneSkyStage), findsNothing);
      expect(find.bySemanticsLabel('Airplane Sky'), findsOneWidget);
    },
  );

  testWidgets(
    'palm landing during active steering does not yank Airplane and lifting palm lets active finger keep steering',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );

      // Active finger steers Airplane to upper-right sky.
      const firstTarget = Offset(940, 260);
      final steerFinger = await tester.startGesture(const Offset(720, 340));
      await tester.pump(const Duration(milliseconds: 20));
      await steerFinger.moveTo(firstTarget);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(
        (game.controller.airplanePosition - firstTarget).distance,
        lessThan(50),
      );

      // Resting palm lands near bottom-left while active finger is still steering.
      final palm = await tester.startGesture(const Offset(200, 820));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(
        (game.controller.airplanePosition - firstTarget).distance,
        lessThan(50),
      );

      // Lifting palm leaves active finger seamlessly steering to a new spot.
      await palm.up();
      await tester.pump(const Duration(milliseconds: 30));

      const secondTarget = Offset(1040, 240);
      await steerFinger.moveTo(secondTarget);
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(
        (game.controller.airplanePosition - secondTarget).distance,
        lessThan(50),
      );
      await steerFinger.up();
      await tester.pump();
    },
  );

  testWidgets(
    'Wind-Down switches to starry night, clears targets, turns taps into yawns/chimes with Zzz, and Wake Up or new day restores daytime flight',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
      final game = await _enterAirplaneSky(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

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

      // Wake Up via Parent Corner restores daytime sky and drifting targets.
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
      expect(
        game.backgroundColor(),
        isNot(equals(AirplaneSkyGame.nightSkyColor)),
      );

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
    },
  );

  testWidgets(
    'compact landscape viewport converts coordinates cleanly for steering and barrel roll without overflow',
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
