import 'dart:ui';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_typography.dart';

void main() {
  test('ActivityTypography builds Andika Bold Flutter TextStyle with open-top 4 cv04 feature', () {
    final style = ActivityTypography.singleGlyphStyle();

    expect(style.fontFamily, equals('Andika'));
    expect(style.fontWeight, equals(FontWeight.w700));
    expect(style.color, equals(const Color(0xFF1E293B)));
    expect(style.fontSize, equals(144));
    expect(style.fontFeatures, contains(const FontFeature('cv04', 1)));

    final twoDigit = ActivityTypography.twoDigitStyle();
    expect(twoDigit.fontSize, equals(124));
    expect(twoDigit.fontFeatures, contains(const FontFeature('cv04', 1)));

    final pair = ActivityTypography.letterPairStyle();
    expect(pair.fontSize, equals(112));
    expect(pair.fontFeatures, contains(const FontFeature('cv04', 1)));

    final counter = ActivityTypography.counterStyle();
    expect(counter.fontSize, equals(136));
    expect(counter.fontFeatures, contains(const FontFeature('cv04', 1)));
  });

  test('ActivityTypography builds Flame TextPaint with Andika Bold and cv04 open-top 4', () {
    final paint = ActivityTypography.flameTextPaint(fontSize: 144);
    final style = paint.style;

    expect(style.fontFamily, equals('Andika'));
    expect(style.fontWeight, equals(FontWeight.w700));
    expect(style.fontSize, equals(144));
    expect(style.color, equals(const Color(0xFF1E293B)));
    expect(style.fontFeatures, contains(const FontFeature('cv04', 1)));
  });
}
