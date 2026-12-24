import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:playbox/controllers/slime_lab_controller.dart';
import 'package:playbox/controllers/slime_lab_tuning.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

/// Maps a [SlimeToyKind] to its bundled surprise-toy sprite filename.
String slimeToySpriteFile(SlimeToyKind kind) => switch (kind) {
  SlimeToyKind.star => WorldAssets.slimeToyStar,
  SlimeToyKind.duck => WorldAssets.slimeToyDuck,
  SlimeToyKind.dino => WorldAssets.slimeToyDino,
  SlimeToyKind.shell => WorldAssets.slimeToyShell,
  SlimeToyKind.gem => WorldAssets.slimeToyGem,
  SlimeToyKind.eyes => WorldAssets.slimeToyEyes,
};

Color _fallbackToyColor(SlimeToyKind kind) => switch (kind) {
  SlimeToyKind.star => const Color(0xFFFFCA28),
  SlimeToyKind.duck => const Color(0xFFFFD54F),
  SlimeToyKind.dino => const Color(0xFF81C784),
  SlimeToyKind.shell => const Color(0xFFF48FB1),
  SlimeToyKind.gem => const Color(0xFF4DD0E1),
  SlimeToyKind.eyes => const Color(0xFFB39DDB),
};

const Color _storybookOutline = Color(0xFF5A4032);

/// Renders the cozy five-slot arched display shelf above the slime puddle.
class SlimeFoundShelfComponent extends Component {
  /// Creates a found-toy display shelf synced to [controller].
  SlimeFoundShelfComponent({
    required this.controller,
    required this.nightness,
  }) : super(priority: 8);

  /// Pure-Dart controller providing found toy count.
  final SlimeLabController controller;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  final Paint _slotFillPaint = Paint();
  final Paint _slotBorderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.5;
  final Paint _slotGlowPaint = Paint();

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final foundCount = controller.foundToys.length;

    for (var i = 0; i < SlimeLabTuning.foundShelfPositions.length; i++) {
      final pos = SlimeLabTuning.foundShelfPositions[i];
      final filled = i < foundCount;

      // Soft recessed medallion showing where uncovered treasures rest.
      final fillColor = filled
          ? const Color(0xFFFFF6DC)
          : const Color(0xFFF3E5D0);
      _slotFillPaint.color = nightTintColor(
        fillColor,
        dim,
      ).withValues(alpha: filled ? 0.90 : 0.62);
      canvas.drawCircle(pos, 46, _slotFillPaint);

      if (filled) {
        _slotGlowPaint.color = nightTintColor(
          const Color(0xFFFFE082),
          dim,
        ).withValues(alpha: 0.34);
        canvas.drawCircle(pos, 53, _slotGlowPaint);
      }

      _slotBorderPaint.color = nightTintColor(
        filled ? const Color(0xFFD99A4E) : const Color(0xFFC5A888),
        dim,
      ).withValues(alpha: filled ? 0.92 : 0.68);
      canvas.drawCircle(pos, 46, _slotBorderPaint);
    }
  }
}

/// Renders the big jiggly, stretchy multi-lobe slime puddle, embedded glitter,
/// buried surprise toys peeking through the gel, and expanding squish ripples.
class SlimePuddleComponent extends Component {
  /// Creates the interactive slime puddle driven by [controller].
  SlimePuddleComponent({
    required this.controller,
    required this.nightness,
    required this.toySpriteFor,
  }) : super(priority: 14);

  /// Pure-Dart slime sandbox controller.
  final SlimeLabController controller;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  /// Looks up a preloaded sprite for [SlimeToyKind].
  final Sprite? Function(SlimeToyKind kind) toySpriteFor;

  static const int _contourSamples = 28;
  static final List<Offset> _glitterOffsets = _buildGlitterOffsets();

  final Paint _shadowPaint = Paint()..color = const Color(0x284A3528);
  final Paint _bodyPaint = Paint();
  final Paint _swirlPaint = Paint();
  final Paint _sheenCoatPaint = Paint();
  final Paint _outlinePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5.0
    ..strokeJoin = StrokeJoin.round;
  final Paint _glossPaint = Paint()..color = const Color(0x9AFFFFFF);
  final Paint _ripplePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4.5;
  final Paint _glitterPaint = Paint();
  final Paint _glintPaint = Paint();

