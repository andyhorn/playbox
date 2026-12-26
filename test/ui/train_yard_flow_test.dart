import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/train_yard_controller.dart';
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

Future<TrainYardGame> _pumpStage(
  WidgetTester tester, {
  required int seed,
  _FakeClock? clock,
  _FakeAudioPort? audio,
  ParentSettingsController? settings,
}) async {
  await tester.binding.setSurfaceSize(const Size(1366, 1024));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final resolvedClock = clock ?? _FakeClock(DateTime(2026, 12, 23, 10, 0));
  final resolvedAudio = audio ?? _FakeAudioPort();
  final resolvedSettings =
      settings ??
      ParentSettingsController(
        settings: InMemorySettingsStore(),
        clock: resolvedClock,
      );
  addTearDown(resolvedSettings.dispose);

  await tester.pumpWidget(
    MaterialApp(
      home: TrainYardStage(
        world: WorldRegistry.byId(WorldId.trainYard),
        clock: resolvedClock,
        parentSettings: resolvedSettings,
        audio: resolvedAudio,
        random: math.Random(seed),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));

  final game = tester
      .widget<GameWidget<TrainYardGame>>(find.byType(GameWidget<TrainYardGame>))
      .game!;
  await tester.runAsync(() => game.preloadSprites());
  await tester.pump();
  return game;
}

/// Pumps 100ms steps until the train is stopped (covers diverts and the
/// Parade circuit, which also ends stopped). Returns false on timeout.
Future<bool> _pumpUntilStopped(WidgetTester tester, TrainYardGame game) async {
  for (var i = 0; i < 200; i++) {
    if (game.controller.phase == TrainYardPhase.stopped) return true;
    await tester.pump(const Duration(milliseconds: 100));
  }
  return game.controller.phase == TrainYardPhase.stopped;
}

Future<void> _tapSwitch(WidgetTester tester, TrainSiding siding) async {
  await tester.tapAt(TrainYardTuning.trackGraph.junctionPosition(siding));
  await tester.pump();
}

Future<void> _tapEngine(WidgetTester tester, TrainYardGame game) async {
  await tester.tapAt(game.controller.enginePosition);
  await tester.pump();
}

/// Pulls [siding]'s switch open, taps the engine (GO), and waits for the
/// train to stop at that siding.
Future<void> _visit(
  WidgetTester tester,
  TrainYardGame game,
  TrainSiding siding,
) async {
  await _tapSwitch(tester, siding);
  await _tapEngine(tester, game);
  expect(await _pumpUntilStopped(tester, game), isTrue);
}

void main() {
  testWidgets(
    'renders TrainYardStage with zero Text widgets, four switch levers, and four spurs',
    (tester) async {
      final game = await _pumpStage(tester, seed: 11);

      expect(find.byType(TrainYardStage), findsOneWidget);
      expect(find.byType(Text), findsNothing);
      expect(game.world.children.whereType<TrainYardBackdrop>(), hasLength(1));
      final track = game.world.children.whereType<TrainTrackComponent>().single;
      expect(track.spurCount, equals(4));
      expect(game.switchLeverComponents, hasLength(4));
      expect(game.sidingComponents, hasLength(4));
      expect(
        TrainYardTuning.switchHitRadius,
        greaterThanOrEqualTo(TrainYardTuning.sidingHitRadius),
      );
    },
  );

  testWidgets(
    'entry auto-stops at the tunnel; pulling a switch and tapping the engine (GO) diverts and boards',
    (tester) async {
      final game = await _pumpStage(tester, seed: 11);
      final controller = game.controller;

      expect(await _pumpUntilStopped(tester, game), isTrue);
      expect(controller.currentSiding, equals(TrainSiding.tunnel));
      expect(controller.visitedSidings, equals([TrainSiding.tunnel]));
      expect(controller.coupledCars, hasLength(1));
      // Arrival never closes a spur.
      expect(controller.isSpurOpen(TrainSiding.tunnel), isTrue);

      // Pull the station switch open: only the lever changes.
      await _tapSwitch(tester, TrainSiding.station);
      expect(controller.isSpurOpen(TrainSiding.station), isTrue);
      expect(controller.phase, equals(TrainYardPhase.stopped));
      final stationLever = game.switchLeverComponents.firstWhere(
        (c) => c.siding == TrainSiding.station,
      );
      expect(stationLever.isOpen, isTrue);

      // GO: first open spur ahead wins, boards on arrival, departs tunnel.
      await _tapEngine(tester, game);
      expect(controller.phase, equals(TrainYardPhase.looping));
      expect(await _pumpUntilStopped(tester, game), isTrue);
      expect(controller.currentSiding, equals(TrainSiding.station));
      expect(controller.coupledCars, hasLength(2));
      expect(
        controller.visitedSidings,
        equals([TrainSiding.tunnel, TrainSiding.station]),
      );
      // Departure auto-closed the tunnel spur; station's stays open.
      expect(controller.isSpurOpen(TrainSiding.tunnel), isFalse);
      expect(controller.isSpurOpen(TrainSiding.station), isTrue);
    },
  );

  testWidgets(
    'tapping a waiting animal never boards; car hops and meadow puffs',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 23, 10, 0));
      final audio = _FakeAudioPort();
      final game = await _pumpStage(
        tester,
        seed: 11,
        clock: clock,
        audio: audio,
      );
      final controller = game.controller;
      expect(await _pumpUntilStopped(tester, game), isTrue);
      expect(controller.coupledCars, hasLength(1));

      // Tap a waiting animal at another siding: bounce only, no boarding.
      final station = controller.sidings.firstWhere(
        (s) => s.kind == TrainSiding.station,
      );
      expect(station.waitingAnimal, isNotNull);
      audio.played.clear();
      await tester.tapAt(station.position);
      await tester.pump();
      expect(controller.coupledCars, hasLength(1));
      expect(controller.currentSiding, equals(TrainSiding.tunnel));

      // Tap the coupled car to make it hop.
      await tester.pump(
        Duration(
          milliseconds: (TrainYardTuning.boardingHopSeconds * 1000).round(),
        ),
      );
      audio.played.clear();
      await tester.tapAt(controller.sampleForCar(0).position);
      await tester.pump();
      expect(controller.coupledCars.first.hopCount, equals(1));
      expect(audio.played.map((c) => c.cue), contains(SoundCue.trainAnimalHop));

      // Tap open meadow centre to spawn a cheerful puff cloud.
      audio.played.clear();
      clock.advance(TrainYardTuning.meadowChugCooldown);
      await tester.tapAt(const Offset(683, 555));
      await tester.pump();
      expect(audio.played.map((c) => c.cue), contains(SoundCue.trainChug));
    },
  );

  testWidgets(
    'all spurs closed: GO loops the main line and tapping the engine stops just before the next junction',
    (tester) async {
      final game = await _pumpStage(tester, seed: 11);
      final controller = game.controller;
      expect(await _pumpUntilStopped(tester, game), isTrue);

      // GO auto-closes the current (only open) spur, so every spur is
      // closed and the train loops the main line.
      await _tapEngine(tester, game);
      expect(controller.isSpurOpen(TrainSiding.tunnel), isFalse);
      expect(controller.phase, equals(TrainYardPhase.looping));
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.phase, equals(TrainYardPhase.looping));

      // Tap the engine while looping: stop on the main line.
      await _tapEngine(tester, game);
      expect(await _pumpUntilStopped(tester, game), isTrue);
      expect(controller.currentSiding, isNull);
      expect(controller.nextJunction, isNotNull);
      expect(controller.engineLocation.isMain, isTrue);
      final junction = TrainYardTuning.trackGraph.junctionDistance(
        controller.nextJunction!,
      );
      expect(controller.engineLocation.distance, lessThan(junction));
      // No boarding and no Visit for a main-line stop.
      expect(controller.coupledCars, hasLength(1));
      expect(controller.visitedSidings, equals([TrainSiding.tunnel]));
    },
  );

  testWidgets(
    'switch taps while moving are inert; they work again once stopped',
    (tester) async {
      final game = await _pumpStage(tester, seed: 11);
      final controller = game.controller;
      expect(await _pumpUntilStopped(tester, game), isTrue);

      await _tapEngine(tester, game); // GO auto-closes tunnel: all-closed loop
      expect(controller.phase, equals(TrainYardPhase.looping));
      await tester.pump(const Duration(milliseconds: 100));

      await _tapSwitch(tester, TrainSiding.station);
      expect(controller.isSpurOpen(TrainSiding.station), isFalse);

      await _tapEngine(tester, game); // stop on the main line
      expect(await _pumpUntilStopped(tester, game), isTrue);

      // Stopped just before station, the engine intercepts that junction's
      // tap, so pull a distant switch instead.
      await _tapSwitch(tester, TrainSiding.barn);
      expect(controller.isSpurOpen(TrainSiding.barn), isTrue);
    },
  );

  testWidgets(
    'visiting all four sidings runs the Parade circuit back to the starting siding and clears cars and visited',
    (tester) async {
      final game = await _pumpStage(tester, seed: 11);
      final controller = game.controller;
      expect(await _pumpUntilStopped(tester, game), isTrue); // tunnel

      await _visit(tester, game, TrainSiding.station);
      await _visit(tester, game, TrainSiding.barn);
      expect(controller.coupledCars, hasLength(3));

      // Fourth visit (bush) triggers the Parade.
      await _tapSwitch(tester, TrainSiding.bush);
      await _tapEngine(tester, game);
      var sawParade = false;
      for (var i = 0; i < 100; i++) {
        if (controller.phase == TrainYardPhase.parade) {
          sawParade = true;
          break;
        }
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(sawParade, isTrue);
      expect(controller.coupledCars, hasLength(4));

      expect(await _pumpUntilStopped(tester, game), isTrue);
      expect(controller.currentSiding, equals(TrainSiding.bush));
      expect(controller.coupledCars, isEmpty);
      expect(controller.visitedSidings, isEmpty);
      final waiting = [
        for (final s in TrainSiding.values) controller.waitingAnimalFor(s)!,
      ];
      expect(waiting.toSet(), hasLength(4));
    },
  );

  testWidgets(
    'Wind-Down keeps spur settings, clears cars and waiting animals, and wakes refilled',
    (tester) async {
      final settings = ParentSettingsController(
        settings: InMemorySettingsStore(),
        clock: _FakeClock(DateTime(2026, 12, 23, 10, 0)),
      );
      final audio = _FakeAudioPort();
      final game = await _pumpStage(
        tester,
        seed: 7,
        audio: audio,
        settings: settings,
      );
      final controller = game.controller;
      expect(await _pumpUntilStopped(tester, game), isTrue);
      await _tapSwitch(tester, TrainSiding.station);
      expect(controller.isSpurOpen(TrainSiding.station), isTrue);

      expect(game.fade.nightness, equals(0.0));
      settings.triggerWindDownNow();
      await tester.pump(const Duration(milliseconds: 500));
      expect(game.fade.nightness, greaterThan(0.0));
      expect(controller.isSleeping, isTrue);
      expect(controller.phase, equals(TrainYardPhase.windDown));
      expect(controller.coupledCars, isEmpty);
      expect(controller.visitedSidings, isEmpty);
      expect(
        TrainSiding.values.every((s) => controller.waitingAnimalFor(s) == null),
        isTrue,
      );
      // Switch settings are kept through Wind-Down.
      expect(controller.isSpurOpen(TrainSiding.tunnel), isTrue);
      expect(controller.isSpurOpen(TrainSiding.station), isTrue);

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

      settings.wakeUp();
      await tester.pump();
      expect(controller.phase, equals(TrainYardPhase.stopped));
      expect(controller.coupledCars, isEmpty);
      expect(controller.isSpurOpen(TrainSiding.station), isTrue);
      final waiting = [
        for (final s in TrainSiding.values) controller.waitingAnimalFor(s)!,
      ];
      expect(waiting.toSet(), hasLength(4));
    },
  );
}
