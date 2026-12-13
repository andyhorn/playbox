import 'package:playbox/worlds/world_definition.dart';

/// Canonical bundled 2D sprite asset paths for the Home Hub and active Worlds.
abstract final class WorldAssets {
  /// Directory prefix matching Flame's default image cache prefix.
  static const String imagePrefix = 'assets/images/';

  /// Filename relative to [imagePrefix] for the Fire Station hydrant Hotspot.
  static const String fireHydrantSprite = 'fire_hydrant.png';

  /// Filename relative to [imagePrefix] for the Dig Site Excavator Toy.
  static const String excavatorSprite = 'excavator.png';

  /// Filename relative to [imagePrefix] for the Dig Site Dump Truck Toy.
  static const String dumpTruckSprite = 'dump_truck.png';

  /// Filename relative to [imagePrefix] for the Dig Site Crane Toy.
  static const String craneSprite = 'crane.png';

  /// Filename relative to [imagePrefix] for the Dig Site dirt mound Hotspot.
  static const String dirtMoundSprite = 'dirt_mound.png';

  /// Filename relative to [imagePrefix] for the Dig Site Crane block base pad.
  static const String blockPadSprite = 'block_pad.png';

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

  /// Filename relative to [imagePrefix] for the fire station building, with
  /// its open bay.
  static const String fireStationBuilding = 'fire_station_building.png';

  /// Filename relative to [imagePrefix] for the house at the house fire
  /// Rescue Site. Its window glass is cut out so the rescuee shows through.
  static const String fireStationHouse = 'fire_station_house.png';

  /// Filename relative to [imagePrefix] for the tree at the cat tree Rescue
  /// Site.
  static const String fireStationCatTree = 'fire_station_cat_tree.png';

  /// Filename relative to [imagePrefix] for the station dog, without its
  /// tail.
  static const String fireStationDog = 'fire_station_dog.png';

  /// Filename relative to [imagePrefix] for the station dog's tail, on a
  /// canvas the size of the whole dog so it lines up with the body.
  static const String fireStationDogTail = 'fire_station_dog_tail.png';

  /// Filename relative to [imagePrefix] for the bell on the station.
  static const String fireStationBell = 'fire_station_bell.png';

  /// Filename relative to [imagePrefix] for the far town skyline strip. It is
  /// two mirrored halves, so it tiles seamlessly.
  static const String fireStationSkyline = 'fire_station_skyline.png';

  /// Filename relative to [imagePrefix] for the near trees-and-cottages strip.
  /// It is two mirrored halves, so it tiles seamlessly.
  static const String fireStationNearStrip = 'fire_station_near_strip.png';

  /// Filename relative to [imagePrefix] for the need-bubble icon of a
  /// burning house.
  static const String fireStationNeedHouseFire =
      'fire_station_need_house_fire.png';

  /// Filename relative to [imagePrefix] for the need-bubble icon of a cat in
  /// a tree.
  static const String fireStationNeedCatTree = 'fire_station_need_cat_tree.png';

  /// Filename relative to [imagePrefix] for one flame on the burning house.
  static const String fireStationFlame = 'fire_station_flame.png';

  /// Filename relative to [imagePrefix] for the leftmost Fire Station cloud.
  static const String fireStationCloud1 = 'fire_station_cloud_1.png';

  /// Filename relative to [imagePrefix] for the low Fire Station cloud.
  static const String fireStationCloud2 = 'fire_station_cloud_2.png';

  /// Filename relative to [imagePrefix] for the wide middle Fire Station cloud.
  static const String fireStationCloud3 = 'fire_station_cloud_3.png';

  /// Filename relative to [imagePrefix] for the small low Fire Station cloud.
  static const String fireStationCloud4 = 'fire_station_cloud_4.png';

  /// Filenames relative to [imagePrefix] for the four drifting Fire Station
  /// cloud layers.
  static const List<String> fireStationClouds = [
    fireStationCloud1,
    fireStationCloud2,
    fireStationCloud3,
    fireStationCloud4,
  ];