  static List<Offset> _buildGlitterOffsets() {
    final rng = math.Random(108);
    return [
      for (var i = 0; i < 22; i++)
        Offset(
          (rng.nextDouble() - 0.5) * SlimeLabTuning.slimeRadiusX * 1.48,
          (rng.nextDouble() - 0.5) * SlimeLabTuning.slimeRadiusY * 1.42,
        ),
    ];
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final settle = 1.0 - dim.clamp(0.0, 1.0);
    final center = SlimeLabTuning.slimeCenter;
    final slimeColor = nightTintColor(controller.currentSlimeColor, dim);
    final contour = _buildSlimeContourPath(settle);

    // 1. Soft grounded tabletop shadow beneath the slime puddle.
    canvas.save();
    canvas.translate(0, 14);
    canvas.drawPath(contour, _shadowPaint);
    canvas.restore();

    // 2. Main translucent slime body fill (rainbow gradient during Mega-Celebration).
    if (controller.phase == SlimeLabPhase.celebrating && settle > 0.1) {
      final shift = controller.celebrationProgress * 220;
      _bodyPaint.shader = Gradient.linear(
        center.translate(-260 + shift % 120, -140),
        center.translate(260, 140),
        [
          nightTintColor(SlimeColorKind.strawberryPink.color, dim)
              .withValues(alpha: 0.88),
          nightTintColor(SlimeColorKind.sunnyMango.color, dim)
              .withValues(alpha: 0.88),
          nightTintColor(SlimeColorKind.mintAqua.color, dim)
              .withValues(alpha: 0.88),
          nightTintColor(SlimeColorKind.lavenderGrape.color, dim)
              .withValues(alpha: 0.88),
        ],
        const [0.0, 0.34, 0.67, 1.0],
      );
    } else {
      _bodyPaint.shader = null;
      _bodyPaint.color = slimeColor.withValues(alpha: 0.84);
    }
    canvas.drawPath(contour, _bodyPaint);

    // 3. Clipped inner slime layers: color swirl, glitter, buried toys, gel sheen.
    canvas.save();
    canvas.clipPath(contour);

    // Swirling color-blend ribbon when mixing in a fresh squeeze bottle!
    if (controller.colorBlendProgress < 0.99) {
      final swirlAlpha = (1.0 - controller.colorBlendProgress) * 0.55;
      _swirlPaint
        ..color = nightTintColor(
          controller.targetSlimeColor,
          dim,
        ).withValues(alpha: swirlAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 44
        ..strokeCap = StrokeCap.round;
      final swirlAngle = controller.colorBlendProgress * math.pi * 2.2;
      canvas.drawArc(
        Rect.fromCenter(center: center, width: 320, height: 220),
        swirlAngle,
        math.pi * 1.15,
        false,
        _swirlPaint,
      );
    }

    // Soft bright inner volume highlight.
    _sheenCoatPaint.color = Color.lerp(
      slimeColor,
      const Color(0xFFFFFFFF),
      0.42,
    )!.withValues(alpha: 0.36);
    canvas.drawOval(
      Rect.fromCenter(
        center: center.translate(-28, -28),
        width: SlimeLabTuning.slimeRadiusX * 1.35,
        height: SlimeLabTuning.slimeRadiusY * 1.15,
      ),
      _sheenCoatPaint,
    );

    // Subtle craft glitter flecks suspended inside the slime.
    for (var i = 0; i < _glitterOffsets.length; i++) {
      final pos = center + _glitterOffsets[i];
      final twinkle =
          0.35 +
          0.65 *
              (0.5 +
                  0.5 *
                      math.sin(
                        controller.elapsedTime * 2.6 + i * 1.3,
                      ));
      _glitterPaint.color = const Color(
        0xFFFFFDF0,
      ).withValues(alpha: twinkle * 0.62 * settle);
      canvas.drawCircle(pos, i.isEven ? 3.5 : 2.3, _glitterPaint);
    }

    // Buried surprise toys dimly peeking through the translucent gel!
    for (final toy in controller.buriedToys) {
      _renderBuriedToy(canvas, toy, slimeColor, dim, settle);
    }

    // Expanding concentric squish ripples from pokes!
    for (final ripple in controller.ripples) {
      final t = ripple.progress;
      final radius = 18 + t * ripple.maxRadius;
      final alpha = (1.0 - t) * 0.65 * settle;
      _ripplePaint.color = const Color(0xFFFFFFFF).withValues(alpha: alpha);
      canvas.drawCircle(ripple.position, radius, _ripplePaint);
    }

    // Glossy translucent wet-slime reflections on top.
    _glossPaint.color = const Color(
      0xFFFFFFFF,
    ).withValues(alpha: 0.56 * (0.45 + 0.55 * settle));
    canvas.save();
    canvas.translate(center.dx - 110, center.dy - 96);
    canvas.rotate(-0.28);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 122, height: 34),
      _glossPaint,
    );
    canvas.restore();
    canvas.drawCircle(center.translate(-186, -42), 14, _glossPaint);
    canvas.drawOval(
      Rect.fromCenter(
        center: center.translate(115, 84),
        width: 56,
        height: 18,
      ),
      _glossPaint..color = const Color(0x55FFFFFF),
    );

