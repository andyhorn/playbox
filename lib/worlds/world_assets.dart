import 'dart:ui';

import 'package:playbox/worlds/sandbox_definition.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Canonical bundled 2D sprite asset paths for the Home Hub and Flame Worlds.
abstract final class WorldAssets {
  /// Directory prefix matching Flame's default image cache prefix.
  static const String imagePrefix = 'assets/images/';

  /// Flutter asset path for a [WorldId] picture card on the Home Hub.
  static String homeCardImageAsset(WorldId id) => switch (id) {
        WorldId.fireStation => '${imagePrefix}home_fire_station.png',
        WorldId.digSite => '${imagePrefix}home_dig_site.png',
      };

  /// Filename relative to [imagePrefix] for a [ToyId] sprite.
  static String toySpriteFile(ToyId id) => switch (id) {
        ToyId.fireTruck => 'fire_truck.png',
        ToyId.waterHose => 'water_hose.png',
        ToyId.ladder => 'ladder.png',
        ToyId.excavator => 'excavator.png',
        ToyId.dumpTruck => 'dump_truck.png',
        ToyId.crane => 'crane.png',
      };

  /// Filename relative to [imagePrefix] for a [HotspotId] sprite.
  static String hotspotSpriteFile(HotspotId id) => switch (id) {
        HotspotId.popupFlames => 'popup_flames.png',
        HotspotId.catInTree => 'tabby_cat.png',
        HotspotId.fireHydrant => 'fire_hydrant.png',
        HotspotId.dirtMounds => 'dirt_mound.png',
        HotspotId.blockPad => 'block_pad.png',
        HotspotId.trafficCone => 'traffic_cone.png',
      };

  /// Every bundled 2D PNG image asset declared in `pubspec.yaml`.
  static List<String> get allImageAssetPaths => [
        for (final world in WorldId.values) homeCardImageAsset(world),
        for (final toy in ToyId.values) '$imagePrefix${toySpriteFile(toy)}',
        for (final hotspot in HotspotId.values)
          '$imagePrefix${hotspotSpriteFile(hotspot)}',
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
