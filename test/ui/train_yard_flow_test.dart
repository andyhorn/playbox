import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/train_yard_tuning.dart';
import 'package:playbox/flame/train_yard_backdrop.dart';
import 'package:playbox/flame/train_yard_components.dart';
import 'package:playbox/flame/train_yard_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/train_yard_stage.dart';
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
    'renders TrainYardStage with zero Text widgets and handles engine, spot, car, and meadow taps',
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
          home: TrainYardStage(
            world: WorldRegistry.byId(WorldId.trainYard),
            clock: clock,
            parentSettings: settings,
            audio: audio,
            random: math.Random(11),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(TrainYardStage), findsOneWidget);
      expect(find.byType(Text), findsNothing);

      final game = tester
          .widget<GameWidget<TrainYardGame>>(
            find.byType(GameWidget<TrainYardGame>),
          )
          .game!;
      await tester.runAsync(() => game.preloadSprites());
      await tester.pump();

      expect(
        game.world.children.whereType<TrainYardBackdrop>(),
        hasLength(1),
      );
      expect(
        game.world.children.whereType<TrainTrackComponent>(),
        hasLength(1),
      );
      expect(game.spotComponents, hasLength(4));

      // 1. Tap the Steam Engine to blow its whistle & boost speed.
      audio.played.clear();
      await tester.tapAt(game.controller.enginePosition);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(audio.played.map((c) => c.cue), contains(SoundCue.trainWhistle));
      expect(game.controller.isBoosted, isTrue);
      expect(game.puffComponents, isNotEmpty);

      // 2. Tap an occupied hiding spot to board an animal onto a coupled car.
      final occupied = game.controller.spots.firstWhere((s) => s.isOccupied);
      audio.played.clear();
      await tester.tapAt(occupied.position);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.passengersBoarded, equals(1));
      expect(game.carComponents, hasLength(1));
      expect(
        audio.played.map((c) => c.cue),
        contains(SoundCue.trainAnimalHop),
      );

      // 3. Tap the coupled passenger car to make it hop!
      await tester.pump(
        Duration(
          milliseconds: (TrainYardTuning.boardingHopSeconds * 1000).round(),
        ),
      );
      final carPos = game.controller.sampleForCar(0).position;
      audio.played.clear();
      await tester.tapAt(carPos);
      await tester.pump();

      expect(game.controller.coupledCars.first.hopCount, equals(1));
      expect(
        audio.played.map((c) => c.cue),
        contains(SoundCue.trainAnimalHop),
      );

      // 4. Tap open meadow center to spawn a cheerful puff cloud.
      audio.played.clear();
      clock.advance(TrainYardTuning.meadowChugCooldown);
      await tester.tapAt(const Offset(683, 555));
      await tester.pump();

      expect(audio.played.map((c) => c.cue), contains(SoundCue.trainChug));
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
        home: TrainYardStage(
          world: WorldRegistry.byId(WorldId.trainYard),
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
        .widget<GameWidget<TrainYardGame>>(
          find.byType(GameWidget<TrainYardGame>),
        )
        .game!;
    expect(game.fade.nightness, equals(0.0));

    settings.triggerWindDownNow();
    await tester.pump(const Duration(milliseconds: 500));
    expect(game.fade.nightness, greaterThan(0.0));
    expect(game.controller.isSleeping, isTrue);

    audio.played.clear();
    await tester.tapAt(const Offset(683, 555));
    await tester.pump();
    await tester.tapAt(const Offset(683, 555));
    await tester.pump();

    expect(
      audio.played.map((c) => c.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
    expect(find.byType(Text), findsNothing);
  });
}
