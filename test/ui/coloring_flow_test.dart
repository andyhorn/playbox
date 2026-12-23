import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/coloring/coloring_pages.dart';
import 'package:playbox/flame/coloring_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/coloring_stage.dart';
import 'package:playbox/ui/playbox_app.dart';

import '../helpers/home_button.dart';
import '../helpers/storybook_fade.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }

  @override
  DateTime now() => _now;
}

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
  testWidgets(
    'Coloring end-to-end flow: enters from Home Hub, picks crayon, scribbles inside lines, flips pages, two-tap clears, sleeps in Wind-Down, and returns home',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));
      final store = InMemorySettingsStore();

      await tester.pumpWidget(
        PlayboxApp(
          audio: audio,
          clock: clock,
          settings: store,
        ),
      );
      await tester.pump();

      // Coloring card is visible on Home Hub right away (without dev flags).
      expect(find.bySemanticsLabel('Coloring'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Coloring'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));

      expect(audio.played.first.cue, equals(SoundCue.coloringEntry));
      expect(find.byType(ColoringStage), findsOneWidget);
      expect(find.byType(Text), findsNothing);
      expect(find.bySemanticsLabel('Home'), findsOneWidget);
      expect(find.bySemanticsLabel('Parent Gate'), findsOneWidget);
      expect(find.bySemanticsLabel('Previous Page'), findsOneWidget);
      expect(find.bySemanticsLabel('Next Page'), findsOneWidget);
      expect(find.bySemanticsLabel('Clear Page'), findsOneWidget);
      expect(find.byType(CrayonPaletteBar), findsOneWidget);

      final game = tester
          .widget<GameWidget<ColoringGame>>(
            find.byType(GameWidget<ColoringGame>),
          )
          .game!;
      final controller = game.controller;
      expect(controller.currentPage.id, equals(ColoringPageId.sun));

      // Pick Blue Crayon from bottom tray.
      audio.played.clear();
      await tester.tap(find.bySemanticsLabel('Blue Crayon'));
      await tester.pump();
      expect(controller.selectedSwatch.id, equals('blue'));
      expect(audio.played.last.cue, equals(SoundCue.crayonPick));

      // Scribble starting inside the Smiling Sun face and dragging outward.
      final stroke = await tester.startGesture(const Offset(683, 360));
      await tester.pump();
      await stroke.moveTo(const Offset(720, 390));
      await tester.pump();
      await stroke.moveTo(const Offset(960, 470));
      await tester.pump();
      await stroke.up();
      await tester.pump();

      expect(controller.currentPageStrokes, hasLength(1));
      expect(controller.currentPageStrokes.single.regionId, equals('sunFace'));
      expect(controller.hasAnyStrokesOnCurrentPage, isTrue);

      // Flip forward and back using the side arrows; artwork stays intact.
      await tester.tap(find.bySemanticsLabel('Next Page'));
      await tester.pump();
      expect(controller.currentPage.id, equals(ColoringPageId.butterfly));
      expect(controller.hasAnyStrokesOnCurrentPage, isFalse);

      await tester.tap(find.bySemanticsLabel('Previous Page'));
      await tester.pump();
      expect(controller.currentPage.id, equals(ColoringPageId.sun));
      expect(controller.currentPageStrokes, hasLength(1));

      // Single tap on Clear Page arms it without wiping; second tap clears.
      await tester.tap(find.bySemanticsLabel('Clear Page'));
      await tester.pump();
      expect(controller.hasAnyStrokesOnCurrentPage, isTrue);

      await tester.tap(find.bySemanticsLabel('Clear Page'));
      await tester.pump();
      expect(controller.hasAnyStrokesOnCurrentPage, isFalse);

      // Trigger Wind-Down via Parent Corner: controls hide and taps emit sleepy Zzz.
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

      expect(controller.isSleeping, isTrue);
      expect(find.byType(CrayonPaletteBar), findsNothing);
      expect(find.bySemanticsLabel('Next Page'), findsNothing);

      // Two-tap Home returns cleanly to Home Hub.
      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      expect(find.byType(ColoringStage), findsNothing);
      expect(find.bySemanticsLabel('Coloring'), findsOneWidget);
    },
  );
}
