import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/shape_sorter_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/routed_audio_port.dart';
import 'package:playbox/ports/settings_store.dart';

class _RecordingAudioPort implements AudioPort {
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

void main() {
  ({
    ShapeSorterController controller,
    _RecordingAudioPort audio,
    _FakeClock clock,
    ParentSettingsController parentSettings,
  }) createSubject({
    int seed = 7,
    bool quietMode = false,
    double masterVolume = 1.0,
    bool startSleeping = false,
  }) {
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final store = InMemorySettingsStore();
    final parentSettings = ParentSettingsController(
      settings: store,
      clock: clock,
    );
    parentSettings.setMasterVolume(masterVolume);
    parentSettings.setQuietMode(quietMode);
    if (startSleeping) {
      parentSettings.triggerWindDownNow();
    }
    final rawAudio = _RecordingAudioPort();
    final routedAudio = RoutedAudioPort(
      delegate: rawAudio,
      settings: parentSettings,
    );
    final controller = ShapeSorterController(
      audio: routedAudio,
      clock: clock,
      parentSettings: parentSettings,
      random: math.Random(seed),
    );
    addTearDown(() {
      controller.dispose();
      parentSettings.dispose();
    });
    return (
      controller: controller,
      audio: rawAudio,
      clock: clock,
      parentSettings: parentSettings,
    );
  }

  test(
    'catalog has 12 unmistakable shapes with distinct colors and deals 3 shuffled shapes clear of corner controls',
    () {
      expect(
        SorterShapeKind.values,
        equals([
          SorterShapeKind.circle,
          SorterShapeKind.square,
          SorterShapeKind.triangle,
          SorterShapeKind.star,
          SorterShapeKind.heart,
          SorterShapeKind.diamond,
          SorterShapeKind.hexagon,
          SorterShapeKind.moon,
          SorterShapeKind.cloud,
          SorterShapeKind.flower,
          SorterShapeKind.plus,
          SorterShapeKind.oval,
        ]),
      );

      final colors = SorterShapeKind.values
          .map(ShapeSorterController.colorForShape)
          .toSet();
      expect(colors, hasLength(12));

      final subject = createSubject(seed: 11);
      final controller = subject.controller;

      expect(controller.viewportSize, equals(const Size(1366, 1024)));
      expect(controller.cutouts, hasLength(3));
      expect(controller.pieces, hasLength(3));
      expect(controller.isCelebrating, isFalse);
      expect(controller.isSleeping, isFalse);

      final cutoutShapes = controller.cutouts.map((c) => c.shape).toList();
      final trayShapes = controller.pieces.map((p) => p.shape).toList();
      expect(cutoutShapes.toSet(), hasLength(3));
      expect(trayShapes.toSet(), equals(cutoutShapes.toSet()));
      expect(trayShapes, isNot(equals(cutoutShapes)));

      for (var i = 0; i < 3; i++) {
        final cutout = controller.cutouts[i];
        final piece = controller.pieces[i];
        expect(cutout.position.dy, lessThan(piece.trayPosition.dy));
        expect(cutout.position.dy, greaterThan(160));
        expect(cutout.position.dx, inInclusiveRange(180, 1186));
        expect(piece.trayPosition.dx, inInclusiveRange(180, 1186));
        expect(piece.trayPosition.dy, lessThan(920));
        expect(piece.isMatched, isFalse);
        expect(piece.isDragged, isFalse);
        expect(piece.position, equals(piece.trayPosition));
      }
    },
  );

  test(
    'consecutive boards deal non-overlapping fresh shapes to maximize variety across all 12 shapes',
    () {
      final subject = createSubject(seed: 42);
      final controller = subject.controller;
      final seenShapes = <SorterShapeKind>{};

      var previousShapes = controller.cutouts.map((c) => c.shape).toSet();
      seenShapes.addAll(previousShapes);

      for (var board = 0; board < 12; board++) {
        for (var i = 0; i < ShapeSorterController.shapesPerBoard; i++) {
          final piece = controller.pieces.firstWhere((p) => !p.isMatched);
          final cutout = controller.cutoutFor(piece.shape);
          controller.handlePointerDown(board * 10 + i + 1, piece.trayPosition);
          controller.handlePointerMove(board * 10 + i + 1, cutout.position);
        }
        subject.clock.advance(ShapeSorterController.boardCelebrationDuration);
        controller.tick();

        final nextShapes = controller.cutouts.map((c) => c.shape).toSet();
        expect(nextShapes, hasLength(ShapeSorterController.shapesPerBoard));
        expect(
          nextShapes.intersection(previousShapes),
          isEmpty,
          reason:
              'Board ${board + 1} should not repeat shapes from the immediately preceding board',
        );
        seenShapes.addAll(nextShapes);
        previousShapes = nextShapes;
      }

      expect(seenShapes.length, greaterThanOrEqualTo(10));
    },
  );

  test(
    'grabbing and dragging a shape follows the finger and magnetically snaps within 52.5 units with sparkle and shapeSnapChime',
    () {
      final subject = createSubject(seed: 13, masterVolume: 0.7);
      final controller = subject.controller;
      final effects = <ShapeSorterEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      final firstPiece = controller.pieces.first;
      final matchingCutout = controller.cutouts.firstWhere(
        (c) => c.shape == firstPiece.shape,
      );

      controller.handlePointerDown(1, firstPiece.trayPosition);
      expect(controller.activeDragShape, equals(firstPiece.shape));
      expect(controller.pieceFor(firstPiece.shape).isDragged, isTrue);

      // Drag partway toward the cutout (still outside 52.5-unit snap radius).
      final midPoint = Offset(
        (firstPiece.trayPosition.dx + matchingCutout.position.dx) / 2,
        560,
      );
      controller.handlePointerMove(1, midPoint);
      expect(controller.pieceFor(firstPiece.shape).position, equals(midPoint));
      expect(controller.pieceFor(firstPiece.shape).isMatched, isFalse);

      // Resting palm elsewhere does not steal or cancel pointer 1's drag.
      controller.handlePointerDown(2, const Offset(1120, 880));
      controller.handlePointerMove(2, const Offset(1135, 875));
      controller.handlePointerUp(2, const Offset(1135, 875));
      expect(controller.activeDragShape, equals(firstPiece.shape));
      expect(controller.pieceFor(firstPiece.shape).position, equals(midPoint));

      // 70 units away is outside the tightened 52.5-unit magnetic snap radius.
      final outsideSnap = matchingCutout.position + const Offset(70, 0);
      controller.handlePointerMove(1, outsideSnap);
      expect(controller.pieceFor(firstPiece.shape).isMatched, isFalse);
      expect(controller.pieceFor(firstPiece.shape).isDragged, isTrue);

      // Drag within 52.5-unit magnetic snap radius -> snaps immediately!
      final nearCutout = matchingCutout.position + const Offset(45, 0);
      controller.handlePointerMove(1, nearCutout);

      final snappedPiece = controller.pieceFor(firstPiece.shape);
      expect(snappedPiece.isMatched, isTrue);
      expect(snappedPiece.isDragged, isFalse);
      expect(snappedPiece.position, equals(matchingCutout.position));
      expect(controller.cutoutFor(firstPiece.shape).isFilled, isTrue);
      expect(controller.activeDragShape, isNull);

      expect(subject.audio.played, hasLength(2));
      expect(subject.audio.played.first.cue, equals(SoundCue.shapeSnapChime));
      expect(
        subject.audio.played.first.intensity,
        equals(SoundIntensity.standard),
      );
      expect(subject.audio.played.first.volume, closeTo(0.7, 0.001));
      expect(
        subject.audio.played.last.cue,
        equals(voiceCueForShape(firstPiece.shape)),
      );
      expect(
        subject.audio.played.last.intensity,
        equals(SoundIntensity.spokenPrompt),
      );
      expect(
        effects.map((e) => e.type),
        equals([ShapeSorterEffectType.shapeSnapped]),
      );
      expect(effects.single.position, equals(matchingCutout.position));
      expect(effects.single.shape, equals(firstPiece.shape));

      // Releasing pointer 1 after snap is a safe no-op.
      controller.handlePointerUp(1, nearCutout);
      expect(subject.audio.played, hasLength(2));

      // Resting palm already down on empty board does not block grabbing second shape.
      controller.handlePointerDown(3, const Offset(160, 880));
      final secondPiece = controller.pieces.firstWhere((p) => !p.isMatched);
      final secondCutout = controller.cutoutFor(secondPiece.shape);
      controller.handlePointerDown(4, secondPiece.trayPosition);
      controller.handlePointerMove(4, const Offset(683, 600));
      // Release directly within 52.5-unit snap radius (~44.7 units away).
      controller.handlePointerUp(
        4,
        secondCutout.position + const Offset(-40, 20),
      );
      controller.handlePointerUp(3, const Offset(160, 880));

      expect(controller.pieceFor(secondPiece.shape).isMatched, isTrue);
      expect(
        controller.pieceFor(secondPiece.shape).position,
        equals(secondCutout.position),
      );
      expect(subject.audio.played, hasLength(4));
      expect(
        subject.audio.played.map((e) => e.cue),
        containsAllInOrder([
          SoundCue.shapeSnapChime,
          voiceCueForShape(firstPiece.shape),
          SoundCue.shapeSnapChime,
          voiceCueForShape(secondPiece.shape),
        ]),
      );
    },
  );

  test(
    'tapping a tray shape hints its matching cutout and tapping an unfilled cutout hints its matching tray shape',
    () {
      final subject = createSubject(seed: 17);
      final controller = subject.controller;
      final effects = <ShapeSorterEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      final piece = controller.pieces.first;
      final cutout = controller.cutoutFor(piece.shape);

      // Tap tray shape without dragging (tiny 6px jitter stays under drag threshold).
      controller.handlePointerDown(1, piece.trayPosition);
      controller.handlePointerMove(1, piece.trayPosition + const Offset(4, -4));
      controller.handlePointerUp(1, piece.trayPosition + const Offset(4, -4));

      expect(controller.activeDragShape, isNull);
      expect(controller.pieceFor(piece.shape).isMatched, isFalse);
      expect(controller.pieceFor(piece.shape).position, equals(piece.trayPosition));
      expect(controller.hintedCutoutShape, equals(piece.shape));
      expect(controller.hintedTrayShape, isNull);
      expect(subject.audio.played.single.cue, equals(SoundCue.shapeHintPop));
      expect(
        subject.audio.played.single.intensity,
        equals(SoundIntensity.standard),
      );
      expect(
        effects.map((e) => e.type),
        equals([ShapeSorterEffectType.shapeHintBounce]),
      );
      expect(effects.single.shape, equals(piece.shape));
      expect(effects.single.position, equals(piece.trayPosition));
      expect(effects.single.targetPosition, equals(cutout.position));

      // Hint clears after hint duration elapses.
      subject.clock.advance(ShapeSorterController.hintPulseDuration);
      controller.tick();
      expect(controller.hintedCutoutShape, isNull);

      // Tap an unfilled cutout directly -> pulses matching tray shape with shapeHintPop.
      subject.audio.played.clear();
      effects.clear();
      final secondCutout = controller.cutouts[1];
      final secondPiece = controller.pieceFor(secondCutout.shape);

      controller.handlePointerDown(2, secondCutout.position);
      controller.handlePointerUp(2, secondCutout.position);

      expect(controller.hintedTrayShape, equals(secondCutout.shape));
      expect(controller.hintedCutoutShape, isNull);
      expect(subject.audio.played.single.cue, equals(SoundCue.shapeHintPop));
      expect(
        effects.map((e) => e.type),
        equals([ShapeSorterEffectType.cutoutHintPulse]),
      );
      expect(effects.single.shape, equals(secondCutout.shape));
      expect(effects.single.position, equals(secondCutout.position));
      expect(effects.single.targetPosition, equals(secondPiece.trayPosition));

      subject.clock.advance(ShapeSorterController.hintPulseDuration);
      controller.tick();
      expect(controller.hintedTrayShape, isNull);
    },
  );

  test(
    'dropping a shape far from its cutout or over a different cutout gently bounces back with shapeBounceBack and zero buzzers',
    () {
      final subject = createSubject(seed: 19);
      final controller = subject.controller;
      final effects = <ShapeSorterEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      final piece = controller.pieces.first;
      final wrongCutout = controller.cutouts.firstWhere(
        (c) => c.shape != piece.shape,
      );

      // Drag shape directly over a different shape's cutout and release.
      controller.handlePointerDown(1, piece.trayPosition);
      controller.handlePointerMove(1, wrongCutout.position);
      expect(controller.pieceFor(piece.shape).isMatched, isFalse);
      expect(controller.cutoutFor(wrongCutout.shape).isFilled, isFalse);

      controller.handlePointerUp(1, wrongCutout.position);

      expect(controller.activeDragShape, isNull);
      expect(controller.pieceFor(piece.shape).isMatched, isFalse);
      expect(controller.pieceFor(piece.shape).isDragged, isFalse);
      expect(controller.pieceFor(piece.shape).position, equals(piece.trayPosition));
      expect(subject.audio.played, hasLength(1));
      expect(subject.audio.played.single.cue, equals(SoundCue.shapeBounceBack));
      expect(
        subject.audio.played.single.intensity,
        equals(SoundIntensity.standard),
      );
      expect(
        effects.map((e) => e.type),
        equals([ShapeSorterEffectType.shapeBounceBack]),
      );
      expect(effects.single.position, equals(wrongCutout.position));
      expect(effects.single.targetPosition, equals(piece.trayPosition));
      expect(effects.single.shape, equals(piece.shape));

      // Dropping in empty board space far from matching cutout also bounces back softly.
      subject.audio.played.clear();
      effects.clear();
      const emptyDrop = Offset(683, 560);
      controller.handlePointerDown(2, piece.trayPosition);
      controller.handlePointerMove(2, emptyDrop);
      controller.handlePointerUp(2, emptyDrop);

      expect(controller.pieceFor(piece.shape).isMatched, isFalse);
      expect(controller.pieceFor(piece.shape).position, equals(piece.trayPosition));
      expect(subject.audio.played.single.cue, equals(SoundCue.shapeBounceBack));
      expect(
        effects.map((e) => e.type),
        equals([ShapeSorterEffectType.shapeBounceBack]),
      );
    },
  );

  test(
    'matching all 3 shapes triggers 1.5s celebration burst with celebrationFanfare and progress before dealing a fresh shuffled board',
    () {
      expect(
        ShapeSorterController.boardCelebrationDuration,
        equals(const Duration(milliseconds: 1500)),
      );

      final subject = createSubject(seed: 23);
      final controller = subject.controller;
      final effects = <ShapeSorterEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      expect(controller.celebrationProgress, equals(0.0));

      for (var i = 0; i < 2; i++) {
        final piece = controller.pieces.firstWhere((p) => !p.isMatched);
        final cutout = controller.cutoutFor(piece.shape);
        controller.handlePointerDown(i + 1, piece.trayPosition);
        controller.handlePointerMove(i + 1, cutout.position);
        controller.handlePointerUp(i + 1, cutout.position);
      }

      expect(controller.matchedCount, equals(2));
      expect(controller.isCelebrating, isFalse);
      expect(controller.celebrationProgress, equals(0.0));

      subject.audio.played.clear();
      effects.clear();

      final lastPiece = controller.pieces.firstWhere((p) => !p.isMatched);
      final lastCutout = controller.cutoutFor(lastPiece.shape);
      controller.handlePointerDown(10, lastPiece.trayPosition);
      controller.handlePointerMove(10, lastCutout.position);

      expect(controller.matchedCount, equals(3));
      expect(controller.isCelebrating, isTrue);
      expect(controller.celebrationProgress, equals(0.0));
      expect(
        subject.audio.played.map((e) => e.cue),
        equals([
          SoundCue.shapeSnapChime,
          voiceCueForShape(lastPiece.shape),
          SoundCue.celebrationFanfare,
          SoundCue.voicePraiseYouDidIt,
        ]),
      );
      expect(
        subject.audio.played
            .firstWhere((e) => e.cue == SoundCue.celebrationFanfare)
            .intensity,
        equals(SoundIntensity.loudAlert),
      );
      expect(
        effects.map((e) => e.type),
        equals([
          ShapeSorterEffectType.shapeSnapped,
          ShapeSorterEffectType.boardCelebration,
        ]),
      );
      expect(effects.last.subdued, isFalse);

      // Halfway through celebration window -> progress is ~0.5 and still celebrating.
      final halfDuration = Duration(
        milliseconds:
            ShapeSorterController.boardCelebrationDuration.inMilliseconds ~/ 2,
      );
      subject.clock.advance(halfDuration);
      controller.tick();
      expect(controller.isCelebrating, isTrue);
      expect(controller.celebrationProgress, closeTo(0.5, 0.01));
      expect(controller.matchedCount, equals(3));

      // Still celebrating 100ms before the full duration ends.
      final remainingBeforeEnd =
          ShapeSorterController.boardCelebrationDuration -
              halfDuration -
              const Duration(milliseconds: 100);
      subject.clock.advance(remainingBeforeEnd);
      controller.tick();
      expect(controller.isCelebrating, isTrue);
      expect(controller.celebrationProgress, greaterThan(0.9));
      expect(controller.matchedCount, equals(3));

      // Deals a fresh board at full boardCelebrationDuration.
      subject.clock.advance(const Duration(milliseconds: 100));
      controller.tick();
      expect(controller.isCelebrating, isFalse);
      expect(controller.celebrationProgress, equals(0.0));
      expect(controller.matchedCount, equals(0));
      expect(controller.pieces.every((p) => !p.isMatched), isTrue);
      expect(controller.cutouts.every((c) => !c.isFilled), isTrue);
      expect(
        controller.pieces.map((p) => p.shape).toList(),
        isNot(equals(controller.cutouts.map((c) => c.shape).toList())),
      );
    },
  );

  test(
    'Quiet Mode suppresses loudAlert celebrationFanfare while keeping shapeSnapChime and subdued sparkles',
    () {
      final subject = createSubject(seed: 29, quietMode: true);
      final controller = subject.controller;
      final effects = <ShapeSorterEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      for (var i = 0; i < 3; i++) {
        final piece = controller.pieces.firstWhere((p) => !p.isMatched);
        final cutout = controller.cutoutFor(piece.shape);
        if (i == 2) {
          subject.audio.played.clear();
          effects.clear();
        }
        controller.handlePointerDown(i + 1, piece.trayPosition);
        controller.handlePointerMove(i + 1, cutout.position);
      }

      expect(controller.isCelebrating, isTrue);
      expect(
        subject.audio.played.map((e) => e.cue),
        equals([
          SoundCue.shapeSnapChime,
          isA<SoundCue>(),
          SoundCue.voicePraiseYouDidIt,
        ]),
      );
      expect(
        subject.audio.played
            .where((e) => e.intensity == SoundIntensity.loudAlert),
        isEmpty,
      );
      final celebration = effects.firstWhere(
        (e) => e.type == ShapeSorterEffectType.boardCelebration,
      );
      expect(celebration.subdued, isTrue);
    },
  );

  test(
    'Wind-Down lets an in-progress shape drag finish before sleeping, sleeps immediately when idle, and Wake Up restores play',
    () {
      final subject = createSubject(seed: 31);
      final controller = subject.controller;
      final effects = <ShapeSorterEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      // Start dragging a shape before Wind-Down triggers.
      final piece = controller.pieces.first;
      final cutout = controller.cutoutFor(piece.shape);
      controller.handlePointerDown(1, piece.trayPosition);
      controller.handlePointerMove(1, const Offset(683, 560));

      subject.parentSettings.triggerWindDownNow();

      // Active drag stays alive until it snaps or is released.
      expect(controller.isSleeping, isFalse);
      expect(controller.isWindDownPending, isTrue);
      expect(controller.activeDragShape, equals(piece.shape));

      // Finish drag by snapping into matching cutout -> enters sleep cleanly.
      controller.handlePointerMove(1, cutout.position);
      expect(controller.pieceFor(piece.shape).isMatched, isTrue);
      expect(controller.isSleeping, isTrue);
      expect(controller.isWindDownPending, isFalse);
      expect(controller.activeDragShape, isNull);

      // During sleep, taps alternate windDownYawn and windDownChime with sleepyZzz.
      subject.audio.played.clear();
      effects.clear();
      controller.handlePointerDown(2, const Offset(500, 500));
      controller.handlePointerUp(2, const Offset(500, 500));
      controller.handlePointerDown(3, const Offset(700, 400));
      controller.handlePointerUp(3, const Offset(700, 400));

      expect(
        subject.audio.played.map((e) => e.cue),
        equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
      );
      expect(
        effects.map((e) => e.type),
        equals([
          ShapeSorterEffectType.sleepyZzz,
          ShapeSorterEffectType.sleepyZzz,
        ]),
      );

      // Wake Up restores bright interactive board cleanly.
      subject.parentSettings.wakeUp();
      expect(controller.isSleeping, isFalse);
      expect(controller.isWindDownPending, isFalse);
      expect(controller.pieces, hasLength(3));
      expect(controller.pieces.any((p) => !p.isMatched), isTrue);

      // Triggering Wind-Down while idle transitions to sleep immediately.
      subject.parentSettings.triggerWindDownNow();
      expect(controller.isSleeping, isTrue);
      expect(controller.isWindDownPending, isFalse);
    },
  );

  test(
    'Wind-Down triggered mid-drag also enters sleep when the drag is released without snapping',
    () {
      final subject = createSubject(seed: 37);
      final controller = subject.controller;

      final piece = controller.pieces.first;
      controller.handlePointerDown(1, piece.trayPosition);
      controller.handlePointerMove(1, const Offset(683, 560));

      subject.parentSettings.triggerWindDownNow();
      expect(controller.isSleeping, isFalse);

      // Release far from cutout -> bounces back and immediately enters sleep.
      controller.handlePointerUp(1, const Offset(683, 560));
      expect(controller.pieceFor(piece.shape).position, equals(piece.trayPosition));
      expect(controller.isSleeping, isTrue);
    },
  );

  test(
    'starting already in Wind-Down opens sleeping until Wake Up deals an active board',
    () {
      final subject = createSubject(seed: 41, startSleeping: true);
      final controller = subject.controller;

      expect(controller.isSleeping, isTrue);

      controller.handlePointerDown(1, const Offset(683, 512));
      expect(subject.audio.played.single.cue, equals(SoundCue.windDownYawn));

      subject.parentSettings.wakeUp();
      expect(controller.isSleeping, isFalse);
      expect(controller.pieces, hasLength(3));
      expect(controller.pieces.every((p) => !p.isMatched), isTrue);
    },
  );
}
