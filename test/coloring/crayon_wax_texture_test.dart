import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/coloring/crayon_wax_texture.dart';

void main() {
  group('crayon wax grain', () {
    test('segment alpha is deterministic for the same stroke and segment', () {
      for (var i = 0; i < 20; i++) {
        expect(
          crayonWaxSegmentAlpha(7, i),
          equals(crayonWaxSegmentAlpha(7, i)),
        );
      }
    });

    test('segment alpha stays in a subtle range and varies along a stroke', () {
      final alphas = [
        for (var i = 0; i < 12; i++) crayonWaxSegmentAlpha(42, i),
      ];
      expect(alphas, everyElement(inInclusiveRange(0.25, 0.55)));
      expect(alphas.toSet(), hasLength(greaterThan(4)));
    });

    test('different strokes get different grain for the same segment', () {
      final alphas = [
        for (var id = 1; id <= 8; id++) crayonWaxSegmentAlpha(id, 0),
      ];
      expect(alphas.toSet(), hasLength(greaterThan(4)));
    });

    test(
      'segment width factor is deterministic and stays thinner than the stroke',
      () {
        for (var i = 0; i < 12; i++) {
          expect(
            crayonWaxSegmentWidthFactor(3, i),
            equals(crayonWaxSegmentWidthFactor(3, i)),
          );
          expect(
            crayonWaxSegmentWidthFactor(3, i),
            inInclusiveRange(0.30, 0.52),
          );
        }
      },
    );

    test('dot grain is deterministic, bounded, and varies by stroke', () {
      for (var id = 1; id <= 8; id++) {
        final grain = crayonWaxDotGrain(id);
        expect(grain, equals(crayonWaxDotGrain(id)));
        expect(grain.alpha, inInclusiveRange(0.25, 0.55));
        expect(grain.radiusFactor, inInclusiveRange(0.50, 0.68));
      }
      // Containment invariant: the grain dot's centre plus its radius
      // must stay inside the base dot on both axes, for many stroke
      // IDs — asserting the component ranges separately would not
      // catch a combination that overflows.
      for (var id = 1; id <= 200; id++) {
        final grain = crayonWaxDotGrain(id);
        expect(
          grain.offset.dx.abs() + grain.radiusFactor,
          lessThanOrEqualTo(1.0),
        );
        expect(
          grain.offset.dy.abs() + grain.radiusFactor,
          lessThanOrEqualTo(1.0),
        );
      }
      final offsets = [
        for (var id = 1; id <= 8; id++) crayonWaxDotGrain(id).offset,
      ];
      expect(offsets.toSet(), hasLength(greaterThan(4)));
    });

    test('segment paths partition the quadratic stroke path exactly', () {
      const points = [
        Offset(100, 100),
        Offset(200, 120),
        Offset(300, 90),
        Offset(420, 160),
      ];
      final segments = crayonWaxSegmentPaths(points);
      expect(segments, hasLength(points.length - 1));

      // Segment 0 starts at the first point, the last segment ends at the
      // last point, and adjacent segments meet at the shared midpoints.
      expect(segments.first.getBounds().topLeft, equals(points.first));
      expect(segments.last.getBounds().bottomRight, equals(points.last));
      for (var i = 0; i < segments.length - 1; i++) {
        final expectedMid = Offset(
          (points[i + 1].dx + points[i + 2].dx) / 2,
          (points[i + 1].dy + points[i + 2].dy) / 2,
        );
        // The end of one segment and the start of the next are the same
        // midpoint, so their bounds share that corner exactly.
        expect(
          segments[i].getBounds().inflate(0.001).contains(expectedMid),
          isTrue,
        );
        expect(
          segments[i + 1].getBounds().inflate(0.001).contains(expectedMid),
          isTrue,
        );
      }
    });

    test('two-point strokes have a single straight segment', () {
      const points = [Offset(10, 20), Offset(90, 80)];
      final segments = crayonWaxSegmentPaths(points);
      expect(segments, hasLength(1));
      expect(
        segments.single.getBounds(),
        equals(Rect.fromPoints(points[0], points[1])),
      );
    });
  });
}
