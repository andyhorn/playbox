import 'package:flame/extensions.dart';
import 'package:playbox/controllers/fire_station_hotspots.dart';
import 'package:playbox/flame/hotspot_component.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

/// The hydrant beside the Fire Station; it bounces when it reacts.
class StationHydrantComponent extends HotspotComponent<StationHotspotKind>
    with SpriteLoader, BundledSprite {
  /// Creates the hydrant drawn for [hotspot], dimmed by [nightness].
  StationHydrantComponent({required super.hotspot, required this.nightness})
    : super(size: fireStationHydrantArt.size.toVector2());

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  @override
  String get spriteAssetFile => WorldAssets.fireHydrantSprite;

  @override
  void onReactionStarted() {
    stage.playBounceEffect(this);
  }

  @override
  void render(Canvas canvas) {
    renderSpriteOrFallback(canvas, nightness: nightness(), keepAspect: true);
  }
}
