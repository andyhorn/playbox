import 'dart:ui';

import 'package:playbox/worlds/world_definition.dart';

/// Canonical bundled 2D sprite asset paths for the Home Hub and active Worlds.
abstract final class WorldAssets {
  /// Directory prefix matching Flame's default image cache prefix.
  static const String imagePrefix = 'assets/images/';

  /// Filename relative to [imagePrefix] for the Fire Station Fire Truck Toy.
  static const String fireTruckSprite = 'fire_truck.png';

  /// Filename relative to [imagePrefix] for the Fire Station pop-up fire Hotspot.
  static const String popupFlamesSprite = 'popup_flames.png';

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

  /// Flutter asset path for the Home Hub playroom backdrop.
  static const String playroomBackdropAsset =
      '${imagePrefix}playroom_backdrop.png';

  /// Flutter asset path for the tileable paper grain drawn over the Home Hub.
  static const String paperGrainAsset = '${imagePrefix}paper_grain.png';

  /// Active Flame sprite filenames loaded by the Fire Station World.
  static const List<String> fireStationSpriteFiles = [
    fireTruckSprite,
    popupFlamesSprite,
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

  /// Bundled Fire Station sprite image asset paths.
  static List<String> get fireStationImageAssetPaths => [
        for (final file in fireStationSpriteFiles) imageAssetPath(file),
      ];

  /// Bundled Dig Site sprite image asset paths.
  static List<String> get digSiteImageAssetPaths => [
        for (final file in digSiteSpriteFiles) imageAssetPath(file),
      ];

  /// Bundled Airplane Sky sprite image asset paths.
  static List<String> get airplaneSkyImageAssetPaths => [
        for (final file in airplaneSkySpriteFiles) imageAssetPath(file),
      ];

  /// Every active bundled PNG image used by the Home Hub and active Worlds.
  static List<String> get activeImageAssetPaths => [
        ...homeHubImageAssetPaths,
        ...fireStationImageAssetPaths,
        ...digSiteImageAssetPaths,
        ...airplaneSkyImageAssetPaths,
      ];

  /// Returns a [Paint] that gently dims a 2D sprite during Wind-Down sleep.
  static Paint spritePaint({required bool sleeping}) {
    if (!sleeping) return Paint();
    return Paint()
      ..colorFilter = const ColorFilter.mode(
        Color(0xFF7B8CA8),
        BlendMode.modulate,
      );
  }
}
