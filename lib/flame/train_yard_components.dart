import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:playbox/controllers/train_yard_controller.dart';
import 'package:playbox/controllers/train_yard_tuning.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

/// Maps a [TrainAnimalKind] to its bundled sprite filename.
String trainAnimalSpriteFile(TrainAnimalKind kind) => switch (kind) {
  TrainAnimalKind.puppy => WorldAssets.trainAnimalPuppy,
  TrainAnimalKind.bear => WorldAssets.trainAnimalBear,
  TrainAnimalKind.bunny => WorldAssets.trainAnimalBunny,
  TrainAnimalKind.duck => WorldAssets.trainAnimalDuck,
  TrainAnimalKind.fox => WorldAssets.trainAnimalFox,
};

/// Maps a [TrainSiding] to its bundled siding prop sprite filename.
String trainSidingSpriteFile(TrainSiding kind) => switch (kind) {
  TrainSiding.tunnel => WorldAssets.trainSpotTunnel,
  TrainSiding.station => WorldAssets.trainSpotStation,
  TrainSiding.bush => WorldAssets.trainSpotBush,
  TrainSiding.barn => WorldAssets.trainSpotBarn,
};

/// Warm storybook fallback colors for each animal passenger kind.
Color _animalFallbackColor(TrainAnimalKind kind) => switch (kind) {
  TrainAnimalKind.puppy => const Color(0xFFE0A96D),
  TrainAnimalKind.bear => const Color(0xFF9C6B43),
  TrainAnimalKind.bunny => const Color(0xFFF5EFE6),
  TrainAnimalKind.duck => const Color(0xFFFDD835),
  TrainAnimalKind.fox => const Color(0xFFE66C37),
};

/// Warm storybook fallback colors for each siding kind.
Color _sidingFallbackColor(TrainSiding kind) => switch (kind) {
  TrainSiding.tunnel => const Color(0xFF8D99AE),
  TrainSiding.station => const Color(0xFFE9C46A),
  TrainSiding.bush => const Color(0xFF52B788),
  TrainSiding.barn => const Color(0xFFD64545),
};

/// Pastel storybook rainbow colors for Whistle Parade celebration steam puffs.
const List<Color> trainParadePuffColors = [
  Color(0xFFFFD6E0),
  Color(0xFFFFF1B8),
  Color(0xFFC8F4DE),
  Color(0xFFCBE8FF),
  Color(0xFFE5D1FF),
];

/// Renders the closed looping wooden train track (gravel bed, wooden crossties,
/// and twin soft steel rails) matching [TrainYardTuning.track] 1:1.
class TrainTrackComponent extends Component {
  /// Creates the wooden track layer dimmed by [nightness].
  TrainTrackComponent({required this.nightness}) : super(priority: 8) {
    _buildGeometry();
  }

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  late final Path _centerPath;
  late final Path _innerRailPath;
  late final Path _outerRailPath;
  late final List<(Offset, Offset)> _ties;

  /// Spur geometry: (inner rail, outer rail, crossties) per siding.
  late final List<_SpurGeometry> _spurs;

  @visibleForTesting
  int get spurCount => _spurs.length;

  final Paint _bedPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 54
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _tieShadowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 11
    ..strokeCap = StrokeCap.round;
  final Paint _tiePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 9
    ..strokeCap = StrokeCap.round;
  final Paint _railBasePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 6.5
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _railSheenPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _buildGeometry() {
    const track = TrainYardTuning.track;
    const gauge = TrainYardTuning.railHalfGauge;

    _centerPath = _stadiumPath(track.center, track.rx, track.ry);
    _innerRailPath = _stadiumPath(
      track.center,
      track.rx - gauge,
      track.ry - gauge,
    );
    _outerRailPath = _stadiumPath(
      track.center,
      track.rx + gauge,
      track.ry + gauge,
    );

    const count = TrainYardTuning.tieCount;
    final step = track.perimeter / count;
    const tieHalfWidth = gauge + 11.0;
    _ties = [
      for (var i = 0; i < count; i++)
        () {
          final sample = track.sampleAtDistance(i * step);
          final start = sample.position - sample.normal * tieHalfWidth;
          final end = sample.position + sample.normal * tieHalfWidth;
          return (start, end);
        }(),
    ];

    _spurs = [
      for (final spur in TrainYardTuning.trackGraph.spurs)
        _SpurGeometry(
          center: (spur.junctionPosition, spur.stopPosition),
          inner: (
            spur.junctionPosition - spur.normal * gauge,
            spur.stopPosition - spur.normal * gauge,
          ),
          outer: (
            spur.junctionPosition + spur.normal * gauge,
            spur.stopPosition + spur.normal * gauge,
          ),
          ties: [
            for (var d = 8.0; d < spur.length - 4; d += 22.0)
              (
                spur.junctionPosition +
                    spur.tangent * d -
                    spur.normal * tieHalfWidth,
                spur.junctionPosition +
                    spur.tangent * d +
                    spur.normal * tieHalfWidth,
              ),
          ],
        ),
    ];
  }

