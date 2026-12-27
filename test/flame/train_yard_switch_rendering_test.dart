import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/train_yard_controller.dart';
import 'package:playbox/controllers/train_yard_tuning.dart';
import 'package:playbox/flame/train_yard_components.dart';
import 'package:playbox/flame/train_yard_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/train_yard_stage.dart';
import 'package:playbox/worlds/world_definition.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);
  final DateTime _now;
  @override
  DateTime now() => _now;
}

class _FakeAudioPort implements AudioPort {
  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {}
}

void main() {
  testWidgets(
    'renders four switch levers and spur track; lever tilts on pull and engine rests on spur',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final clock = _FakeClock(DateTime(2026, 12, 23, 10, 0));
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
            audio: _FakeAudioPort(),
            random: math.Random(11),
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
      await tester.runAsync(() => game.preloadSprites());
      await tester.pump();

      expect(
        game.world.children.whereType<TrainSwitchLeverComponent>(),
        hasLength(4),
      );
      expect(game.switchLeverComponents, hasLength(4));
      // Station spur starts closed: lever points along main line.
      final stationLever = game.switchLeverComponents.firstWhere(
        (c) => c.siding == TrainSiding.station,
      );
      expect(stationLever.isOpen, isFalse);
      final closedTip = stationLever.leverTip;

      // Let the entry run auto-stop at the tunnel spur.
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(game.controller.phase, equals(TrainYardPhase.stopped));
      expect(game.controller.currentSiding, equals(TrainSiding.tunnel));
      expect(
        (game.controller.enginePosition -
                TrainYardTuning.trackGraph.spurStopPosition(TrainSiding.tunnel))
            .distance,
        lessThan(1),
      );

      // Tap the station junction (switch hit radius >= 98): lever opens.
      await tester.tapAt(
        TrainYardTuning.trackGraph.junctionPosition(TrainSiding.station),
      );
      await tester.pump();
      expect(game.controller.isSpurOpen(TrainSiding.station), isTrue);
      expect(stationLever.isOpen, isTrue);
      expect(stationLever.leverTip, isNot(equals(closedTip)));
    },
  );
}
