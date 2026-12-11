import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/sprite_loader.dart';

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

/// Renders a bundled 2D [Sprite] with Wind-Down tint and fallback silhouette.
mixin BundledSprite on SpriteLoader {
  /// The rectangle the decoded sprite occupies inside [box] when it keeps its
  /// own proportions: as large as fits, centred, resting on the bottom edge.
  ///
  /// Returns [box] until the sprite has loaded.
  Rect fittedSpriteRect(Rect box) {
    final loaded = sprite;
    if (loaded == null) return box;
    final source = loaded.srcSize;
    final scale = math.min(box.width / source.x, box.height / source.y);
    final width = source.x * scale;
    final height = source.y * scale;
    return Rect.fromLTWH(
      box.left + (box.width - width) / 2,
      box.bottom - height,
      width,
      height,
    );
  }

  /// Draws the decoded [Sprite], or a soft placeholder while loading.
  ///
  /// [nightness] is the 0-1 Wind-Down dimming applied to the sprite tint.
  /// With [keepAspect] the sprite keeps its own proportions inside the box;
  /// otherwise it is stretched to fill it.
  void renderSpriteOrFallback(
    Canvas canvas, {
    required double nightness,
    Vector2? position,
    Vector2? renderSize,
    double fallbackRadius = 16,
    bool keepAspect = false,
  }) {
    final targetPosition = position ?? Vector2.zero();
    final targetSize = renderSize ?? size;
    final loaded = sprite;
    if (loaded != null) {
      final box = Rect.fromLTWH(
        targetPosition.x,
        targetPosition.y,
        targetSize.x,
        targetSize.y,
      );
      final drawn = keepAspect ? fittedSpriteRect(box) : box;
      loaded.render(
        canvas,
        position: Vector2(drawn.left, drawn.top),
        size: Vector2(drawn.width, drawn.height),
        overridePaint: nightTintPaint(nightness, spriteNightTint),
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