  static Path _stadiumPath(Offset center, double rx, double ry) {
    final rect = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
    return Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(ry)));
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();

    // Soft warm gravel trackbed beneath ties (main loop + spurs).
    _bedPaint.color = nightTintColor(
      const Color(0x88C8B496),
      dim,
    ).withValues(alpha: 0.42);
    canvas.drawPath(_centerPath, _bedPaint);
    for (final spur in _spurs) {
      canvas.drawLine(spur.center.$1, spur.center.$2, _bedPaint);
    }

    // Warm wooden crossties with subtle ground shadow.
    _tieShadowPaint.color = nightTintColor(
      const Color(0x444A3423),
      dim,
    ).withValues(alpha: 0.34);
    _tiePaint.color = nightTintColor(const Color(0xFF9C6B43), dim);
    for (final (start, end) in _ties) {
      canvas.drawLine(
        start.translate(0, 2.5),
        end.translate(0, 2.5),
        _tieShadowPaint,
      );
      canvas.drawLine(start, end, _tiePaint);
    }
    for (final spur in _spurs) {
      for (final (start, end) in spur.ties) {
        canvas.drawLine(
          start.translate(0, 2.5),
          end.translate(0, 2.5),
          _tieShadowPaint,
        );
        canvas.drawLine(start, end, _tiePaint);
      }
    }

    // Twin soft steel rails with a gentle sunlit highlight.
    _railBasePaint.color = nightTintColor(const Color(0xFF5C6B78), dim);
    _railSheenPaint.color = nightTintColor(const Color(0xFFE6EEF2), dim);

    for (final spur in _spurs) {
      canvas.drawLine(spur.inner.$1, spur.inner.$2, _railBasePaint);
      canvas.drawLine(spur.outer.$1, spur.outer.$2, _railBasePaint);
      canvas.drawLine(spur.inner.$1, spur.inner.$2, _railSheenPaint);
      canvas.drawLine(spur.outer.$1, spur.outer.$2, _railSheenPaint);
    }
    canvas.drawPath(_outerRailPath, _railBasePaint);
    canvas.drawPath(_innerRailPath, _railBasePaint);
    canvas.drawPath(_outerRailPath, _railSheenPaint);
    canvas.drawPath(_innerRailPath, _railSheenPaint);
  }
}

class _SpurGeometry {
  const _SpurGeometry({
    required this.center,
    required this.inner,
    required this.outer,
    required this.ties,
  });

  final (Offset, Offset) center;
  final (Offset, Offset) inner;
  final (Offset, Offset) outer;
  final List<(Offset, Offset)> ties;
}

/// A switch lever at a junction. Open: the arm points outward along the
/// spur and the knob is bright green. Closed: the arm lies along the main
/// line and the knob is muted brown-grey. No text.
class TrainSwitchLeverComponent extends PositionComponent {
  /// Creates a lever for [siding] driven by [controller]'s spur state.
  TrainSwitchLeverComponent({
    required this.controller,
    required this.siding,
    required this.nightness,
  }) : super(
         anchor: Anchor.center,
         position: leverBasePosition(siding).toVector2(),
         size: Vector2.all(120),
         priority: 13,
       );

  /// Controller providing spur open/closed state.
  final TrainYardController controller;

  /// Junction this lever controls.
  final TrainSiding siding;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  /// Arm length in stage units.
  static const double armLength = 48;

  /// Base offset from the junction, outward perpendicular to the spur.
  static const double baseOffset = 42;

  /// Stage position of this lever's pivot.
  static Offset leverBasePosition(TrainSiding siding) {
    final spur = TrainYardTuning.trackGraph.spur(siding);
    return spur.junctionPosition + spur.normal * baseOffset;
  }

