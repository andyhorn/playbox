import 'dart:ui';

/// Warm Picture-Book color tokens shared by the Home Hub and shell chrome.
abstract final class StorybookPalette {
  /// Base paper behind every screen and the storybook fade.
  static const Color paperCream = Color(0xFFFAF4E6);

  /// Parent Corner card surface.
  static const Color warmParchment = Color(0xFFF2E6CE);

  /// Pressed face of tactile wooden buttons.
  static const Color birchWood = Color(0xFFD8B07E);

  /// Storybook outline, icon, and text color.
  static const Color deepWalnut = Color(0xFF5A4032);

  /// Primary accent for hold rings and Parent Corner controls.
  static const Color terracottaRed = Color(0xFFD9533F);

  /// Prompt and active glow accent.
  static const Color marigoldOchre = Color(0xFFE9B44C);

  /// Calm green accent.
  static const Color sageMeadow = Color(0xFF7BA674);

  /// Calm sky accent.
  static const Color skyWatercolor = Color(0xFF9BC8DE);

  /// Quiet secondary text and the Parent Gate ring.
  static const Color softSlate = Color(0xFF6C8294);

  /// Wind-Down twilight tint.
  static const Color duskIndigo = Color(0xFF2B3553);

  /// Hard ledge beneath tactile wooden buttons and cards.
  static const Color birchLedge = Color(0xFFC49A6C);

  /// Playroom wall color sampled from the backdrop's edge columns.
  static const Color playroomWall = Color(0xFFFAF0DB);

  /// Playroom baseboard color sampled from the backdrop's edge columns.
  static const Color playroomBaseboard = Color(0xFFDEAA79);

  /// Playroom floor color sampled from the backdrop's left edge.
  static const Color playroomFloorLeft = Color(0xFFD69A5C);

  /// Playroom floor color sampled from the backdrop's right edge.
  static const Color playroomFloorRight = Color(0xFFDDA766);
}
