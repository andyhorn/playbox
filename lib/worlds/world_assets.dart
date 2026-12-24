import 'package:playbox/worlds/world_definition.dart';

/// Canonical bundled 2D sprite asset paths for the Home Hub and active Worlds.
abstract final class WorldAssets {
  /// Directory prefix matching Flame's default image cache prefix.
  static const String imagePrefix = 'assets/images/';

  /// Filename relative to [imagePrefix] for the Fire Station Fire Truck Toy.
  static const String fireTruckSprite = 'fire_truck.png';

  /// Filename relative to [imagePrefix] for the Fire Station pop-up fire Hotspot.
  static const String popupFlamesSprite = 'popup_flames.png';

  /// Filename relative to [imagePrefix] for the Dig Site Dump Truck Toy.
  static const String dumpTruckSprite = 'dump_truck.png';

  /// Filename relative to [imagePrefix] for the Dig Site Crane Toy.
  static const String craneSprite = 'crane.png';

  /// Filename relative to [imagePrefix] for the Airplane Sky Airplane Toy.
  static const String airplaneSprite = 'airplane.png';

  /// Filename relative to [imagePrefix] for the Airplane Sky propeller blades,
  /// drawn over [airplaneSprite].
  static const String airplanePropellerSprite = 'airplane_propeller.png';

  /// Flutter asset path for the Home Hub playroom backdrop.
  static const String playroomBackdropAsset =
      '${imagePrefix}playroom_backdrop.png';

  /// Flutter asset path for the tileable paper grain drawn over the Home Hub.
  static const String paperGrainAsset = '${imagePrefix}paper_grain.png';

  /// Filename relative to [imagePrefix] for the painted Fire Station town map.
  static const String fireStationMap = 'fire_station_map.png';

  /// Filename relative to [imagePrefix] for the painted Fire Station cottage
  /// Alarm scene.
  static const String fireStationSceneCottage =
      'fire_station_scene_cottage.png';

  /// Filename relative to [imagePrefix] for the painted Fire Station bakery
  /// Alarm scene.
  static const String fireStationSceneBakery = 'fire_station_scene_bakery.png';

  /// Filename relative to [imagePrefix] for the painted Fire Station barn
  /// Alarm scene.
  static const String fireStationSceneBarn = 'fire_station_scene_barn.png';

  /// Filename relative to [imagePrefix] for the small Alarm pin badge.
  static const String fireStationPinSmall = 'fire_station_pin_small.png';

  /// Filename relative to [imagePrefix] for the medium Alarm pin badge.
  static const String fireStationPinMedium = 'fire_station_pin_medium.png';

  /// Filename relative to [imagePrefix] for the big Alarm pin badge.
  static const String fireStationPinBig = 'fire_station_pin_big.png';

  /// Filenames relative to [imagePrefix] for the painted Fire Station town map
  /// and its three Alarm scenes.
  static const List<String> fireStationAlarmBackdrops = [
    fireStationMap,
    fireStationSceneCottage,
    fireStationSceneBakery,
    fireStationSceneBarn,
  ];

  /// Filename relative to [imagePrefix] for the painted Shape Sorter playmat.
  static const String shapeSorterPlaymat = 'shape_sorter_playmat.png';

  /// Flutter asset path for the painted Shape Sorter playmat.
  static const String shapeSorterPlaymatAsset = '$imagePrefix$shapeSorterPlaymat';

  /// Filename relative to [imagePrefix] for the painted Color Sort meadow
  /// backdrop.
  static const String colorSortBackdrop = 'color_sort_backdrop.png';

  /// Flutter asset path for the painted Color Sort meadow backdrop.
  static const String colorSortBackdropAsset =
      '$imagePrefix$colorSortBackdrop';

  /// Filename relative to [imagePrefix] for the red Color Sort bucket sprite.
  static const String colorSortBucketRed = 'color_sort_bucket_red.png';

  /// Filename relative to [imagePrefix] for the blue Color Sort bucket sprite.
  static const String colorSortBucketBlue = 'color_sort_bucket_blue.png';

  /// Filename relative to [imagePrefix] for the yellow Color Sort bucket
  /// sprite.
  static const String colorSortBucketYellow = 'color_sort_bucket_yellow.png';

  /// Filename relative to [imagePrefix] for the green Color Sort bucket sprite.
  static const String colorSortBucketGreen = 'color_sort_bucket_green.png';