    canvas.restore();

    // 4. Crisp warm storybook outline around the multi-lobe contour.
    _outlinePaint.color = nightTintColor(
      _storybookOutline,
      dim,
    ).withValues(alpha: 0.72);
    canvas.drawPath(contour, _outlinePaint);

    // 5. Gentle sleepy eyes resting on the calm slime during Wind-Down.
    if (dim > 0.35) {
      final eyeAlpha = ((dim - 0.35) / 0.65).clamp(0.0, 1.0);
      stage.renderClosedSleepEyes(
        canvas,
        leftCenter: center.translate(-44, -8),
        rightCenter: center.translate(44, -8),
        radius: 18,
        strokeWidth: 4.0,
        color: const Color(0xFF2D274A).withValues(alpha: eyeAlpha * 0.85),
      );
    }
  }

  void _renderBuriedToy(
    Canvas canvas,
    BuriedSlimeToy toy,
    Color slimeColor,
    double dim,
    double settle,
  ) {
    final surfaced = toy.pokes > 0;
    final baseScale = (surfaced ? 1.06 : 0.88) * toy.settleProgress;
    if (baseScale <= 0.05) return;

    final wiggleAmp = surfaced ? 0.16 : 0.065;
    final pulseBoost = toy.wiggleTimer > 0
        ? math.sin(toy.wiggleTimer * 24) * 0.16
        : 0.0;
    final angle =
        (math.sin(toy.wigglePhase) * wiggleAmp + pulseBoost) * settle;
    final liftY = surfaced ? -8.0 : math.sin(toy.wigglePhase * 0.8) * 3.0;
    final visibilityAlpha = surfaced ? 0.92 : 0.62;

    canvas.save();
    canvas.translate(toy.position.dx, toy.position.dy + liftY);
    canvas.rotate(angle);
    canvas.scale(baseScale, baseScale);

    // Soft bright halo behind a peeking toy so toddlers spot it easily.
    _glintPaint.color = const Color(
      0xFFFFFDF0,
    ).withValues(alpha: (surfaced ? 0.42 : 0.24) * settle);
    canvas.drawCircle(Offset.zero, surfaced ? 48 : 38, _glintPaint);

    final sprite = toySpriteFor(toy.kind);
    final boxSize = SlimeLabTuning.buriedToySize;
    if (sprite != null) {
      final src = sprite.srcSize;
      final fitScale = math.min(boxSize.width / src.x, boxSize.height / src.y);
      final drawSize = src * fitScale;
      sprite.render(
        canvas,
        position: Vector2(-drawSize.x / 2, -drawSize.y / 2),
        size: drawSize,
        overridePaint: nightTintPaint(
          dim,
          spriteNightTint,
          opacity: visibilityAlpha,
        ),
      );
    } else {
      final fallbackPaint = Paint()
        ..color = nightTintColor(
          _fallbackToyColor(toy.kind),
          dim,
        ).withValues(alpha: visibilityAlpha);
      canvas.drawCircle(Offset.zero, 32, fallbackPaint);
    }

    // Translucent slime gel veil over deeply buried toys (pokes == 0).
    if (!surfaced) {
      _glintPaint.color = slimeColor.withValues(alpha: 0.28);
      canvas.drawCircle(Offset.zero, 44, _glintPaint);
    }

    // Gentle star glint peeking above the buried toy to invite poking!
    final glintWave = 0.5 + 0.5 * math.sin(toy.wigglePhase * 1.25);
    if (glintWave > 0.62 && settle > 0.1) {
      final glintAlpha = ((glintWave - 0.62) / 0.38 * 0.85 * settle).clamp(
        0.0,
        1.0,
      );
      final starPath = stage.buildStarPath(
        const Offset(26, -28),
        outerRadius: surfaced ? 13 : 9,
        innerRadius: surfaced ? 5.5 : 3.8,
        points: 4,
      );
      _glintPaint.color = const Color(0xFFFFFDF2).withValues(alpha: glintAlpha);
      canvas.drawPath(starPath, _glintPaint);
    }

    canvas.restore();
  }

  Path _buildSlimeContourPath(double settle) {
    final center = SlimeLabTuning.slimeCenter;
    final rx = SlimeLabTuning.slimeRadiusX;
    final ry = SlimeLabTuning.slimeRadiusY;
    final t = controller.elapsedTime;
    final jiggle = controller.jiggleAmplitude * settle;
    final jPhase = controller.jigglePhase;

    final pts = <Offset>[];
    for (var i = 0; i < _contourSamples; i++) {
      final angle = i * 2 * math.pi / _contourSamples;
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);

      // Multi-lobe organic jelly contour + breathing + poke jiggle!
      final multiLobe =
          1.0 +
          0.065 * math.sin(angle * 5 + t * 0.9 * settle) +
          0.038 * math.cos(angle * 3 - t * 1.2 * settle);
      final jiggleWave =
          jiggle * 0.11 * math.sin(angle * 4 + jPhase) +
          jiggle * 0.05 * math.cos(angle * 2 - jPhase * 1.4);

      var point = Offset(
        center.dx + cosA * rx * (multiLobe + jiggleWave),
        center.dy + sinA * ry * (multiLobe - jiggleWave * 0.8),
      );

      // Apply elastic drag-stretch pull deformations toward active fingers!
      for (final stretch in controller.stretches) {
        final disp = stretch.displacement;
        final dispLen = disp.distance;
        if (dispLen < 1.0) continue;

        final pullAngle = math.atan2(
          stretch.currentPoint.dy - center.dy,
          stretch.currentPoint.dx - center.dx,
        );
        var angleDiff = (angle - pullAngle).abs();
        if (angleDiff > math.pi) {
          angleDiff = 2 * math.pi - angleDiff;
        }
        // Smooth Gaussian lobe pull around the dragged direction.
        final influence = math.exp(-(angleDiff * angleDiff) / 0.24);
        if (influence > 0.01) {
          point += disp * (influence * 1.05);
        }
      }

      pts.add(point);
    }

    final start = Offset.lerp(pts.last, pts.first, 0.5)!;
    final path = Path()..moveTo(start.dx, start.dy);
    for (var i = 0; i < pts.length; i++) {
      final corner = pts[i];
      final mid = Offset.lerp(corner, pts[(i + 1) % pts.length], 0.5)!;
      path.quadraticBezierTo(corner.dx, corner.dy, mid.dx, mid.dy);
    }
    return path..close();
  }
}

