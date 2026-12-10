import 'dart:async';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Expands a [PositionComponent] hit target by [hitboxPadding] for toddler touch ergonomics.
mixin PaddedHitbox on PositionComponent {
  static const double hitboxPadding = 30;

  @override
  bool containsLocalPoint(Vector2 point) {
    return point.x >= -hitboxPadding &&
        point.x <= size.x + hitboxPadding &&
        point.y >= -hitboxPadding &&
        point.y <= size.y + hitboxPadding;
  }
}

/// Loads and renders a bundled 2D [Sprite] with Wind-Down tint and fallback silhouette.
mixin BundledSprite on PositionComponent, HasGameReference<FlameGame> {
  Sprite? _sprite;
  Future<void>? _spriteLoadFuture;

  /// Filename relative to [WorldAssets.imagePrefix].
  String get spriteAssetFile;

  /// Whether the bundled 2D sprite asset has finished decoding.
  bool get hasSprite => _sprite != null;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    unawaited(ensureSpriteLoaded());
  }

  /// Ensures the bundled 2D sprite is decoded and cached on this component.
  Future<void> ensureSpriteLoaded() {
    return _spriteLoadFuture ??= _loadSprite();
  }

  Future<void> _loadSprite() async {
    final image = await game.images.load(spriteAssetFile);
    if (!isRemoved) {
      _sprite = Sprite(image);
    }
  }

  /// Draws the decoded [Sprite], or a soft placeholder while loading.
  ///
  /// [nightness] is the 0-1 Wind-Down dimming applied to the sprite tint.
  void renderSpriteOrFallback(
    Canvas canvas, {
    required double nightness,
    Vector2? position,
    Vector2? renderSize,
    double fallbackRadius = 16,
  }) {
    final targetPosition = position ?? Vector2.zero();
    final targetSize = renderSize ?? size;
    final loaded = _sprite;
    if (loaded != null) {
      loaded.render(
        canvas,
        position: targetPosition,
        size: targetSize,
        overridePaint: WorldAssets.spritePaint(nightness: nightness),
      );
      return;
    }
    final paint = Paint()
      ..color = nightness >= 0.5
          ? const Color(0xFF546E7A).withValues(alpha: 0.45)
          : const Color(0xFF90A4AE).withValues(alpha: 0.35);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          targetPosition.x + 8,
          targetPosition.y + 8,
          targetSize.x - 16,
          targetSize.y - 16,
        ),
        Radius.circular(fallbackRadius),
      ),
      paint,
    );
  }
}
