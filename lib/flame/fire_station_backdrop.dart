import 'dart:async';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Region of the Fire Station backdrop that is open sky, in stage pixels.
const Rect fireStationOpenSky = Rect.fromLTRB(0, 0, 960, 180);

/// Colour the Fire Station backdrop is modulated toward at full Wind-Down.
const Color fireStationNightTint = Color(0xFF4A5A7A);

/// Returns the [Paint] that dims the Fire Station backdrop by [nightness].
Paint fireStationBackdropPaint(double nightness) =>
    nightTintPaint(nightness, fireStationNightTint);

/// Painted Fire Station scene that fills the stage behind every other layer.
class FireStationBackdrop extends PositionComponent
    with HasGameReference<FlameGame> {
  /// Creates a backdrop covering [size], dimmed by [nightness] (0 day, 1 night).
  FireStationBackdrop({required Size size, required this.nightness})
    : super(size: Vector2(size.width, size.height));

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  Sprite? _sprite;
  Future<void>? _spriteLoadFuture;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    unawaited(ensureSpriteLoaded());
  }

  /// Ensures the painted backdrop image is decoded and cached on this component.
  Future<void> ensureSpriteLoaded() {
    return _spriteLoadFuture ??= _loadSprite();
  }

  Future<void> _loadSprite() async {
    final image = await game.images.load(WorldAssets.fireStationBackdrop);
    if (!isRemoved) {
      _sprite = Sprite(image);
    }
  }

  @override
  void render(Canvas canvas) {
    final sprite = _sprite;
    if (sprite == null) return;
    sprite.render(
      canvas,
      size: size,
      overridePaint: fireStationBackdropPaint(nightness()),
    );
  }
}
