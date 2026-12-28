import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:playbox/coloring/coloring_pages.dart';
import 'package:playbox/ui/storybook_palette.dart';

/// Painted, real-object icon for one [ColoringTool], in the Warm
/// Picture-Book style of the original crayon swatch row.
///
/// Writing tools show their tip pointing up, tinted with the current
/// [ColoringColour] so the icon previews what the tool will draw with.
/// The Eraser shows just the rubber tip of a pencil. The Bucket has no
/// tip, so it shows a bucket with the current Colour as liquid in the
/// rim, a drop spilling over the rim, and a puddle underneath.
class ColoringToolIcon extends StatelessWidget {
  /// Creates a painted icon for [tool] in [colour] at [size] logical px.
  const ColoringToolIcon({
    super.key,
    required this.tool,
    required this.colour,
    required this.size,
  });

  /// Tool the icon represents.
  final ColoringTool tool;

  /// Current Colour, used to tint the tip or the bucket's liquid.
  final ColoringColour colour;

  /// Edge length of the square icon.
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      key: ValueKey('tool-icon-${tool.name}'),
      painter: _ColoringToolIconPainter(tool: tool, colour: colour),
      size: Size(size, size),
    );
  }
}

class _ColoringToolIconPainter extends CustomPainter {
  const _ColoringToolIconPainter({required this.tool, required this.colour});

