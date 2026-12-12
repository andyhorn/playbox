import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/extensions.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/controllers/fire_station_hotspots.dart';
import 'package:playbox/flame/hotspot_component.dart';
import 'package:playbox/flame/night_tint.dart';

/// The station dog, a Flame-painted placeholder until the art pass. It wags
/// its tail each time it reacts, and shows a Zzz while the scene sleeps.
class StationDogComponent extends HotspotComponent<StationHotspotKind> {
  /// Creates the dog drawn for [hotspot], dimmed by [nightness], with a Zzz
  /// while [isAsleep].
  StationDogComponent({
    required super.hotspot,
    required this.nightness,
    required this.isAsleep,
  }) : super(size: fireStationDogArt.size.toVector2());

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  /// Returns whether the scene sleeps at Night.
  final bool Function() isAsleep;

  static const Color _zzz = Color(0xFFFFF59D);

  double _time = 0;

  /// Whether the dog shows its Zzz.
  bool get isShowingZzz => isAsleep();

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  static const Color _coat = Color(0xFFC08A55);
  static const Color _ear = Color(0xFF7A5232);
  static const Color _nose = Color(0xFF2E2420);

  late final _DogTail _tail = _DogTail(nightness: nightness)
    ..position = Vector2(size.x * 0.2, size.y * 0.5);

  /// Whether the tail is wagging.
  bool get isWagging => _tail.children.whereType<RotateEffect>().isNotEmpty;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    add(_tail);
  }

  @override
  void onReactionStarted() {
    for (final wag in _tail.children.whereType<RotateEffect>().toList()) {
      wag.removeFromParent();
    }
    _tail.angle = 0;
    _tail.add(
      RotateEffect.by(
        0.7,
        EffectController(duration: 0.09, reverseDuration: 0.09, repeatCount: 4),
      ),
    );
  }

  @override
  void render(Canvas canvas) {
    final night = nightness();
    final coat = Paint()..color = nightTintColor(_coat, night);
    final ear = Paint()..color = nightTintColor(_ear, night);
    final nose = Paint()..color = nightTintColor(_nose, night);
    final body = Rect.fromLTWH(
      size.x * 0.18,
      size.y * 0.4,
      size.x * 0.55,
      size.y * 0.36,
    );

    canvas
      ..drawOval(body, coat)
      ..drawRect(
        Rect.fromLTWH(
          body.left + 8,
          body.center.dy,
          12,
          size.y - body.center.dy,
        ),
        coat,
      )
      ..drawRect(
        Rect.fromLTWH(
          body.right - 22,
          body.center.dy,
          12,
          size.y - body.center.dy,
        ),
        coat,
      )
      ..drawCircle(Offset(size.x * 0.76, size.y * 0.34), size.y * 0.2, coat)
      ..drawOval(
        Rect.fromLTWH(size.x * 0.66, size.y * 0.2, size.x * 0.1, size.y * 0.3),
        ear,
      )
      ..drawCircle(Offset(size.x * 0.92, size.y * 0.38), 5, nose);
    if (isShowingZzz) _paintZzz(canvas);
  }

  void _paintZzz(Canvas canvas) {
    final head = Offset(size.x * 0.8, size.y * 0.05);
    final bob = math.sin(_time * 2) * 4;
    final stroke = Paint()
      ..color = _zzz
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < 3; i++) {
      final letterSize = 12.0 + i * 5;
      final topLeft = head.translate(i * 16.0, -i * 20.0 + bob);
      final letter = Path()
        ..moveTo(topLeft.dx, topLeft.dy)
        ..lineTo(topLeft.dx + letterSize, topLeft.dy)
        ..lineTo(topLeft.dx, topLeft.dy + letterSize)
        ..lineTo(topLeft.dx + letterSize, topLeft.dy + letterSize);
      canvas.drawPath(letter, stroke);
    }
  }
}

class _DogTail extends PositionComponent {
  _DogTail({required this.nightness})
    : super(size: Vector2(10, 34), anchor: Anchor.bottomCenter);

  final double Function() nightness;

  static const Color _tail = Color(0xFFA9723F);

  @override
  void render(Canvas canvas) {
    final rect = Offset.zero & size.toSize();
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(5)),
      Paint()..color = nightTintColor(_tail, nightness()),
    );
  }
}

/// The station bell, a Flame-painted placeholder until the art pass. It
/// swings each time it reacts.
class StationBellComponent extends HotspotComponent<StationHotspotKind> {
  /// Creates the bell drawn for [hotspot], dimmed by [nightness].
  StationBellComponent({required super.hotspot, required this.nightness})
    : super(size: fireStationBellArt.size.toVector2());

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  static const Color _brass = Color(0xFFE1B341);
  static const Color _bracket = Color(0xFF4D4D4D);

  @override
  void onReactionStarted() {
    for (final swing in children.whereType<RotateEffect>().toList()) {
      swing.removeFromParent();
    }
    angle = 0;
    add(
      RotateEffect.by(
        0.35,
        EffectController(duration: 0.12, reverseDuration: 0.12, repeatCount: 2),
      ),
    );
  }

