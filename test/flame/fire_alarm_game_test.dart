import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_alarm_controller.dart';
import 'package:playbox/controllers/fire_map_flow.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/fire_alarm_effects.dart';
import 'package:playbox/flame/fire_alarm_game.dart';
import 'package:playbox/flame/fire_pin_component.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';
import 'package:playbox/flame/water_stream_arc.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/worlds/fire_alarm_scenes.dart';
import 'package:playbox/worlds/world_assets.dart';

import '../helpers/fake_rive_actor_port.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  @override
  DateTime now() => _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }
}

class _RecordingAudio implements AudioPort {
  final List<SoundCue> played = [];

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {
    played.add(cue);
  }
}

class _Fixture {
  _Fixture({FireMapLayout layout = FireMapLayout.standard, int seed = 7})
    : clock = _FakeClock(DateTime(2026, 12, 20, 10, 0)),
      audio = _RecordingAudio() {
    parentSettings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    flow = FireMapFlow(
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
      random: math.Random(seed),
      layout: layout,
    );
    rive = FakeRiveActorPort();
    game = FireAlarmGame(flow: flow, riveActors: rive);
  }

  final _FakeClock clock;
  final _RecordingAudio audio;
  late final ParentSettingsController parentSettings;
  late final FireMapFlow flow;
  late final FakeRiveActorPort rive;
  late final FireAlarmGame game;

  FireAlarmController get controller => flow.controller;

  void dispose() {
    flow.dispose();
    parentSettings.dispose();
  }
}

