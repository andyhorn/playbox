import 'dart:math' as math;

import 'package:flame/components.dart'
    show ParticleSystemComponent, PositionComponent, Vector2;
import 'package:flame/effects.dart';
import 'package:flame/extensions.dart' show OffsetExtension;
import 'package:flame/game.dart';
import 'package:flame/particles.dart' show ComposedParticle;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/controllers/fire_station_hotspots.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/fire_station_game.dart';
import 'package:playbox/flame/fire_station_hydrant.dart';
import 'package:playbox/flame/fire_station_rescue.dart';
import 'package:playbox/flame/fire_station_road_stops.dart';
import 'package:playbox/flame/fire_station_scenery.dart';
import 'package:playbox/flame/fire_station_station_play.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/fire_station_stage.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/worlds/world_assets.dart';

import '../helpers/fake_rive_actor_port.dart';
import '../helpers/fire_station_points.dart';
import '../helpers/home_button.dart';
import '../helpers/storybook_fade.dart';

class _FakeAudioPort implements AudioPort {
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

class _FlowRandom implements math.Random {
  _FlowRandom({required this.firstSite});

  final RescueSiteKind firstSite;

  @override
  double nextDouble() => 0.5;

  @override
  int nextInt(int max) => max ~/ 2;

  @override
  bool nextBool() => firstSite == RescueSiteKind.catTree;
}

Future<void> _holdAndAdvance(
  WidgetTester tester,
  _FakeClock clock,
  Finder target,
  Duration duration,
) async {
  final gesture = await tester.startGesture(tester.getCenter(target));
  await tester.pump();
  clock.advance(duration);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
  await tester.pump();
}

Future<void> _pumpSeconds(WidgetTester tester, double seconds) async {
  final steps = (seconds * 10).round();
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _playFor(
  WidgetTester tester,
  _FakeClock clock,
  Duration duration,
) async {
  const step = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < duration; t += step) {
    clock.advance(step);
    await tester.pump(step);
  }
}

Offset _onScreen(FireStationGame game, Offset worldPoint) {
  final screen = game.camera.localToGlobal(worldPoint.toVector2());
  return Offset(screen.x, screen.y);
}

Future<void> _playTappingRoadStops(
  WidgetTester tester,
  FireStationGame game,
  _FakeClock clock,
  Duration duration,
) async {
  const step = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < duration; t += step) {
    final controller = game.controller;
    for (final stop in controller.roadStops) {
      if (!stop.isCleared && controller.cameraView.contains(stop.position)) {
        await tester.tapAt(_onScreen(game, stop.position));
      }
    }
    await _playFor(tester, clock, step);
  }
}

Future<FireStationGame> _enterFireStation(
  WidgetTester tester, {
  required _FakeAudioPort audio,
  required _FakeClock clock,
  SettingsStore? settings,
  RiveActorPort riveActors = const NoRiveActorPort(),
  Size surfaceSize = const Size(1366, 1024),
  RescueSiteKind firstSite = RescueSiteKind.houseFire,
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    PlayboxApp(
      audio: audio,
      clock: clock,
      settings: settings ?? InMemorySettingsStore(),
      riveActors: riveActors,
      fireStationRandom: _FlowRandom(firstSite: firstSite),
    ),
  );
  await tester.pump();
  return _openFireStation(tester);
}

Future<FireStationGame> _openFireStation(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('Fire Station'));
  await tester.pump();
  await tester.pump();
  await pumpStorybookFade(tester);
  await tester.pump(const Duration(milliseconds: 50));

  return tester
      .widget<GameWidget<FireStationGame>>(
        find.byType(GameWidget<FireStationGame>),
      )
      .game!;
}

