import 'dart:ui';

import 'package:flame/components.dart';

/// Expands a [PositionComponent] hit target by [hitboxPadding] for toddler touch ergonomics.
mixin PaddedHitbox on PositionComponent {
  static const double hitboxPadding = 24;

  @override
  bool containsLocalPoint(Vector2 point) {
    return point.x >= -hitboxPadding &&
        point.x <= size.x + hitboxPadding &&
        point.y >= -hitboxPadding &&
        point.y <= size.y + hitboxPadding;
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
