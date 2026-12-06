import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/playbox_world_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/home_hold_button.dart';
import 'package:playbox/ui/playbox_app.dart';

class _FakeAudioPort implements AudioPort {
  final List<({SoundCue cue, SoundIntensity intensity})> played = [];

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
  }) {
    played.add((cue: cue, intensity: intensity));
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

void main() {
  Widget buildTestApp({
    required AudioPort audio,
    required Clock clock,
    SettingsStore? settings,
  }) {
    return PlayboxApp(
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

      // Verify Home button is in top-left quadrant.
      final topLeft = tester.getTopLeft(homeButtonFinder);
      expect(topLeft.dx, lessThan(100));
      expect(topLeft.dy, lessThan(100));

      // Brief hold (< 0.8s) updates progress ring but does not exit on release.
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

      // Continuous 0.8s hold returns to Home Hub.
      final fullGesture = await tester.startGesture(
        tester.getCenter(homeButtonFinder),
      );
      await tester.pump();
      clock.advance(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 16));
      await fullGesture.up();
      await tester.pump();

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

      // Second finger touches and lifts while first finger stays down.
      final secondFinger = await tester.startGesture(center);
      await tester.pump();
      await secondFinger.up();
      await tester.pump();

      // Still holding from first finger at 400ms; another 400ms completes 0.8s.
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
}
