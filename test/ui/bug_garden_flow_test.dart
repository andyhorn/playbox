import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/bug_garden_controller.dart';
import 'package:playbox/controllers/bug_garden_tuning.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/bug_garden_backdrop.dart';
import 'package:playbox/flame/bug_garden_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/bug_garden_stage.dart';
import 'package:playbox/worlds/world_definition.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);
  DateTime _now;

  void advance(Duration d) => _now = _now.add(d);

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
    'renders BugGardenStage with zero Text widgets and handles bug smash, leaf shake, and swipe',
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
          home: BugGardenStage(
            world: WorldRegistry.byId(WorldId.bugGarden),
            clock: clock,
            parentSettings: settings,
            audio: audio,
            random: math.Random(17),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(BugGardenStage), findsOneWidget);
      expect(find.byType(Text), findsNothing);

      final game = tester
          .widget<GameWidget<BugGardenGame>>(
            find.byType(GameWidget<BugGardenGame>),
          )
          .game!;
      await tester.runAsync(() => game.preloadSprites());
      await tester.pump();

      expect(
        game.world.children.whereType<BugGardenBackdrop>(),
        hasLength(1),
      );
      expect(game.leafComponents, hasLength(3));
      expect(
        game.bugComponents.length,
        greaterThanOrEqualTo(BugGardenTuning.minActiveBugs),
      );

      // 1. Tap a 1-touch ladybug to pop it into a colorful pastel splat!
      final ladybug = game.controller.bugs.firstWhere(
        (b) => b.kind == GardenBugKind.ladybug,
      );
      audio.played.clear();
      await tester.tapAt(ladybug.position);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.bugs, isNot(contains(ladybug)));
      expect(game.splatComponents, isNotEmpty);
      expect(audio.played.map((c) => c.cue), contains(SoundCue.bugSplatPop));

      // 2. Tap an interactive hiding leaf to shake it and scatter new bugs!
      final leaf = game.controller.leaves.first;
      for (final bug in game.controller.bugs) {
        bug.position = const Offset(1020, 740);
      }
      final beforeBugs = game.controller.bugs.length;
      audio.played.clear();
      await tester.tapAt(leaf.position);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(audio.played.map((c) => c.cue), contains(SoundCue.bugLeafShake));
      expect(game.controller.bugs.length, greaterThan(beforeBugs));

      // 3. Swipe across a spawned 3-ant parade to pop the whole line!
      final parade = game.controller.spawnAntParadeForTest(
        leadPosition: const Offset(760, 620),
        direction: 1.0,
      );
      await tester.pump();
      audio.played.clear();

      final gesture = await tester.startGesture(const Offset(540, 620));
      await tester.pump();
      await gesture.moveTo(const Offset(660, 620));
      await tester.pump();
      await gesture.moveTo(const Offset(800, 620));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      for (final ant in parade) {
        expect(game.controller.bugs, isNot(contains(ant)));
      }
      expect(
        audio.played.where((c) => c.cue == SoundCue.bugSplatPop).length,
        greaterThanOrEqualTo(BugGardenTuning.antParadeCount),
      );
    },
  );

  testWidgets('tapping a surprise bomb or heart explodes and clears all bugs', (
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
        home: BugGardenStage(
          world: WorldRegistry.byId(WorldId.bugGarden),
          clock: clock,
          parentSettings: settings,
          audio: audio,
          random: math.Random(23),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final game = tester
        .widget<GameWidget<BugGardenGame>>(
          find.byType(GameWidget<BugGardenGame>),
        )
        .game!;
    await tester.runAsync(() => game.preloadSprites());

    for (final kind in GardenPowerUpKind.values) {
      final powerUp = game.controller.spawnPowerUpForTest(
        kind: kind,
        position: const Offset(683, 512),
      );
      await tester.pump();
      expect(game.powerUpComponents, hasLength(1));

      final beforeBugs = game.controller.bugs.toList();
      expect(beforeBugs, isNotEmpty);
      audio.played.clear();
      await tester.tapAt(powerUp.position);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.powerUps, isEmpty);
      expect(game.powerUpComponents, isEmpty);
      // Every pre-tap bug was cleared (auto-spawn may refill new ones).
      for (final bug in beforeBugs) {
        expect(game.controller.bugs, isNot(contains(bug)));
      }
      expect(
        audio.played.map((c) => c.cue),
        contains(SoundCue.bugPowerUpExplosion),
      );
    }
  });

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
        home: BugGardenStage(
          world: WorldRegistry.byId(WorldId.bugGarden),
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
        .widget<GameWidget<BugGardenGame>>(
          find.byType(GameWidget<BugGardenGame>),
        )
        .game!;
    expect(game.fade.nightness, equals(0.0));

    settings.triggerWindDownNow();
    await tester.pump(const Duration(milliseconds: 500));
    expect(game.fade.nightness, greaterThan(0.0));
    expect(game.controller.isSleeping, isTrue);
    expect(game.bugComponents, isEmpty);
    expect(game.splatComponents, isEmpty);

    audio.played.clear();
    await tester.tapAt(const Offset(683, 512));
    await tester.pump();
    await tester.tapAt(const Offset(683, 512));
    await tester.pump();

    expect(
      audio.played.map((c) => c.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
    expect(find.byType(Text), findsNothing);
  });
}
