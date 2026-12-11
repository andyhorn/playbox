import 'dart:ui';

import 'package:flame/components.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';

/// Height of the ground line the painted backdrop's station stands on.
const double fireStationGroundY = 795;

/// The sidewalk people walk on, in stage pixels.
const Rect fireStationSidewalk = Rect.fromLTRB(
  0,
  fireStationGroundY,
  1366,
  885,
);

/// The road the cars drive on, in stage pixels.
const Rect fireStationRoad = Rect.fromLTRB(0, 893, 1366, 1024);

/// A painted town building: its walls, roof colour and window rows.
typedef FireStationBuilding = ({
  Rect walls,
  Color wallColor,
  Color roofColor,
  int windowRows,
});

/// The town buildings standing beside the station, behind the parked truck.
const List<FireStationBuilding> fireStationBuildings = [
  (
    walls: Rect.fromLTRB(592, 470, 762, fireStationGroundY),
    wallColor: Color(0xFFE9C27E),
    roofColor: Color(0xFFB86F4C),
    windowRows: 2,
  ),
  (
    walls: Rect.fromLTRB(782, 410, 948, fireStationGroundY),
    wallColor: Color(0xFF9DBFD3),
    roofColor: Color(0xFF6F8FA8),
    windowRows: 3,
  ),
];

const Color _ink = Color(0xFF6B4A3A);
const Color _windowCream = Color(0xFFFFF4D8);
const Color _sidewalkStone = Color(0xFFE9DCC3);
const Color _sidewalkSeam = Color(0xFFD6C3A2);
const Color _curb = Color(0xFFCDB894);
const Color _asphalt = Color(0xFF9C9C96);
const Color _laneDash = Color(0xFFF4E4B4);

/// The painted street and town buildings of the Fire Station, drawn in the
/// storybook style over the backdrop and dimmed with it by Wind-Down.
class FireStationTownScenery extends PositionComponent {
  /// Creates the scenery covering [size], dimmed by [nightness].
  FireStationTownScenery({required super.size, required this.nightness});

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  @override
  void render(Canvas canvas) {
    canvas.saveLayer(
      Offset.zero & size.toSize(),
      fireStationBackdropPaint(nightness()),
    );
    for (final building in fireStationBuildings) {
      _paintBuilding(canvas, building);
    }
    _paintSidewalk(canvas);
    _paintRoad(canvas);
    canvas.restore();
  }

  void _paintBuilding(Canvas canvas, FireStationBuilding building) {
    final walls = building.walls;
    final outline = _outlinePaint(3);
    final wallShape = RRect.fromRectAndCorners(
      walls,
      topLeft: const Radius.circular(10),
      topRight: const Radius.circular(10),
    );
    canvas
      ..drawRRect(wallShape, Paint()..color = building.wallColor)
      ..drawRRect(wallShape, outline);

    final roof = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        walls.left - 10,
        walls.top - 14,
        walls.right + 10,
        walls.top + 12,
      ),
      const Radius.circular(8),
    );
    canvas
      ..drawRRect(roof, Paint()..color = building.roofColor)
      ..drawRRect(roof, outline);

    const windowSize = Size(38, 44);
    const rowGap = 64.0;
    final columns = [
      walls.left + walls.width * 0.3,
      walls.left + walls.width * 0.7,
    ];
    for (var row = 0; row < building.windowRows; row++) {
      final centerY = walls.top + 58 + row * rowGap;
      for (final centerX in columns) {
        _paintWindow(canvas, Offset(centerX, centerY), windowSize);
      }
    }

    final door = RRect.fromRectAndCorners(
      Rect.fromCenter(
        center: Offset(walls.center.dx, walls.bottom - 34),
        width: 44,
        height: 68,
      ),
      topLeft: const Radius.circular(20),
      topRight: const Radius.circular(20),
    );
    canvas
      ..drawRRect(door, Paint()..color = building.roofColor)
      ..drawRRect(door, outline);
  }

  void _paintWindow(Canvas canvas, Offset center, Size size) {
    final pane = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: size.width, height: size.height),
      const Radius.circular(6),
    );
    final mullion = _outlinePaint(2);
    canvas
      ..drawRRect(pane, Paint()..color = _windowCream)
      ..drawRRect(pane, _outlinePaint(2.5))
      ..drawLine(
        Offset(center.dx, center.dy - size.height / 2),
        Offset(center.dx, center.dy + size.height / 2),
        mullion,
      )
      ..drawLine(
        Offset(center.dx - size.width / 2, center.dy),
        Offset(center.dx + size.width / 2, center.dy),
        mullion,
      );
  }

  void _paintSidewalk(Canvas canvas) {
    canvas.drawRect(fireStationSidewalk, Paint()..color = _sidewalkStone);
    final seam = Paint()
      ..color = _sidewalkSeam
      ..strokeWidth = 2;
    for (var x = 60.0; x < fireStationSidewalk.right; x += 120) {
      canvas.drawLine(
        Offset(x, fireStationSidewalk.top + 6),
        Offset(x - 14, fireStationSidewalk.bottom - 4),
        seam,
      );
    }
    final curb = Rect.fromLTRB(
      0,
      fireStationSidewalk.bottom,
      1366,
      fireStationRoad.top,
    );
    canvas.drawRect(curb, Paint()..color = _curb);
  }

  void _paintRoad(Canvas canvas) {
    canvas
      ..drawRect(fireStationRoad, Paint()..color = _asphalt)
      ..drawLine(
        fireStationRoad.topLeft,
        fireStationRoad.topRight,
        _outlinePaint(2),
      );
    final dash = Paint()..color = _laneDash;
    final dashY = fireStationRoad.top + 12;
    for (var x = 20.0; x < fireStationRoad.right; x += 96) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, dashY, 56, 6),
          const Radius.circular(3),
        ),
        dash,
      );
    }
  }

  Paint _outlinePaint(double width) => Paint()
    ..color = _ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round;
}
