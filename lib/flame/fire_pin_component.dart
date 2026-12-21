import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/fire_map_flow.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/worlds/world_assets.dart';

/// The painted alarm badge for one pin on the town map, sized by severity.
class FirePinComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader {
  /// Creates the badge for [pin], drawn while [isShown] returns true and
  /// dimmed by [nightness].
  FirePinComponent({
    required this.pin,
    required this.isShown,
    required this.nightness,
  }) : super(
         position: Vector2(pin.position.dx, pin.position.dy),
         size: Vector2.all(radiusFor(pin.severity) * 2),
         anchor: Anchor.center,
       );

  /// The pin this badge shows.
  final FirePin pin;

  /// Returns whether the map is showing.
  final bool Function() isShown;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  double _elapsed = 0;

  /// Drawn radius of a pin of [severity], in stage units.
  static double radiusFor(FireSeverity severity) => switch (severity) {
    FireSeverity.small => 40,
    FireSeverity.medium => 56,
    FireSeverity.big => 78,
  };

  /// Filename of the painted badge for [severity], relative to
  /// [WorldAssets.imagePrefix].
  static String assetFor(FireSeverity severity) => switch (severity) {
    FireSeverity.small => WorldAssets.fireStationPinSmall,
    FireSeverity.medium => WorldAssets.fireStationPinMedium,
    FireSeverity.big => WorldAssets.fireStationPinBig,
  };

  @override
  String get spriteAssetFile => assetFor(pin.severity);

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    final badge = sprite;
    if (!isShown() || badge == null) return;
    final pulse = 1.0 + math.sin(_elapsed * 5 + pin.spot) * 0.06;
    final source = badge.srcSize;
    final height = size.y;
    final width = height * source.x / source.y;

    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    canvas.scale(pulse);
    badge.render(
      canvas,
      position: Vector2(-width / 2, -height / 2),
      size: Vector2(width, height),
      overridePaint: nightTintPaint(nightness(), fireStationNightTint),
    );
    canvas.restore();
  }
}
