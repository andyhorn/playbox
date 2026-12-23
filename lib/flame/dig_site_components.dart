import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/dig_site_controller.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

/// Dump Truck fallback sprite layer with rubble rocks in its bed and hue tint
/// per Load.
class DumpTruckToyComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates the Dump Truck bound to [controller].
  DumpTruckToyComponent({
    required this.controller,
    required this.nightness,
  }) : super(
         anchor: Anchor.bottomCenter,
         position: controller.truckGroundPoint.toVector2(),
         size: DigSiteController.truckSize.toVector2(),
       );

  /// Controller supplying the truck position, rock count and hue shift.
  final DigSiteController controller;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  static const List<Offset> _rockSpots = [
    Offset(0.17, 0.275),
    Offset(0.30, 0.280),
    Offset(0.42, 0.270),
    Offset(0.23, 0.205),
    Offset(0.36, 0.200),
    Offset(0.30, 0.135),
  ];
  static const List<double> _rockRadii = [
    0.072,
    0.076,
    0.070,
    0.068,
    0.072,
    0.066,
  ];
  static const List<Color> _rockColors = [
    Color(0xFFA89A8C),
    Color(0xFFC2B5A3),
    Color(0xFF8F8A84),
  ];

  final Paint _rockPaint = Paint();
  final Paint _rockHighlightPaint = Paint()..color = const Color(0x38FFFFFF);
  final Paint _rockShadowPaint = Paint()..color = const Color(0x2E3A2E24);
  final Paint _rockOutlinePaint = Paint()
    ..color = const Color(0xFF5A4032)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  double _appliedHue = double.nan;
  double _appliedDim = double.nan;
  ColorFilter? _combinedFilter;
  Path? _cachedBedClip;
  double _cachedBedW = double.nan;
  double _cachedBedH = double.nan;

  @override
  String get spriteAssetFile => WorldAssets.dumpTruckSprite;

  /// Plays a squash-and-stretch bounce.
  void bounce({Vector2? targetScale}) {
    stage.playBounceEffect(this, targetScale: targetScale);
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final hue = controller.truckHueDegrees;

    final loaded = sprite;
    if (loaded != null) {
      if (hue != _appliedHue || dim != _appliedDim) {
        _appliedHue = hue;
        _appliedDim = dim;
        _combinedFilter = hue == 0
            ? null
            : _hueRotation(hue, nightness: dim);
      }
      final paint = hue == 0
          ? nightTintPaint(dim, spriteNightTint)
          : (Paint()
            ..filterQuality = FilterQuality.medium
            ..colorFilter = _combinedFilter);
      final box = Rect.fromLTWH(0, 0, size.x, size.y);
      final drawn = fittedSpriteRect(box);
      loaded.render(
        canvas,
        position: Vector2(drawn.left, drawn.top),
        size: Vector2(drawn.width, drawn.height),
        overridePaint: paint,
      );
    } else {
      renderSpriteOrFallback(
        canvas,
        nightness: dim,
        keepAspect: true,
      );
    }

    _renderRocks(canvas, dim);
  }

  /// Clip path whose bottom follows the inner near lip of the dump truck bed
  /// (measured from `assets/images/dump_truck.png`), so rocks tuck cleanly
  /// behind the front yellow wall while mounding above the rim.
  Path _bedInteriorClip() {
    final w = size.x;
    final h = size.y;
    if (_cachedBedClip == null || w != _cachedBedW || h != _cachedBedH) {
      _cachedBedW = w;
      _cachedBedH = h;
      _cachedBedClip = Path()
        ..moveTo(0.03 * w, -0.15 * h)
        ..lineTo(0.555 * w, -0.15 * h)
        ..lineTo(0.555 * w, 0.115 * h)
        ..quadraticBezierTo(0.525 * w, 0.215 * h, 0.465 * w, 0.295 * h)
        ..lineTo(0.045 * w, 0.295 * h)
        ..close();
    }
    return _cachedBedClip!;
  }

  void _renderRocks(Canvas canvas, double dim) {
    final visibleRocks = math.min(controller.rockCount, _rockSpots.length);
    if (visibleRocks <= 0) return;

    canvas.save();
    canvas.clipPath(_bedInteriorClip());
    for (var i = 0; i < visibleRocks; i++) {
      final spot = _rockSpots[i];
      final center = Offset(spot.dx * size.x, spot.dy * size.y);
      final radius = _rockRadii[i] * size.x;
      final rockRect = Rect.fromCenter(
        center: center,
        width: radius * 2.15,
        height: radius * 1.72,
      );
      _rockPaint.color = nightTintColor(
        _rockColors[i % _rockColors.length],
        dim,
      );
      canvas.drawOval(rockRect, _rockPaint);
      canvas.drawOval(
        rockRect.shift(Offset(0, radius * 0.35)).deflate(radius * 0.15),
        _rockShadowPaint,
      );
      canvas.drawCircle(
        center.translate(-radius * 0.32, -radius * 0.28),
        radius * 0.24,
        _rockHighlightPaint,
      );
      canvas.drawOval(rockRect, _rockOutlinePaint);
    }
    canvas.restore();
  }

  static ColorFilter _hueRotation(double degrees, {double nightness = 0}) {
    final radians = degrees * math.pi / 180;
    final c = math.cos(radians);
    final s = math.sin(radians);
    final modulate = nightTintColor(const Color(0xFFFFFFFF), nightness);
    final mr = modulate.r;
    final mg = modulate.g;
    final mb = modulate.b;
    return ColorFilter.matrix([
      (0.213 + c * 0.787 - s * 0.213) * mr,
      (0.715 - c * 0.715 - s * 0.715) * mg,
      (0.072 - c * 0.072 + s * 0.928) * mb,
      0,
      0,
      (0.213 - c * 0.213 + s * 0.143) * mr,
      (0.715 + c * 0.285 + s * 0.140) * mg,
      (0.072 - c * 0.072 - s * 0.283) * mb,
      0,
      0,
      (0.213 - c * 0.213 - s * 0.787) * mr,
      (0.715 - c * 0.715 + s * 0.715) * mg,
      (0.072 + c * 0.928 + s * 0.072) * mb,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ]);
  }
}

