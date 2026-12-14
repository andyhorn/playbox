import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Where the parts of the Fire Truck's `FireTruck` artboard land in the
/// World, for a truck centred on [center], fitted into [size] and mirrored
/// when it faces left.
@immutable
class FireTruckGeometry {
  /// Creates the geometry of a truck centred on [center] and fitted into
  /// [size], facing right when [facingRight].
  const FireTruckGeometry({
    required this.center,
    required this.size,
    required this.facingRight,
  });

  /// Centre of the truck in World space.
  final Offset center;

  /// Display size the truck art is fitted into.
  final Size size;

  /// Whether the truck faces right.
  final bool facingRight;

  static const double _hitPadding = 20.0;

  static const Size _artSize = Size(260, 154);

  static const double _artAspect = 260 / 154;

  // The mouth of `NozzleTip` in the 260×154 `FireTruck` artboard.
  static const Offset _nozzleArtFraction = Offset(0.895, 0.071);

  // The `Ladder` node's pivot and rail length in the `FireTruck` artboard,
  // and its rotation in the `ladder6` pose at full lift.
  static const Offset _ladderPivotArt = Offset(30, 28);
  static const double _ladderLengthArt = 130;
  static const double _ladderFullLiftRadians = 0.4537856055185257;

  // Covers the ladder from down to fully raised, with room for a finger, and
  // stops at the top of the truck's body.
  static const Rect _ladderTouchArt = Rect.fromLTRB(14, -44, 168, 44);

  // Where the bottoms of the `WheelFront` and `WheelRear` circles touch the
  // ground in the `FireTruck` artboard.
  static const double _wheelGroundArtY = 144;

  /// The water nozzle on the truck's roof.
  Offset get nozzle => _artToWorld(
    Offset(
      _nozzleArtFraction.dx * _artSize.width,
      _nozzleArtFraction.dy * _artSize.height,
    ),
  );

  /// Where the tip of the ladder is when it is raised by [lift], from 0
  /// (down) to 1 (fully raised).
  Offset ladderTip(double lift) {
    final angle = _ladderFullLiftRadians * lift;
    final tipArt =
        _ladderPivotArt +
        Offset(math.cos(angle), -math.sin(angle)) * _ladderLengthArt;
    return _artToWorld(tipArt);
  }

  /// The ladder's touch area, covering it from down to fully raised.
  Rect get ladderHitRect => Rect.fromPoints(
    _artToWorld(_ladderTouchArt.topLeft),
    _artToWorld(_ladderTouchArt.bottomRight),
  );

  /// The World y where the truck's wheels touch the ground.
  double get groundY => _artToWorld(const Offset(0, _wheelGroundArtY)).dy;

  /// The truck's touch area: its display box plus a little padding.
  Rect get hitRect => Rect.fromCenter(
    center: center,
    width: size.width + _hitPadding * 2,
    height: size.height + _hitPadding * 2,
  );

  Offset _artToWorld(Offset artPoint) {
    final artWidth = math.min(size.width, size.height * _artAspect);
    final scale = artWidth / _artSize.width;
    final art = Rect.fromCenter(
      center: center,
      width: artWidth,
      height: _artSize.height * scale,
    );
    final fromLeft = facingRight ? artPoint.dx : _artSize.width - artPoint.dx;
    return Offset(art.left + fromLeft * scale, art.top + artPoint.dy * scale);
  }
}