  /// Whether this siding's spur is currently open.
  bool get isOpen => controller.isSpurOpen(siding);

  /// Direction the arm points: along the spur when open, along the main
  /// line at the junction when closed.
  Offset get leverDirection {
    final spur = TrainYardTuning.trackGraph.spur(siding);
    if (isOpen) return spur.tangent;
    return TrainYardTuning.trackGraph.sampleMain(spur.junctionDistance).tangent;
  }

  /// Stage position of the lever knob.
  Offset get leverTip => leverBasePosition(siding) + leverDirection * armLength;

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final center = Offset(size.x * 0.5, size.y * 0.5);
    final tip = center + leverDirection * armLength;

    // Wooden post.
    final postPaint = Paint()
      ..color = nightTintColor(const Color(0xFF8D6E63), dim);
    final postRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.x * 0.5 - 9, size.y * 0.5 + 6, 18, 34),
      const Radius.circular(6),
    );
    canvas.drawRRect(postRect, postPaint);

    // Arm.
    final armPaint = Paint()
      ..color = nightTintColor(
        isOpen ? const Color(0xFF43A047) : const Color(0xFF6D4C41),
        dim,
      )
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, tip, armPaint);

    // Pivot.
    final pivotPaint = Paint()
      ..color = nightTintColor(const Color(0xFF37474F), dim);
    canvas.drawCircle(center, 14, pivotPaint);

    // Knob: bright green ring when open, muted when closed.
    final knobPaint = Paint()
      ..color = nightTintColor(
        isOpen ? const Color(0xFF66BB6A) : const Color(0xFFB0BEC5),
        dim,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    canvas.drawCircle(tip, 18, knobPaint);
    final knobCore = Paint()
      ..color = nightTintColor(
        isOpen ? const Color(0xFF2E7D32) : const Color(0xFF78909C),
        dim,
      );
    canvas.drawCircle(tip, 10, knobCore);
  }
}

