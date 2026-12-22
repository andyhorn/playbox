import 'dart:math' as math;

import 'package:flame/components.dart' show ParticleSystemComponent;
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/config/dev_flags.dart';
import 'package:playbox/controllers/construction_controller.dart';
import 'package:playbox/flame/construction_game.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/controllers/fire_map_flow.dart';
import 'package:playbox/flame/fire_alarm_game.dart';
import 'package:playbox/flame/playbox_activity_game.dart';
import 'package:playbox/ports/ambient_port.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/activity_stage_view.dart';
import 'package:playbox/ui/airplane_sky_stage.dart';
import 'package:playbox/ui/dig_site_stage.dart';
import 'package:playbox/ui/fire_alarm_stage.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/home_hub_view.dart';
import 'package:playbox/ui/move_and_go_stage.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/ui/shape_sorter_stage.dart';
import 'package:playbox/ui/storybook_fade.dart';

import '../helpers/home_button.dart';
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

/// Taps the first pin on the map, then lets the drive finish so the Alarm
/// starts.
Future<void> _driveToAlarm(
  WidgetTester tester,
  _FakeClock clock,
  FireAlarmGame game,
) async {
  await tester.tapAt(game.flow.pins.first.position);
  await tester.pump(const Duration(milliseconds: 50));
  expect(game.flow.phase, equals(FireMapPhase.driving));
  clock.advance(const Duration(seconds: 4));
  await tester.pump(const Duration(milliseconds: 50));
  expect(game.flow.phase, equals(FireMapPhase.alarm));
}

class _RecordingAmbientPort implements AmbientPort {
  final List<String> calls = [];

  @override
  void playAmbient(AmbientBed bed, {required double volume}) =>
      calls.add('play ${bed.name} ${volume.toStringAsFixed(2)}');

  @override
  void setAmbientVolume(double volume) =>
      calls.add('volume ${volume.toStringAsFixed(2)}');

  @override
  void stopAmbient() => calls.add('stop');
}

