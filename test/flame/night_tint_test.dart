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

  test('nightTintPaint smooths a scaled image by day and at night', () {
    for (final nightness in [0.0, 0.5, 1.0]) {
      expect(
        nightTintPaint(nightness, spriteNightTint).filterQuality,
        equals(FilterQuality.medium),
      );
    }
  });

  test('nightTintPaint scales its alpha by opacity', () {
    expect(nightTintPaint(0, tint).color.a, equals(1));
    expect(nightTintPaint(0, tint, opacity: 0.25).color.a, closeTo(0.25, 0.01));
    expect(nightTintPaint(1, tint, opacity: 0).color.a, equals(0));
    expect(nightTintPaint(1, tint, opacity: 2).color.a, equals(1));
    expect(
      nightTintPaint(1, tint, opacity: 0.5).colorFilter,
      equals(const ColorFilter.mode(tint, BlendMode.modulate)),
    );
  });

  test('nightTintColor leaves a colour unchanged by day', () {
    const day = Color(0xFF9C7656);

    expect(nightTintColor(day, 0), equals(day));
    expect(nightTintColor(day, -1), equals(day));
  });

  test('nightTintColor dims halfway at a nightness of 0.5', () {
    expect(
      nightTintColor(const Color(0xFF9C7656), 0.5),
      isSameColorAs(const Color(0xFF745B47)),
    );
  });

  test('nightTintColor dims a colour as nightTintPaint dims a sprite', () {
    expect(
      nightTintColor(const Color(0xFFFFFFFF), 1),
      isSameColorAs(spriteNightTint),
    );
    expect(
      nightTintColor(const Color(0x80FFFFFF), 2),
      isSameColorAs(spriteNightTint.withAlpha(0x80)),
    );
    expect(
      nightTintColor(const Color(0xFF000000), 1),
      isSameColorAs(const Color(0xFF000000)),
    );
  });
}