/// Renders one siding plus a waiting animal bobbing and waving at its top
/// edge whenever occupied.
class TrainSidingComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates a siding component bound to [siding].
  TrainSidingComponent({
    required this.siding,
    required this.nightness,
    required this.animalSpriteFor,
  }) : super(
         anchor: Anchor.center,
         position: siding.position.toVector2(),
         size:
             (TrainYardTuning.sidingSize *
                     TrainYardTuning.sidingDepthScales[siding.id])
                 .toVector2(),
         priority: siding.position.dy < TrainYardTuning.track.center.dy
             ? 14
             : 26,
       );

  /// Pure-Dart siding model.
  final TrainSidingState siding;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  /// Looks up a preloaded sprite for a waiting [TrainAnimalKind].
  final Sprite? Function(TrainAnimalKind kind) animalSpriteFor;

  static final Paint _shadowPaint = Paint()..color = const Color(0x283B2F2F);
  static final Paint _glintPaint = Paint()..color = const Color(0x99FFFDF2);

  @override
  String get spriteAssetFile => trainSidingSpriteFile(siding.kind);

  @override
  Future<void> ensureSpriteLoaded() async {
    try {
      await game.images.bundle.load('${game.images.prefix}$spriteAssetFile');
      await super.ensureSpriteLoaded();
    } on Object {
      // Fall back gracefully when bundled artwork is not yet available.
    }
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final settle = 1.0 - dim.clamp(0.0, 1.0);

    // Subtle grounded meadow shadow.
    final shadowRect = Rect.fromCenter(
      center: Offset(size.x * 0.5, size.y * 0.90),
      width: size.x * 0.80,
      height: size.y * 0.16,
    );
    canvas.drawOval(shadowRect, _shadowPaint);

    // 1. Waiting animal clue behind the top edge when occupied.
    final waitingAnimal = siding.waitingAnimal;
    if (waitingAnimal != null && settle > 0.05) {
      _renderWaitingAnimal(canvas, waitingAnimal, dim, settle);
    }

    // 2. Siding prop with gentle sway + tap bounce.
    var scaleX = 1.0;
    var scaleY = 1.0;
    var swayAngle = 0.0;

    if (siding.kind == TrainSiding.bush) {
      swayAngle = math.sin(siding.wavePhase * 0.65) * 0.025 * settle;
    }

    if (siding.bounceTimer > 0) {
      final t = (siding.bounceTimer / TrainYardTuning.sidingBounceSeconds)
          .clamp(0.0, 1.0);
      final pulse = math.sin(t * math.pi * 2) * t;
      scaleX = 1.0 + 0.16 * pulse;
      scaleY = 1.0 - 0.12 * pulse;
    } else if (waitingAnimal != null && settle > 0.05) {
      final wiggle = math.pow(
        math.max(0.0, math.sin(siding.wavePhase * 0.95)),
        6,
      );
      scaleX = 1.0 + 0.045 * wiggle * settle;
      scaleY = 1.0 - 0.032 * wiggle * settle;
    }

    canvas.save();
    canvas.translate(size.x * 0.5, size.y * 0.88);
    canvas.rotate(swayAngle);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-size.x * 0.5, -size.y * 0.88);

    if (hasSprite) {
      renderSpriteOrFallback(canvas, nightness: dim, keepAspect: true);
    } else {
      _renderSidingFallback(canvas, dim);
    }
    canvas.restore();
  }

  void _renderWaitingAnimal(
    Canvas canvas,
    TrainAnimalKind waitingAnimal,
    double dim,
    double settle,
  ) {
    final waveAmount = 0.5 + 0.5 * math.sin(siding.wavePhase * 1.2);
    final waveLift = 18.0 + waveAmount * 34.0;
    final waveSide = math.sin(siding.wavePhase * 0.6) * 12.0;
    final waitingSprite = animalSpriteFor(waitingAnimal);

    canvas.save();
    canvas.translate(size.x * 0.5 + waveSide, size.y * 0.30 - waveLift);
    canvas.rotate(math.sin(siding.wavePhase * 1.05) * 0.12);

    if (waitingSprite != null) {
      final box = Vector2(size.x * 0.54, size.y * 0.52);
      final src = waitingSprite.srcSize;
      final fitScale = math.min(box.x / src.x, box.y / src.y);
      final drawSize = src * fitScale;
      waitingSprite.render(
        canvas,
        position: Vector2(-drawSize.x / 2, -drawSize.y / 2),
        size: drawSize,
        overridePaint: nightTintPaint(dim, spriteNightTint),
      );
    } else {
      _renderAnimalFallback(canvas, waitingAnimal, dim, radius: 28);
    }

    // Warm sparkle glint above an occupied siding so toddlers notice it.
    if (waveAmount > 0.68) {
      final glintAlpha = ((waveAmount - 0.68) / 0.32 * 0.72 * settle).clamp(
        0.0,
        1.0,
      );
      _glintPaint.color = const Color(0xFFFFF6B3).withValues(alpha: glintAlpha);
      canvas.drawCircle(const Offset(26, -34), 6.5, _glintPaint);
    }
    canvas.restore();
  }

  void _renderSidingFallback(Canvas canvas, double dim) {
    final fill = Paint()
      ..color = nightTintColor(_sidingFallbackColor(siding.kind), dim);
    final outline = Paint()
      ..color = nightTintColor(const Color(0xFF5A4032), dim)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final rect = Rect.fromLTWH(
      size.x * 0.12,
      size.y * 0.24,
      size.x * 0.76,
      size.y * 0.68,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(28));
    canvas.drawRRect(rrect, fill);
    canvas.drawRRect(rrect, outline);
  }
}