/// Renders one glossy, poppable slime bubble sitting on the puddle surface.
class SlimeBubbleComponent extends PositionComponent {
  /// Creates a glossy surface bubble mirroring [bubble].
  SlimeBubbleComponent({
    required this.bubble,
    required this.nightness,
  }) : super(
         anchor: Anchor.center,
         position: bubble.position.toVector2(),
         size: Vector2.all(bubble.radius * 2.5),
         priority: 24,
       );

  /// Pure-Dart bubble model.
  final SlimeBubble bubble;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  final Paint _fillPaint = Paint();
  final Paint _rimPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.2;
  final Paint _shinePaint = Paint()..color = const Color(0xDDFFFFFF);

  @override
  void update(double dt) {
    super.update(dt);
    position.setValues(bubble.position.dx, bubble.position.dy);
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final r = bubble.radius * bubble.growProgress;
    if (r <= 1.0) return;

    final wobble = 1.0 + 0.06 * math.sin(bubble.wobblePhase);
    final baseColor = nightTintColor(bubble.color, dim);

    canvas.save();
    canvas.translate(size.x * 0.5, size.y * 0.5);
    canvas.scale(wobble, 2.0 - wobble);

    _fillPaint.color = Color.lerp(
      baseColor,
      const Color(0xFFFFFFFF),
      bubble.isRainbow ? 0.45 : 0.30,
    )!.withValues(alpha: 0.68);
    canvas.drawCircle(Offset.zero, r, _fillPaint);

    _rimPaint.color = Color.lerp(
      baseColor,
      const Color(0xFFFFFFFF),
      0.62,
    )!.withValues(alpha: 0.90);
    canvas.drawCircle(Offset.zero, r, _rimPaint);

    // Glossy highlights so bubbles beg to be popped!
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-r * 0.32, -r * 0.32),
        width: r * 0.48,
        height: r * 0.28,
      ),
      _shinePaint,
    );
    canvas.drawCircle(Offset(r * 0.28, r * 0.30), r * 0.13, _shinePaint);

    canvas.restore();
  }
}

