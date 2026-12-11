import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/night_tint.dart';

void main() {
  const tint = Color(0xFF4A5A7A);

  test('nightTintPaint has no colour filter at nightness 0', () {
    expect(nightTintPaint(0, tint).colorFilter, isNull);
    expect(nightTintPaint(-1, tint).colorFilter, isNull);
  });

  test('nightTintPaint modulates by the full tint at nightness 1', () {
    expect(
      nightTintPaint(1, tint).colorFilter,
      equals(const ColorFilter.mode(tint, BlendMode.modulate)),
    );
  });

  test('nightTintPaint blends white toward the tint in between', () {
    final expected = Color.lerp(const Color(0xFFFFFFFF), tint, 0.5)!;
    expect(
      nightTintPaint(0.5, tint).colorFilter,
      equals(ColorFilter.mode(expected, BlendMode.modulate)),
    );
  });

  test('spriteNightTint dims a sprite toward its Wind-Down colour', () {
    expect(nightTintPaint(0, spriteNightTint).colorFilter, isNull);
    expect(
      nightTintPaint(1, spriteNightTint).colorFilter,
      equals(const ColorFilter.mode(Color(0xFF7B8CA8), BlendMode.modulate)),
    );
  });
}