void main() {
  Widget buildTestApp({
    Key? key,
    required AudioPort audio,
    required Clock clock,
    SettingsStore? settings,
    AmbientPort ambient = const SilentAmbientPort(),
    DevFlags devFlags = DevFlags.allEnabled,
  }) {
    return PlayboxApp(
      key: key,
      audio: audio,
      clock: clock,
      settings: settings ?? InMemorySettingsStore(),
      ambient: ambient,
      devFlags: devFlags,
    );
  }

  void expectPlayroomHomeHub(WidgetTester tester, Size viewport) {
    const labels = [
      'Fire Station',
      'Dig Site',
      'Airplane Sky',
      'Shape Sorter',
      'Move & Go',
      'Letter Find',
      'Number Find',
      'Count Play',
    ];
    final rects = <Rect>[];
    for (final label in labels) {
      final finder = find.bySemanticsLabel(label);
      expect(finder, findsOneWidget);
      rects.add(tester.getRect(finder));
    }

    expect(find.byType(Text), findsNothing);

    final scale = math.min(viewport.width / 1366, viewport.height / 1024);
    final minTarget = scale >= 0.7 ? 96.0 : 44.0;
    final gateRect = tester.getRect(find.bySemanticsLabel('Parent Gate'));
    for (var i = 0; i < rects.length; i++) {
      final rect = rects[i];
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(viewport.width));
      expect(rect.bottom, lessThanOrEqualTo(viewport.height));
      expect(
        rect.overlaps(gateRect),
        isFalse,
        reason:
            '${labels[i]} ($rect) must stay clear of Parent Gate ($gateRect)',
      );
      expect(rect.shortestSide, greaterThanOrEqualTo(minTarget - 0.01));
      for (var j = i + 1; j < rects.length; j++) {
        expect(
          rect.overlaps(rects[j]),
          isFalse,
          reason: '${labels[i]} must not overlap ${labels[j]}',
        );
      }
    }
  }

  testWidgets(
    'launches straight into icon-only 8-card Home Hub clear of Parent Gate',
    (tester) async {
      const viewport = Size(1366, 1024);
      await tester.binding.setSurfaceSize(viewport);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      expectPlayroomHomeHub(tester, viewport);
      expect(find.byType(GameWidget<FireAlarmGame>), findsNothing);
      expect(find.byType(GameWidget<ConstructionGame>), findsNothing);
    },
  );

  testWidgets('entering and leaving a World starts and stops its ambient bed', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final ambient = _RecordingAmbientPort();
    await tester.pumpWidget(
      buildTestApp(
        audio: _FakeAudioPort(),
        clock: _FakeClock(DateTime(2026, 12, 6, 9, 0)),
        ambient: ambient,
      ),
    );
    await tester.pump();
    expect(ambient.calls, isEmpty);

    await tester.tap(find.bySemanticsLabel('Dig Site'));
    await tester.pump();
    await tester.pump();
    await pumpStorybookFade(tester);
    expect(ambient.calls, equals(['play digSite 0.20']));

    await tapHomeToReturn(tester);
    await pumpStorybookFade(tester);
    expect(ambient.calls.last, equals('stop'));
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
    await pumpStorybookFade(tester);

    expect(audio.played.length, equals(2));
    expect(audio.played.first.cue, equals(SoundCue.digSiteEntry));
    expect(find.byType(GameWidget<ConstructionGame>), findsOneWidget);
    expect(find.bySemanticsLabel('Home'), findsOneWidget);

    final gameWidget = tester.widget<GameWidget<ConstructionGame>>(
      find.byType(GameWidget<ConstructionGame>),
    );
    final game = gameWidget.game!;
    expect(game.controller.viewportSize, equals(const Size(1366, 1024)));
  });

  testWidgets(
    'tapping top-left Home button twice returns to Home Hub; single accidental tap arms and expires safely',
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
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));

      final homeButtonFinder = find.byType(HomeButton);
      expect(homeButtonFinder, findsOneWidget);

      final topLeft = tester.getTopLeft(homeButtonFinder);
      expect(topLeft.dx, lessThan(100));
      expect(topLeft.dy, lessThan(100));

      // Single tap arms with full countdown ring and does not exit.
      await tester.tap(homeButtonFinder);
      await tester.pump();
      expect(find.byType(GameWidget<FireAlarmGame>), findsOneWidget);

      clock.advance(const Duration(milliseconds: 1500));
      await tester.pump(const Duration(milliseconds: 16));

      final progressIndicator = tester.widget<CircularProgressIndicator>(
        find.descendant(
          of: homeButtonFinder,
          matching: find.byType(CircularProgressIndicator),
        ),
      );
      expect(progressIndicator.value, closeTo(0.5, 0.05));
      expect(find.byType(GameWidget<FireAlarmGame>), findsOneWidget);

      // Letting the 3s armed window expire disarms cleanly.
      clock.advance(const Duration(milliseconds: 1500));
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(GameWidget<FireAlarmGame>), findsOneWidget);

      // Two taps within the window return cleanly to Home Hub.
      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);

      expect(find.byType(GameWidget<FireAlarmGame>), findsNothing);
      expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
      expect(find.bySemanticsLabel('Dig Site'), findsOneWidget);
    },
  );

  testWidgets(
    'simultaneous second pointer on Home button does not double-trigger exit; resting palm on canvas still allows two-tap return',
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
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));

      final homeButtonFinder = find.byType(HomeButton);
      final center = tester.getCenter(homeButtonFinder);

      final firstFinger = await tester.startGesture(center);
      await tester.pump();
      final secondFinger = await tester.startGesture(center);
      await tester.pump();
      await secondFinger.up();
      await tester.pump();
      await firstFinger.up();
      await tester.pump();

      // Clumsy two-finger touch only armed the button; did not exit yet.
      expect(find.byType(GameWidget<FireAlarmGame>), findsOneWidget);

      // Even with a resting palm on the stage, tapping once more confirms exit.
      final palm = await tester.startGesture(const Offset(900, 700));
      await tester.pump();
      await tester.tap(homeButtonFinder);
      await tester.pump();
      await palm.up();
      await pumpStorybookFade(tester);

      expect(find.byType(GameWidget<FireAlarmGame>), findsNothing);
      expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
    },
  );

  testWidgets(
    'Home Hub lays out 8 cards without overflow or Parent Gate overlap on compact landscape size',
    (tester) async {
      const viewport = Size(667, 375);
      await tester.binding.setSurfaceSize(viewport);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expectPlayroomHomeHub(tester, viewport);
    },
  );

  testWidgets(
    'tapping each Phase 2 Home Hub tile enters its stage with entry sound, unobstructed Parent Gate, and two-tap Home return',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      final destinations = [
        ('Airplane Sky', SoundCue.airplaneSkyEntry, AirplaneSkyStage),
        ('Shape Sorter', SoundCue.shapeSorterEntry, ShapeSorterStage),
        ('Move & Go', SoundCue.moveAndGoEntry, MoveAndGoStage),
      ];

      for (final (label, expectedCue, stageType) in destinations) {
        audio.played.clear();
        await tester.tap(find.bySemanticsLabel(label));
        await tester.pump();
        await tester.pump();
        await pumpStorybookFade(tester);

        expect(audio.played.length, equals(2));
        expect(audio.played.first.cue, equals(expectedCue));
        expect(find.byType(stageType), findsOneWidget);
        expect(find.byType(Text), findsNothing);
        expect(find.bySemanticsLabel('Parent Gate'), findsOneWidget);

        await tapHomeToReturn(tester);
        await pumpStorybookFade(tester);

        expect(find.byType(stageType), findsNothing);
        expect(find.bySemanticsLabel(label), findsOneWidget);
      }
    },
  );

  testWidgets(
    'tapping Letter Find, Number Find, and Count Play opens ActivityStageView and returns home via two-tap HomeButton',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      final activities = [
        ('Letter Find', ActivityId.letterFind),
        ('Number Find', ActivityId.numberFind),
        ('Count Play', ActivityId.countPlay),
      ];

      for (final (label, expectedId) in activities) {
        audio.played.clear();
        await tester.tap(find.bySemanticsLabel(label));
        await tester.pump();
        await tester.pump();
        await pumpStorybookFade(tester);

        expect(
          audio.played.map((e) => e.cue).toList(),
          equals([SoundCue.activityEntryChime]),
          reason: '$label should play activityEntryChime exactly once',
        );
        final stage = tester.widget<ActivityStageView>(
          find.byType(ActivityStageView),
        );
        expect(stage.activity.id, equals(expectedId));
        expect(find.byType(Text), findsNothing);
        expect(find.bySemanticsLabel('Parent Gate'), findsOneWidget);

        await tapHomeToReturn(tester);
        await pumpStorybookFade(tester);

        expect(find.byType(ActivityStageView), findsNothing);
        expect(find.bySemanticsLabel(label), findsOneWidget);
      }
    },
  );

  testWidgets(
    'entering v2 Activities from starry Wind-Down Home Hub opens directly into sleeping stages',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 20, 0));
      final store = InMemorySettingsStore();

      await tester.pumpWidget(
        buildTestApp(audio: audio, clock: clock, settings: store),
      );
      await tester.pump();

      // Trigger Wind-Down Sleep Now from Parent Corner.
      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 4),
      );
      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      for (final label in ['Letter Find', 'Number Find', 'Count Play']) {
        audio.played.clear();
        await tester.tap(find.bySemanticsLabel(label));
        await tester.pump();
        await tester.pump();
        await pumpStorybookFade(tester);
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          audio.played.map((e) => e.cue).toList(),
          equals([SoundCue.windDownChime]),
          reason: '$label during Wind-Down should play windDownChime exactly once',
        );
        final game = tester
            .widget<GameWidget<PlayboxActivityGame>>(
              find.byType(GameWidget<PlayboxActivityGame>),
            )
            .game!;
        expect(
          game.isSleeping,
          isTrue,
          reason: '$label during Wind-Down should open sleeping',
        );

        await tapHomeToReturn(tester);
        await pumpStorybookFade(tester);
      }
    },
  );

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
        const Duration(seconds: 4),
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
        const Duration(seconds: 4),
      );
      expect(find.text('Parent Corner'), findsOneWidget);

      final sliderFinder = find.byType(Slider);
      expect(sliderFinder, findsOneWidget);
      final sliderRect = tester.getRect(sliderFinder);
      await tester.tapAt(
        Offset(sliderRect.left + sliderRect.width * 0.25, sliderRect.center.dy),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('quietModeSwitch')));
      await tester.pump();

      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();
      expect(find.text('Parent Corner'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));
      // The siren stays silent in Quiet Mode; only the softened greeting plays.
      expect(audio.played, hasLength(1));
      expect(audio.played.single.cue, equals(SoundCue.voiceGreetingFireStation));
      expect(audio.played.single.intensity, equals(SoundIntensity.spokenPrompt));
      expect(audio.played.single.volume, lessThanOrEqualTo(0.5));

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);

      audio.played.clear();
      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));

      expect(audio.played.length, equals(2));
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
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));
      audio.played.clear();

      final gameWidget = tester.widget<GameWidget<FireAlarmGame>>(
        find.byType(GameWidget<FireAlarmGame>),
      );
      final game = gameWidget.game!;
      expect(game.flow.controller.isSleeping, isFalse);

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 4),
      );

      await tester.tap(find.text('10 min'));
      await tester.pump();
      expect(find.textContaining('Wind-Down in'), findsOneWidget);

      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      clock.advance(const Duration(minutes: 10));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();

      expect(game.flow.controller.isSleeping, isTrue);
      expect(game.backgroundColor(), equals(FireAlarmGame.nightSkyColor));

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
        const Duration(seconds: 4),
      );

      await tester.tap(find.text('Wake Up'));
      await tester.pump();

      expect(game.flow.controller.isSleeping, isFalse);
      expect(find.text('Wake Up'), findsNothing);

      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      expect(game.flow.controller.isSleeping, isTrue);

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
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));

      final restartedGame = tester
          .widget<GameWidget<ConstructionGame>>(
            find.byType(GameWidget<ConstructionGame>),
          )
          .game!;
      expect(restartedGame.controller.isSleeping, isTrue);
      expect(
        restartedGame.backgroundColor(),
        equals(ConstructionGame.nightSkyColor),
      );
    },
  );

  testWidgets(
    'Fire Station map starts the siren drive from a pin, then Alarm supports truck bounce, tap/drag water spray extinguishing, and empty splash',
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
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      audio.played.clear();

      final game = tester
          .widget<GameWidget<FireAlarmGame>>(
            find.byType(GameWidget<FireAlarmGame>),
          )
          .game!;
      final controller = game.flow.controller;
      expect(game.flow.phase, equals(FireMapPhase.map));
      expect(game.flow.pins, isNotEmpty);

      await _driveToAlarm(tester, clock, game);
      expect(audio.played.first.cue, equals(SoundCue.fireTruckSiren));
      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 50));
      audio.played.clear();

      await tester.tapAt(controller.truckPosition);
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.isTruckReacting, isTrue);
      expect(audio.played.last.cue, equals(SoundCue.fireTruckSiren));

      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.isTruckReacting, isFalse);
      audio.played.clear();

      final firstFire = controller.activeFires.first;
      await tester.tapAt(firstFire.position);
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.activeFires, isNot(contains(firstFire)));
      expect(controller.alarmExtinguishedCount, equals(1));
      expect(
        audio.played.map((p) => p.cue),
        containsAll([SoundCue.waterSpray, SoundCue.fireOut]),
      );

      audio.played.clear();
      clock.advance(const Duration(seconds: 1));
      await tester.tapAt(const Offset(900, 170));
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played.last.cue, equals(SoundCue.waterSpray));
    },
  );

  testWidgets(
    'Dig Site canvas supports single-vehicle Excavator scoop, Dump Truck load/dump, Crane stack/smash, and mound regrow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 10, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      audio.played.clear();

      final game = tester
          .widget<GameWidget<ConstructionGame>>(
            find.byType(GameWidget<ConstructionGame>),
          )
          .game!;
      expect(game.world.children.whereType<DigSiteBackdrop>(), isNotEmpty);

      final driveLeft = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Drive Left')),
      );
      for (var i = 0; i < 18; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await driveLeft.up();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.bySemanticsLabel('Vehicle Action'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.dirtMounds[0].isActive, isFalse);
      expect(audio.played.last.cue, equals(SoundCue.excavatorScoop));
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );

      await tester.tap(find.bySemanticsLabel('Dump Truck'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        game.controller.activeVehicle,
        equals(ConstructionVehicle.dumpTruck),
      );

      await tester.tap(find.bySemanticsLabel('Vehicle Action'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isDumpTruckLoaded, isTrue);
      expect(audio.played.last.cue, equals(SoundCue.dumpTruckLoad));
      expect(
        game.vehicleComponent.activeToy.children.whereType<ScaleEffect>(),
        isNotEmpty,
      );

      await tester.tapAt(game.controller.vehiclePosition);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isDumpTruckLoaded, isFalse);
      expect(audio.played.last.cue, equals(SoundCue.dumpTruckRumble));

      await tester.tap(find.bySemanticsLabel('Crane'));
      await tester.pump(const Duration(milliseconds: 50));
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.bySemanticsLabel('Vehicle Action'));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(game.controller.craneStackHeight, equals(4));
      expect(audio.played.last.cue, equals(SoundCue.craneStack));

      await tester.tap(find.bySemanticsLabel('Vehicle Action'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.craneStackHeight, equals(0));
      expect(audio.played.last.cue, equals(SoundCue.blockKnock));

      clock.advance(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.dirtMounds[0].isActive, isTrue);
    },
  );

  testWidgets(
    'Flame canvas tolerates resting palm and secondary touches during active Toy drags and keeps initial targets unobstructed',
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
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));

      final fireGame = tester
          .widget<GameWidget<FireAlarmGame>>(
            find.byType(GameWidget<FireAlarmGame>),
          )
          .game!;

      await _driveToAlarm(tester, clock, fireGame);

      final palmBefore = await tester.startGesture(const Offset(680, 220));
      await tester.pump(const Duration(milliseconds: 20));
      await palmBefore.moveBy(const Offset(12, 6));
      await tester.pump(const Duration(milliseconds: 20));

      final activeFires = fireGame.flow.controller.activeFires.toList();
      final sweep = await tester.startGesture(activeFires[0].position);
      await tester.pump(const Duration(milliseconds: 20));
      await sweep.moveTo(activeFires[1].position);
      await tester.pump(const Duration(milliseconds: 20));
      await sweep.up();
      await palmBefore.up();
      await tester.pump(const Duration(milliseconds: 20));

      expect(
        fireGame.flow.controller.activeFires,
        isNot(contains(activeFires[0])),
      );
      expect(
        fireGame.flow.controller.activeFires,
        isNot(contains(activeFires[1])),
      );

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);

      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));

      final digSiteGame = tester
          .widget<GameWidget<ConstructionGame>>(
            find.byType(GameWidget<ConstructionGame>),
          )
          .game!;
      await tester.tapAt(digSiteGame.controller.vehiclePosition);
      await tester.pump(const Duration(milliseconds: 50));
      expect(digSiteGame.controller.isReacting, isTrue);
    },
  );

  testWidgets('two-finger toy tap enters exactly one world', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    final fireFinger = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Fire Station')),
    );
    final digFinger = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Dig Site')),
    );
    await fireFinger.up();
    await digFinger.up();
    await tester.pump();
    await tester.pump();
    await pumpStorybookFade(tester);

    expect(audio.played.length, equals(2));
    expect(audio.played.first.cue, equals(SoundCue.fireStationEntry));
    expect(find.byType(FireAlarmStage), findsOneWidget);
    expect(find.byType(DigSiteStage), findsNothing);
  });

  testWidgets('fade hides outgoing at midpoint', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Fire Station'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 256));

    final outgoingFade = tester.widget<FadeTransition>(
      find
          .descendant(
            of: find.ancestor(
              of: find.byType(HomeHubView),
              matching: find.byType(StorybookFadeTransition),
            ),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(outgoingFade.opacity.value, lessThanOrEqualTo(0.01));
  });

  testWidgets('incoming home ignores taps until visible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    final digCenter = tester.getCenter(find.bySemanticsLabel('Dig Site'));
    await tester.tap(find.bySemanticsLabel('Fire Station'));
    await tester.pump();
    await tester.pump();
    await pumpStorybookFade(tester);

    await tapHomeToReturn(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    audio.played.clear();

    await tester.tapAt(digCenter);
    await tester.pump();
    await tester.pump();

    expect(audio.played, isEmpty);
    expect(find.byType(DigSiteStage), findsNothing);
    expect(find.byType(FireAlarmStage), findsOneWidget);
  });

  testWidgets('toys become tappable again after returning home', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Fire Station'));
    await tester.pump();
    await tester.pump();
    await pumpStorybookFade(tester);

    await tapHomeToReturn(tester);
    await pumpStorybookFade(tester);
    expect(find.byType(FireAlarmStage), findsNothing);

    audio.played.clear();
    await tester.tap(find.bySemanticsLabel('Dig Site'));
    await tester.pump();
    await tester.pump();
    await pumpStorybookFade(tester);

    expect(audio.played.first.cue, equals(SoundCue.digSiteEntry));
    expect(find.byType(DigSiteStage), findsOneWidget);
  });

  testWidgets('reduce motion swaps instantly', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Fire Station'));
    await tester.pump();

    expect(find.byType(StorybookFadeTransition), findsOneWidget);
    expect(find.byType(FireAlarmStage), findsOneWidget);
    expect(find.byType(HomeHubView), findsNothing);
  });

  testWidgets('reduce motion enabled at runtime swaps instantly', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Fire Station'));
    await tester.pump();
    await tester.pump();
    await pumpStorybookFade(tester);
    expect(find.byType(FireAlarmStage), findsOneWidget);

    await tapHomeToReturn(tester);

    expect(find.byType(StorybookFadeTransition), findsOneWidget);
    expect(find.byType(FireAlarmStage), findsNothing);
    expect(find.byType(HomeHubView), findsOneWidget);
  });

  testWidgets('disable animations swaps instantly', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Fire Station'));
    await tester.pump();

    expect(find.byType(StorybookFadeTransition), findsOneWidget);
    expect(find.byType(FireAlarmStage), findsOneWidget);
    expect(find.byType(HomeHubView), findsNothing);
  });

  testWidgets('swapping the settings store while in a world returns home', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Fire Station'));
    await tester.pump();
    await tester.pump();
    await pumpStorybookFade(tester);
    expect(find.byType(FireAlarmStage), findsOneWidget);

    await tester.pumpWidget(
      buildTestApp(
        audio: audio,
        clock: clock,
        settings: InMemorySettingsStore(),
      ),
    );
    await tester.pump();
    await pumpStorybookFade(tester);

    expect(tester.takeException(), isNull);
    expect(find.byType(FireAlarmStage), findsNothing);
    expect(find.byType(HomeHubView), findsOneWidget);

    audio.played.clear();
    await tester.tap(find.bySemanticsLabel('Dig Site'));
    await tester.pump();
    await tester.pump();
    await pumpStorybookFade(tester);

    expect(audio.played.first.cue, equals(SoundCue.digSiteEntry));
    expect(find.byType(DigSiteStage), findsOneWidget);
  });

  testWidgets('outgoing world stage is muted during the fade back home', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Move & Go'));
    await tester.pump();
    await tester.pump();
    await pumpStorybookFade(tester);

    final stageAudio = tester
        .widget<MoveAndGoStage>(find.byType(MoveAndGoStage))
        .audio;
    audio.played.clear();
    stageAudio.play(SoundCue.moveGoLeft);
    expect(audio.played.single.cue, equals(SoundCue.moveGoLeft));

    await tapHomeToReturn(tester);
    audio.played.clear();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(MoveAndGoStage), findsOneWidget);
    expect(find.byType(HomeHubView), findsOneWidget);

    stageAudio.play(SoundCue.moveGoLeft);
    expect(audio.played, isEmpty);

    await pumpStorybookFade(tester);
    expect(find.byType(MoveAndGoStage), findsNothing);
  });

  testWidgets(
    'hides Move & Go, Letter Find, Number Find, Count Play, and Activity settings by default',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

      await tester.pumpWidget(
        PlayboxApp(
          audio: audio,
          clock: clock,
          settings: InMemorySettingsStore(),
        ),
      );
      await tester.pump();

      for (final visibleLabel in [
        'Fire Station',
        'Dig Site',
        'Airplane Sky',
        'Shape Sorter',
      ]) {
        expect(find.bySemanticsLabel(visibleLabel), findsOneWidget);
      }

      for (final hiddenLabel in [
        'Move & Go',
        'Letter Find',
        'Number Find',
        'Count Play',
      ]) {
        expect(find.bySemanticsLabel(hiddenLabel), findsNothing);
      }

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );

      expect(find.text('Audio & Wind-Down'), findsOneWidget);
      expect(find.text('Activities'), findsNothing);
    },
  );
}
