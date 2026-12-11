import 'dart:ui';

/// Colour a bundled sprite is modulated toward at full Wind-Down.
const Color spriteNightTint = Color(0xFF7B8CA8);

/// Returns a [Paint] that modulates a drawn image toward [tint] by [nightness].
///
/// At a [nightness] of 0 or less this is a plain [Paint] with no colour filter.
Paint nightTintPaint(double nightness, Color tint) {
  if (nightness <= 0) return Paint();
  final amount = nightness.clamp(0.0, 1.0);
  final modulate = Color.lerp(const Color(0xFFFFFFFF), tint, amount)!;
  return Paint()..colorFilter = ColorFilter.mode(modulate, BlendMode.modulate);
}
