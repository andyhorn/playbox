import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flame/components.dart' show ParticleSystemComponent, Vector2;
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_station_town.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';
import 'package:playbox/flame/fire_station_game.dart';
import 'package:playbox/flame/fire_station_town_components.dart';
import 'package:playbox/flame/fire_station_town_scenery.dart';
import 'package:playbox/flame/hotspot_component.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/world_stage_primitives.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/fire_station_stage.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/worlds/world_assets.dart';

import '../helpers/fake_rive_actor_port.dart';
import '../helpers/fire_station_points.dart';
import '../helpers/home_button.dart';
import '../helpers/raster.dart';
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

Future<FireStationGame> _enterFireStation(
  WidgetTester tester, {
  required _FakeAudioPort audio,
  required _FakeClock clock,
  SettingsStore? settings,
  RiveActorPort riveActors = const NoRiveActorPort(),
  Size surfaceSize = const Size(1366, 1024),
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    PlayboxApp(
      audio: audio,
      clock: clock,
      settings: settings ?? InMemorySettingsStore(),
      riveActors: riveActors,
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
    'entering Fire Station shows simplified stage with backdrop, Fire Truck, 2 fires, bundled sprites, and zero v1 sandbox clutter',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));

      final game = await _enterFireStation(tester, audio: audio, clock: clock);

      expect(find.byType(FireStationStage), findsOneWidget);
      expect(find.byType(GameWidget<FireStationGame>), findsOneWidget);
      expect(find.byType(HomeButton), findsOneWidget);

      expect(
        game.world.children.whereType<FireStationBackdrop>(),
        hasLength(1),
      );
      expect(
        game.world.children.whereType<RiveActorSlot<FireTruckComponent>>(),
        hasLength(1),
      );
      expect(game.world.children.whereType<FireSlotComponent>(), hasLength(6));
      expect(game.controller.activeFires, hasLength(2));

      await tester.runAsync(() => game.preloadSprites());
      await tester.pump();

      final truck = game.truckSlot.fallback;
      expect(truck.hasSprite, isTrue);
      final swayLayers = game.world.children.whereType<AmbientSwayComponent>();
      expect(swayLayers, hasLength(5));
      for (final layer in swayLayers) {
        expect(layer.hasSprite, isTrue, reason: layer.imageFile);
      }
      for (final slot in game.world.children.whereType<FireSlotComponent>()) {
        expect(slot.hasSprite, isTrue);
      }
      for (final car in game.world.children.whereType<TownCarComponent>()) {
        expect(car.hasSprite, isTrue);
      }
      for (final person
          in game.world.children.whereType<TownPersonComponent>()) {
        expect(person.hasSprite, isTrue);
      }
    },
  );

  testWidgets(
    'World layers stack backdrop, town scenery, sway layers, night sky, atmosphere, fires, people and cars, truck, then water arc',
    (tester) async {
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
      );
      await _settleRiveSwap(tester, game);

      final layers = game.world.children.toList();
      int indexOfType<T>() => layers.indexWhere((layer) => layer is T);
      final backdrop = indexOfType<FireStationBackdrop>();
      final firstSway = indexOfType<AmbientSwayComponent>();
      final lastSway = layers.lastIndexWhere((l) => l is AmbientSwayComponent);
      final nightSky = indexOfType<NightSkyComponent>();
      final atmosphere = indexOfType<SleepAtmosphereComponent>();
      final firstFire = indexOfType<FireSlotComponent>();
      final lastFire = layers.lastIndexWhere((l) => l is FireSlotComponent);
      final truck = indexOfType<RiveActorSlot<FireTruckComponent>>();

      final scenery = indexOfType<FireStationTownScenery>();
      expect(backdrop, equals(0));
      expect(scenery, equals(backdrop + 1));
      expect(firstSway, equals(scenery + 1));
      expect(lastSway, equals(firstSway + 4));
      expect(
        [
          for (final layer in layers.whereType<AmbientSwayComponent>())
            layer.imageFile,
        ],
        equals([...WorldAssets.fireStationClouds, WorldAssets.fireStationTree]),
      );
      expect(nightSky, equals(lastSway + 1));
      expect(atmosphere, equals(nightSky + 1));
      expect(firstFire, equals(atmosphere + 1));
      expect(
        lastFire,
        equals(firstFire + game.controller.fireSlots.length - 1),
      );
      final townCount = game.controller.townHotspots
          .where((hotspot) => hotspot.kind != TownHotspotKind.cloud)
          .length;
      final firstTown = indexOfType<HotspotComponent<TownHotspotKind>>();
      final lastTown = layers.lastIndexWhere(
        (l) => l is HotspotComponent<TownHotspotKind>,
      );
      expect(firstTown, equals(lastFire + 1));
      expect(lastTown, equals(firstTown + townCount - 1));
      expect(truck, equals(lastTown + 1));
      expect(layers, hasLength(truck + 2));
    },
  );

  testWidgets(
    'night stars and moon sit entirely inside the open sky of the backdrop',
    (tester) async {
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
      );
      final nightSky = game.world.children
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
      final nightSky = game.world.children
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
      expect(game.fade.nightness, inExclusiveRange(0, 1));
      expect(nightSky.opacity!(), equals(game.fade.nightness));
      final backdrop = game.world.children
          .whereType<FireStationBackdrop>()
          .single;
      expect(backdrop.nightness(), equals(game.fade.nightness));
      for (final layer
          in game.world.children.whereType<AmbientSwayComponent>()) {
        expect(layer.nightness(), equals(game.fade.nightness));
      }
      final scenery = game.world.children
          .whereType<FireStationTownScenery>()
          .single;
      expect(scenery.nightness(), equals(game.fade.nightness));
      for (final car in game.world.children.whereType<TownCarComponent>()) {
        expect(car.nightness(), equals(game.fade.nightness));
      }
      for (final person
          in game.world.children.whereType<TownPersonComponent>()) {
        expect(person.nightness(), equals(game.fade.nightness));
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
    'tapping fire extinguishes with particles and waterSpray, empty space splashes, and Fire Truck tap bounces with siren',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      audio.played.clear();

      final fire = game.controller.activeFires.first;
      await tester.tapAt(fire.position + const Offset(100, 0));
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isSlotActive(fire.slotIndex), isFalse);
      expect(game.controller.waveExtinguishedCount, equals(1));
      expect(audio.played.last.cue, equals(SoundCue.waterSpray));
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );

      audio.played.clear();
      await tester.tapAt(fireStationEmptySky);
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played.length, equals(1));
      expect(audio.played.first.cue, equals(SoundCue.waterSpray));

      audio.played.clear();
      await tester.tapAt(game.controller.truckPosition);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isTruckReacting, isTrue);
      expect(audio.played.last.cue, equals(SoundCue.fireTruckSiren));
      expect(audio.played.last.intensity, equals(SoundIntensity.loudAlert));
      final truck = game.truckSlot.fallback;
      expect(truck.children.whereType<ScaleEffect>(), isNotEmpty);
    },
  );

  testWidgets(
    'Quiet Mode mutes Fire Truck siren on tap while keeping bounce feedback and waterSpray audio',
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

      expect(game.controller.isTruckReacting, isTrue);
      final truck = game.truckSlot.fallback;
      expect(truck.children.whereType<ScaleEffect>(), isNotEmpty);
      expect(
        audio.played.where((e) => e.cue == SoundCue.fireTruckSiren),
        isEmpty,
      );

      final fire = game.controller.activeFires.first;
      await tester.tapAt(fire.position);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isSlotActive(fire.slotIndex), isFalse);
      expect(audio.played.last.cue, equals(SoundCue.waterSpray));

      audio.played.clear();
      await tester.tapAt(fireStationEmptySky);
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played.single.cue, equals(SoundCue.waterSpray));
    },
  );

  testWidgets(
    'dragging sweeps fires continuously with rate-limited audio and 5th extinguish runs wave celebration',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      audio.played.clear();

      final initialFires = game.controller.activeFires.toList();
      final drag = await tester.startGesture(const Offset(600, 220));
      await tester.pump(const Duration(milliseconds: 20));
      clock.advance(const Duration(milliseconds: 100));
      await drag.moveTo(initialFires[0].position);
      await tester.pump(const Duration(milliseconds: 20));
      clock.advance(const Duration(milliseconds: 260));
      await drag.moveTo(initialFires[1].position);
      await tester.pump(const Duration(milliseconds: 20));
      await drag.up();
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.controller.isSlotActive(initialFires[0].slotIndex), isFalse);
      expect(game.controller.isSlotActive(initialFires[1].slotIndex), isFalse);
      expect(
        audio.played.where((e) => e.cue == SoundCue.waterSpray).length,
        equals(2),
      );

      while (game.controller.waveExtinguishedCount < 5) {
        if (game.controller.activeFires.isEmpty) {
          clock.advance(const Duration(seconds: 1));
          await tester.pump(const Duration(milliseconds: 50));
        }
        final nextFire = game.controller.activeFires.first;
        await tester.tapAt(nextFire.position);
        await tester.pump(const Duration(milliseconds: 50));
        if (!game.controller.isCelebrating) {
          clock.advance(const Duration(seconds: 1));
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      expect(game.controller.isCelebrating, isTrue);
      expect(game.controller.activeFires, isEmpty);
      expect(
        game.world.children.whereType<FloatingStarParticles>(),
        hasLength(3),
      );

      clock.advance(const Duration(milliseconds: 1300));
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isCelebrating, isFalse);
      expect(game.controller.waveExtinguishedCount, equals(0));
      expect(game.controller.activeFires, hasLength(2));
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

      final fire = game.controller.activeFires.first;
      await finger.moveTo(fire.position);
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.streamTarget, equals(fire.position));
      expect(game.controller.isSlotActive(fire.slotIndex), isFalse);
      expect(audio.played.last.cue, equals(SoundCue.waterSpray));

      await finger.up();
      await tester.pump(const Duration(milliseconds: 20));
    },
  );

  testWidgets('tapping a car beeps and bounces it at once, with no water', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterFireStation(tester, audio: audio, clock: clock);
    await _settleRiveSwap(tester, game);
    audio.played.clear();
    final car = game.world.children.whereType<TownCarComponent>().first;

    await tester.tapAt(car.hotspot.position);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 20));

    expect(audio.played.single.cue, equals(SoundCue.trafficConeBeep));
    expect(audio.played.single.intensity, equals(SoundIntensity.standard));
    expect(car.children.whereType<ScaleEffect>(), isNotEmpty);
    expect(game.isStreamVisible, isFalse);
  });

  testWidgets('tapping a person makes them wave at once, with no water', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterFireStation(tester, audio: audio, clock: clock);
    audio.played.clear();
    final person = game.world.children.whereType<TownPersonComponent>().first;
    expect(person.waveAngle, equals(0));

    await tester.tapAt(person.hotspot.position);
    await tester.pump(const Duration(milliseconds: 20));

    expect(person.waveAngle, isNot(equals(0)));
    expect(audio.played.where((e) => e.cue == SoundCue.waterSpray), isEmpty);
    expect(game.isStreamVisible, isFalse);

    clock.advance(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 20));
    expect(person.waveAngle, equals(0));
  });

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
    final cloud = game.controller.townHotspots.firstWhere(
      (hotspot) => hotspot.kind == TownHotspotKind.cloud,
    );

    await tester.tapAt(cloud.position);
    await tester.pump(const Duration(milliseconds: 20));

    expect(audio.played.single.cue, equals(SoundCue.cloudPuff));
    expect(audio.played.single.intensity, equals(SoundIntensity.standard));
    expect(particleCount(), greaterThan(particlesBefore));
    expect(game.isStreamVisible, isFalse);
  });

  testWidgets(
    'a touch that starts on a car, person or cloud and moves past the drag threshold cancels its reaction and sprays',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      final starts = [
        for (final kind in TownHotspotKind.values)
          game.controller.townHotspots.firstWhere(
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

  testWidgets(
    'the town shows a street with buildings, walking people and cars that drive with the clock',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);

      expect(
        game.world.children.whereType<FireStationTownScenery>(),
        hasLength(1),
      );
      expect(fireStationBuildings.length, inInclusiveRange(2, 3));
      final people = game.world.children.whereType<TownPersonComponent>();
      final cars = game.world.children.whereType<TownCarComponent>();
      expect(people, isNotEmpty);
      expect(cars, isNotEmpty);

      final carStarts = [for (final car in cars) car.position.clone()];
      final personStarts = [for (final p in people) p.position.clone()];
      for (var i = 0; i < 10; i++) {
        clock.advance(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
      }

      for (final (i, car) in cars.indexed) {
        expect(car.position, isNot(equals(carStarts[i])));
        expect(car.position.x, equals(car.hotspot.position.dx));
      }
      for (final (i, person) in people.indexed) {
        expect(person.position, isNot(equals(personStarts[i])));
      }
    },
  );

  testWidgets(
    'a car slows to a stop near the Fire Truck, waits, then drives on past it',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(
        tester,
        audio: _FakeAudioPort(),
        clock: clock,
      );
      final truck = game.controller.truckHitRect;
      final car = game.world.children.whereType<TownCarComponent>().firstWhere(
        (car) => car.position.x < truck.left,
      );

      final xs = <double>[];
      for (var i = 0; i < 250; i++) {
        clock.advance(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
        xs.add(car.position.x);
      }

      const heldSteps = 10;
      final stoppedAt = [
        for (var i = heldSteps; i < xs.length; i++)
          if (xs[i] == xs[i - heldSteps]) i,
      ];
      expect(stoppedAt, isNotEmpty, reason: 'the car never waited');
      final stopX = xs[stoppedAt.first];
      final carFront = stopX + car.size.x / 2;
      expect(truck.left - carFront, inInclusiveRange(0, 120));
      expect(
        xs.sublist(stoppedAt.first).any((x) => x > truck.right),
        isTrue,
        reason: 'the car never drove on past the Fire Truck',
      );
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
    'never more than two ground fires burn at once across extinguish and replacement cycles',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);

      expect(game.controller.activeFires, hasLength(2));
      for (var i = 0; i < 4; i++) {
        await tester.tapAt(game.controller.activeFires.first.position);
        await tester.pump(const Duration(milliseconds: 50));
        expect(game.controller.activeFires.length, lessThanOrEqualTo(2));
        clock.advance(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 50));
        expect(game.controller.activeFires.length, lessThanOrEqualTo(2));
      }
    },
  );

  testWidgets(
    'resting palm elsewhere on canvas does not block tapping or sweeping fires, and 0.8s Home hold exits cleanly',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);

      final palm = await tester.startGesture(fireStationEmptySky);
      await tester.pump(const Duration(milliseconds: 20));
      await palm.moveBy(const Offset(10, 6));
      await tester.pump(const Duration(milliseconds: 20));

      final fires = game.controller.activeFires.toList();
      final tapFinger = await tester.startGesture(fires[0].position);
      await tester.pump(const Duration(milliseconds: 20));
      await tapFinger.moveTo(fires[1].position);
      await tester.pump(const Duration(milliseconds: 20));
      await tapFinger.up();
      await palm.up();
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.controller.isSlotActive(fires[0].slotIndex), isFalse);
      expect(game.controller.isSlotActive(fires[1].slotIndex), isFalse);

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      expect(find.byType(FireStationStage), findsNothing);
      expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
    },
  );

  testWidgets(
    'Wind-Down hides fires, dims sky, plays alternating yawns/chimes with Zzz, and Wake Up restores fires',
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
      expect(game.controller.activeFires, isEmpty);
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
      expect(game.controller.activeFires, hasLength(2));
    },
  );

  testWidgets(
    'compact landscape viewport converts coordinates cleanly so tapping a fire extinguishes it without overflow',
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
      final fire = game.controller.activeFires.first;
      final screenPoint = game.camera.localToGlobal(
        Vector2(fire.position.dx, fire.position.dy),
      );
      await tester.tapAt(Offset(screenPoint.x, screenPoint.y));
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isSlotActive(fire.slotIndex), isFalse);
      expect(game.controller.waveExtinguishedCount, equals(1));
    },
  );

  testWidgets(
    'fire truck uses the sprite fallback when no Rive file is present',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(tester, audio: audio, clock: clock);
      await _settleRiveSwap(tester, game);

      final slot = game.truckSlot;
      expect(slot.isShowingRive, isFalse);
      expect(slot.fallback.isMounted, isTrue);
      expect(slot.fallback.hasSprite, isTrue);
      final expected = game.controller.truckPosition;
      expect(slot.fallback.absoluteCenter.x, closeTo(expected.dx, 0.01));
      expect(slot.fallback.absoluteCenter.y, closeTo(expected.dy, 0.01));
    },
  );

  testWidgets('Rive fire truck receives initial state and isReacting', (
    tester,
  ) async {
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
    final calls = rive.bindings.single.calls;
    expect(game.truckSlot.isShowingRive, isTrue);
    expect(
      calls,
      containsAllInOrder([
        'bool:isSleeping:false',
        'bool:isReacting:false',
        'apply',
      ]),
    );

    await tester.tapAt(game.controller.truckPosition);
    await tester.pump(const Duration(milliseconds: 50));
    expect(game.controller.isTruckReacting, isTrue);
    expect(calls, contains('bool:isReacting:true'));
  });

  testWidgets('Rive fire truck receives isSleeping and clears isReacting', (
    tester,
  ) async {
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
    final calls = rive.bindings.single.calls;

    final gateHold = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Parent Gate')),
    );
    await tester.pump();
    clock.advance(const Duration(milliseconds: 2400));
    await tester.pump(const Duration(milliseconds: 16));

    await tester.tapAt(game.controller.truckPosition);
    await tester.pump(const Duration(milliseconds: 50));
    expect(game.controller.isTruckReacting, isTrue);

    clock.advance(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 16));
    await gateHold.up();
    await tester.pump();
    expect(game.controller.isTruckReacting, isTrue);

    calls.clear();
    await tester.tap(find.text('Sleep Now'));
    expect(game.controller.isSleeping, isTrue);
    expect(game.controller.isTruckReacting, isFalse);
    expect(calls, isEmpty);

    await tester.pump();
    expect(
      calls,
      unorderedEquals(['bool:isSleeping:true', 'bool:isReacting:false']),
    );
  });

  testWidgets(
    'Rive fire truck bounce fires the trigger once without a Flame squash',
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
      final calls = rive.bindings.single.calls;

      await tester.tapAt(game.controller.truckPosition);
      await tester.pump(const Duration(milliseconds: 50));

      expect(calls.where((call) => call == 'fire:bounce'), hasLength(1));
      expect(game.truckSlot.children.whereType<ScaleEffect>(), isEmpty);
      expect(
        game.truckSlot.fallback.children.whereType<ScaleEffect>(),
        isEmpty,
      );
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

  testWidgets('the fallback truck, its beacon and the flames keep proportion', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterFireStation(tester, audio: audio, clock: clock);
    await _settleRiveSwap(tester, game);

    final truck = game.truckSlot.fallback;
    final truckBox = Offset.zero & game.controller.truckSize;
    final truckRect = truck.fittedSpriteRect(truckBox);
    Future<ByteData> truckPixels() async => (await tester.runAsync(
      () => rasterize(
        truck.render,
        width: truckBox.width.toInt(),
        height: truckBox.height.toInt(),
      ),
    ))!;
    final truckWidth = truckBox.width.toInt();
    final drawnTruck = litBounds(await truckPixels(), truckWidth);
    expect(truckRect.width, lessThan(truckBox.width - 20));
    expect(drawnTruck.left, greaterThanOrEqualTo(truckRect.left - 1));
    expect(drawnTruck.right, lessThanOrEqualTo(truckRect.right + 1));

    const beaconYellow = Color(0xFFFFEB3B);
    final beacon = Offset(
      truckRect.left + truckRect.width * 0.74,
      truckRect.top + truckRect.height * 0.13,
    );
    expect(
      pixelAt(await truckPixels(), truckWidth, beacon),
      isNot(equals(beaconYellow)),
    );
    await tester.tapAt(game.controller.truckPosition);
    final flashes = <Color>[];
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      flashes.add(pixelAt(await truckPixels(), truckWidth, beacon));
    }
    expect(flashes, contains(beaconYellow));

    final flames = game.world.children
        .whereType<FireSlotComponent>()
        .firstWhere((slot) => game.controller.isSlotActive(slot.slotIndex));
    final flamesWidth = flames.size.x.toInt();
    final flamesRect = flames.fittedSpriteRect(
      Rect.fromLTWH(0, 0, flames.size.x, flames.size.y),
    );
    var drawnLeft = flames.size.x;
    var drawnRight = 0.0;
    const pulseCycleSteps = 24;
    for (var i = 0; i < pulseCycleSteps; i++) {
      flames.update(0.05);
      final pixels = await tester.runAsync(
        () => rasterize(
          flames.render,
          width: flamesWidth,
          height: flames.size.y.toInt(),
        ),
      );
      const ignoresTheGlow = 200;
      final drawn = litBounds(pixels!, flamesWidth, minAlpha: ignoresTheGlow);
      drawnLeft = math.min(drawnLeft, drawn.left);
      drawnRight = math.max(drawnRight, drawn.right);
    }
    expect(drawnLeft, greaterThanOrEqualTo(flamesRect.left - 1));
    expect(drawnRight, lessThanOrEqualTo(flamesRect.right + 1));
  });
}
