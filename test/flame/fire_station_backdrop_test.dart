import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';

void main() {
  test('fireStationBackdropPaint leaves the backdrop untinted by day', () {
    expect(fireStationBackdropPaint(0).colorFilter, isNull);
  });

  test('fireStationBackdropPaint modulates toward the night tint at night', () {
    expect(
      fireStationBackdropPaint(1).colorFilter,
      equals(const ColorFilter.mode(fireStationNightTint, BlendMode.modulate)),
    );
  });
}
