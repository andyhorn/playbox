import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/config/dev_flags.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/flame/airplane_sky_game.dart';
import 'package:playbox/flame/bug_garden_game.dart';
import 'package:playbox/flame/color_sort_game.dart';
import 'package:playbox/flame/dig_site_game.dart';
import 'package:playbox/flame/fire_alarm_game.dart';
import 'package:playbox/flame/fire_alarm_truck_component.dart';
import 'package:playbox/flame/move_and_go_game.dart';
import 'package:playbox/flame/ocean_reef_game.dart';
import 'package:playbox/flame/painted_backdrop.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/shape_sorter_game.dart';
import 'package:playbox/flame/slime_lab_game.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/train_yard_game.dart';
import 'package:playbox/flame/world_stage_primitives.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/worlds/world_assets.dart';
import 'package:playbox/worlds/world_definition.dart';

import '../helpers/home_button.dart';
import '../helpers/storybook_fade.dart';

class _TestClock implements Clock {
  @override
  DateTime now() => DateTime(2026, 12, 6, 10, 0);
}

Future<Size> _imageSize(String assetPath) async {
  final data = await rootBundle.load(assetPath);
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  final frame = await codec.getNextFrame();
  final image = frame.image;
  addTearDown(image.dispose);
  return Size(image.width.toDouble(), image.height.toDouble());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every active Home Hub and stage sprite asset resolves as a valid PNG',
    () async {
      const expectedActiveAssets = [
        'assets/images/playroom_backdrop.png',
        'assets/images/paper_grain.png',
        'assets/images/home_fire_station.png',
        'assets/images/home_dig_site.png',
        'assets/images/home_airplane_sky.png',
        'assets/images/home_ocean_reef.png',
        'assets/images/home_slime_lab.png',
        'assets/images/home_train_yard.png',
        'assets/images/home_bug_garden.png',
        'assets/images/home_shape_sorter.png',
        'assets/images/home_move_and_go.png',
        'assets/images/home_color_sort.png',
        'assets/images/fire_truck.png',
        'assets/images/popup_flames.png',
        'assets/images/fire_station_pin_small.png',
        'assets/images/fire_station_pin_medium.png',
        'assets/images/fire_station_pin_big.png',
        'assets/images/fire_station_map.png',
        'assets/images/fire_station_scene_cottage.png',
        'assets/images/fire_station_scene_bakery.png',
        'assets/images/fire_station_scene_barn.png',
        'assets/images/dig_site_backdrop.png',
        'assets/images/dig_site_cloud_1.png',
        'assets/images/dump_truck.png',
        'assets/images/airplane.png',
        'assets/images/airplane_propeller.png',
        'assets/images/shape_sorter_playmat.png',
        'assets/images/color_sort_backdrop.png',
        'assets/images/color_sort_bucket_red.png',
        'assets/images/color_sort_bucket_blue.png',
        'assets/images/color_sort_bucket_yellow.png',
        'assets/images/color_sort_bucket_green.png',
        'assets/images/move_forest_backdrop.png',
        'assets/images/move_city_backdrop.png',
        'assets/images/move_forest_pine.png',
        'assets/images/move_city_shop.png',
        'assets/images/move_obstacle_boulder.png',
        'assets/images/move_obstacle_log.png',
        'assets/images/move_obstacle_branch.png',
        'assets/images/move_obstacle_log_arch.png',
        'assets/images/move_obstacle_car.png',
        'assets/images/move_obstacle_pet.png',
        'assets/images/move_obstacle_awning.png',
        'assets/images/move_obstacle_traffic_light.png',
        'assets/images/move_obstacle_person.png',
        'assets/images/airplane_sky_backdrop.png',
        'assets/images/sky_sun.png',
        'assets/images/airplane_sky_hills_far.png',
        'assets/images/airplane_sky_hills_near.png',
        'assets/images/sky_cloud_1.png',
        'assets/images/sky_cloud_2.png',
        'assets/images/sky_star.png',
        'assets/images/sky_ribbon.png',
        'assets/images/ocean_reef_backdrop.png',
        'assets/images/ocean_octopus.png',
        'assets/images/ocean_pufferfish.png',
        'assets/images/ocean_crab.png',
        'assets/images/ocean_turtle.png',
        'assets/images/ocean_shark.png',
        'assets/images/ocean_clownfish.png',
        'assets/images/ocean_whale.png',
        'assets/images/ocean_spot_kelp.png',
        'assets/images/ocean_spot_coral.png',
        'assets/images/ocean_spot_clam.png',
        'assets/images/ocean_spot_chest.png',
        'assets/images/ocean_spot_rock.png',
        'assets/images/ocean_spot_anemone.png',
        'assets/images/slime_lab_backdrop.png',
        'assets/images/slime_toy_star.png',
        'assets/images/slime_toy_duck.png',
        'assets/images/slime_toy_dino.png',
        'assets/images/slime_toy_shell.png',
        'assets/images/slime_toy_gem.png',
        'assets/images/slime_toy_eyes.png',
        'assets/images/train_yard_backdrop.png',
        'assets/images/train_engine.png',
        'assets/images/train_car.png',
        'assets/images/train_spot_tunnel.png',
        'assets/images/train_spot_station.png',
        'assets/images/train_spot_bush.png',
        'assets/images/train_spot_barn.png',
        'assets/images/train_animal_puppy.png',
        'assets/images/train_animal_bear.png',
        'assets/images/train_animal_bunny.png',
        'assets/images/train_animal_duck.png',
        'assets/images/train_animal_fox.png',
        'assets/images/bug_garden_backdrop.png',
        'assets/images/bug_ladybug.png',
        'assets/images/bug_bee.png',
        'assets/images/bug_caterpillar.png',
        'assets/images/bug_beetle.png',
        'assets/images/bug_ant.png',
        'assets/images/bug_butterfly.png',
        'assets/images/bug_spot_leaf.png',
      ];

      expect(
        WorldAssets.activeImageAssetPaths,
        unorderedEquals(expectedActiveAssets),
      );
      expect(
        WorldAssets.airplaneSkySpriteFiles,
        equals([
          WorldAssets.airplaneSprite,
          WorldAssets.airplanePropellerSprite,
          WorldAssets.skyCloud1,
          WorldAssets.skyCloud2,
          WorldAssets.skyStar,
          WorldAssets.skyRibbon,
        ]),
      );

      for (final path in WorldAssets.activeImageAssetPaths) {
        final data = await rootBundle.load(path);
        final bytes = data.buffer.asUint8List();
        expect(
          bytes.length,
          greaterThan(64),
          reason: '$path should be non-empty',
        );
        expect(
          bytes.sublist(0, 8),
          equals(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
          reason: '$path must have a valid PNG signature',
        );
      }
    },
  );

  test('v1 props still used by Count Play stay bundled', () async {
    for (final file in [
      'traffic_cone.png',
      'fire_hydrant.png',
      'tabby_cat.png',
    ]) {
      final data = await rootBundle.load('assets/images/$file');
      expect(data.lengthInBytes, greaterThan(64), reason: file);
    }
  });

  test('World backdrops match the 1366x1024 virtual stage', () async {
    for (final backdrop in [
      for (final file in WorldAssets.fireStationAlarmBackdrops)
        WorldAssets.imageAssetPath(file),
      WorldAssets.digSiteBackdropAsset,
      WorldAssets.airplaneSkyBackdropAsset,
    ]) {
      expect(
        await _imageSize(backdrop),
        equals(const Size(1366, 1024)),
        reason: backdrop,
      );
    }
  });

  test(
    'Airplane Sky hill strips are two mirrored stages wide and reach the floor',
    () async {
      const strips = {
        WorldAssets.airplaneSkyHillsFar: 304.0,
        WorldAssets.airplaneSkyHillsNear: 174.0,
      };
      for (final MapEntry(key: file, value: minHeight) in strips.entries) {
        final image = await _imageSize(WorldAssets.imageAssetPath(file));
        expect(image.width, equals(2 * 1366), reason: file);
        expect(image.height, greaterThanOrEqualTo(minHeight), reason: file);
      }
    },
  );

  test('Dig Site vehicle art matches its box proportions', () async {
    const boxes = {
      WorldAssets.dumpTruckSprite: RiveActorContracts.dumpTruck,
      WorldAssets.craneSprite: RiveActorContracts.crane,
    };
    for (final MapEntry(key: file, value: contract) in boxes.entries) {
      final image = await _imageSize(WorldAssets.imageAssetPath(file));
      final box = contract.artboardSize;
      expect(
        image.aspectRatio / box.aspectRatio,
        closeTo(1, 0.03),
        reason: file,
      );
    }
  });

  test('Airplane art matches its box proportions', () async {
    final box = RiveActorContracts.airplane.artboardSize;
    expect(AirplaneSkyController.defaultAirplaneSize, equals(box));

    final plane = await _imageSize(
      WorldAssets.imageAssetPath(WorldAssets.airplaneSprite),
    );
    final propeller = await _imageSize(
      WorldAssets.imageAssetPath(WorldAssets.airplanePropellerSprite),
    );
    expect(propeller, equals(plane));
    expect(plane.aspectRatio / box.aspectRatio, closeTo(1, 0.03));
  });

  test('Shape Sorter playmat matches the 1366x1024 virtual stage', () async {
    final data = await rootBundle.load(WorldAssets.shapeSorterPlaymatAsset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    addTearDown(frame.image.dispose);

    expect(frame.image.width, 1366);
    expect(frame.image.height, 1024);
  });

  test('Color Sort backdrop matches the 1366x1024 virtual stage', () async {
    final data = await rootBundle.load(WorldAssets.colorSortBackdropAsset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    addTearDown(frame.image.dispose);

    expect(frame.image.width, 1366);
    expect(frame.image.height, 1024);
  });

  test(
    'Move & Go forest backdrop matches the 1366x1024 virtual stage',
    () async {
      final data = await rootBundle.load(WorldAssets.moveForestBackdropAsset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      addTearDown(frame.image.dispose);

      expect(frame.image.width, 1366);
      expect(frame.image.height, 1024);
    },
  );

  testWidgets(
    'Home Hub cards render bundled 2D artwork images for all 10 destinations',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        PlayboxApp(
          audio: const SilentAudioPort(),
          clock: _TestClock(),
          settings: InMemorySettingsStore(),
          devFlags: DevFlags.allEnabled,
        ),
      );
      await tester.pump();

      expect(WorldRegistry.allWorlds, hasLength(10));
      final homeToyAssets = WorldId.values
          .map(WorldAssets.homeCardImageAsset)
          .toSet();
      final renderedAssetNames = [
        for (final image in tester.widgetList<Image>(find.byType(Image)))
          if (image.image case AssetImage(:final assetName)
              when homeToyAssets.contains(assetName))
            assetName,
      ];
      expect(renderedAssetNames, hasLength(10));
      expect(
        renderedAssetNames,
        unorderedEquals(const [
          'assets/images/home_fire_station.png',
          'assets/images/home_dig_site.png',
          'assets/images/home_airplane_sky.png',
          'assets/images/home_ocean_reef.png',
          'assets/images/home_slime_lab.png',
          'assets/images/home_train_yard.png',
          'assets/images/home_bug_garden.png',
          'assets/images/home_shape_sorter.png',
          'assets/images/home_move_and_go.png',
          'assets/images/home_color_sort.png',
        ]),
      );
    },
  );

  testWidgets(
    'Fire Station, Dig Site, Airplane Sky, and Shape Sorter preload bundled 2D sprites cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        PlayboxApp(
          key: const ValueKey('Fire Station'),
          audio: const SilentAudioPort(),
          clock: _TestClock(),
          settings: InMemorySettingsStore(),
        ),
      );
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 20));

      final fireGame = tester
          .widget<GameWidget<FireAlarmGame>>(
            find.byType(GameWidget<FireAlarmGame>),
          )
          .game!;
      await tester.runAsync(() => fireGame.preloadSprites());
      await tester.pump();

      final trucks = fireGame.world.children
          .whereType<RiveActorSlot<FireAlarmTruckComponent>>()
          .map((slot) => slot.fallback)
          .toList();
      expect(trucks, hasLength(1));
      expect(trucks.single.hasSprite, isTrue);
      final fireSpriteFiles = {
        trucks.single.spriteAssetFile,
        WorldAssets.popupFlamesSprite,
        WorldAssets.fireStationPinSmall,
        WorldAssets.fireStationPinMedium,
        WorldAssets.fireStationPinBig,
      };
      for (final file in fireSpriteFiles) {
        expect(fireGame.images.containsKey(file), isTrue, reason: file);
      }
      expect(
        fireSpriteFiles,
        unorderedEquals(WorldAssets.fireStationSpriteFiles),
      );
      expect(
        fireGame.world.children.whereType<AmbientSwayComponent>(),
        isEmpty,
      );
      final swayLayerFiles = <String>{};
      final fireBackdrops = fireGame.world.children
          .whereType<PaintedBackdrop>()
          .toList();
      expect(fireBackdrops, hasLength(4));
      final backdrops = [...fireBackdrops];

      await tester.pumpWidget(
        PlayboxApp(
          key: const ValueKey('Dig Site'),
          audio: const SilentAudioPort(),
          clock: _TestClock(),
          settings: InMemorySettingsStore(),
        ),
      );
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 20));

      final digSiteGame = tester
          .widget<GameWidget<DigSiteGame>>(find.byType(GameWidget<DigSiteGame>))
          .game!;
      await tester.runAsync(() => digSiteGame.preloadSprites());
      await tester.pump();

      expect(digSiteGame.spriteComponents.length, equals(1));
      expect(digSiteGame.hasAllSpritesLoaded, isTrue);
      for (final sprite in digSiteGame.spriteComponents) {
        expect(
          sprite.hasSprite,
          isTrue,
          reason: '${sprite.spriteAssetFile} should load sprite',
        );
      }
      final digSiteSpriteFiles = {
        for (final sprite in digSiteGame.spriteComponents)
          sprite.spriteAssetFile,
      };
      expect(digSiteSpriteFiles, equals({WorldAssets.dumpTruckSprite}));
      final digSiteSwayLayers = digSiteGame.world.children
          .whereType<AmbientSwayComponent>()
          .toList();
      expect(digSiteSwayLayers, hasLength(3));
      for (final layer in digSiteSwayLayers) {
        expect(
          layer.hasSprite,
          isTrue,
          reason: '${layer.imageFile} should load',
        );
      }
      swayLayerFiles.addAll([
        for (final layer in digSiteSwayLayers) layer.imageFile,
      ]);
      backdrops.add(
        digSiteGame.world.children.whereType<PaintedBackdrop>().single,
      );
      for (final backdrop in backdrops) {
        expect(
          backdrop.hasSprite,
          isTrue,
          reason: '${backdrop.spriteAssetFile} should load',
        );
      }

      await tester.pumpWidget(
        PlayboxApp(
          key: const ValueKey('Airplane Sky'),
          audio: const SilentAudioPort(),
          clock: _TestClock(),
          settings: InMemorySettingsStore(),
        ),
      );
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Airplane Sky'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 20));

      final airplaneGame = tester
          .widget<GameWidget<AirplaneSkyGame>>(
            find.byType(GameWidget<AirplaneSkyGame>),
          )
          .game!;
      await tester.runAsync(() => airplaneGame.preloadSprites());
      await tester.pump();

      final airplane = airplaneGame.airplaneSlot.fallback;
      expect(airplane.isMounted, isTrue);
      expect(airplaneGame.hasAllSpritesLoaded, isTrue);
      expect(airplane.hasSprite, isTrue);
      expect(airplane.propeller.hasSprite, isTrue);
      expect(airplane.spriteAssetFile, equals(WorldAssets.airplaneSprite));
      final airplaneSpriteFiles = {
        airplane.spriteAssetFile,
        airplane.propeller.spriteAssetFile,
        for (final image
            in airplaneGame.world.children
                .whereType<SkyTargetsLayer>()
                .single
                .spriteImages)
          image.spriteAssetFile,
      };
      expect(
        airplaneSpriteFiles,
        unorderedEquals(WorldAssets.airplaneSkySpriteFiles),
      );
      final airplaneScenery = airplaneGame.world.children
          .whereType<SpriteLoader>()
          .toList();
      expect(airplaneScenery, hasLength(4));
      for (final layer in airplaneScenery) {
        expect(
          layer.hasSprite,
          isTrue,
          reason: '${layer.spriteAssetFile} should load',
        );
      }
      final airplaneSceneryFiles = {
        for (final layer in airplaneScenery) layer.spriteAssetFile,
      };
      expect(
        airplaneSceneryFiles,
        unorderedEquals(WorldAssets.airplaneSkySceneryFiles),
      );

      await tester.pumpWidget(
        PlayboxApp(
          key: const ValueKey('Shape Sorter'),
          audio: const SilentAudioPort(),
          clock: _TestClock(),
          settings: InMemorySettingsStore(),
          devFlags: DevFlags.allEnabled,
        ),
      );
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Shape Sorter'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 20));

      final shapeSorterGame = tester
          .widget<GameWidget<ShapeSorterGame>>(
            find.byType(GameWidget<ShapeSorterGame>),
          )
          .game!;
      await tester.runAsync(() => shapeSorterGame.preloadSprites());
      await tester.pump();

      expect(shapeSorterGame.hasPlaymatSpriteLoaded, isTrue);

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      await tester.tap(find.bySemanticsLabel('Color Sort'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 20));

      final colorSortGame = tester
          .widget<GameWidget<ColorSortGame>>(
            find.byType(GameWidget<ColorSortGame>),
          )
          .game!;
      await tester.runAsync(() => colorSortGame.preloadSprites());
      await tester.pump();

      expect(colorSortGame.hasPlaymatSpriteLoaded, isTrue);
      expect(colorSortGame.hasAllBucketSpritesLoaded, isTrue);

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      await tester.tap(find.bySemanticsLabel('Move & Go'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 20));

      final moveAndGoGame = tester
          .widget<GameWidget<MoveAndGoGame>>(
            find.byType(GameWidget<MoveAndGoGame>),
          )
          .game!;
      await tester.runAsync(() => moveAndGoGame.preloadSprites());
      await tester.pump();

      expect(moveAndGoGame.hasForestBackdropLoaded, isTrue);
      expect(moveAndGoGame.hasCityBackdropLoaded, isTrue);
      expect(moveAndGoGame.loadedObstacleSpriteCount, equals(9));

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      await tester.tap(find.bySemanticsLabel('Ocean Reef'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 20));

      final oceanGame = tester
          .widget<GameWidget<OceanReefGame>>(
            find.byType(GameWidget<OceanReefGame>),
          )
          .game!;
      await tester.runAsync(() => oceanGame.preloadSprites());
      await tester.pump();

      expect(oceanGame.hasAllSpritesLoaded, isTrue);

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      await tester.tap(find.bySemanticsLabel('Slime Lab'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 20));

      final slimeGame = tester
          .widget<GameWidget<SlimeLabGame>>(
            find.byType(GameWidget<SlimeLabGame>),
          )
          .game!;
      await tester.runAsync(() => slimeGame.preloadSprites());
      await tester.pump();

      expect(slimeGame.hasAllSpritesLoaded, isTrue);

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      await tester.tap(find.bySemanticsLabel('Train Yard'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 20));

      final trainGame = tester
          .widget<GameWidget<TrainYardGame>>(
            find.byType(GameWidget<TrainYardGame>),
          )
          .game!;
      await tester.runAsync(() => trainGame.preloadSprites());
      await tester.pump();

      expect(trainGame.hasAllSpritesLoaded, isTrue);

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      await tester.tap(find.bySemanticsLabel('Bug Garden'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 20));

      final bugGame = tester
          .widget<GameWidget<BugGardenGame>>(
            find.byType(GameWidget<BugGardenGame>),
          )
          .game!;
      await tester.runAsync(() => bugGame.preloadSprites());
      await tester.pump();

      expect(bugGame.hasAllSpritesLoaded, isTrue);

      final loadedStageAssetPaths = {
        WorldAssets.shapeSorterPlaymatAsset,
        ...WorldAssets.colorSortImageAssetPaths,
        ...WorldAssets.oceanReefImageAssetPaths,
        ...WorldAssets.slimeLabImageAssetPaths,
        ...WorldAssets.trainYardImageAssetPaths,
        ...WorldAssets.bugGardenImageAssetPaths,
        for (final file in {
          for (final backdrop in backdrops) backdrop.spriteAssetFile,
          ...fireSpriteFiles,
          ...swayLayerFiles,
          ...digSiteSpriteFiles,
          ...airplaneSpriteFiles,
          ...WorldAssets.moveAndGoSpriteFiles,
          ...airplaneSceneryFiles,
        })
          WorldAssets.imageAssetPath(file),
      };
      expect({
        ...WorldAssets.homeHubImageAssetPaths,
        ...loadedStageAssetPaths,
      }, unorderedEquals(WorldAssets.activeImageAssetPaths));
    },
  );
}
