import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Region of the Fire Station sky that stays open, in viewport pixels.
const Rect fireStationOpenSky = Rect.fromLTRB(0, 0, 960, 180);

/// Colour the Fire Station clouds are modulated toward at full Wind-Down.
const Color fireStationNightTint = Color(0xFF4A5A7A);

/// How far the far skyline strip moves for each pixel the camera moves.
const double fireStationFarStripFactor = 0.25;

/// How far the near trees-and-houses strip moves for each pixel the camera
/// moves.
const double fireStationNearStripFactor = 0.55;

/// A drifting cloud layer: its image, its top-left in World pixels, and its
/// drift cycle in seconds and radians.
typedef FireStationCloudLayer = ({
  String imageFile,
  Offset offset,
  double period,
  double phase,
});

/// The four drifting cloud layers, one per entry in
/// [WorldAssets.fireStationClouds]. Each rests where its cloud Hotspot sits
/// in `fireStationCloudArt`.
const List<FireStationCloudLayer> fireStationCloudLayers = [
  (
    imageFile: WorldAssets.fireStationCloud1,
    offset: Offset(300, 40),
    period: 11,
    phase: 0,
  ),
  (
    imageFile: WorldAssets.fireStationCloud2,
    offset: Offset(60, 300),
    period: 13,
    phase: 1.6,
  ),
  (
    imageFile: WorldAssets.fireStationCloud3,
    offset: Offset(700, 50),
    period: 10,
    phase: 3.2,
  ),
  (
    imageFile: WorldAssets.fireStationCloud4,
    offset: Offset(650, 218),
    period: 14,
    phase: 4.8,
  ),
];

/// A layer drawn behind the World in viewport space that scrolls sideways by
/// [factor] times the camera's movement: 0 holds still, 1 keeps pace with
/// the road.
abstract class FireStationParallaxLayer extends PositionComponent {
  /// Creates a layer covering [size] that reads the camera's left edge from
  /// [cameraLeft] and dims by [nightness].
  FireStationParallaxLayer({
    required Size size,
    required this.factor,
    required this.cameraLeft,
    required this.nightness,
  }) : super(size: Vector2(size.width, size.height));

  /// Pixels this layer moves for each pixel the camera moves.
  final double factor;

  /// Returns the World x of the camera's left edge.
  final double Function() cameraLeft;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  /// How far this layer has moved left on screen.
  double get screenShift => cameraLeft() * factor;

  /// Paints the layer shifted [shift] pixels left, dimmed by [night].
  void paintLayer(Canvas canvas, double shift, double night);

  @override
  void render(Canvas canvas) => paintLayer(canvas, screenShift, nightness());
}

/// The sky: a still gradient behind everything.
class FireStationSky extends FireStationParallaxLayer {
  /// Creates the sky covering [size].
  FireStationSky({
    required super.size,
    required super.cameraLeft,
    required super.nightness,
  }) : super(factor: 0);

  static const Color _top = Color(0xFF7EC3F0);
  static const Color _bottom = Color(0xFFD7EEFB);

  @override
  void paintLayer(Canvas canvas, double shift, double night) {
    final rect = Offset.zero & size.toSize();
    final paint = Paint()
      ..shader = Gradient.linear(rect.topCenter, rect.bottomCenter, [
        nightTintColor(_top, night),
        nightTintColor(_bottom, night),
      ]);
    canvas.drawRect(rect, paint);
  }
}

/// A row of shapes that repeats every [period] pixels along a strip whose
/// bottom edge sits at [baseY].
abstract class _RepeatingStrip extends FireStationParallaxLayer {
  _RepeatingStrip({
    required super.size,
    required super.factor,
    required super.cameraLeft,
    required super.nightness,
  });

  double get period;

  double get baseY => FireStationController.roadBand.top;

  void paintTile(Canvas canvas, double left, double night);

  @override
  void paintLayer(Canvas canvas, double shift, double night) {
    final firstLeft = -(shift % period);
    for (var left = firstLeft; left < size.x; left += period) {
      paintTile(canvas, left, night);
    }
  }
}

/// The far town skyline, scrolling slowly.
class FireStationFarStrip extends _RepeatingStrip {
  /// Creates the skyline covering [size].
  FireStationFarStrip({
    required super.size,
    required super.cameraLeft,
    required super.nightness,
  }) : super(factor: fireStationFarStripFactor);

  static const Color _building = Color(0xFF9DB4C8);
  static const Color _window = Color(0xFFC9D8E4);
  static const List<({double x, double width, double height})> _skyline = [
    (x: 0, width: 110, height: 250),
    (x: 120, width: 80, height: 330),
    (x: 210, width: 130, height: 210),
    (x: 350, width: 90, height: 370),
    (x: 450, width: 120, height: 280),
  ];

  @override
  double get period => 600;

  @override
  void paintTile(Canvas canvas, double left, double night) {
    final body = Paint()..color = nightTintColor(_building, night);
    final window = Paint()..color = nightTintColor(_window, night);
    for (final block in _skyline) {
      final rect = Rect.fromLTWH(
        left + block.x,
        baseY - block.height,
        block.width,
        block.height,
      );
      canvas.drawRect(rect, body);
      for (var y = rect.top + 24; y < rect.bottom - 40; y += 48) {
        canvas.drawRect(Rect.fromLTWH(rect.left + 18, y, 18, 22), window);
        canvas.drawRect(Rect.fromLTWH(rect.right - 36, y, 18, 22), window);
      }
    }
  }
}

