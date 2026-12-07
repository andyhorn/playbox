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

  /// Flutter asset path for a [WorldId] picture card on the Home Hub.
  static String homeCardImageAsset(WorldId id) => switch (id) {
        WorldId.fireStation => '${imagePrefix}home_fire_station.png',
        WorldId.digSite => '${imagePrefix}home_dig_site.png',
      };

  /// Full Flutter asset path for a sprite filename relative to [imagePrefix].
  static String imageAssetPath(String spriteFile) => '$imagePrefix$spriteFile';

  /// Bundled Home Hub World card image asset paths.
  static List<String> get homeHubImageAssetPaths => [
        for (final world in WorldId.values) homeCardImageAsset(world),
      ];

  /// Bundled Fire Station sprite image asset paths.
  static List<String> get fireStationImageAssetPaths => [
        for (final file in fireStationSpriteFiles) imageAssetPath(file),
      ];

  /// Bundled Dig Site sprite image asset paths.
  static List<String> get digSiteImageAssetPaths => [
        for (final file in digSiteSpriteFiles) imageAssetPath(file),
      ];

  /// Every active bundled PNG image used by the Home Hub, Fire Station, and Dig Site.
  static List<String> get activeImageAssetPaths => [
        ...homeHubImageAssetPaths,
        ...fireStationImageAssetPaths,
        ...digSiteImageAssetPaths,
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