Future<_Fixture> _openGame(
  WidgetTester tester, {
  FireMapLayout layout = FireMapLayout.standard,
}) async {
  await tester.binding.setSurfaceSize(const Size(1366, 1024));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final fixture = _Fixture(layout: layout);
  addTearDown(fixture.dispose);
  await tester.pumpWidget(
    MaterialApp(home: GameWidget<FireAlarmGame>(game: fixture.game)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(() => fixture.game.preloadSprites());
  await tester.pump();
  return fixture;
}

Future<void> _startDrive(WidgetTester tester, _Fixture fixture) async {
  final pin = fixture.flow.pins.first;
  fixture.game.handlePointerDown(1, pin.position);
  fixture.game.handlePointerUp(1);
  await tester.pump(const Duration(milliseconds: 16));
  expect(fixture.flow.phase, equals(FireMapPhase.driving));
}

Future<void> _finishDrive(WidgetTester tester, _Fixture fixture) async {
  fixture.clock.advance(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 16));
  expect(fixture.flow.phase, equals(FireMapPhase.alarm));
}

int _particleCount(FireAlarmGame game) =>
    game.world.children.whereType<ParticleSystemComponent>().length;

void main() {
  testWidgets('loads the map with its pins, one truck and every backdrop', (
    tester,
  ) async {
    final fixture = await _openGame(tester);
    final game = fixture.game;

    expect(game.sceneBackdrops, hasLength(FireAlarmScene.values.length));
    expect(game.mapBackdrop.hasSprite, isTrue);
    expect(game.mapBackdrop.spriteAssetFile, WorldAssets.fireStationMap);
    expect(
      [for (final backdrop in game.sceneBackdrops) backdrop.spriteAssetFile],
      equals([
        WorldAssets.fireStationSceneCottage,
        WorldAssets.fireStationSceneBakery,
        WorldAssets.fireStationSceneBarn,
      ]),
    );
    for (final backdrop in game.sceneBackdrops) {
      expect(backdrop.hasSprite, isTrue, reason: backdrop.spriteAssetFile);
    }
    expect(game.truckSlot.fallback.hasSprite, isTrue);

    expect(game.pinComponents, hasLength(fixture.flow.pins.length));
    expect(game.pinComponents, hasLength(3));
    expect(game.mapBackdrop.isShown(), isTrue);
    expect(game.sceneBackdrops.any((b) => b.isShown()), isFalse);
    expect(game.fireComponents, isEmpty);
    expect(game.truckSlot.position.x, equals(240));
    expect(game.truckSlot.scale.x, equals(fireAlarmMapTruckScale));
    expect(game.backgroundColor(), equals(game.skyColor));
  });

  testWidgets('pins grow with severity and sit where the flow puts them', (
    tester,
  ) async {
    final fixture = await _openGame(tester);

    expect(
      FirePinComponent.radiusFor(FireSeverity.small),
      lessThan(FirePinComponent.radiusFor(FireSeverity.medium)),
    );
    expect(
      FirePinComponent.radiusFor(FireSeverity.medium),
      lessThan(FirePinComponent.radiusFor(FireSeverity.big)),
    );
    for (final component in fixture.game.pinComponents) {
      final pin = component.pin;
      expect(component.position.x, equals(pin.position.dx));
      expect(component.position.y, equals(pin.position.dy));
      expect(
        component.size.x,
        equals(FirePinComponent.radiusFor(pin.severity) * 2),
      );
    }
  });

  testWidgets('tapping a pin drives the truck, then starts the Alarm', (
    tester,
  ) async {
    final fixture = await _openGame(tester);
    final game = fixture.game;
    final pin = fixture.flow.pins.first;

    await _startDrive(tester, fixture);
    expect(fixture.audio.played, contains(SoundCue.fireTruckSiren));
    expect(game.mapBackdrop.isShown(), isTrue);
    expect(game.pinComponents.every((pin) => !pin.isShown()), isTrue);

    fixture.clock.advance(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.truckSlot.position.x, isNot(equals(240)));
    expect(game.truckSlot.scale.x, equals(fireAlarmMapTruckScale));

    await _finishDrive(tester, fixture);
    expect(game.mapBackdrop.isShown(), isFalse);
    final shown = game.sceneBackdrops.where((b) => b.isShown()).toList();
    expect(shown, hasLength(1));
    expect(shown.single.scene, equals(pin.scene));
    expect(
      game.truckSlot.position.x,
      equals(fixture.controller.truckPosition.dx),
    );
    expect(game.truckSlot.scale.x, equals(1));
  });

  testWidgets('the truck faces the way it travels', (tester) async {
    const station = Offset(1000, 850);
    const layout = FireMapLayout(
      stationPosition: station,
      pinSpots: [Offset(200, 320), Offset(300, 320), Offset(400, 320)],
      routes: [
        [station, Offset(200, 850)],
        [station, Offset(300, 850)],
        [station, Offset(400, 850)],
      ],
    );
    final fixture = await _openGame(tester, layout: layout);

    await _startDrive(tester, fixture);
    fixture.clock.advance(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 16));
    expect(fixture.game.truckSlot.scale.x, equals(-fireAlarmMapTruckScale));

    await _finishDrive(tester, fixture);
    expect(fixture.game.truckSlot.scale.x, equals(1));
  });

  testWidgets('burning fires render one component each as they change', (
    tester,
  ) async {
    final fixture = await _openGame(tester);
    final game = fixture.game;
    await _startDrive(tester, fixture);
    await _finishDrive(tester, fixture);

    final burning = fixture.controller.activeFires;
    expect(burning, isNotEmpty);
    expect(game.fireComponents, hasLength(burning.length));
    expect(
      [for (final c in game.fireComponents) c.fire],
      unorderedEquals(burning),
    );

    final fire = burning.first;
    game.handlePointerDown(2, fire.position);
    game.handlePointerUp(2);
    await tester.pump(const Duration(milliseconds: 16));
    expect(fixture.controller.activeFires, isNot(contains(fire)));
    expect(
      game.fireComponents,
      hasLength(fixture.controller.activeFires.length),
    );
    expect(
      [for (final c in game.fireComponents) c.fire],
      isNot(contains(fire)),
    );
  });

  testWidgets('a big fire shrinks with each touch', (tester) async {
    final fixture = await _openGame(tester);
    final game = fixture.game;
    final controller = fixture.controller;
    controller.startAlarm(
      size: 3,
      bigFire: true,
      scene: FireAlarmScene.cottage,
    );
    await tester.pump(const Duration(milliseconds: 16));

    for (var i = 0; i < 40 && controller.alarmExtinguishedCount < 2; i++) {
      final fire = controller.activeFires.first;
      game.handlePointerDown(3, fire.position);
      game.handlePointerUp(3);
      fixture.clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final big = controller.activeFires.firstWhere((fire) => fire.isBig);
    final before = big.scale;
    game.handlePointerDown(4, big.position);
    game.handlePointerUp(4);
    await tester.pump(const Duration(milliseconds: 16));
    expect(big.scale, lessThan(before));
    expect(game.fireComponents.any((c) => c.fire == big), isTrue);
  });

  testWidgets('Wind-Down clears pins and puts the truck to sleep', (
    tester,
  ) async {
    final fixture = await _openGame(tester);
    final game = fixture.game;
    final calls = fixture.rive.bindings.single.calls;
    expect(game.truckSlot.isShowingRive, isTrue);

    fixture.parentSettings.triggerWindDownNow();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));

    expect(fixture.flow.pins, isEmpty);
    expect(game.pinComponents, isEmpty);
    expect(fixture.controller.isSleeping, isTrue);
    expect(calls, contains('bool:isSleeping:true'));
    expect(game.backgroundColor(), equals(FireAlarmGame.nightSkyColor));

    await tester.pump(const Duration(seconds: 3));
    expect(game.fade.nightness, equals(1));

    fixture.game.handlePointerDown(5, const Offset(683, 512));
    expect(
      fixture.audio.played,
      anyOf(contains(SoundCue.windDownYawn), contains(SoundCue.windDownChime)),
    );
  });

  testWidgets('Wind-Down during an Alarm removes the fires', (tester) async {
    final fixture = await _openGame(tester);
    await _startDrive(tester, fixture);
    await _finishDrive(tester, fixture);
    expect(fixture.game.fireComponents, isNotEmpty);

    fixture.parentSettings.triggerWindDownNow();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));

    expect(fixture.game.fireComponents, isEmpty);
    expect(fixture.game.mapBackdrop.isShown(), isTrue);
  });

  testWidgets('backdrops dim with the Wind-Down fade', (tester) async {
    final fixture = await _openGame(tester);
    final backdrop = fixture.game.mapBackdrop;

    expect(backdrop.paintFor(0).colorFilter, isNull);
    expect(
      backdrop.paintFor(1).colorFilter,
      equals(const ColorFilter.mode(fireStationNightTint, BlendMode.modulate)),
    );
    expect(backdrop.nightness(), equals(0));
  });

  testWidgets('the real controller effects spawn particles during play', (
    tester,
  ) async {
    final fixture = await _openGame(tester);
    final game = fixture.game;
    await _startDrive(tester, fixture);
    await _finishDrive(tester, fixture);

    final before = _particleCount(game);
    game.handlePointerDown(6, const Offset(900, 200));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_particleCount(game), greaterThan(before));

    game.handlePointerDown(7, fixture.controller.truckPosition);
    await tester.pump(const Duration(milliseconds: 16));
    expect(fixture.controller.isTruckReacting, isTrue);
    game.handlePointerCancel(6);
    game.handlePointerCancel(7);
  });

  testWidgets('every effect type plays without throwing, loud or subdued', (
    tester,
  ) async {
    final fixture = await _openGame(tester);
    var bounces = 0;
    final arc = WaterStreamArcComponent(
      nozzlePosition: fixture.controller.nozzlePosition,
    );
    final player = FireAlarmEffectPlayer(
      stageRoot: fixture.game.world,
      waterArc: arc,
      bounceTruck: () => bounces++,
    );

    for (final subdued in [false, true]) {
      for (final type in FireAlarmEffectType.values) {
        for (final big in [false, true]) {
          player.play(
            FireAlarmEffectEvent(
              type: type,
              position: const Offset(400, 500),
              targetPosition: const Offset(700, 400),
              big: big,
              subdued: subdued,
            ),
          );
        }
      }
      for (var variant = 0; variant < 6; variant++) {
        final before = _particleCount(fixture.game);
        player.play(
          FireAlarmEffectEvent(
            type: FireAlarmEffectType.alarmCelebration,
            position: fixture.controller.nozzlePosition,
            variant: variant,
            subdued: subdued,
          ),
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          _particleCount(fixture.game),
          greaterThan(before),
          reason: 'variant $variant subdued $subdued',
        );
      }
    }
    expect(bounces, equals(4));
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('send-offs never spray water', (tester) async {
    final fixture = await _openGame(tester);
    final arc = WaterStreamArcComponent(
      nozzlePosition: fixture.controller.nozzlePosition,
    );
    final player = FireAlarmEffectPlayer(
      stageRoot: fixture.game.world,
      waterArc: arc,
      bounceTruck: () {},
    );

    for (var variant = 0; variant < 3; variant++) {
      player.play(
        FireAlarmEffectEvent(
          type: FireAlarmEffectType.alarmCelebration,
          position: fixture.controller.nozzlePosition,
          variant: variant,
        ),
      );
      expect(arc.isShowing, isFalse);
    }
  });

  test('WaterStreamArcComponent shows a stream briefly and can be cleared', () {
    final arc = WaterStreamArcComponent(nozzlePosition: const Offset(10, 10));
    expect(arc.isShowing, isFalse);

    arc.showStream(const Offset(300, 200));
    expect(arc.isShowing, isTrue);
    arc.update(1);
    expect(arc.isShowing, isFalse);

    arc.showStream(const Offset(300, 200));
    arc.clear();
    expect(arc.isShowing, isFalse);
  });
}
