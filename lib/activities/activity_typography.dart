import 'dart:ui';

import 'package:flame/text.dart';
import 'package:flutter/painting.dart' show FontWeight, TextStyle;

/// Shared literacy-optimized Andika Bold typography for Letters & Numbers Activities.
///
/// Enables SIL Andika OpenType character variant `cv04=1` so the digit `4`
/// renders with an open top matching early-childhood handwriting instruction.
abstract final class ActivityTypography {
  /// Registered font family name for bundled SIL Andika Bold 700.
  static const String fontFamily = 'Andika';

  /// OpenType features enabling the open-top `4` glyph in SIL Andika.
  static const List<FontFeature> openTopFourFeatures = [
    FontFeature('cv04', 1),
  ];

  /// Warm ivory Choice Tile face (`#FFFDF7`).
  static const Color tileFaceColor = Color(0xFFFFFDF7);

  /// High-contrast dark charcoal glyph ink (`#1E293B`, WCAG AAA >12:1 on ivory).
  static const Color tileInkColor = Color(0xFF1E293B);

  /// Builds a Flutter [TextStyle] in Andika Bold with open-top `4` enabled.
  static TextStyle textStyle({
    required double fontSize,
    Color color = tileInkColor,
    FontWeight fontWeight = FontWeight.w700,
    double? height,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      fontFeatures: openTopFourFeatures,
    );
  }

  /// Style for single-character Choice Tile glyphs (`A–Z`, `a–z`, `1–9`).
  static TextStyle singleGlyphStyle({
    Color color = tileInkColor,
    double fontSize = 144,
  }) {
    return textStyle(fontSize: fontSize, color: color, height: 1.0);
  }

  /// Style for two-digit Choice Tile numerals (`10`).
  static TextStyle twoDigitStyle({
    Color color = tileInkColor,
    double fontSize = 124,
  }) {
    return textStyle(fontSize: fontSize, color: color, height: 1.0);
  }

  /// Style for uppercase+lowercase letter pairs (`Aa`).
  static TextStyle letterPairStyle({
    Color color = tileInkColor,
    double fontSize = 112,
  }) {
    return textStyle(fontSize: fontSize, color: color, height: 1.0);
  }

  /// Style for the Count Play live numeral counter badge.
  static TextStyle counterStyle({
    Color color = tileInkColor,
    double fontSize = 136,
  }) {
    return textStyle(fontSize: fontSize, color: color, height: 1.0);
  }

  /// Builds a Flame [TextPaint] in Andika Bold with open-top `4` enabled.
  static TextPaint flameTextPaint({
    required double fontSize,
    Color color = tileInkColor,
    FontWeight fontWeight = FontWeight.w700,
  }) {
    return TextPaint(
      style: textStyle(
        fontSize: fontSize,
        color: color,
        fontWeight: fontWeight,
        height: 1.0,
      ),
    );
  }
}
