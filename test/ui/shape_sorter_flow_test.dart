import 'package:flame/components.dart' show ParticleSystemComponent;
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/shape_sorter_controller.dart';
import 'package:playbox/flame/shape_sorter_game.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/ui/shape_sorter_stage.dart';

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

Future<ShapeSorterGame> _enterShapeSorter(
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

  await tester.tap(find.bySemanticsLabel('Shape Sorter'));
  await tester.pump();
  await tester.pump();
  await pumpStorybookFade(tester);
  await tester.pump(const Duration(milliseconds: 50));

  return tester
      .widget<GameWidget<ShapeSorterGame>>(
        find.byType(GameWidget<ShapeSorterGame>),
      )
      .game!;
}

Offset _toScreen(ShapeSorterGame game, Offset virtualPoint) {
  final global = game.camera.localToGlobal(
    Vector2(virtualPoint.dx, virtualPoint.dy),
  );
  return Offset(global.x, global.y);
}

void main() {
  test('buildSorterShapePath produces valid non-empty toddler silhouettes for all 12 shapes including crescent moon and wide oval', () {
    const boxSize = Size(184, 184);
    final boundsByShape = <SorterShapeKind, Rect>{};

    for (final shape in SorterShapeKind.values) {
      final path = buildSorterShapePath(shape, boxSize);
      final bounds = path.getBounds();
      boundsByShape[shape] = bounds;

      expect(
        bounds.isEmpty,
        isFalse,
        reason: '$shape path should have non-empty bounds',
      );
      expect(
        bounds.width,
        greaterThan(boxSize.width * 0.45),
        reason: '$shape should fill a chunky toddler-friendly width',
      );
      expect(
        bounds.height,
        greaterThan(boxSize.height * 0.45),
        reason: '$shape should fill a chunky toddler-friendly height',
      );
      expect(
        bounds.width,
        lessThanOrEqualTo(boxSize.width * 1.15),
        reason: '$shape should stay reasonably sized inside the shape slot',
      );
      expect(
        bounds.height,
        lessThanOrEqualTo(boxSize.height * 1.15),
        reason: '$shape should stay reasonably sized inside the shape slot',
      );
      expect(
        (bounds.center - const Offset(92, 92)).distance,
        lessThan(24),
        reason: '$shape should stay visually centered in the shape slot',
      );
    }

    // Oval must be unmistakably wide horizontally compared to circle.
    final circleBounds = boundsByShape[SorterShapeKind.circle]!;
    final ovalBounds = boundsByShape[SorterShapeKind.oval]!;
    expect(circleBounds.width / circleBounds.height, closeTo(1.0, 0.05));
    expect(ovalBounds.width / ovalBounds.height, greaterThan(1.55));

    // Crescent moon should contain its curved left body and carve out its inner right cavity.
    final moonPath = buildSorterShapePath(SorterShapeKind.moon, boxSize);
    expect(moonPath.contains(const Offset(44, 92)), isTrue);
    expect(moonPath.contains(const Offset(122, 82)), isFalse);
  });

  testWidgets(
    'entering Shape Sorter from Home Hub shows wooden board with 3 cutouts, 3 tray shapes, Home hold button, and zero Text',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));

      final game = await _enterShapeSorter(tester, audio: audio, clock: clock);

      expect(find.byType(ShapeSorterStage), findsOneWidget);
      expect(find.byType(GameWidget<ShapeSorterGame>), findsOneWidget);
      expect(find.byType(HomeButton), findsOneWidget);
      expect(find.byType(Text), findsNothing);

      expect(
        game.world.children.whereType<ShapeSorterBoardComponent>(),
        hasLength(1),
      );
      expect(
        game.world.children.whereType<ShapeCutoutComponent>(),
        hasLength(3),
      );
      expect(
        game.world.children.whereType<ShapePieceComponent>(),
        hasLength(3),
      );
      final celebrationOverlays = game.world.children
          .whereType<ShapeCelebrationOverlayComponent>()
          .toList();
      expect(celebrationOverlays, hasLength(1));
      expect(celebrationOverlays.single.isCelebrationVisible, isFalse);
      expect(celebrationOverlays.single.priority, equals(22));
      expect(game.controller.pieces, hasLength(3));
      expect(game.controller.cutouts, hasLength(3));
      expect(audio.played.single.cue, equals(SoundCue.shapeSorterEntry));
    },
  );

  testWidgets(
    'dragging a shape scales it up under the finger, magnetically snaps within 52.5 units with sparkles, and wrong drop bounces back softly',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterShapeSorter(tester, audio: audio, clock: clock);
      audio.played.clear();

      // Drop first shape over a DIFFERENT cutout -> smooth bounce-back with zero buzzers.
      final firstPiece = game.controller.pieces.first;
      final wrongCutout = game.controller.cutouts.firstWhere(
        (c) => c.shape != firstPiece.shape,
      );

      final mismatchDrag = await tester.startGesture(firstPiece.trayPosition);
      await tester.pump(const Duration(milliseconds: 50));

      final draggedComponent = game.world.children
          .whereType<ShapePieceComponent>()
          .firstWhere((c) => c.slotIndex == 0);
      expect(game.controller.pieceFor(firstPiece.shape).isDragged, isTrue);
      expect(draggedComponent.scale.x, greaterThan(1.05));

      await mismatchDrag.moveTo(wrongCutout.position);
      await tester.pump(const Duration(milliseconds: 50));
      await mismatchDrag.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.pieceFor(firstPiece.shape).isMatched, isFalse);
      expect(
        game.controller.pieceFor(firstPiece.shape).position,
        equals(firstPiece.trayPosition),
      );
      expect(audio.played.single.cue, equals(SoundCue.shapeBounceBack));
      expect(
        audio.played.where((e) => e.intensity == SoundIntensity.loudAlert),
        isEmpty,
      );

      // Drag first shape within 52.5 units of its matching cutout -> magnetic snap!
      audio.played.clear();
      final matchingCutout = game.controller.cutoutFor(firstPiece.shape);
      final snapDrag = await tester.startGesture(firstPiece.trayPosition);
      await tester.pump(const Duration(milliseconds: 20));
      await snapDrag.moveTo(matchingCutout.position + const Offset(45, 0));
      await tester.pump(const Duration(milliseconds: 50));
      await snapDrag.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.pieceFor(firstPiece.shape).isMatched, isTrue);
      expect(
        game.controller.pieceFor(firstPiece.shape).position,
        equals(matchingCutout.position),
      );
      expect(audio.played.single.cue, equals(SoundCue.shapeSnapChime));
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );
    },
  );

  testWidgets(
    'tapping a tray shape bounces it and hints its cutout, and tapping an unfilled cutout hints its tray shape',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterShapeSorter(tester, audio: audio, clock: clock);
      audio.played.clear();

      final piece = game.controller.pieces.first;
      await tester.tapAt(piece.trayPosition);
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.hintedCutoutShape, equals(piece.shape));
      expect(audio.played.single.cue, equals(SoundCue.shapeHintPop));
      final trayPieceComponent = game.world.children
          .whereType<ShapePieceComponent>()
          .firstWhere((c) => c.slotIndex == 0);
      expect(trayPieceComponent.children.whereType<ScaleEffect>(), isNotEmpty);

      audio.played.clear();
      final secondCutout = game.controller.cutouts[1];
      await tester.tapAt(secondCutout.position);
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.hintedTrayShape, equals(secondCutout.shape));
      expect(audio.played.single.cue, equals(SoundCue.shapeHintPop));
    },
  );

  testWidgets(
    'matching all 3 shapes plays big visual celebration overlay and dancing pieces before dealing a fresh board, and Quiet Mode subdues visuals and mutes celebrationFanfare',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterShapeSorter(tester, audio: audio, clock: clock);
      audio.played.clear();

      final overlay = game.world.children
          .whereType<ShapeCelebrationOverlayComponent>()
          .single;
      final nightSky = game.world.children
          .whereType<stage.NightSkyComponent>()
          .single;
      final pieces = game.world.children
          .whereType<ShapePieceComponent>()
          .toList();

      expect(overlay.isCelebrationVisible, isFalse);
      expect(overlay.activePaperStarCount, equals(0));
      expect(find.byType(PaperGrainOverlay), findsOneWidget);
      expect(overlay.priority, lessThan(nightSky.priority));
      for (final pieceComponent in pieces) {
        expect(overlay.priority, greaterThan(pieceComponent.priority));
      }

      for (var i = 0; i < 3; i++) {
        final piece = game.controller.pieces.firstWhere((p) => !p.isMatched);
        final cutout = game.controller.cutoutFor(piece.shape);
        final drag = await tester.startGesture(piece.trayPosition);
        await tester.pump(const Duration(milliseconds: 20));
        await drag.moveTo(cutout.position);
        await tester.pump(const Duration(milliseconds: 20));
        await drag.up();
        await tester.pump(const Duration(milliseconds: 20));
      }

      // Advance partway into the celebration window so dance & overlay animate visibly.
      clock.advance(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 120));

      expect(game.controller.isCelebrating, isTrue);
      expect(overlay.isCelebrationVisible, isTrue);
      expect(overlay.celebrationProgress, greaterThan(0.0));
      expect(game.celebrationProgress, greaterThan(0.0));
      final normalStarCount = overlay.activePaperStarCount;
      expect(normalStarCount, greaterThan(0));
      expect(
        pieces.any((component) => component.angle.abs() > 0.001),
        isTrue,
        reason: 'Matched pieces should tilt playfully during celebration dance',
      );
      expect(find.byType(Text), findsNothing);
      expect(
        audio.played.map((e) => e.cue),
        containsAll([SoundCue.shapeSnapChime, SoundCue.celebrationFanfare]),
      );

      // Advance past the full boardCelebrationDuration -> fresh board deals and resets cleanly.
      clock.advance(ShapeSorterController.boardCelebrationDuration);
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isCelebrating, isFalse);
      expect(overlay.isCelebrationVisible, isFalse);
      expect(overlay.activePaperStarCount, equals(0));
      expect(game.celebrationProgress, equals(0.0));
      expect(game.controller.matchedCount, equals(0));
      expect(game.controller.pieces.every((p) => !p.isMatched), isTrue);
      for (final pieceComponent in pieces) {
        expect(pieceComponent.angle, equals(0.0));
      }

      // Enable Quiet Mode in Parent Corner and complete another board.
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

      audio.played.clear();
      for (var i = 0; i < 3; i++) {
        final piece = game.controller.pieces.firstWhere((p) => !p.isMatched);
        final cutout = game.controller.cutoutFor(piece.shape);
        final drag = await tester.startGesture(piece.trayPosition);
        await tester.pump(const Duration(milliseconds: 20));
        await drag.moveTo(cutout.position);
        await tester.pump(const Duration(milliseconds: 20));
        await drag.up();
        await tester.pump(const Duration(milliseconds: 20));
      }

      clock.advance(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 80));

      expect(game.controller.isCelebrating, isTrue);
      expect(overlay.isCelebrationVisible, isTrue);
      expect(overlay.activePaperStarCount, greaterThan(0));
      expect(overlay.activePaperStarCount, lessThan(normalStarCount));
      expect(find.byType(Text), findsNothing);
      expect(
        audio.played.where((e) => e.cue == SoundCue.celebrationFanfare),
        isEmpty,
      );
      expect(
        audio.played.where((e) => e.cue == SoundCue.shapeSnapChime),
        hasLength(3),
      );
    },
  );

  testWidgets(
    'resting palm elsewhere on iPad keeps shape drag uninterrupted and 0.8s Home hold returns cleanly',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterShapeSorter(tester, audio: audio, clock: clock);

      final piece = game.controller.pieces.first;
      final cutout = game.controller.cutoutFor(piece.shape);

      // Start dragging shape with finger 1, then rest a palm elsewhere with finger 2.
      final drag = await tester.startGesture(piece.trayPosition);
      await tester.pump(const Duration(milliseconds: 20));
      await drag.moveTo(const Offset(683, 560));
      await tester.pump(const Duration(milliseconds: 20));

      final palm = await tester.startGesture(const Offset(1180, 900));
      await tester.pump(const Duration(milliseconds: 20));
      await palm.moveBy(const Offset(-12, -8));
      await tester.pump(const Duration(milliseconds: 20));

      // Drag still finishes cleanly despite resting palm.
      await drag.moveTo(cutout.position);
      await tester.pump(const Duration(milliseconds: 20));
      await drag.up();
      await palm.up();
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.controller.pieceFor(piece.shape).isMatched, isTrue);

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      expect(find.byType(ShapeSorterStage), findsNothing);
      expect(find.bySemanticsLabel('Shape Sorter'), findsOneWidget);
    },
  );

  testWidgets(
    'Wind-Down finishes an in-progress drag before dimming to starry night with Zzz taps, and Wake Up restores play',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
      final game = await _enterShapeSorter(tester, audio: audio, clock: clock);

      // Start a 10-minute Wind-Down timer from Parent Corner.
      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('10 min'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      // Begin dragging a shape right before the timer expires.
      final piece = game.controller.pieces.first;
      final cutout = game.controller.cutoutFor(piece.shape);
      final drag = await tester.startGesture(piece.trayPosition);
      await tester.pump(const Duration(milliseconds: 20));
      await drag.moveTo(const Offset(683, 560));
      await tester.pump(const Duration(milliseconds: 20));

      // Timer expires mid-drag -> Wind-Down waits for active drag to complete.
      clock.advance(const Duration(minutes: 10));
      await tester.pump(const Duration(seconds: 1));

      expect(game.controller.isSleeping, isFalse);
      expect(game.controller.isWindDownPending, isTrue);

      // Complete the drag -> snaps into place and transitions into starry night sleep!
      await drag.moveTo(cutout.position);
      await tester.pump(const Duration(milliseconds: 20));
      await drag.up();
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.controller.pieceFor(piece.shape).isMatched, isTrue);
      expect(game.controller.isSleeping, isTrue);
      expect(game.fade.nightness, lessThan(1.0));
      await tester.pump(
        Duration(milliseconds: (windDownFadeSeconds * 1000).round() + 100),
      );
      expect(game.fade.nightness, equals(1.0));
      expect(game.backgroundColor(), equals(ShapeSorterGame.nightSkyColor));

      final nightSky = game.world.children
          .whereType<stage.NightSkyComponent>()
          .single;
      final board = game.world.children
          .whereType<ShapeSorterBoardComponent>()
          .single;
      final pieces = game.world.children
          .whereType<ShapePieceComponent>()
          .toList();
      expect(nightSky.priority, greaterThan(board.priority));
      for (final shapePiece in pieces) {
        expect(nightSky.priority, greaterThan(shapePiece.priority));
      }

      audio.played.clear();
      await tester.tapAt(const Offset(683, 512));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(400, 420));
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        audio.played.map((e) => e.cue),
        equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
      );
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );

      // Wake Up in Parent Corner cleanly restores bright interactive board.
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
      await tester.pump(
        Duration(milliseconds: (windDownFadeSeconds * 1000).round() + 100),
      );
      expect(game.fade.nightness, equals(0.0));
      expect(
        game.backgroundColor(),
        isNot(equals(ShapeSorterGame.nightSkyColor)),
      );
      expect(game.controller.pieces.any((p) => !p.isMatched), isTrue);
    },
  );

  testWidgets(
    'compact landscape viewport converts coordinates cleanly so dragging snaps a shape without overflow',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterShapeSorter(
        tester,
        audio: audio,
        clock: clock,
        surfaceSize: const Size(667, 375),
      );

      expect(tester.takeException(), isNull);
      final piece = game.controller.pieces.first;
      final cutout = game.controller.cutoutFor(piece.shape);

      final drag = await tester.startGesture(
        _toScreen(game, piece.trayPosition),
      );
      await tester.pump(const Duration(milliseconds: 20));
      await drag.moveTo(_toScreen(game, cutout.position));
      await tester.pump(const Duration(milliseconds: 20));
      await drag.up();
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.controller.pieceFor(piece.shape).isMatched, isTrue);
    },
  );
}