/// Visual representation of one [DigBoulder] rolling across the Dig Site.
class BoulderComponent extends PositionComponent {
  /// Creates a visual boulder mirroring [boulder].
  BoulderComponent({
    required this.boulder,
    required this.nightness,
  }) : _outline = _lumpyOutline(boulder.radius, math.Random(boulder.seed)),
       _flecks = _scatteredFlecks(boulder.radius, math.Random(boulder.seed + 1)),
       _crackAngles = [
         for (var i = 0; i < boulder.touchesToBreak - 1; i++)
           math.Random(boulder.seed + 10 + i).nextDouble() * 2 * math.pi,
       ],
       _baseColor = Color.lerp(
         _lightStone,
         _darkStone,
         math.Random(boulder.seed + 2).nextDouble(),
       )!,
       super(
         anchor: Anchor.center,
         position: boulder.center.toVector2(),
         size: Vector2.all(boulder.radius * 2),
         priority: 20 + boulder.lane,
       );

  /// Pure-Dart boulder model driving position, spin and cracks.
  final DigBoulder boulder;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  static const Color _lightStone = Color(0xFFB4ADA4);
  static const Color _darkStone = Color(0xFF8A837B);
  static final Paint _crackPaint = Paint()
    ..color = const Color(0xFF3A3430)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 5;
  static final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF4E4741)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4;
  static final Paint _fleckPaint = Paint()..color = const Color(0x66332E2A);
  static final Paint _shadowPaint = Paint()..color = const Color(0x33000000);
  static final Paint _shinePaint = Paint()..color = const Color(0x40FFFFFF);

  final Path _outline;
  final List<Offset> _flecks;
  final List<double> _crackAngles;
  final Color _baseColor;
  final Paint _stonePaint = Paint();
  int _lastTouchesTaken = 0;

  @override
  void update(double dt) {
    super.update(dt);
    position.setValues(boulder.x, boulder.laneY);
    if (boulder.touchesTaken > _lastTouchesTaken) {
      _lastTouchesTaken = boulder.touchesTaken;
      stage.playBounceEffect(this, targetScale: Vector2(1.12, 0.9));
    }
  }

  @override
  void render(Canvas canvas) {
    final radius = boulder.radius;
    final hop = -math.sin(boulder.spin * 2).abs() * 4;
    final shadow = Rect.fromCenter(
      center: Offset(radius, radius * 1.9),
      width: radius * 1.7,
      height: radius * 0.3,
    );
    canvas.drawOval(shadow, _shadowPaint);

    _stonePaint.color = nightTintColor(_baseColor, nightness());

    canvas.save();
    canvas.translate(radius, radius + hop);
    canvas.rotate(boulder.spin);
    canvas.drawPath(_outline, _stonePaint);
    for (final fleck in _flecks) {
      canvas.drawCircle(fleck, radius * 0.12, _fleckPaint);
    }
    canvas.drawPath(_outline, _outlinePaint);
    for (final angle in _crackAngles.take(boulder.touchesTaken)) {
      canvas.drawLine(
        Offset.fromDirection(angle, radius * 0.15),
        Offset.fromDirection(angle, radius * 0.85),
        _crackPaint,
      );
    }
    canvas.restore();

    final shineCenter = Offset(radius * 0.65, radius * 0.6 + hop);
    canvas.drawCircle(shineCenter, radius * 0.22, _shinePaint);
  }

  static Path _lumpyOutline(double radius, math.Random random) {
    const cornerCount = 10;
    final corners = [
      for (var i = 0; i < cornerCount; i++)
        Offset.fromDirection(
          i * 2 * math.pi / cornerCount,
          radius * (0.88 + random.nextDouble() * 0.16),
        ),
    ];
    final start = Offset.lerp(corners.last, corners.first, 0.5)!;
    final path = Path()..moveTo(start.dx, start.dy);
    for (var i = 0; i < cornerCount; i++) {
      final corner = corners[i];
      final midpoint = Offset.lerp(
        corner,
        corners[(i + 1) % cornerCount],
        0.5,
      )!;
      path.quadraticBezierTo(corner.dx, corner.dy, midpoint.dx, midpoint.dy);
    }
    return path..close();
  }

  static List<Offset> _scatteredFlecks(double radius, math.Random random) => [
    for (var i = 0; i < 3; i++)
      Offset.fromDirection(
        random.nextDouble() * 2 * math.pi,
        radius * (0.2 + random.nextDouble() * 0.4),
      ),
  ];
}

