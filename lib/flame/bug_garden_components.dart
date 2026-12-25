import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/bug_garden_controller.dart';
import 'package:playbox/controllers/bug_garden_tuning.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Maps a [GardenBugKind] to its bundled sprite filename.
String bugSpriteFile(GardenBugKind kind) => switch (kind) {
  GardenBugKind.ladybug => WorldAssets.bugLadybug,
  GardenBugKind.bee => WorldAssets.bugBee,
  GardenBugKind.caterpillar => WorldAssets.bugCaterpillar,
  GardenBugKind.beetle => WorldAssets.bugBeetle,
  GardenBugKind.ant => WorldAssets.bugAnt,
  GardenBugKind.butterfly => WorldAssets.bugButterfly,
};

/// Rainbow pastel accent colors used around huge beetle splats & butterfly bursts.
const List<Color> bugGardenRainbowColors = [
  Color(0xFFFF7A90),
  Color(0xFFFFCA3A),
  Color(0xFF7BE495),
  Color(0xFF4FC3F7),
  Color(0xFFC084FC),
];

/// Renders one colorful pastel watercolor-jelly splat puddle on the garden floor.
class GardenSplatComponent extends PositionComponent {
  /// Creates a splat component mirroring [splat].
  GardenSplatComponent({
    required this.splat,
    required this.nightness,
  }) : _puddlePath = _buildOrganicSplatPath(splat.radius, splat.seed),
       _droplets = _buildDroplets(splat.radius, splat.seed, splat.isBig),
       super(
         anchor: Anchor.center,
         position: splat.position.toVector2(),
         size: Vector2.all(splat.radius * 3.2),
         priority: 10,
       );

  /// Pure-Dart splat model.
  final GardenSplat splat;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  final Path _puddlePath;
  final List<_SplatDroplet> _droplets;
  final Paint _fillPaint = Paint();
  final Paint _rimPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0;
  final Paint _glossPaint = Paint();
  final Paint _dropletPaint = Paint();

  @override
  void render(Canvas canvas) {
    final alpha = splat.opacity;
    if (alpha <= 0.01) return;

    final dim = nightness();
    final baseColor = nightTintColor(splat.color, dim);

    // Pop-in bloom on first 0.16s + playful squish-wiggle on tap.
    final bloom = (splat.ageSeconds / 0.16).clamp(0.0, 1.0);
    final introScale = 0.65 + 0.35 * math.sin(bloom * math.pi * 0.5);
    var scaleX = introScale;
    var scaleY = introScale;
    if (splat.squishTimer > 0) {
      final t = (splat.squishTimer / BugGardenTuning.splatSquishSeconds).clamp(
        0.0,
        1.0,
      );
      final wobble = math.sin(t * math.pi * 4) * t * 0.24;
      scaleX *= 1.0 + wobble;
      scaleY *= 1.0 - wobble * 0.85;
    }

    canvas.save();
    canvas.translate(size.x * 0.5, size.y * 0.5);
    canvas.scale(scaleX, scaleY);

    // Soft outer watercolor bleed.
    _fillPaint.color = baseColor.withValues(alpha: 0.32 * alpha);
    canvas.save();
    canvas.scale(1.12, 1.12);
    canvas.drawPath(_puddlePath, _fillPaint);
    canvas.restore();

    // Main translucent pastel paint-jelly puddle.
    _fillPaint.color = baseColor.withValues(alpha: 0.78 * alpha);
    canvas.drawPath(_puddlePath, _fillPaint);

    // Gentle storybook rim outline.
    _rimPaint.color = Color.lerp(
      baseColor,
      const Color(0xFF5D4037),
      0.24,
    )!.withValues(alpha: 0.55 * alpha);
    canvas.drawPath(_puddlePath, _rimPaint);

    // Satellite paint droplets (rainbow hues for the big blue beetle!).
    for (var i = 0; i < _droplets.length; i++) {
      final drop = _droplets[i];
      final dropColor = splat.isRainbow
          ? nightTintColor(
              bugGardenRainbowColors[i % bugGardenRainbowColors.length],
              dim,
            )
          : baseColor;
      _dropletPaint.color = dropColor.withValues(alpha: 0.82 * alpha);
      canvas.drawCircle(drop.offset, drop.radius, _dropletPaint);
    }

    // Wet glossy jelly highlight.
    _glossPaint.color = const Color(0xFFFFFFFF).withValues(alpha: 0.52 * alpha);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-splat.radius * 0.26, -splat.radius * 0.24),
        width: splat.radius * 0.44,
        height: splat.radius * 0.22,
      ),
      _glossPaint,
    );
    canvas.drawCircle(
      Offset(splat.radius * 0.22, -splat.radius * 0.14),
      splat.radius * 0.09,
      _glossPaint,
    );

    canvas.restore();
  }

  static Path _buildOrganicSplatPath(double radius, int seed) {
    final rng = math.Random(seed);
    const lobes = 10;
    final pts = <Offset>[];
    for (var i = 0; i < lobes; i++) {
      final angle = i * 2 * math.pi / lobes;
      final wobble = 0.76 + rng.nextDouble() * 0.46;
      pts.add(Offset.fromDirection(angle, radius * wobble));
    }
    final start = Offset.lerp(pts.last, pts.first, 0.5)!;
    final path = Path()..moveTo(start.dx, start.dy);
    for (var i = 0; i < lobes; i++) {
      final corner = pts[i];
      final mid = Offset.lerp(corner, pts[(i + 1) % lobes], 0.5)!;
      path.quadraticBezierTo(corner.dx, corner.dy, mid.dx, mid.dy);
    }
    return path..close();
  }

  static List<_SplatDroplet> _buildDroplets(
    double radius,
    int seed,
    bool isBig,
  ) {
    final rng = math.Random(seed ^ 0x5A17);
    final count = isBig ? 10 : 5;
    return [
      for (var i = 0; i < count; i++)
        _SplatDroplet(
          offset: Offset.fromDirection(
            (i * 2 * math.pi / count) + (rng.nextDouble() - 0.5) * 0.35,
            radius * (1.12 + rng.nextDouble() * 0.42),
          ),
          radius: (isBig ? 7.5 : 4.5) + rng.nextDouble() * (isBig ? 7.5 : 4.5),
        ),
    ];
  }
}