  /// Filename relative to [imagePrefix] for the painted Shape Sorter playmat.
  static const String shapeSorterPlaymat = 'shape_sorter_playmat.png';

  /// Flutter asset path for the painted Shape Sorter playmat.
  static const String shapeSorterPlaymatAsset =
      '$imagePrefix$shapeSorterPlaymat';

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

  /// Filename relative to [imagePrefix] for the swaying Dig Site tree layer.
  static const String digSiteTree = 'dig_site_tree.png';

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

  /// Active Flame sprite filenames loaded by the Fire Station World.
  static const List<String> fireStationSpriteFiles = [
    fireStationBuilding,
    fireStationHouse,
    fireStationFlame,
    fireStationCatTree,
    fireStationDog,
    fireStationDogTail,
    fireStationBell,
    fireStationSkyline,
    fireStationNearStrip,
    airplaneSkyBackdrop,
    fireStationNeedHouseFire,
    fireStationNeedCatTree,
    fireHydrantSprite,
    moveObstacleCar,
    moveObstacleTrafficLight,
    moveObstaclePet,
  ];

  /// Active Flame sprite filenames loaded by the Dig Site World.
  static const List<String> digSiteSpriteFiles = [
    excavatorSprite,
    dumpTruckSprite,
    craneSprite,
    dirtMoundSprite,
    blockPadSprite,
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

  /// Flutter asset path for a [WorldId] playroom toy on the Home Hub.
  static String homeCardImageAsset(WorldId id) => switch (id) {
    WorldId.fireStation => '${imagePrefix}home_fire_station.png',
    WorldId.digSite => '${imagePrefix}home_dig_site.png',
    WorldId.airplaneSky => '${imagePrefix}home_airplane_sky.png',
    WorldId.shapeSorter => '${imagePrefix}home_shape_sorter.png',
    WorldId.moveAndGo => '${imagePrefix}home_move_and_go.png',
  };

  /// Full Flutter asset path for a sprite filename relative to [imagePrefix].
  static String imageAssetPath(String spriteFile) => '$imagePrefix$spriteFile';

  /// Bundled Home Hub image asset paths: backdrop, toys, and paper grain.
  static List<String> get homeHubImageAssetPaths => [
    playroomBackdropAsset,
    for (final world in WorldId.values) homeCardImageAsset(world),
    paperGrainAsset,
  ];

  /// Bundled Fire Station image asset paths: sprites and the drifting clouds.
  static List<String> get fireStationImageAssetPaths => [
    for (final file in fireStationClouds) imageAssetPath(file),
    for (final file in fireStationSpriteFiles) imageAssetPath(file),
  ];

  /// Bundled Dig Site image asset paths: sprites, the painted backdrop and its
  /// sway layers.
  static List<String> get digSiteImageAssetPaths => [
    digSiteBackdropAsset,
    imageAssetPath(digSiteTree),
    imageAssetPath(digSiteCloud),
    for (final file in digSiteSpriteFiles) imageAssetPath(file),
  ];

  /// Bundled Airplane Sky image asset paths: sprites and scenery.
  static List<String> get airplaneSkyImageAssetPaths => [
    for (final file in airplaneSkySceneryFiles) imageAssetPath(file),
    for (final file in airplaneSkySpriteFiles) imageAssetPath(file),
  ];

  /// Bundled Shape Sorter image asset paths.
  static List<String> get shapeSorterImageAssetPaths => [
    shapeSorterPlaymatAsset,
  ];

  /// Bundled Move & Go image asset paths.
  static List<String> get moveAndGoImageAssetPaths => [
    for (final file in moveAndGoSpriteFiles) imageAssetPath(file),
  ];

  /// Every active bundled PNG image used by the Home Hub and active Worlds,
  /// each listed once even when several Worlds share it.
  static List<String> get activeImageAssetPaths => {
    ...homeHubImageAssetPaths,
    ...fireStationImageAssetPaths,
    ...digSiteImageAssetPaths,
    ...airplaneSkyImageAssetPaths,
    ...shapeSorterImageAssetPaths,
    ...moveAndGoImageAssetPaths,
  }.toList();
}