/// Rubble chunks arcing from a smashed boulder into the Dump Truck bed.
class RubbleFlightComponent extends Component {
  /// Creates rubble flying from [from] to [to] over [durationSeconds].
  RubbleFlightComponent({
    required this.from,
    required this.to,
    required this.durationSeconds,
    required this.onLanded,
    math.Random? random,
  }) : _chunks = _scatteredChunks(random ?? math.Random()),
       super(priority: 30);

  /// Start coordinate in stage units.
  final Offset from;

  /// Destination coordinate in stage units.
  final Offset to;

  /// Flight duration in seconds.
  final double durationSeconds;

  /// Called once when the rubble lands.
  final VoidCallback onLanded;

  static const double _arcHeight = 260;
  static final Paint _chunkPaint = Paint()..color = const Color(0xFF9A938B);
  static final Paint _chunkOutlinePaint = Paint()
    ..color = const Color(0xFF4E4741)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5;

  final List<({Offset offset, double radius})> _chunks;
  double _time = 0;
  bool _hasLanded = false;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    if (_hasLanded || _time < durationSeconds) return;
    _hasLanded = true;
    removeFromParent();
    onLanded();
  }

  @override
  void render(Canvas canvas) {
    final progress = (_time / durationSeconds).clamp(0.0, 1.0);
    final lift = _arcHeight * 4 * progress * (1 - progress);
    final middle = Offset.lerp(from, to, progress)!.translate(0, -lift);
    final spread = 1 - progress * 0.7;
    for (final chunk in _chunks) {
      final center = middle + chunk.offset * spread;
      canvas.drawCircle(center, chunk.radius, _chunkPaint);
      canvas.drawCircle(center, chunk.radius, _chunkOutlinePaint);
    }
  }

  static List<({Offset offset, double radius})> _scatteredChunks(
    math.Random random,
  ) => [
    for (var i = 0; i < 5; i++)
      (
        offset: Offset(
          (random.nextDouble() - 0.5) * 44,
          (random.nextDouble() - 0.5) * 30,
        ),
        radius: 7 + random.nextDouble() * 6,
      ),
  ];
}
