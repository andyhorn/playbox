import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/playbox_world_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/home_hold_button.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/worlds/sandbox_definition.dart';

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

void main() {
  Widget buildTestApp({
    Key? key,
    required AudioPort audio,
    required Clock clock,
    SettingsStore? settings,
  }) {
    return PlayboxApp(
      key: key,
      audio: audio,
      clock: clock,
      settings: settings ?? InMemorySettingsStore(),
    );
  }

  testWidgets('launches straight into icon-only Home Hub with both Worlds', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
    expect(find.bySemanticsLabel('Dig Site'), findsOneWidget);
    expect(find.byType(Text), findsNothing);
    expect(find.byType(GameWidget<PlayboxWorldGame>), findsNothing);
  });

  testWidgets('tapping a World card plays sound and opens Flame World stage', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Dig Site'));
    await tester.pump();
    await tester.pump();

    expect(audio.played.length, equals(1));
    expect(audio.played.first.cue, equals(SoundCue.digSiteEntry));
    expect(find.byType(GameWidget<PlayboxWorldGame>), findsOneWidget);
    expect(find.bySemanticsLabel('Home'), findsOneWidget);

    final gameWidget = tester.widget<GameWidget<PlayboxWorldGame>>(
      find.byType(GameWidget<PlayboxWorldGame>),
    );
    final game = gameWidget.game!;
    expect(game.controller.viewportSize, equals(const Size(1366, 1024)));
  });

  testWidgets(
    'holding top-left Home button for 0.8s returns to Home Hub; early release cancels',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();

      final homeButtonFinder = find.byType(HomeHoldButton);
      expect(homeButtonFinder, findsOneWidget);

      final topLeft = tester.getTopLeft(homeButtonFinder);
      expect(topLeft.dx, lessThan(100));
      expect(topLeft.dy, lessThan(100));

      final shortGesture = await tester.startGesture(
        tester.getCenter(homeButtonFinder),
      );
      await tester.pump();
      clock.advance(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 16));

      final progressIndicator = tester.widget<CircularProgressIndicator>(
        find.descendant(
          of: homeButtonFinder,
          matching: find.byType(CircularProgressIndicator),
        ),
      );
      expect(progressIndicator.value, closeTo(0.5, 0.05));

      await shortGesture.up();
      await tester.pump();
      expect(find.byType(GameWidget<PlayboxWorldGame>), findsOneWidget);

      await _holdAndAdvance(
        tester,
        clock,
        homeButtonFinder,
        const Duration(milliseconds: 800),
      );

      expect(find.byType(GameWidget<PlayboxWorldGame>), findsNothing);
      expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
      expect(find.bySemanticsLabel('Dig Site'), findsOneWidget);
    },
  );

  testWidgets(
    'secondary pointer on Home button does not reset or cancel active hold',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();

      final homeButtonFinder = find.byType(HomeHoldButton);
      final center = tester.getCenter(homeButtonFinder);

      final firstFinger = await tester.startGesture(center);
      await tester.pump();
      clock.advance(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 16));

      final secondFinger = await tester.startGesture(center);
      await tester.pump();
      await secondFinger.up();
      await tester.pump();

      clock.advance(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 16));
      await firstFinger.up();
      await tester.pump();

      expect(find.byType(GameWidget<PlayboxWorldGame>), findsNothing);
      expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
    },
  );

  testWidgets('Home Hub lays out without overflow on compact landscape size', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(667, 375));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
    expect(find.bySemanticsLabel('Dig Site'), findsOneWidget);
  });

  testWidgets(
    'Parent Gate requires continuous 3.0s hold to open Parent Corner; early release cancels',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 19, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      final gateFinder = find.bySemanticsLabel('Parent Gate');
      expect(gateFinder, findsOneWidget);
      expect(tester.getTopRight(gateFinder).dx, greaterThan(1200));
      expect(tester.getTopRight(gateFinder).dy, lessThan(120));

      await _holdAndAdvance(
        tester,
        clock,
        gateFinder,
        const Duration(seconds: 2),
      );
      expect(find.text('Parent Corner'), findsNothing);

      await _holdAndAdvance(
        tester,
        clock,
        gateFinder,
        const Duration(seconds: 3),
      );
      expect(find.text('Parent Corner'), findsOneWidget);
    },
  );

  testWidgets(
    'Parent Corner Master Volume and Quiet Mode filter World entry audio',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 19, 0));
      final store = InMemorySettingsStore();

      await tester.pumpWidget(
        buildTestApp(audio: audio, clock: clock, settings: store),
      );
      await tester.pump();

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      expect(find.text('Parent Corner'), findsOneWidget);

      final sliderFinder = find.byType(Slider);
      expect(sliderFinder, findsOneWidget);
      final sliderRect = tester.getRect(sliderFinder);
      await tester.tapAt(
        Offset(sliderRect.left + sliderRect.width * 0.25, sliderRect.center.dy),
      );
      await tester.pump();

      await tester.tap(find.byType(Switch));
      await tester.pump();

      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();
      expect(find.text('Parent Corner'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      expect(audio.played, isEmpty);

      await _holdAndAdvance(
        tester,
        clock,
        find.byType(HomeHoldButton),
        const Duration(milliseconds: 800),
      );

      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      await tester.pump();

      expect(audio.played.length, equals(1));
      expect(audio.played.first.cue, equals(SoundCue.digSiteEntry));
      expect(audio.played.first.volume, lessThan(0.5));
    },
  );

  testWidgets(
    'Wind-Down timer and Sleep Now dim active World to night, play yawns/chimes on tap, and Wake Up restores play',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 19, 30));
      final store = InMemorySettingsStore();

      await tester.pumpWidget(
        buildTestApp(audio: audio, clock: clock, settings: store),
      );
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      audio.played.clear();

      final gameWidget = tester.widget<GameWidget<PlayboxWorldGame>>(
        find.byType(GameWidget<PlayboxWorldGame>),
      );
      final game = gameWidget.game!;
      expect(game.controller.isSleeping, isFalse);

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );

      await tester.tap(find.text('10 min'));
      await tester.pump();
      expect(find.textContaining('Wind-Down in'), findsOneWidget);

      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      clock.advance(const Duration(minutes: 10));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();

      expect(game.controller.isSleeping, isTrue);
      expect(game.backgroundColor(), equals(PlayboxWorldGame.nightSkyColor));

      await tester.tapAt(const Offset(683, 512));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(683, 512));
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        audio.played.map((e) => e.cue),
        equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
      );

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );

      await tester.tap(find.text('Wake Up'));
      await tester.pump();

      expect(game.controller.isSleeping, isFalse);
      expect(find.text('Wake Up'), findsNothing);

      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      expect(game.controller.isSleeping, isTrue);

      await tester.pumpWidget(
        buildTestApp(
          key: const ValueKey('restarted'),
          audio: audio,
          clock: clock,
          settings: store,
        ),
      );
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      await tester.pump();

      final restartedGame = tester
          .widget<GameWidget<PlayboxWorldGame>>(
            find.byType(GameWidget<PlayboxWorldGame>),
          )
          .game!;
      expect(restartedGame.controller.isSleeping, isTrue);
      expect(
        restartedGame.backgroundColor(),
        equals(PlayboxWorldGame.nightSkyColor),
      );
    },
  );

  testWidgets(
    'Fire Station canvas supports dragging/tapping Toys, pairings, hydrant splash, and cooldown resets',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 10, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      audio.played.clear();

      final game = tester
          .widget<GameWidget<PlayboxWorldGame>>(
            find.byType(GameWidget<PlayboxWorldGame>),
          )
          .game!;

      final truckStart = game.controller.toy(ToyId.fireTruck).position;
      await tester.tapAt(truckStart);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.toy(ToyId.fireTruck).isReacting, isTrue);
      expect(audio.played.last.cue, equals(SoundCue.fireTruckSiren));

      clock.advance(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 50));
      audio.played.clear();

      final truckDrag = await tester.startGesture(truckStart);
      await tester.pump(const Duration(milliseconds: 20));
      await truckDrag.moveBy(const Offset(120, -40));
      await tester.pump(const Duration(milliseconds: 20));
      await truckDrag.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        game.controller.toy(ToyId.fireTruck).position.dx,
        closeTo(truckStart.dx + 120, 5),
      );
      expect(audio.played, isEmpty);

      final hydrantPos =
          game.controller.hotspot(HotspotId.fireHydrant).definition.position;
      await tester.tapAt(hydrantPos);
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played.last.cue, equals(SoundCue.hydrantSplash));

      final hoseStart = game.controller.toy(ToyId.waterHose).position;
      final flamesPos =
          game.controller.hotspot(HotspotId.popupFlames).definition.position;
      final hoseDrag = await tester.startGesture(hoseStart);
      await tester.pump(const Duration(milliseconds: 20));
      await hoseDrag.moveBy(flamesPos - hoseStart);
      await tester.pump(const Duration(milliseconds: 20));
      await hoseDrag.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        game.controller.hotspot(HotspotId.popupFlames).isActive,
        isFalse,
      );
      expect(audio.played.last.cue, equals(SoundCue.waterSpray));

      final ladderStart = game.controller.toy(ToyId.ladder).position;
      final catPos =
          game.controller.hotspot(HotspotId.catInTree).definition.position;
      final ladderDrag = await tester.startGesture(ladderStart);
      await tester.pump(const Duration(milliseconds: 20));
      await ladderDrag.moveBy(catPos - ladderStart);
      await tester.pump(const Duration(milliseconds: 20));
      await ladderDrag.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.hotspot(HotspotId.catInTree).isActive, isFalse);
      expect(audio.played.last.cue, equals(SoundCue.catMeow));

      clock.advance(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
      expect(
        game.controller.hotspot(HotspotId.popupFlames).isActive,
        isTrue,
      );
      expect(game.controller.hotspot(HotspotId.catInTree).isActive, isTrue);
    },
  );
}
