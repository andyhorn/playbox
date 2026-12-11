import 'dart:ui';

/// Colour a bundled sprite is modulated toward at full Wind-Down.
const Color spriteNightTint = Color(0xFF7B8CA8);

Color _modulation(double nightness, Color tint) =>
    Color.lerp(const Color(0xFFFFFFFF), tint, nightness.clamp(0.0, 1.0))!;

/// Returns a [Paint] that modulates a drawn image toward [tint] by [nightness].
///
/// At a [nightness] of 0 or less the [Paint] has no colour filter. The image is
/// smoothed as it scales, which [Paint] doesn't do by default. [opacity] scales
/// the [Paint]'s alpha, so an image can fade out as it dims.
Paint nightTintPaint(double nightness, Color tint, {double opacity = 1}) {
  final alpha = opacity.clamp(0.0, 1.0);
  final paint = Paint()
    ..filterQuality = FilterQuality.medium
    ..color = const Color(0xFFFFFFFF).withValues(alpha: alpha);
  if (nightness <= 0) return paint;
  final modulate = _modulation(nightness, tint);
  return paint..colorFilter = ColorFilter.mode(modulate, BlendMode.modulate);
}

/// Returns [day] dimmed by [nightness] just as [nightTintPaint] dims a sprite,
/// so a code-drawn shape matches the sprites beside it.
Color nightTintColor(Color day, double nightness) {
  if (nightness <= 0) return day;
  final modulate = _modulation(nightness, spriteNightTint);
  return Color.from(
    alpha: day.a,
    red: day.r * modulate.r,
    green: day.g * modulate.g,
    blue: day.b * modulate.b,
  );
}
