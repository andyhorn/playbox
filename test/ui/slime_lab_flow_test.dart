import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/slime_lab_controller.dart';
import 'package:playbox/controllers/slime_lab_tuning.dart';
import 'package:playbox/flame/slime_lab_backdrop.dart';
import 'package:playbox/flame/slime_lab_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/slime_lab_stage.dart';
import 'package:playbox/worlds/world_definition.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);
  final DateTime _now;

  @override
  DateTime now() => _now;
}

class _RecordedCue {
  const _RecordedCue(this.cue, this.intensity, this.volume);
  final SoundCue cue;
  final SoundIntensity intensity;
  final double volume;
}

class _FakeAudioPort implements AudioPort {
  final List<_RecordedCue> played = [];

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {
    played.add(_RecordedCue(cue, intensity, volume));
  }
}

void main() {
  testWidgets(
    'mounts SlimeLabStage with zero Text widgets, squishes slime, splashes color, and uncovers buried toy',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final clock = _FakeClock(DateTime(2026, 12, 23, 10, 0));
      final audio = _FakeAudioPort();
      final settings = ParentSettingsController(
        settings: InMemorySettingsStore(),
        clock: clock,
      );
      addTearDown(settings.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: SlimeLabStage(
            world: WorldRegistry.byId(WorldId.slimeLab),
            clock: clock,
            parentSettings: settings,
            audio: audio,
            random: math.Random(11),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(SlimeLabStage), findsOneWidget);
      expect(find.byType(Text), findsNothing);

      final game = tester
          .widget<GameWidget<SlimeLabGame>>(
            find.byType(GameWidget<SlimeLabGame>),
          )
          .game!;
      await tester.runAsync(() => game.preloadSprites());
      await tester.pump();

      expect(
        game.world.children.whereType<SlimeLabBackdrop>(),
        hasLength(1),
      );
      expect(game.potComponents, hasLength(4));

      // Poke the center of the slime puddle -> squish + bubbles!
      final bubblesBefore = game.controller.bubbles.length;
      audio.played.clear();
      await tester.tapAt(SlimeLabTuning.slimeCenter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.bubbles.length, greaterThan(bubblesBefore));
      expect(game.bubbleComponents, isNotEmpty);
      expect(audio.played.map((c) => c.cue), contains(SoundCue.slimeSquish));

      // Tap a color squeeze bottle -> color splash & smooth color change!
      final lavenderPot = game.controller.colorPots.firstWhere(
        (p) => p.kind == SlimeColorKind.lavenderGrape,
      );
      audio.played.clear();
      await tester.tapAt(lavenderPot.position);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        game.controller.currentColorKind,
        equals(SlimeColorKind.lavenderGrape),
      );
      expect(
        audio.played.map((c) => c.cue),
        contains(SoundCue.slimeColorSplash),
      );

      // Poke a buried surprise toy twice to pop it onto the display shelf!
      final toy = game.controller.buriedToys.first;
      final toyPos = toy.position;
      audio.played.clear();
      await tester.tapAt(toyPos);
      await tester.pump();
      await tester.tapAt(toyPos);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.foundToys, hasLength(1));
      expect(game.foundToyComponents, hasLength(1));
      expect(
        audio.played.map((c) => c.cue),
        contains(SoundCue.slimeTreasurePop),
      );
    },
  );

  testWidgets('dims smoothly into Wind-Down and emits sleepy cues on tap', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final clock = _FakeClock(DateTime(2026, 12, 23, 10, 0));
    final audio = _FakeAudioPort();
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: SlimeLabStage(
          world: WorldRegistry.byId(WorldId.slimeLab),
          clock: clock,
          parentSettings: settings,
          audio: audio,
          random: math.Random(7),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final game = tester
        .widget<GameWidget<SlimeLabGame>>(
          find.byType(GameWidget<SlimeLabGame>),
        )
        .game!;
    expect(game.fade.nightness, equals(0.0));

    settings.triggerWindDownNow();
    await tester.pump(const Duration(milliseconds: 500));
    expect(game.fade.nightness, greaterThan(0.0));
    expect(game.controller.bubbles, isEmpty);
    expect(game.controller.stretches, isEmpty);

    audio.played.clear();
    await tester.tapAt(const Offset(683, 512));
    await tester.pump();
    await tester.tapAt(const Offset(683, 512));
    await tester.pump();

    expect(
      audio.played.map((c) => c.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
  });
}