class _SplatDroplet {
  const _SplatDroplet({required this.offset, required this.radius});
  final Offset offset;
  final double radius;
}

/// Renders one interactive hiding garden leaf that wiggles periodically and
/// bounces when tapped to scatter new bugs.
class BugLeafSpotComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates a leaf spot component bound to [leaf].
  BugLeafSpotComponent({
    required this.leaf,
    required this.nightness,
  }) : super(
         anchor: Anchor.center,
         position: leaf.position.toVector2(),
         size: BugGardenTuning.leafSize.toVector2(),
         priority: 16,
       );

  /// Pure-Dart hiding leaf model.
  final BugLeafSpot leaf;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  static final Paint _shadowPaint = Paint()..color = const Color(0x28334D2B);

  @override
  String get spriteAssetFile => WorldAssets.bugSpotLeaf;

  @override
  Future<void> ensureSpriteLoaded() async {
    try {
      await game.images.bundle.load('${game.images.prefix}$spriteAssetFile');
      await super.ensureSpriteLoaded();
    } on Object {
      // Allow graceful painted leaf fallback when PNG is absent.
    }
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final settle = 1.0 - dim.clamp(0.0, 1.0);

    // Soft grounded shadow beneath the leaf.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x * 0.5, size.y * 0.84),
        width: size.x * 0.74,
        height: size.y * 0.20,
      ),
      _shadowPaint,
    );

    // Gentle idle rustle + periodic wiggle hint + snappy tap shake.
    var angle = leaf.restAngle + math.sin(leaf.wigglePhase) * 0.025 * settle;
    var scaleX = 1.0;
    var scaleY = 1.0;

    if (leaf.shakeTimer > 0) {
      final t = (leaf.shakeTimer / BugGardenTuning.leafShakeSeconds).clamp(
        0.0,
        1.0,
      );
      final shake = math.sin(t * math.pi * 5) * t;
      angle += shake * 0.24;
      scaleX = 1.0 + 0.16 * math.sin(t * math.pi);
      scaleY = 1.0 - 0.10 * math.sin(t * math.pi);
    } else if (leaf.hintWiggleTimer > 0 && settle > 0.05) {
      final t =
          (leaf.hintWiggleTimer / BugGardenTuning.leafHintWiggleSeconds).clamp(
            0.0,
            1.0,
          );
      final hint = math.sin(t * math.pi * 4) * math.sin(t * math.pi);
      angle += hint * 0.14 * settle;
      scaleX = 1.0 + 0.05 * hint.abs() * settle;
    }

    canvas.save();
    canvas.translate(size.x * 0.5, size.y * 0.56);
    canvas.rotate(angle);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-size.x * 0.5, -size.y * 0.56);

    if (sprite != null) {
      renderSpriteOrFallback(canvas, nightness: dim, keepAspect: true);
    } else {
      _renderFallbackLeaf(canvas, dim);
    }

    canvas.restore();
  }

  void _renderFallbackLeaf(Canvas canvas, double dim) {
    final cx = size.x * 0.5;
    final cy = size.y * 0.52;
    final leafPath = Path()
      ..moveTo(cx - size.x * 0.42, cy + size.y * 0.14)
      ..quadraticBezierTo(
        cx - size.x * 0.10,
        cy - size.y * 0.44,
        cx + size.x * 0.42,
        cy - size.y * 0.12,
      )
      ..quadraticBezierTo(
        cx + size.x * 0.10,
        cy + size.y * 0.42,
        cx - size.x * 0.42,
        cy + size.y * 0.14,
      )
      ..close();

    final fillPaint = Paint()
      ..color = nightTintColor(const Color(0xFF56AB5B), dim);
    final outlinePaint = Paint()
      ..color = nightTintColor(const Color(0xFF2E6B34), dim)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final veinPaint = Paint()
      ..color = nightTintColor(const Color(0xFF81C784), dim)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(leafPath, fillPaint);
    canvas.drawPath(leafPath, outlinePaint);
    canvas.drawLine(
      Offset(cx - size.x * 0.36, cy + size.y * 0.10),
      Offset(cx + size.x * 0.30, cy - size.y * 0.08),
      veinPaint,
    );
  }
}

