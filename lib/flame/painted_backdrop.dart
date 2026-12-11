import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/flame/sprite_loader.dart';

/// One painted image that fills the stage behind every other layer.
abstract class PaintedBackdrop extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader {
  /// Creates a backdrop covering [size], dimmed by [nightness] (0 day, 1 night).
  PaintedBackdrop({required Size size, required this.nightness})
    : super(size: Vector2(size.width, size.height));

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  /// Returns the [Paint] that dims the image by [nightness].
  Paint paintFor(double nightness);

  @override
  void render(Canvas canvas) {
    final backdrop = sprite;
    if (backdrop == null) return;
    backdrop.render(canvas, size: size, overridePaint: paintFor(nightness()));
  }
}
