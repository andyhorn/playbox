import 'dart:ui';

import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/painted_backdrop.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Region of the Train Yard upper sky clear of the Home button and Parent Gate.
const Rect trainYardOpenSky = Rect.fromLTRB(160, 24, 1206, 220);

/// Sunlit countryside region where gentle daytime pollen sparkles drift.
const Rect trainYardPollenRegion = Rect.fromLTRB(90, 180, 1276, 860);

/// Warm twilight indigo tint blended into the Train Yard backdrop during Wind-Down.
const Color trainYardNightTint = Color(0xFF314466);

/// Painted sunny countryside scene filling the Train Yard stage behind all layers.
class TrainYardBackdrop extends PaintedBackdrop {
  /// Creates a Train Yard backdrop covering [size], dimmed by [nightness].
  TrainYardBackdrop({required super.size, required super.nightness});

  @override
  String get spriteAssetFile => WorldAssets.trainYardBackdrop;

  @override
  Future<void> ensureSpriteLoaded() async {
    try {
      await game.images.bundle.load('${game.images.prefix}$spriteAssetFile');
      await super.ensureSpriteLoaded();
    } on Object {
      // Fall back gracefully when bundled artwork is not yet available.
    }
  }

  @override
  Paint paintFor(double nightness) =>
      nightTintPaint(nightness, trainYardNightTint);

  @override
  void render(Canvas canvas) {
    if (sprite != null) {
      super.render(canvas);
      return;
    }

    // Warm storybook countryside fallback while painted PNG decodes or is absent.
    final dim = nightness();
    final skyPaint = Paint()
      ..color = nightTintColor(const Color(0xFFB3E5FC), dim);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.x, size.y), skyPaint);

    final farHillPaint = Paint()
      ..color = nightTintColor(const Color(0xFFAED581), dim);
    final farHill = Path()
      ..moveTo(0, size.y * 0.34)
      ..quadraticBezierTo(
        size.x * 0.28,
        size.y * 0.18,
        size.x * 0.56,
        size.y * 0.30,
      )
      ..quadraticBezierTo(
        size.x * 0.82,
        size.y * 0.40,
        size.x,
        size.y * 0.24,
      )
      ..lineTo(size.x, size.y)
      ..lineTo(0, size.y)
      ..close();
    canvas.drawPath(farHill, farHillPaint);

    final meadowPaint = Paint()
      ..color = nightTintColor(const Color(0xFF9CCC65), dim);
    canvas.drawRect(
      Rect.fromLTWH(0, size.y * 0.32, size.x, size.y * 0.68),
      meadowPaint,
    );
  }
}
