import 'dart:math' as math;

import 'package:flame/extensions.dart';
import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/fire_station_town.dart';
import 'package:playbox/flame/hotspot_component.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

/// A car driving along the Fire Station street; it bounces when tapped.
class TownCarComponent extends HotspotComponent<TownHotspotKind>
    with SpriteLoader, BundledSprite {
  /// Creates the car drawn for [hotspot], dimmed by [nightness].
  TownCarComponent({required super.hotspot, required this.nightness})
    : super(size: townCarSize.toVector2());

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  @override
  String get spriteAssetFile => WorldAssets.moveObstacleCar;

  @override
  void onReactionStarted() {
    stage.playBounceEffect(this);
  }

  @override
  void render(Canvas canvas) {
    renderSpriteOrFallback(canvas, nightness: nightness(), keepAspect: true);
  }
}

/// A person walking the Fire Station sidewalk; they wave when tapped.
class TownPersonComponent extends HotspotComponent<TownHotspotKind>
    with SpriteLoader, BundledSprite {
  /// Creates the person drawn for [hotspot], dimmed by [nightness].
  TownPersonComponent({required super.hotspot, required this.nightness})
    : super(size: townPersonSize.toVector2());

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  static const double _waveRadians = 0.2;
  static const double _waveSpeed = 14;

  double _waveElapsed = 0;

  @override
  String get spriteAssetFile => WorldAssets.moveObstaclePerson;

  /// How far the person is currently rocking in their wave, in radians.
  @visibleForTesting
  double get waveAngle {
    if (!hotspot.isReacting) return 0;
    return _waveRadians * math.sin(_waveElapsed * _waveSpeed);
  }

  @override
  void onReactionStarted() {
    _waveElapsed = math.pi / (2 * _waveSpeed);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (hotspot.isReacting) _waveElapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    final feet = Offset(size.x / 2, size.y);
    canvas
      ..save()
      ..translate(feet.dx, feet.dy)
      ..rotate(waveAngle)
      // The person art walks to the left, so mirror it to walk right.
      ..scale(isHeadingLeft ? 1 : -1, 1)
      ..translate(-feet.dx, -feet.dy);
    renderSpriteOrFallback(canvas, nightness: nightness(), keepAspect: true);
    canvas.restore();
  }
}