/// Renders one chunky storybook color squeeze bottle along the table flank.
class SlimeColorPotComponent extends PositionComponent {
  /// Creates a color squeeze bottle component mirroring [pot].
  SlimeColorPotComponent({
    required this.pot,
    required this.isSelected,
    required this.nightness,
  }) : super(
         anchor: Anchor.center,
         position: pot.position.toVector2(),
         size: SlimeLabTuning.potSize.toVector2(),
         priority: 20,
       );

  /// Pure-Dart color squeeze bottle model.
  final SlimeColorPot pot;

  /// Returns whether this pot's color is the active slime color.
  final bool Function() isSelected;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  final Paint _shadowPaint = Paint()..color = const Color(0x2A4A3528);
  final Paint _bodyPaint = Paint();
  final Paint _bandPaint = Paint();
  final Paint _capPaint = Paint();
  final Paint _glossPaint = Paint()..color = const Color(0x88FFFFFF);
  final Paint _outlinePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.8
    ..strokeJoin = StrokeJoin.round;

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final selected = isSelected();
    final pigment = nightTintColor(pot.color, dim);
    final outline = nightTintColor(_storybookOutline, dim);

    var scaleX = 1.0;
    var scaleY = 1.0;
    var rotation = 0.0;
    if (pot.bounceTimer > 0) {
      final t = (pot.bounceTimer / SlimeLabTuning.potBounceSeconds).clamp(
        0.0,
        1.0,
      );
      final squeeze = math.sin(t * math.pi * 2) * t;
      scaleX = 1.0 + 0.20 * squeeze;
      scaleY = 1.0 - 0.16 * squeeze;
      rotation = squeeze * 0.12 * (pot.position.dx < 683 ? 1 : -1);
    }