  final ColoringTool tool;
  final ColoringColour colour;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outline = Paint()
      ..color = StorybookPalette.deepWalnut
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, w * 0.055)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    switch (tool) {
      case ColoringTool.crayon:
        _paintCrayon(canvas, w, h, outline);
      case ColoringTool.pencil:
        _paintPencil(canvas, w, h, outline);
      case ColoringTool.marker:
        _paintMarker(canvas, w, h, outline);
      case ColoringTool.bucket:
        _paintBucket(canvas, w, h, outline);
      case ColoringTool.eraser:
        _paintEraser(canvas, w, h, outline);
    }
  }

  void _fillAndOutline(Canvas canvas, Path path, Paint fill, Paint outline) {
    canvas.drawPath(path, fill);
    canvas.drawPath(path, outline);
  }

  void _paintCrayon(Canvas canvas, double w, double h, Paint outline) {
    final left = w * 0.22;
    final right = w * 0.78;
    final top = h * 0.38;
    final bottom = h * 0.94;

    final wax = LinearGradient(
      colors: [colour.color, colour.darkColor],
    ).createShader(Rect.fromLTRB(left, 0, right, bottom));

    final tip = Path()
      ..moveTo(left, top)
      ..lineTo(w * 0.42, h * 0.08)
      ..quadraticBezierTo(w * 0.5, h * 0.03, w * 0.58, h * 0.08)
      ..lineTo(right, top)
      ..close();
    _fillAndOutline(canvas, tip, Paint()..shader = wax, outline);

    final body = RRect.fromRectAndRadius(
      Rect.fromLTRB(left, top, right, bottom),
      Radius.circular(w * 0.11),
    );
    canvas.drawRRect(body, Paint()..shader = wax);

    // Paper wrapper band with an oval emblem.
    final bandTop = top + (bottom - top) * 0.14;
    final bandBottom = bottom - (bottom - top) * 0.14;
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRect(
      Rect.fromLTRB(left, bandTop, right, bandBottom),
      Paint()..color = StorybookPalette.paperCream,
    );
    canvas.drawLine(Offset(left, bandTop), Offset(right, bandTop), outline);
    canvas.drawLine(
      Offset(left, bandBottom),
      Offset(right, bandBottom),
      outline,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, (bandTop + bandBottom) / 2),
        width: (right - left) * 0.42,
        height: (bandBottom - bandTop) * 0.52,
      ),
      Paint()..color = colour.darkColor,
    );
    canvas.restore();
    canvas.drawRRect(body, outline);
  }

  void _paintPencil(Canvas canvas, double w, double h, Paint outline) {
    final left = w * 0.34;
    final right = w * 0.66;
    final bodyTop = h * 0.42;
    final bottom = h * 0.94;

    // Wooden cone with a lead core in the current Colour.
    final cone = Path()
      ..moveTo(left, bodyTop)
      ..lineTo(w * 0.5, h * 0.06)
      ..lineTo(right, bodyTop)
      ..close();
    _fillAndOutline(
      canvas,
      cone,
      Paint()..color = StorybookPalette.birchWood,
      outline,
    );
    final lead = Path()
      ..moveTo(w * 0.5, h * 0.06)
      ..lineTo(w * 0.465, h * 0.30)
      ..lineTo(w * 0.535, h * 0.30)
      ..close();
    canvas.drawPath(lead, Paint()..color = colour.color);
    canvas.drawPath(lead, outline);

    // Classic yellow body ending in a ferrule band (no eraser end, so the
    // pencil is not confused with the Eraser tool).
    final body = RRect.fromRectAndRadius(
      Rect.fromLTRB(left, bodyTop, right, bottom),
      Radius.circular(w * 0.06),
    );
    canvas.drawRRect(body, Paint()..color = StorybookPalette.marigoldOchre);
    final ferruleTop = bottom - (bottom - bodyTop) * 0.14;
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRect(
      Rect.fromLTRB(left, ferruleTop, right, bottom),
      Paint()..color = StorybookPalette.softSlate,
    );
    canvas.drawLine(
      Offset(left, ferruleTop),
      Offset(right, ferruleTop),
      outline,
    );
    canvas.restore();
    canvas.drawRRect(body, outline);
  }

  void _paintMarker(Canvas canvas, double w, double h, Paint outline) {
    final left = w * 0.30;
    final right = w * 0.70;
    final bodyTop = h * 0.40;
    final bottom = h * 0.94;

    // Flat chisel tip in the current Colour.
    final tip = Path()
      ..moveTo(w * 0.38, h * 0.07)
      ..lineTo(w * 0.62, h * 0.07)
      ..lineTo(right, bodyTop)
      ..lineTo(left, bodyTop)
      ..close();
    _fillAndOutline(
      canvas,
      tip,
      Paint()..color = colour.color,
      outline,
    );

    // Dark body with a light cap ring near the bottom.
    final body = RRect.fromRectAndRadius(
      Rect.fromLTRB(left, bodyTop, right, bottom),
      Radius.circular(w * 0.08),
    );
    canvas.drawRRect(body, Paint()..color = colour.darkColor);
    final capTop = bottom - (bottom - bodyTop) * 0.16;
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRect(
      Rect.fromLTRB(left, capTop, right, bottom),
      Paint()..color = StorybookPalette.paperCream,
    );
    canvas.drawLine(Offset(left, capTop), Offset(right, capTop), outline);
    canvas.restore();
    canvas.drawRRect(body, outline);
  }

  void _paintBucket(Canvas canvas, double w, double h, Paint outline) {
    // Handle: an arc above the bucket.
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.32),
        width: w * 0.58,
        height: h * 0.40,
      ),
      math.pi,
      math.pi,
      false,
      outline,
    );

    // Trapezoid body, wider at the rim.
    final body = Path()
      ..moveTo(w * 0.11, h * 0.34)
      ..lineTo(w * 0.89, h * 0.34)
      ..lineTo(w * 0.78, h * 0.76)
      ..lineTo(w * 0.22, h * 0.76)
      ..close();
    _fillAndOutline(
      canvas,
      body,
      Paint()..color = StorybookPalette.warmParchment,
      outline,
    );

    // Liquid surface in the rim.
    final rim = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.34),
      width: w * 0.78,
      height: h * 0.15,
    );
    canvas.drawOval(rim, Paint()..color = colour.color);
    canvas.drawOval(rim, outline);

    // Drop spilling over the right rim.
    final drop = Path()
      ..moveTo(w * 0.80, h * 0.30)
      ..quadraticBezierTo(w * 0.90, h * 0.46, w * 0.80, h * 0.58)
      ..quadraticBezierTo(w * 0.70, h * 0.46, w * 0.80, h * 0.30)
      ..close();
    _fillAndOutline(canvas, drop, Paint()..color = colour.color, outline);

    // Puddle underneath the drop.
    final puddle = Rect.fromCenter(
      center: Offset(w * 0.76, h * 0.86),
      width: w * 0.36,
      height: h * 0.11,
    );
    canvas.drawOval(puddle, Paint()..color = colour.color);
    canvas.drawOval(puddle, outline);
  }

  void _paintEraser(Canvas canvas, double w, double h, Paint outline) {
    final body = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.22, h * 0.14, w * 0.78, h * 0.94),
      Radius.circular(w * 0.16),
    );
    final seam = h * 0.54;

    // Pink rubber top, warm sleeve below (just the eraser tip of a pencil).
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRect(
      Rect.fromLTRB(w * 0.22, h * 0.14, w * 0.78, seam),
      Paint()..color = const Color(0xFFF2A0B5),
    );
    canvas.drawRect(
      Rect.fromLTRB(w * 0.22, seam, w * 0.78, h * 0.94),
      Paint()..color = StorybookPalette.birchWood,
    );
    canvas.drawLine(Offset(w * 0.22, seam), Offset(w * 0.78, seam), outline);
    canvas.restore();
    canvas.drawRRect(body, outline);
  }

  @override
  bool shouldRepaint(covariant _ColoringToolIconPainter oldDelegate) =>
      oldDelegate.tool != tool || oldDelegate.colour != colour;
}