  /// Active Flame bucket sprite filenames loaded by Color Sort.
  static const List<String> colorSortBucketFiles = [
    colorSortBucketRed,
    colorSortBucketBlue,
    colorSortBucketYellow,
    colorSortBucketGreen,
  ];

  /// Filename relative to [imagePrefix] for the painted Move & Go forest backdrop.
  static const String moveForestBackdrop = 'move_forest_backdrop.png';

  /// Flutter asset path for the painted Move & Go forest backdrop.
  static const String moveForestBackdropAsset =
      '$imagePrefix$moveForestBackdrop';

  /// Filename relative to [imagePrefix] for the painted Move & Go city backdrop.
  static const String moveCityBackdrop = 'move_city_backdrop.png';

  /// Filename relative to [imagePrefix] for the Move & Go forest pine prop.
  static const String moveForestPine = 'move_forest_pine.png';

  /// Filename relative to [imagePrefix] for the Move & Go city shop prop.
  static const String moveCityShop = 'move_city_shop.png';

  /// Filename relative to [imagePrefix] for the Move & Go boulder obstacle.
  static const String moveObstacleBoulder = 'move_obstacle_boulder.png';

  /// Filename relative to [imagePrefix] for the Move & Go log obstacle.
  static const String moveObstacleLog = 'move_obstacle_log.png';

  /// Filename relative to [imagePrefix] for the Move & Go branch obstacle.
  static const String moveObstacleBranch = 'move_obstacle_branch.png';

  /// Filename relative to [imagePrefix] for the Move & Go log-arch obstacle.
  static const String moveObstacleLogArch = 'move_obstacle_log_arch.png';

  /// Filename relative to [imagePrefix] for the Move & Go car obstacle.
  static const String moveObstacleCar = 'move_obstacle_car.png';

  /// Filename relative to [imagePrefix] for the Move & Go pet obstacle.
  static const String moveObstaclePet = 'move_obstacle_pet.png';

  /// Filename relative to [imagePrefix] for the Move & Go awning obstacle.
  static const String moveObstacleAwning = 'move_obstacle_awning.png';

  /// Filename relative to [imagePrefix] for the Move & Go traffic light obstacle.
  static const String moveObstacleTrafficLight =
      'move_obstacle_traffic_light.png';

  /// Filename relative to [imagePrefix] for the Move & Go person obstacle.
  static const String moveObstaclePerson = 'move_obstacle_person.png';

  /// Active Flame sprite filenames loaded by Move & Go.
  static const List<String> moveAndGoSpriteFiles = [
    moveForestBackdrop,
    moveCityBackdrop,
    moveForestPine,
    moveCityShop,
    moveObstacleBoulder,
    moveObstacleLog,
    moveObstacleBranch,
    moveObstacleLogArch,
    moveObstacleCar,
    moveObstaclePet,
    moveObstacleAwning,
    moveObstacleTrafficLight,
    moveObstaclePerson,
  ];

  /// Filename relative to [imagePrefix] for the painted Dig Site backdrop.
  static const String digSiteBackdrop = 'dig_site_backdrop.png';

  /// Flutter asset path for the painted Dig Site backdrop.
  static const String digSiteBackdropAsset = '$imagePrefix$digSiteBackdrop';

  /// Filename relative to [imagePrefix] for the Dig Site cloud, drawn three
  /// times at different sizes.
  static const String digSiteCloud = 'dig_site_cloud_1.png';

  /// Filename relative to [imagePrefix] for the painted Airplane Sky backdrop.
  static const String airplaneSkyBackdrop = 'airplane_sky_backdrop.png';

  /// Flutter asset path for the painted Airplane Sky backdrop.
  static const String airplaneSkyBackdropAsset =
      '$imagePrefix$airplaneSkyBackdrop';

  /// Filename relative to [imagePrefix] for the Airplane Sky sun.
  static const String airplaneSkySun = 'sky_sun.png';

  /// Filename relative to [imagePrefix] for the far Airplane Sky hills strip.
  static const String airplaneSkyHillsFar = 'airplane_sky_hills_far.png';

  /// Filename relative to [imagePrefix] for the near Airplane Sky hills strip.
  static const String airplaneSkyHillsNear = 'airplane_sky_hills_near.png';

  /// Filename relative to [imagePrefix] for the first Airplane Sky cloud Hotspot.
  static const String skyCloud1 = 'sky_cloud_1.png';

  /// Filename relative to [imagePrefix] for the second Airplane Sky cloud
  /// Hotspot.
  static const String skyCloud2 = 'sky_cloud_2.png';