    // Soft grounded shadow beneath bottle.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x * 0.5, size.y * 0.93),
        width: size.x * 0.78,
        height: 18,
      ),
      _shadowPaint,
    );

    canvas.save();
    canvas.translate(size.x * 0.5, size.y * 0.88);
    canvas.rotate(rotation);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-size.x * 0.5, -size.y * 0.88);

    // Selection halo when this pigment is active.
    if (selected) {
      final haloPaint = Paint()
        ..color = pigment.withValues(alpha: 0.34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(10, 42, size.x - 20, size.y - 52),
          const Radius.circular(28),
        ),
        haloPaint,
      );
    }

    // Tapered squeeze nozzle tip at top.
    final nozzlePath = Path()
      ..moveTo(size.x * 0.38, 44)
      ..lineTo(size.x * 0.45, 16)
      ..quadraticBezierTo(size.x * 0.50, 9, size.x * 0.55, 16)
      ..lineTo(size.x * 0.62, 44)
      ..close();
    _capPaint.color = nightTintColor(const Color(0xFFFFFAF0), dim);
    canvas.drawPath(nozzlePath, _capPaint);
    canvas.drawPath(nozzlePath, _outlinePaint..color = outline);

    // Cute colorful paint droplet perched on the nozzle tip!
    _bodyPaint.color = pigment;
    canvas.drawCircle(Offset(size.x * 0.5, 12), 8, _bodyPaint);

    // Collar ring beneath the nozzle.
    final collarRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.x * 0.28, 38, size.x * 0.44, 15),
      const Radius.circular(8),
    );
    canvas.drawRRect(collarRect, _capPaint);
    canvas.drawRRect(collarRect, _outlinePaint..color = outline);

    // Chunky rounded paint bottle body.
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(16, 50, size.x - 32, size.y - 62),
      const Radius.circular(24),
    );
    canvas.drawRRect(bodyRect, _bodyPaint);

    // Cream craft label band with a visual-only paint splat icon (zero text).
    final bandRect = Rect.fromLTWH(18, 76, size.x - 36, 42);
    _bandPaint.color = nightTintColor(const Color(0xFFFFF8EC), dim);
    canvas.drawRect(bandRect, _bandPaint);
    canvas.drawCircle(Offset(size.x * 0.5, 97), 13, _bodyPaint);
    canvas.drawCircle(Offset(size.x * 0.5 - 12, 91), 5, _bodyPaint);
    canvas.drawCircle(Offset(size.x * 0.5 + 13, 102), 4.5, _bodyPaint);

    // Glossy bottle highlight.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(25, 58, 12, size.y - 82),
        const Radius.circular(6),
      ),
      _glossPaint,
    );

    canvas.drawRRect(bodyRect, _outlinePaint..color = outline);

    canvas.restore();
  }
}

/// Renders an uncovered surprise toy hopping onto and bouncing on the shelf.
class FoundSlimeToyComponent extends PositionComponent {
  /// Creates a found-toy component bound to [toy].
  FoundSlimeToyComponent({
    required this.toy,
    required this.nightness,
    required this.spriteFor,
  }) : super(
         anchor: Anchor.center,
         position: toy.currentPosition.toVector2(),
         size: SlimeLabTuning.foundToySize.toVector2(),
         priority: 28,
       );

  /// Pure-Dart found toy model.
  final FoundSlimeToy toy;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  /// Looks up the preloaded sprite for [SlimeToyKind].
  final Sprite? Function(SlimeToyKind kind) spriteFor;

  @override
  void update(double dt) {
    super.update(dt);
    final pos = toy.currentPosition;
    final settle = 1.0 - nightness().clamp(0.0, 1.0);
    final bobY = toy.hopProgress >= 1.0
        ? math.sin(toy.bobPhase) * 4.5 * settle
        : 0.0;
    position.setValues(pos.dx, pos.dy + bobY);
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final sprite = spriteFor(toy.kind);

    var scaleX = 1.0;
    var scaleY = 1.0;
    var rotation = 0.0;

    if (toy.hopProgress < 1.0) {
      final hopPop = 0.8 + 0.35 * math.sin(toy.hopProgress * math.pi);
      scaleX = hopPop;
      scaleY = hopPop;
      rotation = math.sin(toy.hopProgress * math.pi * 2) * 0.22;
    } else if (toy.bounceTimer > 0) {
      final t = (toy.bounceTimer / SlimeLabTuning.foundToyBounceSeconds).clamp(
        0.0,
        1.0,
      );
      final pulse = math.sin(t * math.pi * 2) * t;
      scaleX = 1.0 + 0.22 * pulse;
      scaleY = 1.0 - 0.14 * pulse;
      rotation = pulse * 0.18;
    }

    canvas.save();
    canvas.translate(size.x * 0.5, size.y * 0.5);
    canvas.rotate(rotation);
    canvas.scale(scaleX, scaleY);

    if (sprite != null) {
      final src = sprite.srcSize;
      final fitScale = math.min(size.x / src.x, size.y / src.y);
      final drawSize = src * fitScale;
      sprite.render(
        canvas,
        position: Vector2(-drawSize.x / 2, -drawSize.y / 2),
        size: drawSize,
        overridePaint: nightTintPaint(dim, spriteNightTint),
      );
    } else {
      final fallbackPaint = Paint()
        ..color = nightTintColor(_fallbackToyColor(toy.kind), dim);
      canvas.drawCircle(Offset.zero, size.x * 0.34, fallbackPaint);
    }

    canvas.restore();
  }
}