/// Renders one active garden bug with species-specific animations and shell
/// bonk feedback for the 3-touch chunky blue beetle.
class GardenBugComponent extends PositionComponent {
  /// Creates a bug visual component bound to [bug].
  GardenBugComponent({
    required this.bug,
    required this.nightness,
    required this.spriteFor,
  }) : super(
         anchor: Anchor.center,
         position: bug.position.toVector2(),
         size: _sizeForKind(bug.kind).toVector2(),
         priority:
             bug.kind == GardenBugKind.bee ||
                 bug.kind == GardenBugKind.butterfly
             ? 24
             : 22,
       );

  /// Pure-Dart bug model.
  final GardenBug bug;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  /// Looks up the preloaded sprite for [GardenBugKind].
  final Sprite? Function(GardenBugKind kind) spriteFor;

  static final Paint _shadowPaint = Paint()..color = const Color(0x26334D2B);
  final Paint _bonkRingPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4.0;

  static Size _sizeForKind(GardenBugKind kind) => switch (kind) {
    GardenBugKind.beetle => BugGardenTuning.beetleSize,
    GardenBugKind.ant => BugGardenTuning.antSize,
    GardenBugKind.butterfly => BugGardenTuning.butterflySize,
    _ => BugGardenTuning.bugBaseSize,
  };