/// Renders the painted Steam Engine chugging around the closed track loop.
class TrainEngineComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates a steam engine visual driven by [controller].
  TrainEngineComponent({required this.controller, required this.nightness})
    : super(
        anchor: Anchor.center,
        position: controller.enginePosition.toVector2(),
        size: TrainYardTuning.engineSize.toVector2(),
        priority: 24,
      );

  /// Controller providing train position, speed, bounce, and sleep state.
  final TrainYardController controller;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  static final Paint _shadowPaint = Paint()..color = const Color(0x2A3B2F2F);

  @override
  String get spriteAssetFile => WorldAssets.trainEngine;

  @override
  Future<void> ensureSpriteLoaded() async {
    try {
      await game.images.bundle.load('${game.images.prefix}$spriteAssetFile');
      await super.ensureSpriteLoaded();
    } on Object {
      // Fall back gracefully when bundled artwork is not yet available.
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    final pos = controller.enginePosition;
    final settle = 1.0 - nightness().clamp(0.0, 1.0);
    final chugBob = controller.isSleeping
        ? 0.0
        : math.sin(controller.elapsedTime * 11.0) * 2.5 * settle;
    position.setValues(pos.dx, pos.dy - 14 + chugBob);
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final sample = controller.engineSample;

    // Ground shadow hugging the track.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x * 0.5, size.y * 0.88),
        width: size.x * 0.78,
        height: size.y * 0.16,
      ),
      _shadowPaint,
    );

    var bounceX = 1.0;
    var bounceY = 1.0;
    var hopOffsetY = 0.0;
    if (controller.engineBounceTimer > 0) {
      final t =
          (controller.engineBounceTimer / TrainYardTuning.engineBounceSeconds)
              .clamp(0.0, 1.0);
      final pulse = math.sin(t * math.pi * 2) * t;
      bounceX = 1.0 + 0.14 * pulse;
      bounceY = 1.0 - 0.10 * pulse;
      hopOffsetY = -math.sin(t * math.pi) * 18.0;
    }

    canvas.save();
    canvas.translate(size.x * 0.5, size.y * 0.5 + hopOffsetY);
    canvas.rotate(sample.tiltAngle);
    canvas.scale((sample.facingRight ? 1.0 : -1.0) * bounceX, bounceY);
    canvas.translate(-size.x * 0.5, -size.y * 0.5);

    if (hasSprite) {
      renderSpriteOrFallback(canvas, nightness: dim, keepAspect: true);
    } else {
      _renderEngineFallback(canvas, dim);
    }

    // Gentle sleeping eyes when Wind-Down parks the engine for the night.
    if (dim > 0.45) {
      stage.renderClosedSleepEyes(
        canvas,
        leftCenter: Offset(size.x * 0.64, size.y * 0.46),
        rightCenter: Offset(size.x * 0.78, size.y * 0.46),
        radius: 6.0,
        strokeWidth: 2.8,
        color: const Color(0xFF1F2937)
            .withValues(alpha: ((dim - 0.45) / 0.55).clamp(0.0, 1.0)),
      );
    }

    canvas.restore();
  }

  void _renderEngineFallback(Canvas canvas, double dim) {
    final bodyPaint = Paint()
      ..color = nightTintColor(const Color(0xFFD84315), dim);
    final cabPaint = Paint()
      ..color = nightTintColor(const Color(0xFFFBC02D), dim);
    final wheelPaint = Paint()
      ..color = nightTintColor(const Color(0xFF4E342E), dim);
    final outline = Paint()
      ..color = nightTintColor(const Color(0xFF3E2723), dim)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    final boiler = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.x * 0.18, size.y * 0.34, size.x * 0.64, size.y * 0.38),
      const Radius.circular(18),
    );
    final cab = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.x * 0.16, size.y * 0.18, size.x * 0.30, size.y * 0.46),
      const Radius.circular(12),
    );
    final stack = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.x * 0.64, size.y * 0.12, size.x * 0.12, size.y * 0.26),
      const Radius.circular(6),
    );
    canvas
      ..drawRRect(stack, wheelPaint)
      ..drawRRect(boiler, bodyPaint)
      ..drawRRect(boiler, outline)
      ..drawRRect(cab, cabPaint)
      ..drawRRect(cab, outline);

    for (final x in [size.x * 0.30, size.x * 0.52, size.x * 0.72]) {
      canvas.drawCircle(Offset(x, size.y * 0.76), 14, wheelPaint);
    }
  }
}

/// Renders one coupled Open Train Car trailing behind the engine with its
/// animal passenger seated inside (or arcing joyfully aboard!).
class CoupledTrainCarComponent extends PositionComponent {
  /// Creates a coupled car component for [car].
  CoupledTrainCarComponent({
    required this.controller,
    required this.car,
    required this.nightness,
    required this.carSprite,
    required this.animalSpriteFor,
  }) : super(
         anchor: Anchor.center,
         size: TrainYardTuning.carSize.toVector2(),
         priority: 22,
       );

  /// Controller providing track positions for coupled cars.
  final TrainYardController controller;

  /// Pure-Dart coupled car model.
  final CoupledTrainCar car;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  /// Returns the preloaded open train car sprite, or `null` for fallback.
  final Sprite? Function() carSprite;

  /// Looks up a preloaded sprite for the riding [TrainAnimalKind].
  final Sprite? Function(TrainAnimalKind kind) animalSpriteFor;

