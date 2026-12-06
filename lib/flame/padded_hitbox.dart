import 'dart:async';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:playbox/flame/playbox_world_game.dart';
import 'package:playbox/worlds/sandbox_definition.dart';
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
mixin BundledSprite on PositionComponent, HasGameReference<PlayboxWorldGame> {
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
  void renderSpriteOrFallback(
    Canvas canvas, {
    required bool sleeping,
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
        overridePaint: WorldAssets.spritePaint(sleeping: sleeping),
      );
      return;
    }
    final paint = Paint()
      ..color = sleeping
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

/// Draws the Fire Station tabby cat silhouette centered at [center].
void drawTabbyCat(
  Canvas canvas,
  Offset center, {
  required bool sleeping,
}) {
  final cx = center.dx;
  final cy = center.dy;

  final furPaint = Paint()
    ..color = sleeping ? const Color(0xFFA66B38) : const Color(0xFFFF9800);
  final bellyPaint = Paint()
    ..color = sleeping ? const Color(0xFFD0B18A) : const Color(0xFFFFE0B2);
  final eyePaint = Paint()..color = const Color(0xFF212121);

  canvas.drawOval(
    Rect.fromCenter(center: Offset(cx, cy + 18), width: 58, height: 64),
    furPaint,
  );
  canvas.drawOval(
    Rect.fromCenter(center: Offset(cx, cy + 24), width: 32, height: 38),
    bellyPaint,
  );

  canvas.drawCircle(Offset(cx, cy - 22), 26, furPaint);

  final leftEar = Path()
    ..moveTo(cx - 22, cy - 34)
    ..lineTo(cx - 16, cy - 58)
    ..lineTo(cx - 4, cy - 42)
    ..close();
  final rightEar = Path()
    ..moveTo(cx + 22, cy - 34)
    ..lineTo(cx + 16, cy - 58)
    ..lineTo(cx + 4, cy - 42)
    ..close();
  canvas.drawPath(leftEar, furPaint);
  canvas.drawPath(rightEar, furPaint);

  if (sleeping) {
    final linePaint = Paint()
      ..color = const Color(0xFF212121)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(cx - 13, cy - 22), Offset(cx - 5, cy - 22), linePaint);
    canvas.drawLine(Offset(cx + 5, cy - 22), Offset(cx + 13, cy - 22), linePaint);
  } else {
    canvas.drawCircle(Offset(cx - 9, cy - 23), 4, eyePaint);
    canvas.drawCircle(Offset(cx + 9, cy - 23), 4, eyePaint);
  }

  canvas.drawCircle(
    Offset(cx, cy - 14),
    3.5,
    Paint()..color = const Color(0xFFE91E63),
  );
}

/// Draws a rock (even index) or dinosaur bone (odd index) at [center].
void drawExcavationLoot(
  Canvas canvas,
  Offset center, {
  required int index,
  required bool sleeping,
}) {
  if (index.isEven) {
    final rockPaint = Paint()
      ..color = sleeping ? const Color(0xFF546E7A) : const Color(0xFF90A4AE);
    canvas.drawCircle(center, 14, rockPaint);
    return;
  }

  final bonePaint = Paint()
    ..color = sleeping ? const Color(0xFFBDBDBD) : const Color(0xFFFFF8E1)
    ..strokeWidth = 8
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(
    Offset(center.dx - 14, center.dy),
    Offset(center.dx + 14, center.dy),
    bonePaint,
  );
  canvas.drawCircle(Offset(center.dx - 14, center.dy - 4), 5, bonePaint);
  canvas.drawCircle(Offset(center.dx + 14, center.dy + 4), 5, bonePaint);
}

/// Triggers the declarative reaction tween configured by [animation] on [target].
void playReactionTween(
  PositionComponent target,
  ReactionAnimation animation, {
  Vector2? bounceScale,
}) {
  switch (animation) {
    case ReactionAnimation.none:
      return;
    case ReactionAnimation.bounce:
      for (final effect in target.children.whereType<ScaleEffect>().toList()) {
        effect.removeFromParent();
      }
      target.scale = Vector2.all(1);
      target.add(
        ScaleEffect.to(
          bounceScale ?? Vector2(1.18, 0.85),
          EffectController(
            duration: 0.14,
            reverseDuration: 0.16,
          ),
        ),
      );
    case ReactionAnimation.wobble:
      for (final effect in target.children.whereType<RotateEffect>().toList()) {
        effect.removeFromParent();
      }
      target.angle = 0;
      target.add(
        RotateEffect.to(
          0.22,
          EffectController(
            duration: 0.1,
            reverseDuration: 0.1,
            repeatCount: 2,
            alternate: true,
          ),
        ),
      );
  }
}