  /// Filename relative to [imagePrefix] for the Airplane Sky star Hotspot.
  static const String skyStar = 'sky_star.png';

  /// Filename relative to [imagePrefix] for the Airplane Sky ribbon Hotspot.
  static const String skyRibbon = 'sky_ribbon.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef backdrop.
  static const String oceanReefBackdrop = 'ocean_reef_backdrop.png';

  /// Flutter asset path for the Ocean Reef backdrop.
  static const String oceanReefBackdropAsset = '$imagePrefix$oceanReefBackdrop';

  /// Filename relative to [imagePrefix] for the Ocean Reef Octopus sprite.
  static const String oceanOctopus = 'ocean_octopus.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef Pufferfish sprite.
  static const String oceanPufferfish = 'ocean_pufferfish.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef Crab sprite.
  static const String oceanCrab = 'ocean_crab.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef Sea Turtle sprite.
  static const String oceanTurtle = 'ocean_turtle.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef Baby Shark sprite.
  static const String oceanShark = 'ocean_shark.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef Clownfish sprite.
  static const String oceanClownfish = 'ocean_clownfish.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef Friendly Whale sprite.
  static const String oceanWhale = 'ocean_whale.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef Kelp hiding spot.
  static const String oceanSpotKelp = 'ocean_spot_kelp.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef Coral hiding spot.
  static const String oceanSpotCoral = 'ocean_spot_coral.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef Clamshell hiding spot.
  static const String oceanSpotClam = 'ocean_spot_clam.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef Treasure Chest hiding spot.
  static const String oceanSpotChest = 'ocean_spot_chest.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef Rock Cave hiding spot.
  static const String oceanSpotRock = 'ocean_spot_rock.png';

  /// Filename relative to [imagePrefix] for the Ocean Reef Sea Anemone hiding spot.
  static const String oceanSpotAnemone = 'ocean_spot_anemone.png';

  /// Filename relative to [imagePrefix] for the Slime Lab tabletop backdrop.
  static const String slimeLabBackdrop = 'slime_lab_backdrop.png';

  /// Flutter asset path for the Slime Lab backdrop.
  static const String slimeLabBackdropAsset = '$imagePrefix$slimeLabBackdrop';

  /// Filename relative to [imagePrefix] for the Slime Lab starfish treasure.
  static const String slimeToyStar = 'slime_toy_star.png';

  /// Filename relative to [imagePrefix] for the Slime Lab rubber ducky treasure.
  static const String slimeToyDuck = 'slime_toy_duck.png';

  /// Filename relative to [imagePrefix] for the Slime Lab baby dino treasure.
  static const String slimeToyDino = 'slime_toy_dino.png';

  /// Filename relative to [imagePrefix] for the Slime Lab seashell treasure.
  static const String slimeToyShell = 'slime_toy_shell.png';

  /// Filename relative to [imagePrefix] for the Slime Lab crystal gem treasure.
  static const String slimeToyGem = 'slime_toy_gem.png';

  /// Filename relative to [imagePrefix] for the Slime Lab googly buddy treasure.
  static const String slimeToyEyes = 'slime_toy_eyes.png';

  /// Filename relative to [imagePrefix] for the Train Yard countryside backdrop.
  static const String trainYardBackdrop = 'train_yard_backdrop.png';

  /// Flutter asset path for the Train Yard backdrop.
  static const String trainYardBackdropAsset = '$imagePrefix$trainYardBackdrop';

  /// Filename relative to [imagePrefix] for the Train Yard steam engine Toy.
  static const String trainEngine = 'train_engine.png';

  /// Filename relative to [imagePrefix] for the Train Yard open passenger car.
  static const String trainCar = 'train_car.png';

  /// Filename relative to [imagePrefix] for the Train Yard stone tunnel spot.
  static const String trainSpotTunnel = 'train_spot_tunnel.png';

  /// Filename relative to [imagePrefix] for the Train Yard station spot.
  static const String trainSpotStation = 'train_spot_station.png';

  /// Filename relative to [imagePrefix] for the Train Yard meadow bush spot.
  static const String trainSpotBush = 'train_spot_bush.png';

  /// Filename relative to [imagePrefix] for the Train Yard barn shed spot.
  static const String trainSpotBarn = 'train_spot_barn.png';

  /// Filename relative to [imagePrefix] for the Train Yard golden puppy passenger.
  static const String trainAnimalPuppy = 'train_animal_puppy.png';

  /// Filename relative to [imagePrefix] for the Train Yard teddy bear passenger.
  static const String trainAnimalBear = 'train_animal_bear.png';