  static final Paint _shadowPaint = Paint()..color = const Color(0x283B2F2F);
  static final Paint _couplerPaint = Paint()
    ..color = const Color(0xFF4E342E)
    ..strokeWidth = 6
    ..strokeCap = StrokeCap.round;

  int get _carIndex => controller.coupledCars.indexOf(car);

  @override
  void update(double dt) {
    super.update(dt);
    final idx = _carIndex;
    if (idx < 0) return;
    final sample = controller.sampleForCar(idx);
    final bob = math.sin(car.bobPhase) * 2.0;
    position.setValues(sample.position.dx, sample.position.dy - 10 + bob);
  }

  @override
  void render(Canvas canvas) {
    final idx = _carIndex;
    if (idx < 0) return;

    final dim = nightness();
    final sample = controller.sampleForCar(idx);

    // Draw warm wooden/iron coupler link toward the car or engine ahead.
    final aheadPos = idx == 0
        ? controller.enginePosition
        : controller.sampleForCar(idx - 1).position;
    final toAhead = aheadPos - sample.position;
    if (toAhead.distance > 10 && toAhead.distance < 220) {
      final dir = toAhead / toAhead.distance;
      final start = Offset(size.x * 0.5, size.y * 0.66) + dir * 24;
      final end = Offset(size.x * 0.5, size.y * 0.66) + dir * 56;
      _couplerPaint.color = nightTintColor(const Color(0xFF5D4037), dim);
      canvas.drawLine(start, end, _couplerPaint);
    }

    // Ground shadow beneath the car.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x * 0.5, size.y * 0.88),
        width: size.x * 0.76,
        height: size.y * 0.16,
      ),
      _shadowPaint,
    );

    // Hop bounce when tapped by the child.
    var bounceX = 1.0;
    var bounceY = 1.0;
    var hopY = 0.0;
    if (car.hopTimer > 0) {
      final t = (car.hopTimer / TrainYardTuning.carHopSeconds).clamp(0.0, 1.0);
      hopY = -math.sin(t * math.pi) * 28.0;
      final squash = math.sin(t * math.pi * 2) * t;
      bounceX = 1.0 + 0.14 * squash;
      bounceY = 1.0 - 0.10 * squash;
    }

    final boardT = car.boardingProgress;

    canvas.save();
    canvas.translate(size.x * 0.5, size.y * 0.5 + hopY);

    // 1. Render the animal passenger (either arcing from a siding or seated in car).
    if (boardT < 1.0) {
      // Compute arc offset relative to this car's current stage center.
      final seatStage = Offset(position.x, position.y - 26);
      final linear = Offset.lerp(car.boardOrigin, seatStage, boardT)!;
      final arcLift = math.sin(boardT * math.pi) * 125.0;
      final localAnimalPos = Offset(
        linear.dx - position.x,
        linear.dy - position.y - arcLift,
      );
      canvas.save();
      canvas.translate(localAnimalPos.dx, localAnimalPos.dy);
      canvas.rotate((1 - boardT) * 0.35);
      _renderRidingAnimal(canvas, dim, sample.facingRight);
      canvas.restore();
    } else {
      canvas.save();
      canvas.rotate(sample.tiltAngle);
      canvas.scale(bounceX, bounceY);
      final riderBob = math.sin(car.bobPhase * 1.1) * 3.5;
      canvas.translate(0, -24 + riderBob);
      _renderRidingAnimal(canvas, dim, sample.facingRight);
      canvas.restore();
    }

    // 2. Render the open passenger car body in front of the animal's lower half.
    canvas.save();
    canvas.rotate(sample.tiltAngle);
    canvas.scale((sample.facingRight ? 1.0 : -1.0) * bounceX, bounceY);
    canvas.translate(-size.x * 0.5, -size.y * 0.5);

    final loadedCar = carSprite();
    if (loadedCar != null) {
      final src = loadedCar.srcSize;
      final fitScale = math.min(size.x / src.x, size.y / src.y);
      final drawSize = src * fitScale;
      loadedCar.render(
        canvas,
        position: Vector2((size.x - drawSize.x) / 2, size.y - drawSize.y),
        size: drawSize,
        overridePaint: nightTintPaint(dim, spriteNightTint),
      );
    } else {
      _renderCarFallback(canvas, dim);
    }
    canvas.restore();

    canvas.restore();
  }

  void _renderRidingAnimal(Canvas canvas, double dim, bool facingRight) {
    final sprite = animalSpriteFor(car.animal);
    canvas.save();
    canvas.scale(facingRight ? 1.0 : -1.0, 1.0);
    if (sprite != null) {
      const box = TrainYardTuning.animalSize;
      final src = sprite.srcSize;
      final fitScale = math.min(box.width / src.x, box.height / src.y);
      final drawSize = src * fitScale;
      sprite.render(
        canvas,
        position: Vector2(-drawSize.x / 2, -drawSize.y / 2),
        size: drawSize,
        overridePaint: nightTintPaint(dim, spriteNightTint),
      );
    } else {
      _renderAnimalFallback(canvas, car.animal, dim, radius: 26);
    }
    canvas.restore();
  }

  void _renderCarFallback(Canvas canvas, double dim) {
    const trims = [
      Color(0xFF42A5F5),
      Color(0xFF66BB6A),
      Color(0xFFFFB74D),
      Color(0xFFAB47BC),
      Color(0xFFEF5350),
    ];
    final bodyPaint = Paint()
      ..color = nightTintColor(trims[car.colorIndex % trims.length], dim);
    final wheelPaint = Paint()
      ..color = nightTintColor(const Color(0xFF4E342E), dim);
    final outline = Paint()
      ..color = nightTintColor(const Color(0xFF3E2723), dim)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2;

    final tub = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.x * 0.14, size.y * 0.42, size.x * 0.72, size.y * 0.34),
      const Radius.circular(12),
    );
    canvas
      ..drawRRect(tub, bodyPaint)
      ..drawRRect(tub, outline)
      ..drawCircle(Offset(size.x * 0.30, size.y * 0.78), 11, wheelPaint)
      ..drawCircle(Offset(size.x * 0.70, size.y * 0.78), 11, wheelPaint);
  }
}

