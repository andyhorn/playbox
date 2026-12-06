import 'dart:ui';

import 'package:flame/components.dart';

/// Decorative Fire Station garage building and rescue tree backdrop.
class FireStationBackdrop extends Component {
  FireStationBackdrop({required this.isSleeping});

  final bool Function() isSleeping;

  @override
  void render(Canvas canvas) {
    final sleeping = isSleeping();

    _drawFirehouse(canvas, sleeping);
    _drawRescueTree(canvas, sleeping);
  }

  void _drawFirehouse(Canvas canvas, bool sleeping) {
    final wallPaint = Paint()
      ..color = sleeping ? const Color(0xFF5D2929) : const Color(0xFFD32F2F);
    final roofPaint = Paint()
      ..color = sleeping ? const Color(0xFF3E2723) : const Color(0xFF5D4037);
    final bayPaint = Paint()
      ..color = sleeping ? const Color(0xFF263238) : const Color(0xFF37474F);
    final trimPaint = Paint()
      ..color = sleeping ? const Color(0xFF9E8A55) : const Color(0xFFFFD54F);

    const building = Rect.fromLTWH(210, 405, 360, 315);
    canvas.drawRRect(
      RRect.fromRectAndRadius(building, const Radius.circular(18)),
      wallPaint,
    );

    final roofPath = Path()
      ..moveTo(190, 415)
      ..lineTo(390, 325)
      ..lineTo(590, 415)
      ..close();
    canvas.drawPath(roofPath, roofPaint);

    const bayDoor = Rect.fromLTWH(265, 505, 250, 215);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bayDoor, const Radius.circular(14)),
      bayPaint,
    );

    canvas.drawCircle(const Offset(390, 425), 26, trimPaint);
  }

  void _drawRescueTree(Canvas canvas, bool sleeping) {
    final trunkPaint = Paint()
      ..color = sleeping ? const Color(0xFF3E2723) : const Color(0xFF6D4C41);
    final canopyPaint = Paint()
      ..color = sleeping ? const Color(0xFF1B4332) : const Color(0xFF43A047);
    final canopyHighlightPaint = Paint()
      ..color = sleeping ? const Color(0xFF2D6A4F) : const Color(0xFF66BB6A);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(1152, 430, 56, 300),
        const Radius.circular(14),
      ),
      trunkPaint,
    );

    canvas.drawCircle(const Offset(1180, 370), 125, canopyPaint);
    canvas.drawCircle(const Offset(1095, 420), 92, canopyPaint);
    canvas.drawCircle(const Offset(1255, 415), 88, canopyPaint);
    canvas.drawCircle(const Offset(1175, 335), 82, canopyHighlightPaint);
  }
}
