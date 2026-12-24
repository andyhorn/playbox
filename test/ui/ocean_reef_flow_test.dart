import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/ocean_reef_tuning.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/ocean_reef_backdrop.dart';
import 'package:playbox/flame/ocean_reef_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/ocean_reef_stage.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/worlds/world_definition.dart';

import '../helpers/home_button.dart';
import '../helpers/storybook_fade.dart';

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
    'enters Ocean Reef from Home Hub, loads all sprites, reveals sea animals, and returns Home',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));
      final audio = _FakeAudioPort();

      await tester.pumpWidget(
        PlayboxApp(
          audio: audio,
          clock: clock,
          settings: InMemorySettingsStore(),
        ),
      );
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Ocean Reef'));
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(OceanReefStage), findsOneWidget);
      expect(find.byType(Text), findsNothing);
      expect(
        audio.played.map((c) => c.cue),
        containsAllInOrder([
          SoundCue.oceanReefEntry,
          SoundCue.voiceGreetingOceanReef,
        ]),
      );

      final game = tester
          .widget<GameWidget<OceanReefGame>>(
            find.byType(GameWidget<OceanReefGame>),
          )
          .game!;
      await tester.runAsync(() => game.preloadSprites());
      await tester.pump();

      expect(game.hasAllSpritesLoaded, isTrue);
      expect(
        game.world.children.whereType<OceanReefBackdrop>(),
        hasLength(1),
      );
      expect(game.spotComponents, hasLength(6));

      // Tap an occupied hiding spot to reveal a sea animal!
      final occupied = game.controller.spots.firstWhere((s) => s.isOccupied);
      audio.played.clear();
      await tester.tapAt(occupied.position);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.foundInRound, equals(1));
      expect(game.animalComponents, hasLength(1));
      expect(
        audio.played.map((c) => c.cue),
        contains(SoundCue.oceanRevealSplash),
      );

      // Two-tap Home button returns to Home Hub cleanly.
      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      expect(find.byType(OceanReefStage), findsNothing);
      expect(find.bySemanticsLabel('Ocean Reef'), findsOneWidget);
    },
  );

  testWidgets('dims smoothly into Wind-Down and emits sleepy cues on tap', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));
    final audio = _FakeAudioPort();
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: OceanReefStage(
          world: WorldRegistry.byId(WorldId.oceanReef),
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
        .widget<GameWidget<OceanReefGame>>(
          find.byType(GameWidget<OceanReefGame>),
        )
        .game!;
    expect(game.fade.nightness, equals(0.0));

    settings.triggerWindDownNow();
    await tester.pump(const Duration(milliseconds: 500));
    expect(game.fade.nightness, greaterThan(0.0));

    audio.played.clear();
    await tester.tapAt(const Offset(683, 512));
    await tester.pump();
    await tester.tapAt(const Offset(683, 512));
    await tester.pump();

    expect(
      audio.played.map((c) => c.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
    expect(find.byType(HomeButton), findsNothing);
  });

  testWidgets('caps active particle bursts during rapid multi-finger bubble sweeps', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final clock = _FakeClock(DateTime(2026, 12, 22, 10, 0));
    final audio = _FakeAudioPort();
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: OceanReefStage(
          world: WorldRegistry.byId(WorldId.oceanReef),
          clock: clock,
          parentSettings: settings,
          audio: audio,
          random: math.Random(11),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final game = tester
        .widget<GameWidget<OceanReefGame>>(
          find.byType(GameWidget<OceanReefGame>),
        )
        .game!;

    // Fill the water with bubbles by tapping across the upper reef.
    for (var i = 0; i < 12; i++) {
      final pt = Offset(180.0 + i * 85, 240);
      game.controller.handlePointerDown(10 + i, pt);
      game.controller.handlePointerEnd(10 + i);
    }
    expect(game.controller.bubbles.length, greaterThan(16));

    // Sweep straight across all bubbles at once.
    game.controller.handlePointerDown(1, const Offset(120, 240));
    game.controller.handlePointerMove(1, const Offset(1240, 240));
    game.controller.handlePointerEnd(1);

    expect(
      game.activeEffectCount,
      lessThanOrEqualTo(OceanReefTuning.maxActiveParticleEffects),
    );
  });
}