/// Renders one rising watercolor-style steam or meadow puff cloud.
class TrainSteamPuffComponent extends PositionComponent {
  /// Creates a steam puff cloud mirroring [puff].
  TrainSteamPuffComponent({required this.puff, required this.nightness})
    : super(
        anchor: Anchor.center,
        position: puff.position.toVector2(),
        size: Vector2.all(puff.baseRadius * 4),
        priority: 30,
      );

  /// Pure-Dart steam puff model.
  final TrainSteamPuff puff;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  final Paint _fillPaint = Paint();

  @override
  void update(double dt) {
    super.update(dt);
    position.setValues(puff.position.dx, puff.position.dy);
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final t = puff.progress;
    final alpha = ((1.0 - t) * 0.85).clamp(0.0, 1.0);
    if (alpha <= 0.01) return;

    final scale = 0.8 + t * 0.75;
    final r = puff.baseRadius * scale;
    final tintIndex = puff.rainbowTintIndex;
    final baseColor = tintIndex == null
        ? const Color(0xFFFFFBF2)
        : trainParadePuffColors[tintIndex % trainParadePuffColors.length];

    _fillPaint.color = nightTintColor(baseColor, dim).withValues(alpha: alpha);
    final c = Offset(size.x * 0.5, size.y * 0.5);
    canvas
      ..drawCircle(c, r, _fillPaint)
      ..drawCircle(c.translate(-r * 0.65, r * 0.16), r * 0.72, _fillPaint)
      ..drawCircle(c.translate(r * 0.65, r * 0.14), r * 0.70, _fillPaint);
  }
}

void _renderAnimalFallback(
  Canvas canvas,
  TrainAnimalKind kind,
  double dim, {
  required double radius,
}) {
  final fill = Paint()..color = nightTintColor(_animalFallbackColor(kind), dim);
  final outline = Paint()
    ..color = nightTintColor(const Color(0xFF4A3423), dim)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  final eyePaint = Paint()..color = const Color(0xFF3E2723);

  canvas
    ..drawCircle(Offset(-radius * 0.52, -radius * 0.62), radius * 0.34, fill)
    ..drawCircle(Offset(radius * 0.52, -radius * 0.62), radius * 0.34, fill)
    ..drawCircle(Offset.zero, radius, fill)
    ..drawCircle(Offset.zero, radius, outline)
    ..drawCircle(Offset(-radius * 0.30, -radius * 0.10), 3.2, eyePaint)
    ..drawCircle(Offset(radius * 0.30, -radius * 0.10), 3.2, eyePaint);
}