  /// Filename relative to [imagePrefix] for the Train Yard bunny passenger.
  static const String trainAnimalBunny = 'train_animal_bunny.png';

  /// Filename relative to [imagePrefix] for the Train Yard duckling passenger.
  static const String trainAnimalDuck = 'train_animal_duck.png';

  /// Filename relative to [imagePrefix] for the Train Yard baby fox passenger.
  static const String trainAnimalFox = 'train_animal_fox.png';

  /// Filename relative to [imagePrefix] for the Bug Garden meadow backdrop.
  static const String bugGardenBackdrop = 'bug_garden_backdrop.png';

  /// Flutter asset path for the Bug Garden backdrop.
  static const String bugGardenBackdropAsset = '$imagePrefix$bugGardenBackdrop';

  /// Filename relative to [imagePrefix] for the Bug Garden ladybug sprite.
  static const String bugLadybug = 'bug_ladybug.png';

  /// Filename relative to [imagePrefix] for the Bug Garden bumblebee sprite.
  static const String bugBee = 'bug_bee.png';

  /// Filename relative to [imagePrefix] for the Bug Garden caterpillar sprite.
  static const String bugCaterpillar = 'bug_caterpillar.png';

  /// Filename relative to [imagePrefix] for the Bug Garden blue beetle sprite.
  static const String bugBeetle = 'bug_beetle.png';

  /// Filename relative to [imagePrefix] for the Bug Garden marching ant sprite.
  static const String bugAnt = 'bug_ant.png';

  /// Filename relative to [imagePrefix] for the Bug Garden butterfly sprite.
  static const String bugButterfly = 'bug_butterfly.png';

  /// Filename relative to [imagePrefix] for the Bug Garden hiding leaf prop.
  static const String bugSpotLeaf = 'bug_spot_leaf.png';

  /// Active Flame sprite filenames loaded by the Fire Station World.
  static const List<String> fireStationSpriteFiles = [
    fireTruckSprite,
    popupFlamesSprite,
    fireStationPinSmall,
    fireStationPinMedium,
    fireStationPinBig,
  ];

  /// Active Flame sprite filenames loaded by the Dig Site World.
  static const List<String> digSiteSpriteFiles = [
    dumpTruckSprite,
  ];

  /// Active Flame sprite filenames loaded by the Airplane Sky World.
  static const List<String> airplaneSkySpriteFiles = [
    airplaneSprite,
    airplanePropellerSprite,
    skyCloud1,
    skyCloud2,
    skyStar,
    skyRibbon,
  ];

  /// Airplane Sky scenery filenames: the sky, the sun and the two hill strips.
  static const List<String> airplaneSkySceneryFiles = [
    airplaneSkyBackdrop,
    airplaneSkySun,
    airplaneSkyHillsFar,
    airplaneSkyHillsNear,
  ];

  /// Active Flame sprite filenames loaded by the Ocean Reef World.
  static const List<String> oceanReefSpriteFiles = [
    oceanOctopus,
    oceanPufferfish,
    oceanCrab,
    oceanTurtle,
    oceanShark,
    oceanClownfish,
    oceanWhale,
    oceanSpotKelp,
    oceanSpotCoral,
    oceanSpotClam,
    oceanSpotChest,
    oceanSpotRock,
    oceanSpotAnemone,
  ];

  /// Active Flame sprite filenames loaded by the Slime Lab World.
  static const List<String> slimeLabSpriteFiles = [
    slimeToyStar,
    slimeToyDuck,
    slimeToyDino,
    slimeToyShell,
    slimeToyGem,
    slimeToyEyes,
  ];

  /// Active Flame sprite filenames loaded by the Train Yard World.
  static const List<String> trainYardSpriteFiles = [
    trainEngine,
    trainCar,
    trainSpotTunnel,
    trainSpotStation,
    trainSpotBush,
    trainSpotBarn,
    trainAnimalPuppy,
    trainAnimalBear,
    trainAnimalBunny,
    trainAnimalDuck,
    trainAnimalFox,
  ];

  /// Active Flame sprite filenames loaded by the Bug Garden World.
  static const List<String> bugGardenSpriteFiles = [
    bugLadybug,
    bugBee,
    bugCaterpillar,
    bugBeetle,
    bugAnt,
    bugButterfly,
    bugSpotLeaf,
  ];

