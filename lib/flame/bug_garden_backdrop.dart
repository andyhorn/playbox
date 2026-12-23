import 'dart:ui';

import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/painted_backdrop.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Upper sunlit garden sky region clear of the Home button and Parent Gate.
const Rect bugGardenOpenSky = Rect.fromLTRB(150, 24, 1216, 230);

/// Meadow region where soft sunlit golden pollen drifts during daytime.
const Rect bugGardenPollenRegion = Rect.fromLTRB(90, 175, 1276, 860);

/// Deep moonlit garden twilight tint blended into Bug Garden during Wind-Down.
const Color bugGardenNightTint = Color(0xFF263B59);

/// Painted sunlit garden meadow backdrop filling the Bug Garden stage.
class BugGardenBackdrop extends PaintedBackdrop {
  /// Creates a Bug Garden backdrop covering [size], dimmed by [nightness].
  BugGardenBackdrop({required super.size, required super.nightness});

  @override
  String get spriteAssetFile => WorldAssets.bugGardenBackdrop;

  @override
  Future<void> ensureSpriteLoaded() async {
    try {
      await game.images.bundle.load('${game.images.prefix}$spriteAssetFile');
      await super.ensureSpriteLoaded();
    } on Object {
      // Fall back gracefully to painted meadow when PNG artwork is absent.
    }
  }

  @override
  Paint paintFor(double nightness) =>
      nightTintPaint(nightness, bugGardenNightTint);

  @override
  void render(Canvas canvas) {
    if (sprite != null) {
      super.render(canvas);
      return;
    }

    // Warm sunlit storybook meadow fallback while painted PNG decodes or is absent.
    final dim = nightness();

    // Soft pastel morning sky band along the upper horizon.
    final skyPaint = Paint()
      ..color = nightTintColor(const Color(0xFFD8F3DC), dim);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.x, size.y * 0.24), skyPaint);

    // Distant sunny rolling meadow hills.
    final farHillPaint = Paint()
      ..color = nightTintColor(const Color(0xFFB7E4C7), dim);
    final farHill = Path()
      ..moveTo(0, size.y * 0.22)
      ..quadraticBezierTo(
        size.x * 0.26,
        size.y * 0.12,
        size.x * 0.54,
        size.y * 0.20,
      )
      ..quadraticBezierTo(
        size.x * 0.80,
        size.y * 0.27,
        size.x,
        size.y * 0.16,
      )
      ..lineTo(size.x, size.y)
      ..lineTo(0, size.y)
      ..close();
    canvas.drawPath(farHill, farHillPaint);

    // Wide sunlit lawn filling the interactive bug-smashing meadow.
    final lawnPaint = Paint()
      ..color = nightTintColor(const Color(0xFFA7D97B), dim);
    canvas.drawRect(
      Rect.fromLTWH(0, size.y * 0.20, size.x, size.y * 0.80),
      lawnPaint,
    );

    // Warm sunlit meadow clearing glow in the center.
    final clearingPaint = Paint()
      ..color = nightTintColor(const Color(0xFFC5E898), dim);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x * 0.52, size.y * 0.56),
        width: size.x * 0.78,
        height: size.y * 0.62,
      ),
      clearingPaint,
    );

    // Winding warm garden stepping stones along the lower meadow path.
    final stonePaint = Paint()
      ..color = nightTintColor(const Color(0xFFE7D8B9), dim);
    const stones = [
      (0.18, 0.72, 92.0, 44.0),
      (0.35, 0.78, 108.0, 48.0),
      (0.54, 0.74, 114.0, 50.0),
      (0.73, 0.79, 102.0, 46.0),
      (0.88, 0.71, 88.0, 42.0),
    ];
    for (final (fx, fy, w, h) in stones) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.x * fx, size.y * fy),
          width: w,
          height: h,
        ),
        stonePaint,
      );
    }

    // Scattered tiny storybook wildflowers along the meadow margins.
    final petalPaint = Paint();
    final centerPaint = Paint()
      ..color = nightTintColor(const Color(0xFFFFD54F), dim);
    const flowers = [
      (0.10, 0.30, Color(0xFFFFF8E1)),
      (0.27, 0.27, Color(0xFFFFCDD2)),
      (0.46, 0.25, Color(0xFFFFF8E1)),
      (0.68, 0.27, Color(0xFFE1BEE7)),
      (0.89, 0.28, Color(0xFFFFF8E1)),
      (0.12, 0.88, Color(0xFFFFCDD2)),
      (0.44, 0.90, Color(0xFFFFF8E1)),
      (0.78, 0.89, Color(0xFFE1BEE7)),
      (0.92, 0.85, Color(0xFFFFF8E1)),
    ];
    for (final (fx, fy, color) in flowers) {
      final pos = Offset(size.x * fx, size.y * fy);
      petalPaint.color = nightTintColor(color, dim);
      canvas.drawCircle(pos, 11, petalPaint);
      canvas.drawCircle(pos, 4.5, centerPaint);
    }
  }
}
