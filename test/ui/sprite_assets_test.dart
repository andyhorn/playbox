import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/controllers/fire_station_road_stops.dart';
import 'package:playbox/flame/airplane_sky_game.dart';
import 'package:playbox/flame/construction_game.dart';
import 'package:playbox/flame/fire_station_game.dart';
import 'package:playbox/flame/fire_station_hydrant.dart';
import 'package:playbox/flame/fire_station_rescue.dart';
import 'package:playbox/flame/fire_station_road_stops.dart';
import 'package:playbox/flame/fire_station_scenery.dart';
import 'package:playbox/flame/move_and_go_game.dart';
import 'package:playbox/flame/painted_backdrop.dart';
import 'package:playbox/flame/shape_sorter_game.dart';
import 'package:playbox/flame/sprite_loader.dart';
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
        'assets/images/home_shape_sorter.png',
        'assets/images/home_move_and_go.png',
        'assets/images/fire_station_building.png',
        'assets/images/fire_station_house.png',
        'assets/images/fire_station_flame.png',
        'assets/images/fire_station_cat_tree.png',
        'assets/images/fire_station_dog.png',
        'assets/images/fire_station_dog_tail.png',
        'assets/images/fire_station_bell.png',
        'assets/images/fire_station_skyline.png',
        'assets/images/fire_station_near_strip.png',
        'assets/images/fire_station_need_house_fire.png',
        'assets/images/fire_station_need_cat_tree.png',
        'assets/images/fire_hydrant.png',
        'assets/images/fire_station_cloud_1.png',
        'assets/images/fire_station_cloud_2.png',
        'assets/images/fire_station_cloud_3.png',
        'assets/images/fire_station_cloud_4.png',
        'assets/images/dig_site_backdrop.png',
        'assets/images/dig_site_tree.png',
        'assets/images/dig_site_cloud_1.png',
        'assets/images/excavator.png',
        'assets/images/dump_truck.png',
        'assets/images/crane.png',
        'assets/images/dirt_mound.png',
        'assets/images/block_pad.png',
        'assets/images/airplane.png',
        'assets/images/airplane_propeller.png',
        'assets/images/shape_sorter_playmat.png',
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
      'fire_truck.png',
    ]) {
      final data = await rootBundle.load('assets/images/$file');
      expect(data.lengthInBytes, greaterThan(64), reason: file);
    }
  });

  test('World backdrops match the 1366x1024 virtual stage', () async {
    for (final backdrop in [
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

  test('the Fire Station skyline and near strips are two mirrored stages wide, '
      'so they tile with no seam', () async {
    for (final file in [
      WorldAssets.fireStationSkyline,
      WorldAssets.fireStationNearStrip,
    ]) {
      final image = await _imageSize(WorldAssets.imageAssetPath(file));
      expect(image.width, equals(2 * 1366), reason: file);
    }
  });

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
    'Home Hub cards render bundled 2D artwork images for all 5 destinations',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        PlayboxApp(
          audio: const SilentAudioPort(),
          clock: _TestClock(),
          settings: InMemorySettingsStore(),
        ),
      );
      await tester.pump();

      expect(WorldRegistry.allWorlds, hasLength(5));
      final homeToyAssets = WorldId.values
          .map(WorldAssets.homeCardImageAsset)
          .toSet();
      final renderedAssetNames = [
        for (final image in tester.widgetList<Image>(find.byType(Image)))
          if (image.image case AssetImage(:final assetName)
              when homeToyAssets.contains(assetName))
            assetName,
      ];
      expect(renderedAssetNames, hasLength(5));
      expect(
        renderedAssetNames,
        unorderedEquals(const [
          'assets/images/home_fire_station.png',
          'assets/images/home_dig_site.png',
          'assets/images/home_airplane_sky.png',
          'assets/images/home_shape_sorter.png',
          'assets/images/home_move_and_go.png',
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
          .widget<GameWidget<FireStationGame>>(
            find.byType(GameWidget<FireStationGame>),
          )
          .game!;
      await tester.runAsync(() => fireGame.preloadSprites());
      await tester.pump();

      final hydrant = fireGame.world.children
          .whereType<StationHydrantComponent>()
          .single;
      expect(hydrant.hasSprite, isTrue);
      final station = fireGame.world.children
          .whereType<FireStationBuildingComponent>()
          .single;
      final house = fireGame.world.children
          .whereType<RescueHouseComponent>()
          .single;
      expect(station.hasSprite, isTrue);
      final tree = fireGame.world.children.whereType<CatTreeComponent>().single;
      expect(house.hasSprite, isTrue);
      expect(tree.hasSprite, isTrue);
      final fireSpriteFiles = {
        station.spriteAssetFile,
        house.spriteAssetFile,
        tree.spriteAssetFile,
        WorldAssets.fireStationDog,
        WorldAssets.fireStationDogTail,
        WorldAssets.fireStationBell,
        WorldAssets.fireStationSkyline,
        WorldAssets.fireStationNearStrip,
        WorldAssets.airplaneSkyBackdrop,
        ...NeedBubbleComponent.iconFiles.values,
        hydrant.spriteAssetFile,
        WorldAssets.fireStationFlame,
        for (final kind in RoadStopKind.values) roadStopSpriteFile(kind),
      };
      for (final file in fireSpriteFiles) {
        expect(fireGame.images.containsKey(file), isTrue, reason: file);
      }
      expect(
        fireSpriteFiles,
        unorderedEquals(WorldAssets.fireStationSpriteFiles),
      );
      final swayLayers = fireGame.world.children
          .whereType<AmbientSwayComponent>()
          .toList();
      expect(swayLayers, hasLength(4));
      for (final layer in swayLayers) {
        expect(
          layer.hasSprite,
          isTrue,
          reason: '${layer.imageFile} should load',
        );
      }
      final swayLayerFiles = {for (final layer in swayLayers) layer.imageFile};
      final backdrops = <PaintedBackdrop>[];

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
          .widget<GameWidget<ConstructionGame>>(
            find.byType(GameWidget<ConstructionGame>),
          )
          .game!;
      await tester.runAsync(() => digSiteGame.preloadSprites());
      await tester.pump();

      expect(digSiteGame.spriteComponents.length, equals(6));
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
      expect(
        digSiteSpriteFiles,
        unorderedEquals(WorldAssets.digSiteSpriteFiles),
      );
      final digSiteSwayLayers = digSiteGame.world.children
          .whereType<AmbientSwayComponent>()
          .toList();
      expect(digSiteSwayLayers, hasLength(4));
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

      final loadedStageAssetPaths = {
        WorldAssets.shapeSorterPlaymatAsset,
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
