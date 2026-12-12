import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/extensions.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/controllers/fire_station_road_stops.dart';
import 'package:playbox/flame/hotspot_component.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

/// The Move & Go obstacle sprite drawn for a Road Stop of [kind].
String roadStopSpriteFile(RoadStopKind kind) => switch (kind) {
  RoadStopKind.car => WorldAssets.moveObstacleCar,
  RoadStopKind.redLight => WorldAssets.moveObstacleTrafficLight,
  RoadStopKind.dog => WorldAssets.moveObstaclePet,
};

/// A Road Stop on the Journey: the car pulls aside, the red light's lamp
/// turns green, or the dog trots off once a tap clears it.
class RoadStopComponent extends HotspotComponent<RoadStopKind>
    with SpriteLoader, BundledSprite {
  /// Creates the drawing of [stop], dimmed by [nightness].
  RoadStopComponent({required this.stop, required this.nightness})
    : super(hotspot: stop.hotspot, size: stop.artRect.size.toVector2());

  /// The controller's Road Stop this component draws.
  final RoadStop stop;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  static const double _clearSeconds = 0.8;
  static const Offset _carPullAside = Offset(60, 150);
  static const Offset _dogTrotOff = Offset(320, 170);

  // Centres of the red, yellow and green lamps as fractions of the
  // 127×300 traffic light sprite, and their radius as a fraction of its
  // width.
  static const List<Offset> _lampFractions = [
    Offset(0.38, 0.2),
    Offset(0.38, 0.415),
    Offset(0.38, 0.625),
  ];
  static const double _lampRadiusFraction = 0.22;
  static const Color _lampOff = Color(0xFF3B3632);
  static const Color _red = Color(0xFFE5483B);
  static const Color _green = Color(0xFF4CC266);

  double _clearedFor = 0;

  @override
  String get spriteAssetFile => roadStopSpriteFile(stop.kind);

  /// How far the clear reaction has played, from 0 (not cleared) to 1.
  double get clearProgress => math.min(1, _clearedFor / _clearSeconds);

  /// Pulses the stop once, for a nudge.
  void pulse() {
    stage.playBounceEffect(this, targetScale: Vector2.all(1.12));
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (stop.isCleared) _clearedFor += dt;
  }

  @override
  void render(Canvas canvas) {
    switch (stop.kind) {
      case RoadStopKind.car:
        _renderMoved(canvas, _carPullAside, fade: false);
      case RoadStopKind.dog:
        _renderMoved(canvas, _dogTrotOff, fade: true);
      case RoadStopKind.redLight:
        _renderSprite(canvas);
        _paintLamps(canvas);
    }
  }

  void _renderMoved(Canvas canvas, Offset away, {required bool fade}) {
    final eased = 1 - math.pow(1 - clearProgress, 2).toDouble();
    final hop = fade ? -40 * math.sin(math.pi * clearProgress * 3).abs() : 0;
    canvas.save();
    canvas.translate(away.dx * eased, away.dy * eased + hop * (1 - eased));
    if (fade && clearProgress > 0) {
      final alpha = (1 - clearProgress).clamp(0.0, 1.0);
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
      _renderSprite(canvas);
      canvas.restore();
    } else {
      _renderSprite(canvas);
    }
    canvas.restore();
  }

  void _renderSprite(Canvas canvas) {
    renderSpriteOrFallback(canvas, nightness: nightness(), keepAspect: true);
  }

  void _paintLamps(Canvas canvas) {
    final art = fittedSpriteRect(Offset.zero & size.toSize());
    final radius = art.width * _lampRadiusFraction;
    final lit = stop.isCleared ? 2 : 0;
    for (var lamp = 0; lamp < _lampFractions.length; lamp++) {
      final fraction = _lampFractions[lamp];
      final center = Offset(
        art.left + art.width * fraction.dx,
        art.top + art.height * fraction.dy,
      );
      final color = lamp == lit
          ? (stop.isCleared ? _green : _red)
          : _lampOff.withValues(alpha: 0.85);
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = nightTintColor(color, nightness()),
      );
    }
  }
}