Future<void> _settleRiveSwap(WidgetTester tester, FireStationGame game) async {
  await tester.runAsync(() => game.preloadSprites());
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets(
    'entering Fire Station shows the painted station, road, hydrant, Fire Truck and bundled sprites, with no single-screen backdrop',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));

      final game = await _enterFireStation(tester, audio: audio, clock: clock);

      expect(find.byType(FireStationStage), findsOneWidget);
      expect(find.byType(GameWidget<FireStationGame>), findsOneWidget);
      expect(find.byType(HomeButton), findsOneWidget);

      expect(
        game.world.children.whereType<FireStationBuildingComponent>(),
        hasLength(1),
      );
      expect(
        game.world.children.whereType<FireStationRoadComponent>(),
        hasLength(1),
      );
      expect(
        game.world.children.whereType<RiveActorSlot<PositionComponent>>(),
        hasLength(1),
      );
      expect(
        game.descendants().whereType<SpriteLoader>().map(
          (loader) => loader.spriteAssetFile,
        ),
        isNot(contains('fire_station_backdrop.png')),
      );

      await tester.runAsync(() => game.preloadSprites());
      await tester.pump();

      final swayLayers = game.world.children.whereType<AmbientSwayComponent>();
      expect(swayLayers, hasLength(4));
      for (final layer in swayLayers) {
        expect(layer.hasSprite, isTrue, reason: layer.imageFile);
      }
    },
  );

  testWidgets(
    'the sky, night sky and parallax strips sit behind the World, which stacks the room behind the house window, road, station, alarm light, house, cat tree, clouds, hydrant, bay door, station dog, bell, truck, water arc, then need bubble',
    (tester) async {
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
      );
      await _settleRiveSwap(tester, game);

      expect(
        game.camera.backdrop.children.map((layer) => layer.runtimeType),
        equals([
          FireStationSky,
          NightSkyComponent,
          FireStationFarStrip,
          FireStationNearStrip,
        ]),
      );
      expect(
        game.camera.viewport.children.whereType<SleepAtmosphereComponent>(),
        hasLength(1),
      );

      final layers = game.world.children.toList();
      int indexOfType<T>() => layers.indexWhere((layer) => layer is T);
      final room = indexOfType<RescueHouseRoomComponent>();
      final road = indexOfType<FireStationRoadComponent>();
      final station = indexOfType<FireStationBuildingComponent>();
      final house = indexOfType<RescueHouseComponent>();
      final tree = indexOfType<CatTreeComponent>();
      final firstSway = indexOfType<AmbientSwayComponent>();
      final lastSway = layers.lastIndexWhere((l) => l is AmbientSwayComponent);
      final hydrant = indexOfType<StationHydrantComponent>();
      final truck = indexOfType<RiveActorSlot<PositionComponent>>();

      expect(room, equals(0));
      expect(road, equals(room + 1));
      expect(station, equals(road + 1));
      expect(indexOfType<StationAlarmLightComponent>(), equals(station + 1));
      expect(house, equals(station + 2));
      expect(tree, equals(house + 1));
      expect(firstSway, equals(tree + 1));
      expect(lastSway, equals(firstSway + 3));
      expect([
        for (final layer in layers.whereType<AmbientSwayComponent>())
          layer.imageFile,
      ], equals(WorldAssets.fireStationClouds));
      expect(hydrant, equals(lastSway + 1));
      expect(indexOfType<BayDoorComponent>(), equals(hydrant + 1));
      expect(indexOfType<StationDogComponent>(), equals(hydrant + 2));
      expect(indexOfType<StationBellComponent>(), equals(hydrant + 3));
      expect(truck, equals(hydrant + 4));
      expect(indexOfType<NeedBubbleComponent>(), equals(truck + 2));
      expect(layers, hasLength(truck + 3));
    },
  );

  testWidgets('night stars and moon sit entirely inside the open sky', (
    tester,
  ) async {
    final game = await _enterFireStation(
      tester,
      audio: _FakeAudioPort(),
      clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
    );
    final nightSky = game.camera.backdrop.children
        .whereType<NightSkyComponent>()
        .single;

    expect(nightSky.starCenters, hasLength(10));
    for (var i = 0; i < nightSky.starCenters.length; i++) {
      final disk = Rect.fromCircle(
        center: nightSky.starCenters[i],
        radius: 4.5,
      );
      expect(
        fireStationOpenSky.contains(disk.topLeft) &&
            fireStationOpenSky.contains(disk.bottomRight),
        isTrue,
        reason: 'star $i at ${nightSky.starCenters[i]} leaves the open sky',
      );
    }
    final moon = Rect.fromCircle(
      center: nightSky.moonCenterPixels,
      radius: nightSky.moonRadius,
    );
    expect(fireStationOpenSky.contains(moon.topLeft), isTrue);
    expect(fireStationOpenSky.contains(moon.bottomRight), isTrue);
  });

  testWidgets('the camera holds still on the station while time passes', (
    tester,
  ) async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterFireStation(
      tester,
      audio: _FakeAudioPort(),
      clock: clock,
    );
    final station = game.controller.cameraView;

    expect(game.camera.visibleWorldRect, equals(station));
    for (var i = 0; i < 20; i++) {
      clock.advance(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(game.camera.visibleWorldRect, equals(station));
  });

  testWidgets(
    'a Rescue: the camera holds on the station through Station Time, follows the truck on the Journey and holds still on the house fire',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
      );
      final controller = game.controller;
      final station = game.camera.visibleWorldRect;

      await _playFor(tester, clock, const Duration(seconds: 9));
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));
      expect(game.camera.visibleWorldRect, equals(station));

      await _playFor(tester, clock, const Duration(seconds: 1));
      expect(controller.rescuePhase, equals(RescuePhase.dispatch));
      expect(game.camera.visibleWorldRect, equals(station));
      expect(game.needBubble.isVisible, isTrue);

      await tester.tapAt(_onScreen(game, controller.truckPosition));
      await tester.pump(const Duration(milliseconds: 20));
      expect(controller.rescuePhase, equals(RescuePhase.journey));

      final truckOnScreenAtStart = _onScreen(game, controller.truckPosition);
      for (var second = 1; second <= 5; second++) {
        await _playFor(tester, clock, const Duration(seconds: 1));
        expect(game.camera.visibleWorldRect, isNot(equals(station)));
        expect(
          game.camera.visibleWorldRect.center.dx,
          closeTo(controller.cameraTarget.dx, 0.01),
        );
        expect(
          game.truckSlot.position.x,
          closeTo(controller.truckPosition.dx, 0.01),
        );
        final truckOnScreen = _onScreen(game, controller.truckPosition);
        expect(truckOnScreen.dx, closeTo(truckOnScreenAtStart.dx, 1));
        expect(truckOnScreen.dx / 1366, inInclusiveRange(0.3, 0.4));
      }

      await _playTappingRoadStops(
        tester,
        game,
        clock,
        const Duration(seconds: 8),
      );
      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
      final site = game.camera.visibleWorldRect;
      expect(site.contains(FireStationController.houseRect.center), isTrue);
      expect(game.needBubble.isVisible, isTrue);
      expect(
        game.world.children.whereType<HouseFlameComponent>(),
        hasLength(3),
      );

      await _playFor(tester, clock, const Duration(seconds: 3));
      expect(game.camera.visibleWorldRect, equals(site));
    },
  );

  testWidgets(
    'spraying the flames on screen puts out the house fire and the truck drives home',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
      );
      final controller = game.controller;
      await _playFor(tester, clock, const Duration(seconds: 10));
      await tester.tapAt(_onScreen(game, controller.truckPosition));
      await _playTappingRoadStops(
        tester,
        game,
        clock,
        const Duration(seconds: 8),
      );
      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));

      final flames = game.world.children
          .whereType<HouseFlameComponent>()
          .toList();
      for (final flame in flames) {
        final finger = await tester.startGesture(
          _onScreen(game, flame.flame.position),
        );
        await _playFor(tester, clock, const Duration(milliseconds: 1600));
        await finger.up();
        await tester.pump();
        expect(flame.flame.isOut, isTrue);
      }

      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      expect(game.needBubble.isVisible, isFalse);
    },
  );

  testWidgets(
    'leaving mid-Rescue and coming back starts at the first-visit Station Time',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
      );
      await _playFor(tester, clock, const Duration(seconds: 10));
      await tester.tapAt(_onScreen(game, game.controller.truckPosition));
      await _playFor(tester, clock, const Duration(seconds: 2));
      expect(game.controller.rescuePhase, equals(RescuePhase.journey));

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      final reentered = await _openFireStation(tester);

      expect(reentered.controller.rescuePhase, RescuePhase.stationTime);
      expect(
        reentered.controller.truckPosition,
        equals(FireStationController.defaultTruckPosition),
      );
      expect(reentered.controller.truckDirt, equals(0.0));
      await _playFor(tester, clock, const Duration(milliseconds: 9800));
      expect(reentered.controller.rescuePhase, RescuePhase.stationTime);
      await _playFor(tester, clock, const Duration(milliseconds: 400));
      expect(reentered.controller.rescuePhase, RescuePhase.dispatch);
    },
  );

  testWidgets(
    'the Road Stops are drawn on the road with their Move & Go sprites, a waiting stop pulses when it nudges, and a real tap clears it',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
      );
      final controller = game.controller;
      expect(game.world.children.whereType<RoadStopComponent>(), isEmpty);
      await _playFor(tester, clock, const Duration(seconds: 10));
      await tester.tapAt(_onScreen(game, controller.truckPosition));
      await _playFor(tester, clock, const Duration(seconds: 3));
      await tester.runAsync(() => game.preloadSprites());

      final drawn = game.world.children.whereType<RoadStopComponent>().toList();
      expect(drawn.map((c) => c.stop), orderedEquals(controller.roadStops));
      final first = drawn.first;
      expect(
        first.spriteAssetFile,
        isIn([
          WorldAssets.moveObstacleCar,
          WorldAssets.moveObstacleTrafficLight,
          WorldAssets.moveObstaclePet,
        ]),
      );
      expect(controller.isTruckDriving, isFalse);
      expect(first.children.whereType<ScaleEffect>(), isEmpty);

      var nudged = false;
      final sub = controller.effects.listen((event) {
        if (event.type == FireStationEffectType.roadStopNudge) nudged = true;
      });
      addTearDown(sub.cancel);
      for (var i = 0; i < 80 && !nudged; i++) {
        await _playFor(tester, clock, const Duration(milliseconds: 100));
      }
      expect(nudged, isTrue);
      expect(first.children.whereType<ScaleEffect>(), isNotEmpty);

      await tester.tapAt(_onScreen(game, first.stop.position));
      await _playFor(tester, clock, const Duration(seconds: 1));
      expect(first.stop.isCleared, isTrue);
      expect(first.clearProgress, equals(1.0));
      expect(controller.isTruckDriving, isTrue);
    },
  );

  testWidgets(
    'the Rive truck gets the siren and driving state on the Journey',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final rive = FakeRiveActorPort();
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
        riveActors: rive,
      );
      await _settleRiveSwap(tester, game);
      final calls = rive.bindings.single.calls;

      await _playFor(tester, clock, const Duration(seconds: 10));
      expect(calls, contains('bool:isSirenOn:true'));
      await tester.tapAt(_onScreen(game, game.controller.truckPosition));
      await _playFor(tester, clock, const Duration(milliseconds: 200));
      expect(calls, contains('bool:isDriving:true'));
    },
  );

  testWidgets(
    'when the camera moves, the sky stays still and the far and near strips scroll at two speeds, both slower than the road',
    (tester) async {
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
      );
      final backdrop = game.camera.backdrop.children;
      final sky = backdrop.whereType<FireStationSky>().single;
      final far = backdrop.whereType<FireStationFarStrip>().single;
      final near = backdrop.whereType<FireStationNearStrip>().single;
      final roadPoint = Vector2(1200, game.controller.cameraTarget.dy);
      double roadScreenX() => game.camera.localToGlobal(roadPoint).x;
      final skyBefore = sky.screenShift;
      final farBefore = far.screenShift;
      final nearBefore = near.screenShift;
      final roadBefore = roadScreenX();

      game.moveCameraTo(game.controller.cameraTarget + const Offset(600, 0));
      await tester.pump(const Duration(milliseconds: 16));

      final skyMoved = sky.screenShift - skyBefore;
      final farMoved = far.screenShift - farBefore;
      final nearMoved = near.screenShift - nearBefore;
      final roadMoved = roadBefore - roadScreenX();
      expect(roadMoved, closeTo(600, 0.01));
      expect(skyMoved, equals(0));
      expect(farMoved, greaterThan(0));
      expect(nearMoved, greaterThan(farMoved));
      expect(roadMoved, greaterThan(nearMoved));
    },
  );

  testWidgets(
    'a real tap on the screen reaches the controller in World coordinates once the camera has moved',
    (tester) async {
      final audio = _FakeAudioPort();
      final game = await _enterFireStation(
        tester,
        audio: audio,
        clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
      );
      const cameraShift = Offset(600, 0);
      game.moveCameraTo(game.controller.cameraTarget + cameraShift);
      await tester.pump(const Duration(milliseconds: 16));
      audio.played.clear();
      final hydrant = game.controller.hotspots.singleWhere(
        (hotspot) => hotspot.kind == StationHotspotKind.hydrant,
      );
      final onScreen = hydrant.position - cameraShift;

      await tester.tapAt(onScreen);
      await tester.pump(const Duration(milliseconds: 20));

      expect(hydrant.isReacting, isTrue);
      expect(audio.played.single.cue, equals(SoundCue.hydrantSplash));
      expect(game.isStreamVisible, isFalse);
    },
  );

  testWidgets(
    'Wind-Down eases the World in over time and Wake Up eases it back out',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
      );
      final nightSky = game.camera.backdrop.children
          .whereType<NightSkyComponent>()
          .single;
      expect(game.fade.nightness, equals(0));

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      await _pumpSeconds(tester, 1.25);
      final nightness = game.fade.nightness;
      expect(nightness, inExclusiveRange(0, 1));
      expect(nightSky.opacity!(), equals(nightness));
      for (final layer
          in game.camera.backdrop.children
              .whereType<FireStationParallaxLayer>()) {
        expect(layer.nightness(), equals(nightness));
      }
      expect(
        game.world.children
            .whereType<FireStationRoadComponent>()
            .single
            .nightness(),
        equals(nightness),
      );
      expect(
        game.world.children
            .whereType<FireStationBuildingComponent>()
            .single
            .nightness(),
        equals(nightness),
      );
      expect(
        game.world.children
            .whereType<StationHydrantComponent>()
            .single
            .nightness(),
        equals(nightness),
      );
      for (final layer
          in game.world.children.whereType<AmbientSwayComponent>()) {
        expect(layer.nightness(), equals(nightness));
      }

      await _pumpSeconds(tester, 3);
      expect(game.fade.nightness, equals(1));

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('Wake Up'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      await _pumpSeconds(tester, 3);
      expect(game.fade.nightness, equals(0));
    },
  );

  testWidgets(
    'a Fire Station opened during Wind-Down is fully night once open',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        PlayboxApp(
          audio: _FakeAudioPort(),
          clock: clock,
          settings: InMemorySettingsStore(),
        ),
      );
      await tester.pump();

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      final game = await _openFireStation(tester);

      expect(game.controller.isSleeping, isTrue);
      expect(game.fade.nightness, equals(1));
    },
  );

  testWidgets(
    'tapping empty space splashes with waterSpray, and a Fire Truck tap honks',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      audio.played.clear();

      await tester.tapAt(fireStationEmptySky);
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played.length, equals(1));
      expect(audio.played.first.cue, equals(SoundCue.waterSpray));
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );

      audio.played.clear();
      await tester.tapAt(game.controller.truckPosition);
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played.last.cue, equals(SoundCue.fireTruckHorn));
      expect(audio.played.last.intensity, equals(SoundIntensity.standard));
    },
  );

  testWidgets(
    'Quiet Mode keeps the Fire Truck horn and waterSpray audio on tap',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));

      await tester.pumpWidget(
        PlayboxApp(
          audio: audio,
          clock: clock,
          settings: InMemorySettingsStore(),
        ),
      );
      await tester.pump();

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      expect(find.text('Parent Corner'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('quietModeSwitch')));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));
      // The siren stays silent in Quiet Mode; only the softened greeting plays.
      expect(audio.played, hasLength(1));
      expect(
        audio.played.single.cue,
        equals(SoundCue.voiceGreetingFireStation),
      );
      expect(
        audio.played.single.intensity,
        equals(SoundIntensity.spokenPrompt),
      );
      expect(audio.played.single.volume, lessThanOrEqualTo(0.5));

      final game = tester
          .widget<GameWidget<FireStationGame>>(
            find.byType(GameWidget<FireStationGame>),
          )
          .game!;
      expect(game.controller.isQuietMode, isTrue);

      await tester.tapAt(game.controller.truckPosition);
      await tester.pump(const Duration(milliseconds: 50));

      expect(audio.played.last.cue, equals(SoundCue.fireTruckHorn));

      audio.played.clear();
      await tester.tapAt(fireStationEmptySky);
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played.single.cue, equals(SoundCue.waterSpray));
    },
  );

  testWidgets(
    'holding a finger still keeps the stream visible until the finger lifts, then it stops shortly after',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      const emptyGround = fireStationEmptyGrass;

      final finger = await tester.startGesture(emptyGround);
      await _pumpSeconds(tester, 1);

      expect(game.isStreamVisible, isTrue);
      expect(game.streamTarget, equals(emptyGround));

      await finger.up();
      await _pumpSeconds(tester, 0.5);

      expect(game.isStreamVisible, isFalse);
    },
  );

  testWidgets('a quick tap on empty space sprays a short burst of stream', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterFireStation(tester, audio: audio, clock: clock);
    audio.played.clear();
    const emptyGround = fireStationEmptyGrass;

    await tester.tapAt(emptyGround);
    await tester.pump(const Duration(milliseconds: 50));

    expect(audio.played.single.cue, equals(SoundCue.waterSpray));
    expect(game.isStreamVisible, isTrue);
    expect(game.streamTarget, equals(emptyGround));

    await _pumpSeconds(tester, 0.5);
    expect(game.isStreamVisible, isFalse);
  });

  testWidgets(
    'dragging bends the single stream to follow the finger with no new burst on every move',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      int particleCount() =>
          game.world.children.whereType<ParticleSystemComponent>().length;

      final finger = await tester.startGesture(fireStationEmptyGrass);
      await tester.pump(const Duration(milliseconds: 20));
      final particlesAfterDown = particleCount();

      const sweep = [Offset(1200, 670), Offset(1150, 690), Offset(1300, 660)];
      for (final point in sweep) {
        await finger.moveTo(point);
        await tester.pump(const Duration(milliseconds: 50));
        expect(game.isStreamVisible, isTrue);
        expect(game.streamTarget, equals(point));
      }

      expect(particleCount(), lessThanOrEqualTo(particlesAfterDown));
      await finger.up();
      await tester.pump(const Duration(milliseconds: 20));
    },
  );

  testWidgets(
    'a drag that starts on the Fire Truck sprays once it moves past the drag threshold',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      audio.played.clear();

      final finger = await tester.startGesture(game.controller.truckPosition);
      await tester.pump(const Duration(milliseconds: 20));
      await finger.moveBy(const Offset(8, 0));
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.isStreamVisible, isFalse);
      expect(audio.played.where((e) => e.cue == SoundCue.waterSpray), isEmpty);

      await finger.moveBy(const Offset(32, 0));
      await tester.pump(const Duration(milliseconds: 20));

      final stillOnTruck = game.controller.truckPosition + const Offset(40, 0);
      expect(game.controller.isTruckHit(stillOnTruck), isTrue);
      expect(game.isStreamVisible, isTrue);
      expect(game.streamTarget, equals(stillOnTruck));
      expect(audio.played.last.cue, equals(SoundCue.waterSpray));

      await finger.moveTo(fireStationEmptySky);
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.streamTarget, equals(fireStationEmptySky));

      await finger.up();
      await tester.pump(const Duration(milliseconds: 20));
    },
  );

  testWidgets('tapping a cloud puffs it at once, with no water', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterFireStation(tester, audio: audio, clock: clock);
    audio.played.clear();
    int particleCount() =>
        game.world.children.whereType<ParticleSystemComponent>().length;
    final particlesBefore = particleCount();
    final cloud = game.controller.hotspots.firstWhere(
      (hotspot) => hotspot.kind == StationHotspotKind.cloud,
    );

    await tester.tapAt(cloud.position);
    await tester.pump(const Duration(milliseconds: 20));

    expect(audio.played.single.cue, equals(SoundCue.cloudPuff));
    expect(audio.played.single.intensity, equals(SoundIntensity.standard));
    expect(particleCount(), greaterThan(particlesBefore));
    expect(game.isStreamVisible, isFalse);
  });

  testWidgets(
    'tapping the hydrant bounces it and splashes a fountain, with no water',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      await _settleRiveSwap(tester, game);
      audio.played.clear();
      int particleCount() =>
          game.world.children.whereType<ParticleSystemComponent>().length;
      final particlesBefore = particleCount();
      final hydrant = game.world.children
          .whereType<StationHydrantComponent>()
          .single;

      await tester.tapAt(hydrant.hotspot.position);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));

      expect(audio.played.single.cue, equals(SoundCue.hydrantSplash));
      expect(hydrant.children.whereType<ScaleEffect>(), isNotEmpty);
      expect(particleCount(), greaterThan(particlesBefore));
      expect(game.isStreamVisible, isFalse);
    },
  );

  testWidgets(
    'a tap on the station dog wags it and a tap on the bell swings it',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      audio.played.clear();
      final dog = game.world.children.whereType<StationDogComponent>().single;
      final bell = game.world.children.whereType<StationBellComponent>().single;

      await tester.tapAt(_onScreen(game, dog.hotspot.position));
      await tester.tapAt(_onScreen(game, bell.hotspot.position));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));

      expect(
        audio.played.map((e) => e.cue),
        equals([SoundCue.dogBark, SoundCue.stationBellTap]),
      );
      expect(dog.isWagging, isTrue);
      expect(bell.children.whereType<RotateEffect>(), isNotEmpty);
      expect(game.isStreamVisible, isFalse);

      await _pumpSeconds(tester, 2);
      expect(dog.isWagging, isFalse);
      expect(bell.angle, closeTo(0, 0.001));
    },
  );

  testWidgets(
    'a tap on the bay door rolls its slats down over the doorway, and another rolls them up',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      final door = game.world.children.whereType<BayDoorComponent>().single;
      final target = _onScreen(game, fireStationBayDoorTarget.center);
      expect(door.closedFraction, equals(0));

      await tester.tapAt(target);
      await _playFor(tester, clock, const Duration(seconds: 2));
      expect(game.controller.isBayDoorOpen, isFalse);
      expect(door.closedFraction, equals(1));

      await tester.tapAt(target);
      await _playFor(tester, clock, const Duration(milliseconds: 300));
      expect(door.closedFraction, inExclusiveRange(0, 1));
      await _playFor(tester, clock, const Duration(seconds: 2));
      expect(door.closedFraction, equals(0));
    },
  );

  testWidgets(
    'a touch that starts on a Hotspot and moves past the drag threshold cancels its reaction and sprays',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      final starts = [
        for (final kind in StationHotspotKind.values)
          game.controller.hotspots.firstWhere(
            (hotspot) => hotspot.kind == kind,
          ),
      ];

      for (final hotspot in starts) {
        audio.played.clear();
        final finger = await tester.startGesture(hotspot.position);
        await tester.pump(const Duration(milliseconds: 20));
        expect(hotspot.isReacting, isTrue, reason: hotspot.kind.name);
        expect(game.isStreamVisible, isFalse, reason: hotspot.kind.name);

        await finger.moveBy(const Offset(0, 30));
        await tester.pump(const Duration(milliseconds: 20));

        expect(hotspot.isReacting, isFalse, reason: hotspot.kind.name);
        expect(game.isStreamVisible, isTrue, reason: hotspot.kind.name);
        expect(audio.played.last.cue, equals(SoundCue.waterSpray));

        await finger.up();
        await _pumpSeconds(tester, 0.5);
      }
    },
  );

  testWidgets('the Fire Truck is drawn at its bigger size', (tester) async {
    final game = await _enterFireStation(
      tester,
      audio: _FakeAudioPort(),
      clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
    );
    await _settleRiveSwap(tester, game);

    expect(game.truckSlot.size.x, greaterThanOrEqualTo(260 * 1.5));
    expect(game.truckSlot.size.y, greaterThanOrEqualTo(154 * 1.5));
    expect(game.truckSlot.fallback.size, equals(game.truckSlot.size));
  });

  testWidgets(
    'a resting palm elsewhere on the canvas does not block a second finger spraying, and 0.8s Home hold exits cleanly',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);

      final palm = await tester.startGesture(fireStationEmptySky);
      await tester.pump(const Duration(milliseconds: 20));
      await palm.moveBy(const Offset(10, 6));
      await tester.pump(const Duration(milliseconds: 20));

      final finger = await tester.startGesture(fireStationEmptyGrass);
      await tester.pump(const Duration(milliseconds: 20));
      expect(game.streamTarget, equals(fireStationEmptyGrass));
      await finger.moveBy(const Offset(-40, 0));
      await tester.pump(const Duration(milliseconds: 20));
      expect(
        game.streamTarget,
        equals(fireStationEmptyGrass + const Offset(-40, 0)),
      );
      await finger.up();
      await palm.up();
      await tester.pump(const Duration(milliseconds: 20));

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      expect(find.byType(FireStationStage), findsNothing);
      expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
    },
  );

  testWidgets(
    'Wind-Down dims the sky and plays alternating yawns/chimes with Zzz, and Wake Up wakes the World',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      audio.played.clear();

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(game.controller.isSleeping, isTrue);
      expect(game.backgroundColor(), equals(FireStationGame.nightSkyColor));

      await tester.tapAt(const Offset(683, 512));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(game.controller.truckPosition);
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        audio.played.map((e) => e.cue),
        equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
      );
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('Wake Up'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(game.controller.isSleeping, isFalse);
    },
  );

  testWidgets(
    'compact landscape viewport converts coordinates cleanly so tapping a cloud reaches it without overflow',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(
        tester,
        audio: audio,
        clock: clock,
        surfaceSize: const Size(667, 375),
      );

      expect(tester.takeException(), isNull);
      final cloud = game.controller.hotspots.first;
      final screenPoint = game.camera.localToGlobal(
        Vector2(cloud.position.dx, cloud.position.dy),
      );
      await tester.tapAt(Offset(screenPoint.x, screenPoint.y));
      await tester.pump(const Duration(milliseconds: 50));

      expect(cloud.isReacting, isTrue);
    },
  );

  testWidgets(
    'the Rive fire truck slot receives every truck property from the controller',
    (tester) async {
      final rive = FakeRiveActorPort();
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
        riveActors: rive,
      );
      await _settleRiveSwap(tester, game);

      expect(rive.bindings, hasLength(1));
      expect(game.truckSlot.isShowingRive, isTrue);
      expect(
        rive.bindings.single.calls,
        containsAllInOrder([
          'bool:isSleeping:false',
          'bool:isSirenOn:false',
          'bool:isDriving:false',
          'bool:facingRight:true',
          'number:ladderLift:0.0',
          'number:dirt:0.0',
          'string:rider:none',
          'apply',
        ]),
      );
    },
  );

  testWidgets('the Rive fire truck falls asleep with Wind-Down', (
    tester,
  ) async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final rive = FakeRiveActorPort();
    final game = await _enterFireStation(
      tester,
      audio: _FakeAudioPort(),
      clock: clock,
      riveActors: rive,
    );
    await _settleRiveSwap(tester, game);
    final calls = rive.bindings.single.calls;

    final gateHold = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Parent Gate')),
    );
    await tester.pump();
    clock.advance(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 16));
    await gateHold.up();
    await tester.pump();

    calls.clear();
    await tester.tap(find.text('Sleep Now'));
    expect(game.controller.isSleeping, isTrue);
    await tester.pump();

    expect(calls, equals(['bool:isSleeping:true']));
  });

  testWidgets(
    'a tap on the parked Rive fire truck fires honk once and plays the horn',
    (tester) async {
      final audio = _FakeAudioPort();
      final rive = FakeRiveActorPort();
      final game = await _enterFireStation(
        tester,
        audio: audio,
        clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
        riveActors: rive,
      );
      await _settleRiveSwap(tester, game);
      final calls = rive.bindings.single.calls;
      audio.played.clear();

      await tester.tapAt(game.controller.truckPosition);
      await tester.pump(const Duration(milliseconds: 50));

      expect(calls.where((call) => call == 'fire:honk'), hasLength(1));
      expect(audio.played.single.cue, equals(SoundCue.fireTruckHorn));
      expect(game.truckSlot.children.whereType<ScaleEffect>(), isEmpty);
    },
  );

  testWidgets(
    'leaving and re-entering Fire Station disposes and reloads the Rive truck',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final rive = FakeRiveActorPort();
      final game = await _enterFireStation(
        tester,
        audio: audio,
        clock: clock,
        riveActors: rive,
      );
      await _settleRiveSwap(tester, game);
      expect(rive.bindings, hasLength(1));
      expect(rive.bindings.first.disposeCount, equals(0));

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      expect(find.byType(FireStationStage), findsNothing);
      expect(rive.bindings.first.disposeCount, equals(1));

      final reentered = await _openFireStation(tester);
      await _settleRiveSwap(tester, reentered);
      expect(rive.bindings, hasLength(2));
      expect(rive.bindings.last.disposeCount, equals(0));
      expect(reentered.truckSlot.isShowingRive, isTrue);
    },
  );

  testWidgets(
    'the Rive bear cub slot receives pose and isSleeping and stands where the controller puts it',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final rive = FakeRiveActorPort();
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
        riveActors: rive,
      );
      final controller = game.controller;
      await _settleRiveSwap(tester, game);
      expect(game.rescueeSlot, isNull);

      await _playFor(tester, clock, const Duration(seconds: 10));
      await tester.tapAt(_onScreen(game, controller.truckPosition));
      await tester.pump(const Duration(milliseconds: 20));
      await _playTappingRoadStops(
        tester,
        game,
        clock,
        const Duration(seconds: 8),
      );
      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
      await _settleRiveSwap(tester, game);

      final slot = game.rescueeSlot!;
      expect(slot.contract, equals(RiveActorContracts.bearCub));
      expect(slot.isShowingRive, isTrue);
      expect(slot.isVisible, isTrue);
      expect(
        Offset(slot.position.x, slot.position.y),
        equals(controller.rescuee!.position),
      );
      final calls = rive.bindings
          .singleWhere(
            (binding) => binding.contract == RiveActorContracts.bearCub,
          )
          .calls;
      expect(
        calls,
        containsAllInOrder([
          'bool:isSleeping:false',
          'string:pose:waiting',
          'apply',
        ]),
      );

      final gateHold = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Parent Gate')),
      );
      await tester.pump();
      clock.advance(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 16));
      await gateHold.up();
      await tester.pump();

      calls.clear();
      await tester.tap(find.text('Sleep Now'));
      expect(controller.isSleeping, isTrue);
      await tester.pump();
      expect(
        calls,
        containsAll(['bool:isSleeping:true', 'string:pose:sleeping']),
      );
    },
  );

  testWidgets(
    'at the cat tree, real taps on the ladder reach the controller, the truck slot gets ladderLift, the kitten slot gets its pose, and rider kitten rides home',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final rive = FakeRiveActorPort();
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
        riveActors: rive,
        firstSite: RescueSiteKind.catTree,
      );
      final controller = game.controller;
      await _settleRiveSwap(tester, game);
      final truck = rive.bindings
          .singleWhere(
            (binding) => binding.contract == RiveActorContracts.fireTruck,
          )
          .calls;
      final house = game.world.children
          .whereType<RescueHouseComponent>()
          .single;
      final tree = game.world.children.whereType<CatTreeComponent>().single;

      await _playFor(tester, clock, const Duration(seconds: 10));
      expect(controller.activeSite, equals(RescueSiteKind.catTree));
      expect(game.needBubble.bubble()!.site, equals(RescueSiteKind.catTree));
      await tester.tapAt(_onScreen(game, controller.truckPosition));
      await tester.pump(const Duration(milliseconds: 20));
      await _playTappingRoadStops(
        tester,
        game,
        clock,
        const Duration(seconds: 8),
      );
      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
      await _settleRiveSwap(tester, game);
      expect(tree.isVisible, isTrue);
      expect(house.isVisible, isFalse);
      expect(
        game.camera.visibleWorldRect.contains(
          FireStationController.catTreeBranchRect.center,
        ),
        isTrue,
      );

      final kitten = game.rescueeSlot!;
      expect(kitten.contract, equals(RiveActorContracts.kitten));
      expect(kitten.isVisible, isTrue);
      expect(
        Offset(kitten.position.x, kitten.position.y),
        equals(controller.rescuee!.position),
      );
      expect(
        rive.bindings
            .singleWhere(
              (binding) => binding.contract == RiveActorContracts.kitten,
            )
            .calls,
        containsAllInOrder(['string:pose:waiting', 'apply']),
      );

      final ladder = _onScreen(game, controller.ladderHitRect.center);
      await tester.tapAt(ladder);
      await tester.pump(const Duration(milliseconds: 20));
      expect(controller.ladderLift, greaterThan(0));
      expect(game.isStreamVisible, isFalse);
      expect(truck, contains('number:ladderLift:${controller.ladderLift}'));

      await tester.tapAt(ladder);
      await tester.tapAt(ladder);
      await tester.pump(const Duration(milliseconds: 20));
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      expect(truck, contains('number:ladderLift:1.0'));

      await _playFor(
        tester,
        clock,
        FireStationController.kittenClimbDownDuration +
            FireStationController.rescueeCheerDuration,
      );
      expect(controller.truckRider, equals(TruckRider.kitten));
      expect(truck, contains('string:rider:kitten'));
      expect(kitten.isVisible, isFalse);
    },
  );

  testWidgets(
    'the station alarm light flashes over the station while the alarm rings, and is dark otherwise',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
      );
      final light = game.world.children
          .whereType<StationAlarmLightComponent>()
          .single;
      final station = game.world.children
          .whereType<FireStationBuildingComponent>()
          .single;
      final children = game.world.children.toList();
      expect(children.indexOf(light), greaterThan(children.indexOf(station)));
      expect(
        FireStationController.stationRect.contains(
          Offset(light.position.x, light.position.y),
        ),
        isTrue,
      );
      expect(light.isLit, isFalse);

      await _playFor(tester, clock, const Duration(seconds: 10));
      expect(game.controller.isAlarmLightOn, isTrue);
      final seen = <bool>{};
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        seen.add(light.isLit);
      }
      expect(seen, equals({true, false}));

      await tester.tapAt(_onScreen(game, game.controller.truckPosition));
      await tester.pump(const Duration(milliseconds: 100));
      expect(light.isLit, isFalse);
    },
  );

  testWidgets(
    'at Night the station dog shows a Zzz, and the flames and the need bubble dim with the scene',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
      );
      final controller = game.controller;
      final dog = game.world.children.whereType<StationDogComponent>().single;
      await _playFor(tester, clock, const Duration(seconds: 10));
      await tester.tapAt(_onScreen(game, controller.truckPosition));
      await _playTappingRoadStops(
        tester,
        game,
        clock,
        const Duration(seconds: 8),
      );
      expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
      expect(dog.isShowingZzz, isFalse);

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();
      await _pumpSeconds(tester, 1.25);

      final nightness = game.fade.nightness;
      expect(nightness, inExclusiveRange(0, 1));
      expect(dog.isShowingZzz, isTrue);
      expect(dog.nightness(), equals(nightness));
      expect(game.needBubble.nightness(), equals(nightness));
      final flames = game.world.children.whereType<HouseFlameComponent>();
      expect(flames, hasLength(3));
      for (final flame in flames) {
        expect(flame.nightness(), equals(nightness));
      }
    },
  );

  testWidgets(
    'in Quiet Mode the parking celebration floats fewer, fainter stars',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
        settings: InMemorySettingsStore()
          ..setBool(ParentSettingsKeys.quietMode, true),
      );
      final controller = game.controller;
      await _playFor(tester, clock, const Duration(seconds: 10));
      await tester.tapAt(_onScreen(game, controller.truckPosition));
      await _playTappingRoadStops(
        tester,
        game,
        clock,
        const Duration(seconds: 8),
      );
      for (final flame in controller.houseFlames.toList()) {
        final finger = await tester.startGesture(
          _onScreen(game, flame.position),
        );
        await _playFor(tester, clock, const Duration(milliseconds: 1600));
        await finger.up();
        await tester.pump();
      }
      await _playFor(tester, clock, FireStationController.rescueeCheerDuration);
      expect(controller.isTruckDriving, isTrue);

      await tester.tapAt(const Offset(683, 200));
      await tester.pump(const Duration(milliseconds: 20));

      final stars = game.world.children
          .whereType<FloatingStarParticles>()
          .single;
      expect(stars.opacity, equals(quietModeCelebrationOpacity));
      expect(
        (stars.particle! as ComposedParticle).children.length,
        lessThan(9),
      );
    },
  );
}