/// The near trees and houses, scrolling faster than the skyline but slower
/// than the road.
class FireStationNearStrip extends _RepeatingStrip {
  /// Creates the trees and houses covering [size].
  FireStationNearStrip({
    required super.size,
    required super.cameraLeft,
    required super.nightness,
  }) : super(factor: fireStationNearStripFactor);

  static const Color _grass = Color(0xFF8CC572);
  static const Color _leaves = Color(0xFF5FA352);
  static const Color _trunk = Color(0xFF8A6243);
  static const Color _wall = Color(0xFFF2D7A6);
  static const Color _roof = Color(0xFFC9705A);

  @override
  double get period => 480;

  @override
  void paintTile(Canvas canvas, double left, double night) {
    final grass = Paint()..color = nightTintColor(_grass, night);
    final leaves = Paint()..color = nightTintColor(_leaves, night);
    final trunk = Paint()..color = nightTintColor(_trunk, night);
    final wall = Paint()..color = nightTintColor(_wall, night);
    final roof = Paint()..color = nightTintColor(_roof, night);

    canvas.drawRect(
      Rect.fromLTRB(left, baseY - 40, left + period, baseY),
      grass,
    );

    canvas.drawRect(Rect.fromLTWH(left + 50, baseY - 150, 22, 110), trunk);
    canvas.drawCircle(Offset(left + 61, baseY - 180), 62, leaves);

    final house = Rect.fromLTWH(left + 170, baseY - 170, 170, 130);
    canvas.drawRect(house, wall);
    final roofPath = Path()
      ..moveTo(house.left - 18, house.top)
      ..lineTo(house.center.dx, house.top - 80)
      ..lineTo(house.right + 18, house.top)
      ..close();
    canvas.drawPath(roofPath, roof);

    canvas.drawRect(Rect.fromLTWH(left + 400, baseY - 120, 18, 80), trunk);
    canvas.drawCircle(Offset(left + 409, baseY - 140), 48, leaves);
  }
}

/// The road in the World, from the station out to the far end.
class FireStationRoadComponent extends PositionComponent {
  /// Creates the road over [FireStationController.roadBand], dimmed by
  /// [nightness].
  FireStationRoadComponent({required this.nightness})
    : super(
        position: FireStationController.roadBand.topLeft.toVector2(),
        size: FireStationController.roadBand.size.toVector2(),
      );

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  static const Color _pavement = Color(0xFFCFC8BC);
  static const Color _asphalt = Color(0xFF5E6268);
  static const Color _lane = Color(0xFFF4E9B8);
  static const double _dashLength = 70;
  static const double _dashGap = 60;

  @override
  void render(Canvas canvas) {
    final night = nightness();
    final origin = FireStationController.roadBand.topLeft;
    final band = Offset.zero & size.toSize();
    final asphalt = FireStationController.roadAsphalt.shift(-origin);
    final pavement = Rect.fromLTRB(0, 0, band.width, asphalt.top);
    final bay = FireStationController.bayRect;
    // The bay opens onto the road, so the parked truck's wheels reach the
    // asphalt across the pavement.
    final driveway = Rect.fromLTRB(
      bay.left - origin.dx,
      0,
      bay.right - origin.dx,
      asphalt.top,
    );
    final asphaltPaint = Paint()..color = nightTintColor(_asphalt, night);
    canvas
      ..drawRect(pavement, Paint()..color = nightTintColor(_pavement, night))
      ..drawRect(asphalt, asphaltPaint)
      ..drawRect(driveway, asphaltPaint);

    final lane = Paint()..color = nightTintColor(_lane, night);
    final laneY = asphalt.center.dy - 5;
    for (var x = 0.0; x < band.width; x += _dashLength + _dashGap) {
      canvas.drawRect(Rect.fromLTWH(x, laneY, _dashLength, 10), lane);
    }
  }
}

/// The fire station building with its open bay, at the left end of the
/// World.
class FireStationBuildingComponent extends PositionComponent {
  /// Creates the station over [FireStationController.stationRect], dimmed by
  /// [nightness].
  FireStationBuildingComponent({required this.nightness})
    : super(
        position: FireStationController.stationRect.topLeft.toVector2(),
        size: FireStationController.stationRect.size.toVector2(),
      );

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  static const Color _brick = Color(0xFFC6463A);
  static const Color _trim = Color(0xFFF3E6CF);
  static const Color _bay = Color(0xFF3A2F2C);
  static const Color _window = Color(0xFFBFE3F5);

  @override
  void render(Canvas canvas) {
    final night = nightness();
    final station = FireStationController.stationRect;
    final body = Offset.zero & size.toSize();
    final bay = FireStationController.bayRect.shift(-station.topLeft);
    final sign = Rect.fromLTWH(
      body.left + 40,
      body.top + 24,
      body.width - 80,
      50,
    );
    final trimPaint = Paint()..color = nightTintColor(_trim, night);
    final windowPaint = Paint()..color = nightTintColor(_window, night);

    canvas
      ..drawRect(body, Paint()..color = nightTintColor(_brick, night))
      ..drawRect(sign, trimPaint)
      ..drawRect(bay.inflate(12), trimPaint)
      ..drawRect(bay, Paint()..color = nightTintColor(_bay, night));
    for (final x in [body.left + 30, body.right - 90]) {
      canvas.drawRect(Rect.fromLTWH(x, body.top + 110, 60, 60), windowPaint);
    }
  }
}
