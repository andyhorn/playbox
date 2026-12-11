import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/controllers/count_play_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/count_play_game.dart';
import 'package:playbox/flame/playbox_activity_game.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ports/voice_port.dart';
import 'package:playbox/ui/activity_stage_view.dart';
import 'package:playbox/ui/speaker_button.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  @override
  DateTime now() => _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }
}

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

class _ManualVoicePort implements VoicePort {
  final List<VoiceCue> spoken = [];
  int stopCount = 0;
  Completer<VoicePlayResult>? _inFlight;

  @override
  Future<VoicePlayResult> speak(VoiceCue cue) {
    _inFlight?.complete(VoicePlayResult.interrupted);
    spoken.add(cue);
    final completer = Completer<VoicePlayResult>();
    _inFlight = completer;
    return completer.future;
  }

  void completeCurrent() {
    final current = _inFlight;
    _inFlight = null;
    current?.complete(VoicePlayResult.completed);
  }

  @override
  Future<void> stop() async {
    stopCount += 1;
    final current = _inFlight;
    _inFlight = null;
    current?.complete(VoicePlayResult.interrupted);
  }

  @override
  Future<void> setVolume(double volume) async {}
}

Future<CountPlayGame> _mountCountPlayGame(
  WidgetTester tester, {
  required CountPlayController controller,
  required ParentSettingsController settings,
  required AudioPort audio,
}) async {
  await tester.binding.setSurfaceSize(const Size(1366, 1024));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final game = CountPlayGame(
    controller: controller,
    parentSettings: settings,
    audio: audio,
  );
  await tester.pumpWidget(
    MaterialApp(
      home: GameWidget<CountPlayGame>(game: game),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return game;
}

void main() {
  test('computePropSlots arranges 1–5 in a centered row/arc and 6–10 in a centered 2×5 grid above the Drop Zone', () {
    final dropZoneSnapTop =
        CountPlayGame.dropZoneCenter.dy -
        CountPlayGame.dropZoneSize.height / 2 -
        CountPlayGame.snapMargin;

    // 1–5: centered single row with gentle arc (outer props slightly lower than center).
    final fiveSlots = CountPlayGame.computePropSlots(5);
    expect(fiveSlots, hasLength(5));
    expect(fiveSlots[2].x, closeTo(683.0, 0.01));
    expect(fiveSlots[0].y, greaterThan(fiveSlots[2].y));
    expect(fiveSlots[4].y, closeTo(fiveSlots[0].y, 0.01));
    for (var i = 1; i < fiveSlots.length; i++) {
      expect(
        fiveSlots[i].x - fiveSlots[i - 1].x,
        closeTo(CountPlayGame.propSize + CountPlayGame.gridGutter, 0.01),
      );
    }

    // 6–10: centered 2×5 grid cleanly above Drop Zone snap halo.
    final eightSlots = CountPlayGame.computePropSlots(8);
    expect(eightSlots, hasLength(8));
    // Top row has 5 props at identical y.
    final topY = eightSlots[0].y;
    for (var i = 0; i < 5; i++) {
      expect(eightSlots[i].y, equals(topY));
    }
    // Bottom row has 3 centered props one step below.
    final bottomY = eightSlots[5].y;
    expect(
      bottomY - topY,
      closeTo(CountPlayGame.propSize + CountPlayGame.gridGutter, 0.01),
    );
    expect(eightSlots[6].x, closeTo(683.0, 0.01));
    for (final slot in eightSlots) {
      expect(
        slot.y + CountPlayGame.propSize / 2,
        lessThan(dropZoneSnapTop),
      );
    }
  });

  testWidgets('pure-drag with palm-resting tolerance snaps within 80px Drop Zone margin and reveals live counter badge', (tester) async {
    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(2),
    );
    addTearDown(controller.dispose);

    // Ensure at least 2 props so first drop doesn't immediately celebrate.
    while (controller.targetCount < 2) {
      controller.dropPropInZone(0);
      voice.completeCurrent();
      await tester.pump();
      voice.completeCurrent();
      await tester.pump();
      clock.advance(CountPlayController.postVoiceAdvanceDelay);
      controller.tick();
    }

    final game = await _mountCountPlayGame(
      tester,
      controller: controller,
      settings: settings,
      audio: audio,
    );

    expect(game.propComponents, hasLength(controller.targetCount));
    expect(game.counterBadge.isVisible, isFalse);
    expect(game.counterBadge.displayedCount, equals(0));

    final prop0 = game.propComponents[0];
    final start = Offset(prop0.position.x, prop0.position.y);

    // Palm rests on empty background (pointer 1) before child grabs prop 0 (pointer 2).
    game.beginPointer(1, const Offset(80, 900));
    expect(game.activeDragPropId, isNull);

    game.beginPointer(2, start);
    expect(game.activeDragPropId, equals(0));
    expect(prop0.isDragging, isTrue);

    // Extra finger (pointer 3) touching during drag is ignored.
    game.beginPointer(3, Offset(game.propComponents[1].position.x, game.propComponents[1].position.y));
    expect(game.activeDragPropId, equals(0));

    // Drag just inside the 80px magnetic snap margin above the Drop Zone top edge.
    final snapTarget = Offset(
      game.dropZoneSnapRect.center.dx,
      game.dropZoneSnapRect.top + 10,
    );
    game.movePointer(2, snapTarget);
    expect(game.isDropZoneHighlighted, isTrue);

    // Release inside snap halo -> snaps into Drop Zone, increments counter, reveals badge.
    game.endPointer(2, snapTarget);
    game.update(0.016);

    expect(controller.countedCount, equals(1));
    expect(prop0.isCounted, isTrue);
    expect(game.counterBadge.isVisible, isTrue);
    expect(game.counterBadge.displayedCount, equals(1));
    expect(game.isDropZoneHighlighted, isFalse);

    // Tapping the already-counted prop triggers a soft bounce without incrementing count.
    game.update(0.30); // Let settle MoveEffect finish.
    game.beginPointer(4, Offset(prop0.position.x, prop0.position.y));
    game.update(0.016);
    expect(controller.countedCount, equals(1));
    expect(prop0.children.whereType<ScaleEffect>(), isNotEmpty);
  });

  testWidgets('partial drop springs back in 320ms and tapping uncounted prop plays Playful tap-wiggle without counting', (tester) async {
    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(8),
    );
    addTearDown(controller.dispose);

    final game = await _mountCountPlayGame(
      tester,
      controller: controller,
      settings: settings,
      audio: audio,
    );

    final prop0 = game.propComponents[0];
    final home = prop0.homePosition;
    final start = Offset(home.x, home.y);

    // Tap uncounted prop -> Playful tap-wiggle (MoveByEffect + RotateEffect), count stays 0.
    game.beginPointer(10, start);
    game.endPointer(10, start.translate(4, 3));
    game.update(0.016);
    expect(controller.countedCount, equals(0));
    expect(prop0.isCounted, isFalse);
    expect(prop0.children.whereType<MoveByEffect>(), isNotEmpty);
    expect(prop0.children.whereType<RotateEffect>(), isNotEmpty);

    // Advance past tap-wiggle.
    game.update(0.5);

    // Partial drag outside the 80px Drop Zone snap halo -> 320ms spring-back to home.
    final partialRelease = Offset(home.x, home.y + 80);
    expect(game.isInsideSnapZone(Vector2(partialRelease.dx, partialRelease.dy)), isFalse);
    game.beginPointer(11, start);
    game.movePointer(11, partialRelease);
    game.endPointer(11, partialRelease);
    game.update(0.016);

    expect(controller.countedCount, equals(0));
    final moveEffects = prop0.children.whereType<MoveEffect>().toList();
    expect(moveEffects, isNotEmpty);
    expect(
      moveEffects.last.controller.duration,
      closeTo(CountPlayGame.springBackMs / 1000.0, 0.001),
    );

    // After 320ms spring-back completes, prop returns to home slot.
    game.update(0.40);
    expect(prop0.position.x, closeTo(home.x, 1.0));
    expect(prop0.position.y, closeTo(home.y, 1.0));
  });

  testWidgets('ActivityStageView mounts CountPlayGame for ActivityId.countPlay and handles Wind-Down sleep', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final clock = _FakeClock(DateTime(2026, 12, 11, 20, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();

    await tester.pumpWidget(
      MaterialApp(
        home: ActivityStageView(
          activity: ActivityRegistry.byId(ActivityId.countPlay),
          clock: clock,
          parentSettings: settings,
          audio: audio,
          voice: voice,
          onReturnHome: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final game = tester
        .widget<GameWidget<PlayboxActivityGame>>(
          find.byType(GameWidget<PlayboxActivityGame>),
        )
        .game!;
    expect(game, isA<CountPlayGame>());
    final countPlayGame = game as CountPlayGame;
    expect(countPlayGame.isSleeping, isFalse);
    expect(voice.spoken, isNotEmpty);

    // Immediate Wind-Down dims Nightness 0 -> 1, disables SpeakerButton, and reacts to sleepy taps.
    settings.triggerWindDownNow();
    await tester.pump();

    expect(countPlayGame.isSleeping, isTrue);
    expect(
      tester.widget<SpeakerButton>(find.byType(SpeakerButton)).enabled,
      isFalse,
    );

    countPlayGame.update(windDownFadeSeconds);
    expect(countPlayGame.nightness, equals(1.0));

    countPlayGame.beginPointer(20, const Offset(683, 512));
    countPlayGame.update(0.016);
    expect(audio.played.last.cue, equals(SoundCue.windDownYawn));
    expect(
      countPlayGame.world.children.whereType<ParticleSystemComponent>(),
      isNotEmpty,
    );
  });
}
