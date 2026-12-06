import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

/// Decorative Dig Site hills, dirt berm, and gantry frame backdrop.
class DigSiteBackdrop extends Component {
  DigSiteBackdrop({required this.isSleeping});

  /// Returns whether Wind-Down sleep dimming is active.
  final bool Function() isSleeping;

  @override
  void render(Canvas canvas) {
    final sleeping = isSleeping();

    _drawQuarryHills(canvas, sleeping);
    _drawConstructionFence(canvas, sleeping);
    _drawSignpost(canvas, sleeping);
  }

  void _drawQuarryHills(Canvas canvas, bool sleeping) {
    final farHillPaint = Paint()
      ..color = sleeping ? const Color(0xFF4A3728) : const Color(0xFFD7A86E);
    final nearHillPaint = Paint()
      ..color = sleeping ? const Color(0xFF3E2D20) : const Color(0xFFC68B59);

    final farHill = Path()
      ..moveTo(0, 725)
      ..quadraticBezierTo(280, 520, 620, 725)
      ..close();
    canvas.drawPath(farHill, farHillPaint);

    final nearHill = Path()
      ..moveTo(460, 725)
      ..quadraticBezierTo(840, 545, 1180, 725)
      ..close();
    canvas.drawPath(nearHill, nearHillPaint);
  }

  void _drawConstructionFence(Canvas canvas, bool sleeping) {
    final woodPaint = Paint()
      ..color = sleeping ? const Color(0xFF3E2723) : const Color(0xFF8D6E63);
    final stripePaint = Paint()
      ..color = sleeping ? const Color(0xFF8C7238) : const Color(0xFFFFB300);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(780, 650, 290, 22),
        const Radius.circular(6),
      ),
      stripePaint,
    );
    for (final postX in [805.0, 920.0, 1035.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(postX, 642, 16, 80),
          const Radius.circular(4),
        ),
        woodPaint,
      );
    }
  }

  void _drawSignpost(Canvas canvas, bool sleeping) {
    final postPaint = Paint()
      ..color = sleeping ? const Color(0xFF455A64) : const Color(0xFF78909C);
    final signPaint = Paint()
      ..color = sleeping ? const Color(0xFF8C6E24) : const Color(0xFFFFC107);

    canvas.drawRect(const Rect.fromLTWH(160, 575, 14, 150), postPaint);
    canvas.save();
    canvas.translate(167, 575);
    canvas.rotate(math.pi / 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-32, -32, 64, 64),
        const Radius.circular(8),
      ),
      signPaint,
    );
    canvas.restore();
  }
}
