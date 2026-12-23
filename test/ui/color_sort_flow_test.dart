import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/config/dev_flags.dart';
import 'package:playbox/controllers/color_sort_controller.dart';
import 'package:playbox/flame/color_sort_game.dart';
import 'package:playbox/flame/world_stage_primitives.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/color_sort_stage.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/playbox_app.dart';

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

Future<ColorSortGame> _enterColorSort(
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
      devFlags: DevFlags.allEnabled,
    ),
  );
  await tester.pump();

  await tester.tap(find.bySemanticsLabel('Color Sort'));
  await tester.pump();
  await tester.pump();
  await pumpStorybookFade(tester);
  await tester.pump(const Duration(milliseconds: 50));

  return tester
      .widget<GameWidget<ColorSortGame>>(find.byType(GameWidget<ColorSortGame>))
      .game!;
}

Offset _toScreen(ColorSortGame game, Offset virtualPoint) {
  final global = game.camera.localToGlobal(
    Vector2(virtualPoint.dx, virtualPoint.dy),
  );
  return Offset(global.x, global.y);
}

void main() {
  testWidgets(
    'entering Color Sort from Home Hub shows playmat with 3 bins, 9 tray pieces, Home hold button, and zero Text',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));

      final game = await _enterColorSort(tester, audio: audio, clock: clock);

      expect(find.byType(ColorSortStage), findsOneWidget);
      expect(find.byType(GameWidget<ColorSortGame>), findsOneWidget);
      expect(find.byType(HomeButton), findsOneWidget);
      expect(find.byType(Text), findsNothing);

      expect(
        game.world.children.whereType<ColorSortPlaymatComponent>(),
        hasLength(1),
      );
      expect(
        game.world.children.whereType<ColorSortBinComponent>(),
        hasLength(3),
      );
      expect(
        game.world.children.whereType<ColorSortPieceComponent>(),
        hasLength(9),
      );
      final celebrationOverlays = game.world.children
          .whereType<ColorSortCelebrationOverlayComponent>()
          .toList();
      expect(celebrationOverlays, hasLength(1));
      expect(celebrationOverlays.single.isCelebrationVisible, isFalse);
      expect(celebrationOverlays.single.priority, equals(22));
      final sleepAtmosphere = game.world.children
          .whereType<SleepAtmosphereComponent>()
          .single;
      final nightSky = game.world.children
          .whereType<NightSkyComponent>()
          .single;
      expect(sleepAtmosphere.priority, equals(24));
      expect(nightSky.priority, equals(25));
      expect(game.controller.pieces, hasLength(9));
      expect(game.controller.bins, hasLength(3));
      expect(audio.played.first.cue, equals(SoundCue.colorSortEntry));
    },
  );

  testWidgets(
    'dragging a piece to a wrong-color bin bounces back softly, and dragging within 90 units of its matching bin settles it',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));
      final game = await _enterColorSort(tester, audio: audio, clock: clock);
      audio.played.clear();

      final piece = game.controller.pieces.first;
      final wrongBin = game.controller.bins.firstWhere(
        (b) => b.color != piece.color,
      );

      final mismatchDrag = await tester.startGesture(piece.trayPosition);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.pieceForId(piece.id).isDragged, isTrue);
      await mismatchDrag.moveTo(wrongBin.position);
      await tester.pump(const Duration(milliseconds: 50));
      await mismatchDrag.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.pieceForId(piece.id).isSorted, isFalse);
      expect(
        game.controller.pieceForId(piece.id).position,
        equals(piece.trayPosition),
      );
      expect(audio.played.single.cue, equals(SoundCue.shapeBounceBack));
      expect(
        audio.played.where((e) => e.intensity == SoundIntensity.loudAlert),
        isEmpty,
      );

      audio.played.clear();
      final matchingBin = game.controller.binForColor(piece.color);
      final snapDrag = await tester.startGesture(piece.trayPosition);
      await tester.pump(const Duration(milliseconds: 20));
      await snapDrag.moveTo(matchingBin.position + const Offset(45, 0));
      await tester.pump(const Duration(milliseconds: 50));
      await snapDrag.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.pieceForId(piece.id).isSorted, isTrue);
      expect(
        game.controller.pieceForId(piece.id).position,
        equals(
          matchingBin.position + ColorSortController.settleSlotOffsets.first,
        ),
      );
      expect(audio.played.first.cue, equals(SoundCue.shapeSnapChime));
    },
  );

  testWidgets(
    'tapping a tray piece hints its bin and tapping an unfilled bin hints a matching piece',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));
      final game = await _enterColorSort(tester, audio: audio, clock: clock);
      audio.played.clear();

      final piece = game.controller.pieces.first;
      await tester.tapAt(piece.trayPosition);
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.hintedBinColor, equals(piece.color));
      expect(
        audio.played.map((e) => e.cue),
        equals([SoundCue.shapeHintPop, voiceCueForSortColor(piece.color)]),
      );

      audio.played.clear();
      final otherBin = game.controller.bins.firstWhere(
        (b) => b.color != piece.color,
      );
      await tester.tapAt(otherBin.position);
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.hintedPieceId, isNotNull);
      expect(
        game.controller.pieceForId(game.controller.hintedPieceId!).color,
        equals(otherBin.color),
      );
      expect(audio.played.single.cue, equals(SoundCue.shapeHintPop));
    },
  );

  testWidgets(
    'sorting all 9 pieces plays the celebration overlay before dealing a fresh batch',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));
      final game = await _enterColorSort(tester, audio: audio, clock: clock);
      audio.played.clear();

      final overlay = game.world.children
          .whereType<ColorSortCelebrationOverlayComponent>()
          .single;
      expect(overlay.isCelebrationVisible, isFalse);

      for (var i = 0; i < 9; i++) {
        final piece = game.controller.pieces.firstWhere((p) => !p.isSorted);
        final bin = game.controller.binForColor(piece.color);
        final drag = await tester.startGesture(piece.trayPosition);
        await tester.pump(const Duration(milliseconds: 20));
        await drag.moveTo(bin.position);
        await tester.pump(const Duration(milliseconds: 20));
        await drag.up();
        await tester.pump(const Duration(milliseconds: 20));
      }

      clock.advance(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 120));

      expect(game.controller.isCelebrating, isTrue);
      expect(overlay.isCelebrationVisible, isTrue);
      expect(overlay.celebrationProgress, greaterThan(0.0));
      expect(game.celebrationProgress, greaterThan(0.0));
      expect(find.byType(Text), findsNothing);
      expect(
        audio.played.map((e) => e.cue),
        containsAll([SoundCue.shapeSnapChime, SoundCue.celebrationFanfare]),
      );

      clock.advance(ColorSortController.batchCelebrationDuration);
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isCelebrating, isFalse);
      expect(overlay.isCelebrationVisible, isFalse);
      expect(game.celebrationProgress, equals(0.0));
      expect(game.controller.sortedCount, equals(0));
      expect(game.controller.pieces.every((p) => !p.isSorted), isTrue);
    },
  );

  testWidgets(
    'resting palm elsewhere keeps a piece drag uninterrupted and 0.8s Home hold returns cleanly',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));
      final game = await _enterColorSort(tester, audio: audio, clock: clock);

      final piece = game.controller.pieces.first;
      final bin = game.controller.binForColor(piece.color);

      final drag = await tester.startGesture(piece.trayPosition);
      await tester.pump(const Duration(milliseconds: 20));
      await drag.moveTo(const Offset(683, 560));
      await tester.pump(const Duration(milliseconds: 20));

      final palm = await tester.startGesture(const Offset(1180, 900));
      await tester.pump(const Duration(milliseconds: 20));
      await palm.moveBy(const Offset(-12, -8));
      await tester.pump(const Duration(milliseconds: 20));

      await drag.moveTo(bin.position);
      await tester.pump(const Duration(milliseconds: 20));
      await drag.up();
      await palm.up();
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.controller.pieceForId(piece.id).isSorted, isTrue);

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      expect(find.byType(ColorSortStage), findsNothing);
      expect(find.bySemanticsLabel('Color Sort'), findsOneWidget);
    },
  );

  testWidgets(
    'compact landscape viewport converts coordinates cleanly so dragging settles a piece without overflow',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));
      final game = await _enterColorSort(
        tester,
        audio: audio,
        clock: clock,
        surfaceSize: const Size(667, 375),
      );

      expect(tester.takeException(), isNull);
      final piece = game.controller.pieces.first;
      final bin = game.controller.binForColor(piece.color);

      final drag = await tester.startGesture(
        _toScreen(game, piece.trayPosition),
      );
      await tester.pump(const Duration(milliseconds: 20));
      await drag.moveTo(_toScreen(game, bin.position));
      await tester.pump(const Duration(milliseconds: 20));
      await drag.up();
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.controller.pieceForId(piece.id).isSorted, isTrue);
    },
  );
}