  /// Flutter asset path for a [WorldId] playroom toy on the Home Hub.
  static String homeCardImageAsset(WorldId id) => switch (id) {
        WorldId.fireStation => '${imagePrefix}home_fire_station.png',
        WorldId.digSite => '${imagePrefix}home_dig_site.png',
        WorldId.airplaneSky => '${imagePrefix}home_airplane_sky.png',
        WorldId.oceanReef => '${imagePrefix}home_ocean_reef.png',
        WorldId.slimeLab => '${imagePrefix}home_slime_lab.png',
        WorldId.trainYard => '${imagePrefix}home_train_yard.png',
        WorldId.bugGarden => '${imagePrefix}home_bug_garden.png',
        WorldId.shapeSorter => '${imagePrefix}home_shape_sorter.png',
        WorldId.moveAndGo => '${imagePrefix}home_move_and_go.png',
        WorldId.colorSort => '${imagePrefix}home_color_sort.png',
      };

  /// Full Flutter asset path for a sprite filename relative to [imagePrefix].
  static String imageAssetPath(String spriteFile) => '$imagePrefix$spriteFile';

  /// Bundled Home Hub image asset paths: backdrop, toys, and paper grain.
  static List<String> get homeHubImageAssetPaths => [
        playroomBackdropAsset,
        for (final world in WorldId.values) homeCardImageAsset(world),
        paperGrainAsset,
      ];

  /// Bundled Fire Station image asset paths: sprites, the painted town map and
  /// the Alarm scenes.
  static List<String> get fireStationImageAssetPaths => [
        for (final file in fireStationAlarmBackdrops) imageAssetPath(file),
        for (final file in fireStationSpriteFiles) imageAssetPath(file),
      ];

  /// Bundled Dig Site image asset paths: sprites, the painted backdrop and its
  /// sway layers.
  static List<String> get digSiteImageAssetPaths => [
        digSiteBackdropAsset,
        imageAssetPath(digSiteCloud),
        for (final file in digSiteSpriteFiles) imageAssetPath(file),
      ];

  /// Bundled Airplane Sky image asset paths: sprites and scenery.
  static List<String> get airplaneSkyImageAssetPaths => [
        for (final file in airplaneSkySceneryFiles) imageAssetPath(file),
        for (final file in airplaneSkySpriteFiles) imageAssetPath(file),
      ];

  /// Bundled Ocean Reef image asset paths: backdrop, sea animals, and spots.
  static List<String> get oceanReefImageAssetPaths => [
        oceanReefBackdropAsset,
        for (final file in oceanReefSpriteFiles) imageAssetPath(file),
      ];

  /// Bundled Slime Lab image asset paths: backdrop and hidden surprise toys.
  static List<String> get slimeLabImageAssetPaths => [
        slimeLabBackdropAsset,
        for (final file in slimeLabSpriteFiles) imageAssetPath(file),
      ];

  /// Bundled Train Yard image asset paths: backdrop, train, spots, and animals.
  static List<String> get trainYardImageAssetPaths => [
        trainYardBackdropAsset,
        for (final file in trainYardSpriteFiles) imageAssetPath(file),
      ];

  /// Bundled Bug Garden image asset paths: backdrop, bugs, and leaf spots.
  static List<String> get bugGardenImageAssetPaths => [
        bugGardenBackdropAsset,
        for (final file in bugGardenSpriteFiles) imageAssetPath(file),
      ];

  /// Bundled Shape Sorter image asset paths.
  static List<String> get shapeSorterImageAssetPaths => [
        shapeSorterPlaymatAsset,
      ];

  /// Bundled Move & Go image asset paths.
  static List<String> get moveAndGoImageAssetPaths => [
        for (final file in moveAndGoSpriteFiles) imageAssetPath(file),
      ];

  /// Bundled Color Sort image asset paths.
  static List<String> get colorSortImageAssetPaths => [
        colorSortBackdropAsset,
        for (final file in colorSortBucketFiles) imageAssetPath(file),
      ];

  /// Every active bundled PNG image used by the Home Hub and active Worlds.
  static List<String> get activeImageAssetPaths => [
        ...homeHubImageAssetPaths,
        ...fireStationImageAssetPaths,
        ...digSiteImageAssetPaths,
        ...airplaneSkyImageAssetPaths,
        ...oceanReefImageAssetPaths,
        ...slimeLabImageAssetPaths,
        ...trainYardImageAssetPaths,
        ...bugGardenImageAssetPaths,
        ...shapeSorterImageAssetPaths,
        ...moveAndGoImageAssetPaths,
        ...colorSortImageAssetPaths,
      ];
}
