import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/color_sort_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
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
    ColorSortController controller,
    _RecordingAudioPort audio,
    _FakeClock clock,
    ParentSettingsController parentSettings,
  })
  createSubject({
    int seed = 7,
    bool quietMode = false,
    double masterVolume = 1.0,
    bool startSleeping = false,
  }) {
    final clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));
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
    final controller = ColorSortController(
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

  void sortPiece(
    ColorSortController controller,
    ColorSortPiece piece, {
    int pointerId = 1,
  }) {
    final bin = controller.binForColor(piece.color);
    controller.handlePointerDown(pointerId, piece.trayPosition);
    controller.handlePointerMove(pointerId, bin.position);
    controller.handlePointerUp(pointerId, bin.position);
  }

  test('core-4 palette deals 3 colors, 9 pieces, 3 per bin, none starting under its own bin', () {
    expect(SortColor.values, hasLength(4));
    expect(
      SortColor.values.map(ColorSortController.colorForSortColor).toSet(),
      hasLength(4),
    );
    expect(voiceCueForSortColor(SortColor.red), SoundCue.voiceColorRed);
    expect(voiceCueForSortColor(SortColor.blue), SoundCue.voiceColorBlue);
    expect(voiceCueForSortColor(SortColor.yellow), SoundCue.voiceColorYellow);
    expect(voiceCueForSortColor(SortColor.green), SoundCue.voiceColorGreen);

    final subject = createSubject(seed: 11);
    final controller = subject.controller;

    expect(controller.viewportSize, equals(const Size(1366, 1024)));
    expect(controller.bins, hasLength(ColorSortController.binsPerBatch));
    expect(controller.pieces, hasLength(ColorSortController.piecesPerBatch));
    expect(controller.sortedCount, equals(0));
    expect(controller.isCelebrating, isFalse);
    expect(controller.isSleeping, isFalse);

    final binColors = controller.bins.map((b) => b.color).toSet();
    expect(binColors, hasLength(3));
    expect(SortColor.values.toSet().containsAll(binColors), isTrue);
    for (final bin in controller.bins) {
      expect(bin.sortedCount, equals(0));
      expect(bin.isFull, isFalse);
      expect(
        controller.pieces.where((p) => p.color == bin.color),
        hasLength(ColorSortController.piecesPerBin),
      );
    }
    expect(controller.pieces.map((p) => p.id).toSet(), hasLength(9));

    for (final piece in controller.pieces) {
      final bin = controller.binForColor(piece.color);
      expect(
        piece.trayPosition.dx,
        isNot(equals(bin.position.dx)),
        reason: 'no piece starts in the tray column beneath its own bin',
      );
      expect(piece.position, equals(piece.trayPosition));
      expect(piece.isSorted, isFalse);
      expect(piece.isDragged, isFalse);
    }
  });

  test('consecutive batches avoid repeating the previous batch color set', () {
    final subject = createSubject(seed: 42);
    final controller = subject.controller;

    var previousColors = controller.bins.map((b) => b.color).toSet();
    for (var batch = 0; batch < 6; batch++) {
      for (var i = 0; i < ColorSortController.piecesPerBatch; i++) {
        final piece = controller.pieces.firstWhere((p) => !p.isSorted);
        sortPiece(controller, piece, pointerId: i + 1);
      }
      expect(controller.sortedCount, equals(9));
      subject.clock.advance(ColorSortController.batchCelebrationDuration);
      controller.tick();

      final nextColors = controller.bins.map((b) => b.color).toSet();
      expect(
        nextColors,
        isNot(equals(previousColors)),
        reason: 'batch ${batch + 1} should not repeat the previous color set',
      );
      previousColors = nextColors;
    }
  });

  test('dragging a piece within 90 units of its matching bin snaps it into the first settle slot with snap chime only', () {
    final subject = createSubject(seed: 13, masterVolume: 0.7);
    final controller = subject.controller;
    final effects = <ColorSortEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    final piece = controller.pieces.first;
    final bin = controller.binForColor(piece.color);

    controller.handlePointerDown(1, piece.trayPosition);
    expect(controller.activeDragPieceId, equals(piece.id));
    expect(controller.pieceForId(piece.id).isDragged, isTrue);

    final midPoint = Offset((piece.trayPosition.dx + bin.position.dx) / 2, 560);
    controller.handlePointerMove(1, midPoint);
    expect(controller.pieceForId(piece.id).position, equals(midPoint));
    expect(controller.pieceForId(piece.id).isSorted, isFalse);

    // Resting palm elsewhere does not steal or cancel pointer 1's drag.
    controller.handlePointerDown(2, const Offset(1120, 880));
    controller.handlePointerMove(2, const Offset(1135, 875));
    controller.handlePointerUp(2, const Offset(1135, 875));
    expect(controller.activeDragPieceId, equals(piece.id));
    expect(controller.pieceForId(piece.id).position, equals(midPoint));

    // 100 units away is outside the 90-unit bin snap radius.
    final outsideSnap = bin.position + const Offset(100, 0);
    controller.handlePointerMove(1, outsideSnap);
    expect(controller.pieceForId(piece.id).isSorted, isFalse);
    expect(controller.pieceForId(piece.id).isDragged, isTrue);

    // Drag within the snap radius -> snaps immediately into the first slot.
    final nearBin = bin.position + const Offset(45, 0);
    controller.handlePointerMove(1, nearBin);

    final snapped = controller.pieceForId(piece.id);
    expect(snapped.isSorted, isTrue);
    expect(snapped.isDragged, isFalse);
    expect(
      snapped.position,
      equals(bin.position + ColorSortController.settleSlotOffsets.first),
    );
    expect(controller.binForColor(piece.color).sortedCount, equals(1));
    expect(controller.sortedCount, equals(1));
    expect(controller.activeDragPieceId, isNull);

    expect(subject.audio.played, hasLength(1));
    expect(subject.audio.played.single.cue, equals(SoundCue.shapeSnapChime));
    expect(
      subject.audio.played.single.intensity,
      equals(SoundIntensity.standard),
    );
    expect(subject.audio.played.single.volume, closeTo(0.7, 0.001));
    expect(
      effects.map((e) => e.type),
      equals([ColorSortEffectType.pieceSorted]),
    );
    expect(effects.single.color, equals(piece.color));
    expect(effects.single.pieceId, equals(piece.id));

    // Releasing pointer 1 after the snap is a safe no-op.
    controller.handlePointerUp(1, nearBin);
    expect(subject.audio.played, hasLength(1));

    // Sorting a second piece of the same color reports its own pieceId so
    // the canvas bounces the newly settled piece, not the first one.
    final secondPiece = controller.pieces.firstWhere(
      (p) => p.color == piece.color && !p.isSorted,
    );
    effects.clear();
    sortPiece(controller, secondPiece, pointerId: 3);
    expect(effects.single.type, equals(ColorSortEffectType.pieceSorted));
    expect(effects.single.pieceId, equals(secondPiece.id));
    expect(effects.single.pieceId, isNot(equals(piece.id)));
  });

  test('tapping a loose piece hints its matching bin and tapping an unfilled bin hints a matching piece', () {
    final subject = createSubject(seed: 17);
    final controller = subject.controller;
    final effects = <ColorSortEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    final piece = controller.pieces.first;
    final bin = controller.binForColor(piece.color);

    // Tap the piece without dragging (tiny jitter stays under threshold).
    controller.handlePointerDown(1, piece.trayPosition);
    controller.handlePointerMove(1, piece.trayPosition + const Offset(4, -4));
    controller.handlePointerUp(1, piece.trayPosition + const Offset(4, -4));

    expect(controller.activeDragPieceId, isNull);
    expect(controller.pieceForId(piece.id).isSorted, isFalse);
    expect(
      controller.pieceForId(piece.id).position,
      equals(piece.trayPosition),
    );
    expect(controller.hintedBinColor, equals(piece.color));
    expect(controller.hintedPieceId, isNull);
    expect(subject.audio.played, hasLength(2));
    expect(subject.audio.played.first.cue, equals(SoundCue.shapeHintPop));
    expect(
      subject.audio.played.last.cue,
      equals(voiceCueForSortColor(piece.color)),
    );
    expect(
      subject.audio.played.last.intensity,
      equals(SoundIntensity.spokenPrompt),
    );
    expect(
      effects.map((e) => e.type),
      equals([ColorSortEffectType.pieceHintBounce]),
    );
    expect(effects.single.position, equals(piece.trayPosition));
    expect(effects.single.targetPosition, equals(bin.position));

    // Hint clears after the hint duration elapses.
    subject.clock.advance(ColorSortController.hintPulseDuration);
    controller.tick();
    expect(controller.hintedBinColor, isNull);

    // Tap an unfilled bin directly -> pulses a matching loose piece.
    subject.audio.played.clear();
    effects.clear();
    final otherBin = controller.bins.firstWhere((b) => b != bin);
    controller.handlePointerDown(2, otherBin.position);
    controller.handlePointerUp(2, otherBin.position);

    expect(controller.hintedPieceId, isNotNull);
    expect(
      controller.pieceForId(controller.hintedPieceId!).color,
      equals(otherBin.color),
    );
    expect(controller.hintedBinColor, isNull);
    expect(subject.audio.played.single.cue, equals(SoundCue.shapeHintPop));
    expect(
      effects.map((e) => e.type),
      equals([ColorSortEffectType.binHintPulse]),
    );
    expect(effects.single.position, equals(otherBin.position));
    expect(
      effects.single.targetPosition,
      equals(controller.pieceForId(controller.hintedPieceId!).trayPosition),
    );

    subject.clock.advance(ColorSortController.hintPulseDuration);
    controller.tick();
    expect(controller.hintedPieceId, isNull);
  });

  test('dropping a piece over a wrong-color bin or off all bins gently bounces back with shapeBounceBack and zero buzzers', () {
    final subject = createSubject(seed: 19);
    final controller = subject.controller;
    final effects = <ColorSortEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    final piece = controller.pieces.first;
    final wrongBin = controller.bins.firstWhere((b) => b.color != piece.color);

    controller.handlePointerDown(1, piece.trayPosition);
    controller.handlePointerMove(1, wrongBin.position);
    expect(controller.pieceForId(piece.id).isSorted, isFalse);
    expect(controller.binForColor(piece.color).sortedCount, equals(0));

    controller.handlePointerUp(1, wrongBin.position);

    expect(controller.activeDragPieceId, isNull);
    expect(controller.pieceForId(piece.id).isSorted, isFalse);
    expect(controller.pieceForId(piece.id).isDragged, isFalse);
    expect(
      controller.pieceForId(piece.id).position,
      equals(piece.trayPosition),
    );
    expect(subject.audio.played, hasLength(1));
    expect(subject.audio.played.single.cue, equals(SoundCue.shapeBounceBack));
    expect(
      subject.audio.played.single.intensity,
      equals(SoundIntensity.standard),
    );
    expect(
      effects.map((e) => e.type),
      equals([ColorSortEffectType.pieceBounceBack]),
    );
    expect(effects.single.position, equals(wrongBin.position));
    expect(effects.single.targetPosition, equals(piece.trayPosition));

    // Dropping in empty board space also bounces back softly.
    subject.audio.played.clear();
    effects.clear();
    const emptyDrop = Offset(683, 560);
    controller.handlePointerDown(2, piece.trayPosition);
    controller.handlePointerMove(2, emptyDrop);
    controller.handlePointerUp(2, emptyDrop);

    expect(controller.pieceForId(piece.id).isSorted, isFalse);
    expect(
      controller.pieceForId(piece.id).position,
      equals(piece.trayPosition),
    );
    expect(subject.audio.played.single.cue, equals(SoundCue.shapeBounceBack));
    expect(
      effects.map((e) => e.type),
      equals([ColorSortEffectType.pieceBounceBack]),
    );
  });

  test(
    'tapping a sorted piece or a full bin bounces gently with no state change',
    () {
      final subject = createSubject(seed: 23);
      final controller = subject.controller;
      final effects = <ColorSortEffectEvent>[];
      final sub = controller.effects.listen(effects.add);
      addTearDown(sub.cancel);

      final firstPiece = controller.pieces.first;
      sortPiece(controller, firstPiece);
      final bin = controller.binForColor(firstPiece.color);

      // Tapping the center of a partially filled bin hints an unsorted piece
      // of that color instead of being swallowed by the settled piece.
      subject.audio.played.clear();
      effects.clear();
      controller.handlePointerDown(2, bin.position);
      controller.handlePointerUp(2, bin.position);
      expect(controller.hintedPieceId, isNotNull);
      expect(
        controller.pieceForId(controller.hintedPieceId!).color,
        equals(firstPiece.color),
      );
      expect(controller.pieceForId(controller.hintedPieceId!).isSorted, isFalse);
      expect(
        effects.map((e) => e.type),
        equals([ColorSortEffectType.binHintPulse]),
      );
      expect(effects.single.pieceId, equals(controller.hintedPieceId));

      // Tapping directly on the settled piece still bounces it gently.
      subject.audio.played.clear();
      effects.clear();
      final sorted = controller.pieceForId(firstPiece.id);
      controller.handlePointerDown(3, sorted.position);
      controller.handlePointerUp(3, sorted.position);

      expect(controller.pieceForId(firstPiece.id).isSorted, isTrue);
      expect(
        controller.pieceForId(firstPiece.id).position,
        equals(sorted.position),
      );
      expect(subject.audio.played, hasLength(2));
      expect(subject.audio.played.first.cue, equals(SoundCue.shapeHintPop));
      expect(
        subject.audio.played.last.cue,
        equals(voiceCueForSortColor(firstPiece.color)),
      );
      expect(
        subject.audio.played.last.intensity,
        equals(SoundIntensity.spokenPrompt),
      );
      expect(
        effects.map((e) => e.type),
        equals([ColorSortEffectType.pieceHintBounce]),
      );
      expect(effects.single.pieceId, equals(firstPiece.id));

      // Fill the bin to 2 of 3, then tapping its center still hints the 3rd.
      final secondPiece = controller.pieces.firstWhere(
        (p) => p.color == firstPiece.color && !p.isSorted,
      );
      final thirdPiece = controller.pieces.firstWhere(
        (p) => p.color == firstPiece.color && !p.isSorted && p.id != secondPiece.id,
      );
      sortPiece(controller, secondPiece, pointerId: 10);
      subject.audio.played.clear();
      effects.clear();
      controller.handlePointerDown(11, bin.position);
      controller.handlePointerUp(11, bin.position);
      expect(controller.hintedPieceId, equals(thirdPiece.id));
      expect(
        effects.map((e) => e.type),
        equals([ColorSortEffectType.binHintPulse]),
      );

      // Fill the bin, then tapping the full bin bounces with no hint state.
      sortPiece(controller, thirdPiece, pointerId: 12);
      final fullBin = controller.binForColor(firstPiece.color);
      expect(fullBin.isFull, isTrue);

      subject.audio.played.clear();
      effects.clear();
      controller.handlePointerDown(20, fullBin.position);
      controller.handlePointerUp(20, fullBin.position);

      expect(controller.hintedPieceId, isNull);
      expect(controller.hintedBinColor, isNull);
      expect(subject.audio.played.single.cue, equals(SoundCue.shapeHintPop));
      expect(
        effects.map((e) => e.type),
        equals([ColorSortEffectType.binHintPulse]),
      );
    },
  );

  test('sorting all 9 pieces triggers a 1.5s celebration before dealing a fresh batch', () {
    expect(
      ColorSortController.batchCelebrationDuration,
      equals(const Duration(milliseconds: 1500)),
    );

    final subject = createSubject(seed: 29);
    final controller = subject.controller;
    final effects = <ColorSortEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    expect(controller.celebrationProgress, equals(0.0));

    for (var i = 0; i < 8; i++) {
      sortPiece(
        controller,
        controller.pieces.firstWhere((p) => !p.isSorted),
        pointerId: i + 1,
      );
    }
    expect(controller.sortedCount, equals(8));
    expect(controller.isCelebrating, isFalse);

    subject.audio.played.clear();
    effects.clear();

    final lastPiece = controller.pieces.firstWhere((p) => !p.isSorted);
    sortPiece(controller, lastPiece, pointerId: 10);

    expect(controller.sortedCount, equals(9));
    expect(controller.isCelebrating, isTrue);
    expect(controller.celebrationProgress, equals(0.0));
    expect(
      subject.audio.played.map((e) => e.cue),
      equals([
        SoundCue.shapeSnapChime,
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
        ColorSortEffectType.pieceSorted,
        ColorSortEffectType.batchCelebration,
      ]),
    );
    expect(effects.last.subdued, isFalse);

    // Halfway through the celebration window -> progress ~0.5, still celebrating.
    final halfDuration = Duration(
      milliseconds:
          ColorSortController.batchCelebrationDuration.inMilliseconds ~/ 2,
    );
    subject.clock.advance(halfDuration);
    controller.tick();
    expect(controller.isCelebrating, isTrue);
    expect(controller.celebrationProgress, closeTo(0.5, 0.01));
    expect(controller.sortedCount, equals(9));

    // Deals a fresh batch at the full celebration duration.
    subject.clock.advance(
      ColorSortController.batchCelebrationDuration - halfDuration,
    );
    controller.tick();
    expect(controller.isCelebrating, isFalse);
    expect(controller.celebrationProgress, equals(0.0));
    expect(controller.sortedCount, equals(0));
    expect(controller.pieces.every((p) => !p.isSorted), isTrue);
    expect(controller.bins.every((b) => !b.isFull), isTrue);
  });

  test('Quiet Mode suppresses loudAlert celebrationFanfare while keeping snap chime and subdued effects', () {
    final subject = createSubject(seed: 31, quietMode: true);
    final controller = subject.controller;
    final effects = <ColorSortEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    for (var i = 0; i < 9; i++) {
      final piece = controller.pieces.firstWhere((p) => !p.isSorted);
      if (i == 8) {
        subject.audio.played.clear();
        effects.clear();
      }
      sortPiece(controller, piece, pointerId: i + 1);
    }

    expect(controller.isCelebrating, isTrue);
    expect(
      subject.audio.played.map((e) => e.cue),
      equals([
        SoundCue.shapeSnapChime,
        SoundCue.voicePraiseYouDidIt,
      ]),
    );
    expect(
      subject.audio.played.where(
        (e) => e.intensity == SoundIntensity.loudAlert,
      ),
      isEmpty,
    );
    expect(
      effects
          .firstWhere((e) => e.type == ColorSortEffectType.pieceSorted)
          .subdued,
      isTrue,
    );
    expect(
      effects
          .firstWhere((e) => e.type == ColorSortEffectType.batchCelebration)
          .subdued,
      isTrue,
    );
  });

  test('Wind-Down lets an in-progress drag finish before sleeping, sleeps immediately when idle, and Wake Up restores play', () {
    final subject = createSubject(seed: 37);
    final controller = subject.controller;
    final effects = <ColorSortEffectEvent>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    final piece = controller.pieces.first;
    final bin = controller.binForColor(piece.color);
    controller.handlePointerDown(1, piece.trayPosition);
    controller.handlePointerMove(1, const Offset(683, 560));

    subject.parentSettings.triggerWindDownNow();

    expect(controller.isSleeping, isFalse);
    expect(controller.isWindDownPending, isTrue);
    expect(controller.activeDragPieceId, equals(piece.id));

    // Finish the drag by snapping into the matching bin -> enters sleep.
    controller.handlePointerMove(1, bin.position);
    expect(controller.pieceForId(piece.id).isSorted, isTrue);
    expect(controller.isSleeping, isTrue);
    expect(controller.isWindDownPending, isFalse);
    expect(controller.activeDragPieceId, isNull);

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
      equals([ColorSortEffectType.sleepyZzz, ColorSortEffectType.sleepyZzz]),
    );

    // Wake Up restores interactive play.
    subject.parentSettings.wakeUp();
    expect(controller.isSleeping, isFalse);
    expect(controller.isWindDownPending, isFalse);
    expect(controller.pieces, hasLength(9));
    expect(controller.pieces.any((p) => !p.isSorted), isTrue);

    // Triggering Wind-Down while idle transitions to sleep immediately.
    subject.parentSettings.triggerWindDownNow();
    expect(controller.isSleeping, isTrue);
    expect(controller.isWindDownPending, isFalse);
  });

  test('Wind-Down triggered mid-drag also enters sleep when the drag is released without snapping', () {
    final subject = createSubject(seed: 41);
    final controller = subject.controller;

    final piece = controller.pieces.first;
    controller.handlePointerDown(1, piece.trayPosition);
    controller.handlePointerMove(1, const Offset(683, 560));

    subject.parentSettings.triggerWindDownNow();
    expect(controller.isSleeping, isFalse);

    controller.handlePointerUp(1, const Offset(683, 560));
    expect(
      controller.pieceForId(piece.id).position,
      equals(piece.trayPosition),
    );
    expect(controller.isSleeping, isTrue);
  });

  test('starting already in Wind-Down opens sleeping until Wake Up deals an active batch', () {
    final subject = createSubject(seed: 43, startSleeping: true);
    final controller = subject.controller;

    expect(controller.isSleeping, isTrue);

    controller.handlePointerDown(1, const Offset(683, 512));
    expect(subject.audio.played.single.cue, equals(SoundCue.windDownYawn));

    subject.parentSettings.wakeUp();
    expect(controller.isSleeping, isFalse);
    expect(controller.pieces, hasLength(9));
    expect(controller.pieces.every((p) => !p.isSorted), isTrue);
  });
}