  @override
  void update(double dt) {
    super.update(dt);
    position.setValues(bug.position.dx, bug.position.dy);
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final sprite = spriteFor(bug.kind);

    var scaleX = bug.facingRight ? 1.0 : -1.0;
    var scaleY = 1.0;
    var rotation = 0.0;

    switch (bug.kind) {
      case GardenBugKind.ladybug:
        rotation = math.sin(bug.animPhase * 1.4) * 0.08;
      case GardenBugKind.bee:
        rotation = math.cos(bug.animPhase * 0.85) * 0.14;
        scaleY = 1.0 + 0.06 * math.sin(bug.animPhase * 4.0);
      case GardenBugKind.caterpillar:
        final inch = math.sin(bug.animPhase * 1.3);
        scaleX *= 1.0 + 0.10 * inch;
        scaleY = 1.0 - 0.08 * inch;
      case GardenBugKind.beetle:
        rotation = math.sin(bug.animPhase) * 0.06;
        if (bug.bonkTimer > 0) {
          final t = (bug.bonkTimer / BugGardenTuning.beetleBonkSeconds).clamp(
            0.0,
            1.0,
          );
          final bonk = math.sin(t * math.pi * 4) * t;
          scaleX *= 1.0 + 0.22 * math.sin(t * math.pi);
          scaleY *= 1.0 - 0.18 * math.sin(t * math.pi);
          rotation += bonk * 0.22;
        }
      case GardenBugKind.ant:
        rotation = math.sin(bug.animPhase * 2.2) * 0.09;
      case GardenBugKind.butterfly:
        final flap = 0.86 + 0.18 * math.sin(bug.animPhase * 2.6);
        scaleY = flap;
        rotation = math.sin(bug.animPhase * 0.7) * 0.12;
    }

    // Soft ground shadow (lower & smaller for flying bees & butterflies).
    final shadowY =
        bug.kind == GardenBugKind.bee || bug.kind == GardenBugKind.butterfly
        ? size.y * 0.96
        : size.y * 0.82;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x * 0.5, shadowY),
        width: size.x * 0.58,
        height: size.y * 0.16,
      ),
      _shadowPaint,
    );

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
      _renderFallbackBug(canvas, dim);
    }

    // Subtle visual sparkle/crack ring for a bonked chunky blue beetle.
    if (bug.isBigBeetle && bug.touchesTaken > 0) {
      _bonkRingPaint.color = nightTintColor(
        const Color(0xFFFFF59D),
        dim,
      ).withValues(alpha: 0.85);
      final radius = size.x * (0.34 + 0.06 * bug.touchesTaken);
      canvas.drawCircle(Offset.zero, radius, _bonkRingPaint);
    }

    canvas.restore();
  }

  void _renderFallbackBug(Canvas canvas, double dim) {
    final baseColor = nightTintColor(
      BugGardenController.splatColorFor(bug.kind),
      dim,
    );
    final bodyPaint = Paint()..color = baseColor;
    final darkPaint = Paint()
      ..color = nightTintColor(const Color(0xFF3E2723), dim);
    final eyePaint = Paint()..color = const Color(0xFFFFFFFF);

    switch (bug.kind) {
      case GardenBugKind.caterpillar:
        for (var i = -1; i <= 1; i++) {
          canvas.drawCircle(
            Offset(i * size.x * 0.22, i.isEven ? -3 : 3),
            size.y * 0.22,
            bodyPaint,
          );
        }
        canvas.drawCircle(Offset(size.x * 0.28, -6), 5, eyePaint);
        canvas.drawCircle(Offset(size.x * 0.30, -6), 2.5, darkPaint);
      case GardenBugKind.butterfly:
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(-12, -14),
            width: size.x * 0.42,
            height: size.y * 0.34,
          ),
          bodyPaint,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(12, -14),
            width: size.x * 0.42,
            height: size.y * 0.34,
          ),
          bodyPaint,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(0, 8),
            width: size.x * 0.56,
            height: size.y * 0.28,
          ),
          bodyPaint,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 12, height: 34),
          darkPaint,
        );
      case GardenBugKind.ladybug:
      case GardenBugKind.bee:
      case GardenBugKind.beetle:
      case GardenBugKind.ant:
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: size.x * 0.64,
            height: size.y * 0.52,
          ),
          bodyPaint,
        );
        canvas.drawCircle(
          Offset(size.x * 0.24, 0),
          size.y * 0.18,
          darkPaint,
        );
        canvas.drawCircle(Offset(size.x * 0.28, -5), 4.5, eyePaint);
        canvas.drawCircle(Offset(size.x * 0.30, -5), 2.2, darkPaint);
    }
  }
}

/// Renders one rare surprise power-up: a friendly pulsing bomb or heart.
/// Vector-only (like the bug fallbacks) so it always reads at a glance and
/// invites a tap. A soft pulsing halo keeps it noticeable among the bugs.
class GardenPowerUpComponent extends PositionComponent {
  /// Creates a power-up component bound to [powerUp].
  GardenPowerUpComponent({
    required this.powerUp,
    required this.nightness,
  }) : super(
          anchor: Anchor.center,
          position: powerUp.position.toVector2(),
          size: BugGardenTuning.powerUpSize.toVector2(),
          priority: 26,
        );