  @override
  void render(Canvas canvas) {
    final night = nightness();
    final brass = Paint()..color = nightTintColor(_brass, night);
    final bell = Path()
      ..moveTo(size.x * 0.3, size.y * 0.2)
      ..quadraticBezierTo(size.x * 0.5, 0, size.x * 0.7, size.y * 0.2)
      ..lineTo(size.x * 0.95, size.y * 0.8)
      ..lineTo(size.x * 0.05, size.y * 0.8)
      ..close();

    canvas
      ..drawRect(
        Rect.fromLTWH(size.x * 0.45, 0, size.x * 0.1, size.y * 0.15),
        Paint()..color = nightTintColor(_bracket, night),
      )
      ..drawPath(bell, brass)
      ..drawCircle(Offset(size.x * 0.5, size.y * 0.88), size.x * 0.1, brass);
  }
}

/// The station's bay door: Flame-painted slats that roll down over the
/// doorway, behind the parked Fire Truck, and back up into the roller
/// housing above it, which is where a tap rolls the door.
class BayDoorComponent extends PositionComponent {
  /// Creates the door over [FireStationController.bayRect], following
  /// [isOpen] and dimmed by [nightness].
  BayDoorComponent({required this.isOpen, required this.nightness})
    : super(
        position: FireStationController.bayRect.topLeft.toVector2(),
        size: FireStationController.bayRect.size.toVector2(),
      );

  /// Returns whether the controller has the door rolled up.
  final bool Function() isOpen;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  /// How long the door takes to roll all the way up or down, in seconds.
  static const double rollSeconds = 1;

  static const Color _slat = Color(0xFFD9DCE0);
  static const Color _seam = Color(0xFF9AA0A8);
  static const Color _roller = Color(0xFF7D838C);
  static const double _slatHeight = 26;
  static const double _rollerHeight = 26;

  double _closedFraction = 0;

  /// How far the door is rolled down, from 0 (up) to 1 (down).
  double get closedFraction => _closedFraction;

  @override
  void update(double dt) {
    super.update(dt);
    final target = isOpen() ? 0.0 : 1.0;
    final step = dt / rollSeconds;
    final gap = target - _closedFraction;
    _closedFraction = gap.abs() <= step
        ? target
        : _closedFraction + step * gap.sign;
  }

  @override
  void render(Canvas canvas) {
    final night = nightness();
    final slat = Paint()..color = nightTintColor(_slat, night);
    final seam = Paint()
      ..color = nightTintColor(_seam, night)
      ..strokeWidth = 3;
    final drop = size.y * _closedFraction;

    if (drop > 0) {
      canvas.drawRect(Rect.fromLTWH(0, 0, size.x, drop), slat);
      for (var y = drop; y > 0; y -= _slatHeight) {
        canvas.drawLine(Offset(0, y), Offset(size.x, y), seam);
      }
    }
    final roller = Paint()..color = nightTintColor(_roller, night);
    final housing = fireStationBayDoorTarget.shift(
      -FireStationController.bayRect.topLeft,
    );
    canvas
      ..drawRect(
        Rect.fromLTWH(0, -_rollerHeight, size.x, _rollerHeight),
        roller,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(housing, const Radius.circular(18)),
        roller,
      );
    for (var y = housing.top + _slatHeight; y < housing.bottom; y += _slatHeight) {
      canvas.drawLine(
        Offset(housing.left + 12, y),
        Offset(housing.right - 12, y),
        seam,
      );
    }
  }
}

/// The station's alarm light, painted over the station sprite. It flashes
/// while the alarm rings, so a Quiet Mode Dispatch still shows the alarm.
class StationAlarmLightComponent extends PositionComponent {
  /// Creates the light, flashing while [isOn] and dimmed by [nightness].
  StationAlarmLightComponent({required this.isOn, required this.nightness})
    : super(
        position: _center.toVector2(),
        size: Vector2.all(_diameter),
        anchor: Anchor.center,
      );

  /// Returns whether the controller has the alarm light on.
  final bool Function() isOn;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  /// How long the light stays lit, and then dark, in each flash, in seconds.
  static const double flashSeconds = 0.25;

  // On the station's sign, clear of the bay door's roller housing and the
  // bell.
  static const Offset _center = Offset(270, 470);
  static const double _diameter = 56;
  static const Color _lit = Color(0xFFFF3B30);
  static const Color _dark = Color(0xFF7A2A26);
  static const Color _glow = Color(0x66FF6B5E);

  double _onFor = 0;

  /// Whether the light is lit right now, flashing while it is on.
  bool get isLit => isOn() && (_onFor / flashSeconds).floor().isEven;

  @override
  void update(double dt) {
    super.update(dt);
    _onFor = isOn() ? _onFor + dt : 0;
  }

  @override
  void render(Canvas canvas) {
    final center = Offset(size.x / 2, size.y / 2);
    final radius = size.x / 2;
    final lit = isLit;
    if (lit) {
      canvas.drawCircle(
        center,
        radius * 1.6,
        Paint()
          ..color = _glow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    final lamp = nightTintColor(lit ? _lit : _dark, nightness());
    canvas.drawCircle(center, radius, Paint()..color = lamp);
  }
}
