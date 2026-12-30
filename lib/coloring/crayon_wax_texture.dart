library;

import 'dart:ui';

/// Deterministic wax-grain texture for Crayon strokes.
///
/// Every value here is a pure function of stable stroke identity — the
/// stroke's monotonically increasing `id` and, for multi-point strokes,
/// the segment index along the stroke. No `Random`, clock, frame count,
/// or other mutable state is consulted, so a stroke renders identically
/// on every frame and never shimmers or re-randomises.
///
/// Pencil, Marker, and Eraser strokes never call these helpers: the
/// renderer branches on `stroke.tool == ColoringTool.crayon` only.

/// Maps `(strokeId, segmentIndex, salt)` to a stable value in `[0, 1)`.
///
/// A SplitMix64-style integer mixer over 32-bit-masked inputs. Integer
/// arithmetic only, so the result is identical on every platform and run
/// (unlike `Object.hashCode`, whose seed is randomised per isolate).
double _unitFor(int strokeId, int segmentIndex, int salt) {
  var hash = (strokeId & 0xFFFFFFFF) * 0x9E3779B1;
  hash =
      (hash + (segmentIndex & 0xFFFFFFFF) * 0x85EBCA6B + salt * 0xC2B2AE35) &
      0xFFFFFFFF;
  // SplitMix64 finaliser, folded back to 32 bits.
  hash ^= hash >> 16;
  hash = (hash * 0x7FEB352D) & 0xFFFFFFFF;
  hash ^= hash >> 13;
  hash = (hash * 0x846CA68B) & 0xFFFFFFFF;
  hash ^= hash >> 16;
  return hash / 4294967296.0;
}

/// Wax-grain overlay alpha for one `(strokeId, segmentIndex)` pair.
double _waxGrainAlpha(int strokeId, int segmentIndex) =>
    0.25 + 0.30 * _unitFor(strokeId, segmentIndex, 0x11);

/// Overlay alpha for the wax grain drawn over one segment of a Crayon
/// stroke. Combined with the reduced base-pass alpha this gives a
/// subtle variable opacity along the stroke.
double crayonWaxSegmentAlpha(int strokeId, int segmentIndex) =>
    _waxGrainAlpha(strokeId, segmentIndex);

/// Width, as a fraction of the stroke width, for the wax grain drawn
/// over one segment of a Crayon stroke. Always thinner than the base
/// pass, so grain never extends past the stroke outline.
double crayonWaxSegmentWidthFactor(int strokeId, int segmentIndex) =>
    0.30 + 0.22 * _unitFor(strokeId, segmentIndex, 0x29);

/// Deterministic grain overlay for a single-point Crayon dot.
class CrayonWaxDotGrain {
  /// Creates a dot-grain description.
  const CrayonWaxDotGrain({
    required this.alpha,
    required this.radiusFactor,
    required this.offset,
  });

  /// Overlay alpha, in the same range as [crayonWaxSegmentAlpha].
  final double alpha;

  /// Grain dot radius as a fraction of the base dot radius.
  final double radiusFactor;

  /// Grain dot centre offset as a fraction of the base dot radius.
  /// Bounded so the grain dot always stays inside the base dot.
  final Offset offset;

  @override
  bool operator ==(Object other) =>
      other is CrayonWaxDotGrain &&
      other.alpha == alpha &&
      other.radiusFactor == radiusFactor &&
      other.offset == offset;

  @override
  int get hashCode => Object.hash(alpha, radiusFactor, offset);
}

/// Returns the deterministic wax grain overlay for a single-point dot
/// from [strokeId].
CrayonWaxDotGrain crayonWaxDotGrain(int strokeId) {
  final radiusFactor = 0.50 + 0.18 * _unitFor(strokeId, 0, 0x37);
  // Scale the offset by the spare radius (1 - radiusFactor) so the grain
  // dot's centre plus its radius never extends past the base dot, on
  // either axis, whatever the hash produces.
  final spare = 1.0 - radiusFactor;
  return CrayonWaxDotGrain(
    alpha: _waxGrainAlpha(strokeId, 0),
    radiusFactor: radiusFactor,
    offset: Offset(
      (-1.0 + 2.0 * _unitFor(strokeId, 0, 0x41)) * spare,
      (-1.0 + 2.0 * _unitFor(strokeId, 0, 0x53)) * spare,
    ),
  );
}

/// Splits [points] into one [Path] per segment, partitioning exactly the
/// same smooth quadratic path the renderer draws for the full stroke:
/// interior control points become quadratic segments meeting at shared
/// midpoints, and the final segment is the straight tail to the last
/// point. Drawing each segment with its own deterministic alpha/width
/// therefore varies opacity along the stroke without changing its
/// geometry, so region clipping and the highlight pass are unaffected.
///
/// Returns an empty list for fewer than two points.
List<Path> crayonWaxSegmentPaths(List<Offset> points) {
  if (points.length < 2) return const [];
  if (points.length == 2) {
    return [
      Path()
        ..moveTo(points[0].dx, points[0].dy)
        ..lineTo(points[1].dx, points[1].dy),
    ];
  }

  Offset midpoint(Offset a, Offset b) =>
      Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);

  final segments = <Path>[];
  for (var i = 1; i < points.length - 1; i++) {
    final start = i == 1 ? points.first : midpoint(points[i - 1], points[i]);
    final end = midpoint(points[i], points[i + 1]);
    segments.add(
      Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(points[i].dx, points[i].dy, end.dx, end.dy),
    );
  }
  final tailStart = midpoint(points[points.length - 2], points.last);
  segments.add(
    Path()
      ..moveTo(tailStart.dx, tailStart.dy)
      ..lineTo(points.last.dx, points.last.dy),
  );
  return segments;
}