  /// Pure-Dart power-up model.
  final GardenPowerUp powerUp;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  static final Paint _shadowPaint = Paint()..color = const Color(0x26334D2B);
  final Paint _haloPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5.0;

  @override
  void update(double dt) {
    super.update(dt);
    position.setValues(powerUp.position.dx, powerUp.position.dy);
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final pulse = 1.0 + 0.07 * math.sin(powerUp.animPhase * 2.0);
    final haloAlpha = (0.35 + 0.30 * (0.5 + 0.5 * math.sin(powerUp.animPhase * 2.0)))
        .clamp(0.0, 0.8);

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x * 0.5, size.y * 0.88),
        width: size.x * 0.6,
        height: size.y * 0.16,
      ),
      _shadowPaint,
    );

    canvas.save();
    canvas.translate(size.x * 0.5, size.y * 0.5);
    canvas.scale(pulse, pulse);
    canvas.rotate(math.sin(powerUp.animPhase * 0.8) * 0.08);

    final accent = nightTintColor(
      BugGardenController.powerUpSplatColorFor(powerUp.kind),
      dim,
    );
    _haloPaint.color = accent.withValues(alpha: haloAlpha);
    canvas.drawCircle(Offset.zero, size.x * 0.46, _haloPaint);

    switch (powerUp.kind) {
      case GardenPowerUpKind.bomb:
        _renderBomb(canvas, dim, accent);
      case GardenPowerUpKind.heart:
        _renderHeart(canvas, dim, accent);
    }

    canvas.restore();
  }

  void _renderBomb(Canvas canvas, double dim, Color accent) {
    final r = size.x * 0.32;
    final bodyPaint = Paint()
      ..color = nightTintColor(const Color(0xFF37474F), dim);
    final capPaint = Paint()
      ..color = nightTintColor(const Color(0xFF8D6E63), dim);
    final fusePaint = Paint()
      ..color = nightTintColor(const Color(0xFF6D4C41), dim)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round;
    final glossPaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.55);

    canvas.drawCircle(Offset(0, 10), r, bodyPaint);
    canvas.drawCircle(Offset(-r * 0.38, 10 - r * 0.38), r * 0.24, glossPaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, -r * 0.82), width: 26, height: 18),
        const Radius.circular(5),
      ),
      capPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(10, -r * 0.92)
        ..quadraticBezierTo(26, -r * 1.28, 40, -r * 1.16),
      fusePaint,
    );

    // Friendly star spark at the fuse tip.
    final spark = Path();
    for (var i = 0; i < 8; i++) {
      final angle = -math.pi / 2 + i * math.pi / 4;
      final radius = i.isEven ? 15.0 : 6.0;
      final point = Offset.fromDirection(angle, radius).translate(40, -r * 1.16);
      if (i == 0) {
        spark.moveTo(point.dx, point.dy);
      } else {
        spark.lineTo(point.dx, point.dy);
      }
    }
    spark.close();
    canvas.drawPath(spark, Paint()..color = accent);
  }

  void _renderHeart(Canvas canvas, double dim, Color accent) {
    final w = size.x * 0.78;
    final h = size.y * 0.72;
    final path = Path()
      ..moveTo(0, h * 0.38)
      ..quadraticBezierTo(-w * 0.5, -h * 0.22, -w * 0.36, -h * 0.28)
      ..quadraticBezierTo(-w * 0.18, -h * 0.44, 0, -h * 0.18)
      ..quadraticBezierTo(w * 0.18, -h * 0.44, w * 0.36, -h * 0.28)
      ..quadraticBezierTo(w * 0.5, -h * 0.22, 0, h * 0.38)
      ..close();
    canvas.drawPath(path, Paint()..color = accent);
    canvas.drawPath(
      path,
      Paint()
        ..color = nightTintColor(const Color(0xFFC2185B), dim)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-w * 0.22, -h * 0.16),
        width: w * 0.24,
        height: h * 0.20,
      ),
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.5),
    );
  }
}
