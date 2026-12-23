import 'dart:ui';

import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/painted_backdrop.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Upper craft-room region clear of the Home button and Parent Gate for stars.
const Rect slimeLabUpperSky = Rect.fromLTRB(150, 24, 1216, 250);

/// Cozy craft-tabletop region where soft daytime sparkles drift.
const Rect slimeLabSparkleRegion = Rect.fromLTRB(120, 210, 1246, 860);

/// Cozy moonlit lavender-indigo tint blended into the Slime Lab during Wind-Down.
const Color slimeLabNightTint = Color(0xFF2D274A);

/// Painted craft-tabletop Slime Lab backdrop filling the stage behind all layers.
class SlimeLabBackdrop extends PaintedBackdrop {
  /// Creates a Slime Lab backdrop covering [size], dimmed by [nightness].
  SlimeLabBackdrop({required super.size, required super.nightness});

  @override
  String get spriteAssetFile => WorldAssets.slimeLabBackdrop;

  @override
  Paint paintFor(double nightness) =>
      nightTintPaint(nightness, slimeLabNightTint);

  @override
  Future<void> ensureSpriteLoaded() async {
    try {
      await game.images.bundle.load('${game.images.prefix}$spriteAssetFile');
      await super.ensureSpriteLoaded();
    } on Object {
      // Allow graceful fallback if the bundled PNG has not been written yet.
    }
  }

  @override
  void render(Canvas canvas) {
    if (sprite != null) {
      super.render(canvas);
      return;
    }

    // Warm storybook tabletop fallback when the painted PNG is unavailable.
    final dim = nightness();
    final wallPaint = Paint()
      ..color = nightTintColor(const Color(0xFFF6ECF7), dim);
    final tablePaint = Paint()
      ..color = nightTintColor(const Color(0xFFE7CCA7), dim);
    final matPaint = Paint()
      ..color = nightTintColor(const Color(0xFFFAF3E6), dim);
    final matBorderPaint = Paint()
      ..color = nightTintColor(const Color(0xFFD5B792), dim)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;

    canvas.drawRect(Rect.fromLTWH(0, 0, size.x, size.y * 0.28), wallPaint);
    canvas.drawRect(
      Rect.fromLTWH(0, size.y * 0.28, size.x, size.y * 0.72),
      tablePaint,
    );
    final matRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.x * 0.5, size.y * 0.56),
        width: size.x * 0.62,
        height: size.y * 0.54,
      ),
      const Radius.circular(64),
    );
    canvas.drawRRect(matRect, matPaint);
    canvas.drawRRect(matRect, matBorderPaint);
  }
}
