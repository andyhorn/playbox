import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/ocean_reef_controller.dart';
import 'package:playbox/controllers/ocean_reef_tuning.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Maps a [SeaAnimalKind] to its bundled sprite filename.
String oceanAnimalSpriteFile(SeaAnimalKind kind) => switch (kind) {
  SeaAnimalKind.octopus => WorldAssets.oceanOctopus,
  SeaAnimalKind.pufferfish => WorldAssets.oceanPufferfish,
  SeaAnimalKind.crab => WorldAssets.oceanCrab,
  SeaAnimalKind.turtle => WorldAssets.oceanTurtle,
  SeaAnimalKind.shark => WorldAssets.oceanShark,
  SeaAnimalKind.clownfish => WorldAssets.oceanClownfish,
};

/// Maps an [OceanSpotKind] to its bundled hiding-spot sprite filename.
String oceanSpotSpriteFile(OceanSpotKind kind) => switch (kind) {
  OceanSpotKind.kelp => WorldAssets.oceanSpotKelp,
  OceanSpotKind.coral => WorldAssets.oceanSpotCoral,
  OceanSpotKind.clam => WorldAssets.oceanSpotClam,
  OceanSpotKind.chest => WorldAssets.oceanSpotChest,
  OceanSpotKind.rock => WorldAssets.oceanSpotRock,
  OceanSpotKind.anemone => WorldAssets.oceanSpotAnemone,
};

/// Playful storybook slime-ink colors for squishy octopus blobs.
const List<Color> oceanInkBlobColors = [
  Color(0xFF9E72C3),
  Color(0xFFD97AA6),
  Color(0xFF5FB8B0),
  Color(0xFF8CC46E),
];

/// Renders one reef hiding spot plus an animated peek-a-boo clue behind it
/// whenever a sea animal is hiding inside.
class OceanHidingSpotComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates a hiding spot component bound to [spot].
  OceanHidingSpotComponent({
    required this.spot,
    required this.nightness,
    required this.animalSpriteFor,
  }) : super(
         anchor: Anchor.center,
         position: spot.position.toVector2(),
         size:
             (OceanReefTuning.spotSize *
                     OceanReefTuning.spotDepthScales[spot.id])
                 .toVector2(),
         priority: 12 + (spot.position.dy ~/ 100),
       );

  /// Pure-Dart hiding spot model.
  final OceanHidingSpot spot;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  /// Looks up a preloaded sprite for the peeking [SeaAnimalKind].
  final Sprite? Function(SeaAnimalKind kind) animalSpriteFor;

  static final Paint _shadowPaint = Paint()..color = const Color(0x2A3B2F2F);
  static final Paint _peekShimmerPaint = Paint()..color = const Color(0x88FFFDF2);

  @override
  String get spriteAssetFile => oceanSpotSpriteFile(spot.kind);

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final settle = 1.0 - dim.clamp(0.0, 1.0);

    // Subtle grounded sand shadow beneath the hiding spot.
    final shadowRect = Rect.fromCenter(
      center: Offset(size.x * 0.5, size.y * 0.90),
      width: size.x * 0.78,
      height: size.y * 0.16,
    );
    canvas.drawOval(shadowRect, _shadowPaint);

    // 1. Peek-a-boo animal peeking over the top edge when occupied!
    final hidden = spot.hiddenAnimal;
    if (hidden != null && settle > 0.05) {
      _renderPeekingClue(canvas, hidden, dim, settle);
    }

    // 2. Hiding spot prop with gentle underwater sway + tap bounce.
    final swayAmp = switch (spot.kind) {
      OceanSpotKind.kelp || OceanSpotKind.anemone => 0.045,
      OceanSpotKind.coral => 0.025,
      OceanSpotKind.clam || OceanSpotKind.chest || OceanSpotKind.rock => 0.012,
    };
    final swayAngle = math.sin(spot.peekPhase * 0.65) * swayAmp * settle;

    var scaleX = 1.0;
    var scaleY = 1.0;
    if (spot.bounceTimer > 0) {
      final t =
          (spot.bounceTimer / OceanReefTuning.spotBounceSeconds).clamp(0.0, 1.0);
      final pulse = math.sin(t * math.pi * 2) * t;
      scaleX = 1.0 + 0.16 * pulse;
      scaleY = 1.0 - 0.12 * pulse;
    } else if (hidden != null && settle > 0.05) {
      // Tiny anticipatory wiggle inviting a tap when an animal is hiding!
      final wiggle = math.pow(math.max(0.0, math.sin(spot.peekPhase * 0.9)), 6);
      scaleX = 1.0 + 0.04 * wiggle * settle;
      scaleY = 1.0 - 0.03 * wiggle * settle;
    }

    canvas.save();
    canvas.translate(size.x * 0.5, size.y * 0.88);
    canvas.rotate(swayAngle);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-size.x * 0.5, -size.y * 0.88);
    renderSpriteOrFallback(canvas, nightness: dim, keepAspect: true);
    canvas.restore();
  }

  void _renderPeekingClue(
    Canvas canvas,
    SeaAnimalKind hidden,
    double dim,
    double settle,
  ) {
    final peekWave = 0.5 + 0.5 * math.sin(spot.peekPhase * 1.15);
    final peekLift = 14.0 + peekWave * 36.0;
    final peekSide = math.sin(spot.peekPhase * 0.55) * 14.0;
    final peekSprite = animalSpriteFor(hidden);

    canvas.save();
    canvas.translate(size.x * 0.5 + peekSide, size.y * 0.34 - peekLift);
    canvas.rotate(math.sin(spot.peekPhase * 0.9) * 0.10);

    if (peekSprite != null) {
      final box = Vector2(size.x * 0.56, size.y * 0.52);
      final src = peekSprite.srcSize;
      final fitScale = math.min(box.x / src.x, box.y / src.y);
      final drawSize = src * fitScale;
      peekSprite.render(
        canvas,
        position: Vector2(-drawSize.x / 2, -drawSize.y / 2),
        size: drawSize,
        overridePaint: nightTintPaint(dim, spriteNightTint),
      );
    } else {
      canvas.drawCircle(Offset.zero, 24, _peekShimmerPaint);
    }

    // Little sparkle glint above a peeking spot so toddlers notice movement.
    if (peekWave > 0.72) {
      final glintAlpha = ((peekWave - 0.72) / 0.28 * 0.65 * settle).clamp(
        0.0,
        1.0,
      );
      _peekShimmerPaint.color = const Color(
        0xFFFFFDF2,
      ).withValues(alpha: glintAlpha);
      canvas.drawCircle(const Offset(26, -34), 6, _peekShimmerPaint);
    }
    canvas.restore();
  }
}

/// Renders one revealed sea animal swimming and performing species reactions.
class RevealedAnimalComponent extends PositionComponent {
  /// Creates a revealed sea animal visual bound to [animal].
  RevealedAnimalComponent({
    required this.animal,
    required this.nightness,
    required this.spriteFor,
  }) : super(
         anchor: Anchor.center,
         position: animal.position.toVector2(),
         size: OceanReefTuning.animalSize.toVector2(),
         priority: 24,
       );

  /// Pure-Dart revealed animal model.
  final RevealedSeaAnimal animal;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  /// Looks up the preloaded sprite for [SeaAnimalKind].
  final Sprite? Function(SeaAnimalKind kind) spriteFor;

  static final Paint _fallbackPaint = Paint()..color = const Color(0xFF4DB6AC);

  @override
  void update(double dt) {
    super.update(dt);
    final bobY = animal.kind == SeaAnimalKind.crab
        ? -math.sin(animal.bobPhase * 1.6).abs() * 14
        : math.sin(animal.bobPhase) * 10;
    position.setValues(animal.position.dx, animal.position.dy + bobY);
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final sprite = spriteFor(animal.kind);

    var scaleX = animal.facingRight ? 1.0 : -1.0;
    var scaleY = 1.0;
    var rotation = 0.0;

    if (animal.isPuffed) {
      final t =
          (animal.reactionTimer / OceanReefTuning.reactionDurationSeconds)
              .clamp(0.0, 1.0);
      final puff = 1.0 + 0.56 * math.sin(t * math.pi);
      final jiggle = 1.0 + 0.06 * math.sin(animal.bobPhase * 4.5);
      scaleX *= puff * jiggle;
      scaleY *= puff / jiggle;
    } else if (animal.kind == SeaAnimalKind.clownfish &&
        animal.reactionTimer > 0) {
      rotation = animal.spinProgress * math.pi * 2 * (animal.facingRight ? 1 : -1);
    } else if (animal.kind == SeaAnimalKind.crab) {
      rotation = math.sin(animal.bobPhase * 1.8) * 0.11;
    } else if (animal.reactionTimer > 0) {
      final t =
          (animal.reactionTimer / OceanReefTuning.reactionDurationSeconds)
              .clamp(0.0, 1.0);
      final bounce = 1.0 + 0.18 * math.sin(t * math.pi * 2);
      scaleX *= bounce;
      scaleY *= (2.0 - bounce).clamp(0.84, 1.2);
    } else {
      rotation = math.sin(animal.bobPhase * 0.8) * 0.06;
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
      canvas.drawCircle(Offset.zero, size.x * 0.35, _fallbackPaint);
    }

    canvas.restore();
  }
}

/// Renders one translucent poppable water bubble.
class OceanBubbleComponent extends PositionComponent {
  /// Creates a bubble component mirroring [bubble].
  OceanBubbleComponent({
    required this.bubble,
    required this.nightness,
  }) : super(
         anchor: Anchor.center,
         position: bubble.position.toVector2(),
         size: Vector2.all(bubble.radius * 2.4),
         priority: 28,
       );

  /// Pure-Dart bubble model.
  final OceanBubble bubble;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  final Paint _fillPaint = Paint();
  final Paint _rimPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.2;
  final Paint _rainbowRimPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.6;
  final Paint _shinePaint = Paint()..color = const Color(0xCCFFFFFF);

  @override
  void update(double dt) {
    super.update(dt);
    position.setValues(bubble.position.dx, bubble.position.dy);
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final r = bubble.radius;
    final center = Offset(size.x * 0.5, size.y * 0.5);
    final wobble = 1.0 + 0.05 * math.sin(bubble.wobblePhase * 1.4);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(wobble, 2.0 - wobble);

    final baseFill = bubble.isRainbow
        ? const Color(0x66FFE8F5)
        : const Color(0x52DDF9FF);
    _fillPaint.color = nightTintColor(baseFill, dim).withValues(alpha: 0.44);
    canvas.drawCircle(Offset.zero, r, _fillPaint);

    _rimPaint.color = nightTintColor(
      bubble.isRainbow ? const Color(0xFFFFB5E0) : const Color(0xFFEFFFFF),
      dim,
    ).withValues(alpha: 0.85);
    canvas.drawCircle(Offset.zero, r, _rimPaint);

    if (bubble.isRainbow) {
      _rainbowRimPaint.color = nightTintColor(
        const Color(0xFF9BE7FF),
        dim,
      ).withValues(alpha: 0.72);
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r * 0.88),
        0.4,
        math.pi * 0.9,
        false,
        _rainbowRimPaint,
      );
    }

    // Glossy storybook bubble highlights.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-r * 0.34, -r * 0.34),
        width: r * 0.44,
        height: r * 0.28,
      ),
      _shinePaint,
    );
    canvas.drawCircle(Offset(r * 0.28, r * 0.34), r * 0.12, _shinePaint);

    canvas.restore();
  }
}

/// Renders one jiggly, squishy octopus ink-slime blob that stretches on poke.
class OceanInkBlobComponent extends PositionComponent {
  /// Creates a squishy ink-slime blob mirroring [blob].
  OceanInkBlobComponent({
    required this.blob,
    required this.nightness,
  }) : super(
         anchor: Anchor.center,
         position: blob.position.toVector2(),
         size: Vector2.all(blob.radius * 3.0),
         priority: 30,
       );

  /// Pure-Dart squishy ink blob model.
  final OceanInkBlob blob;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  final Paint _fillPaint = Paint();
  final Paint _outlinePaint = Paint()
    ..color = const Color(0xCC5A4032)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.5;
  final Paint _glossPaint = Paint()..color = const Color(0x99FFFFFF);
  final Paint _innerGlowPaint = Paint();

  @override
  void update(double dt) {
    super.update(dt);
    position.setValues(blob.position.dx, blob.position.dy);
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final r = blob.radius;
    final baseColor = nightTintColor(
      oceanInkBlobColors[blob.hueIndex % oceanInkBlobColors.length],
      dim,
    );

    // Extra stretchy jiggle when squished!
    var stretchX = 1.0 + 0.08 * math.sin(blob.wobblePhase);
    var stretchY = 1.0 - 0.08 * math.sin(blob.wobblePhase);
    if (blob.squishCount > 0) {
      stretchX *= 1.24;
      stretchY *= 0.84;
    }
    if (blob.squishPulseTimer > 0) {
      final t = (blob.squishPulseTimer / 0.55).clamp(0.0, 1.0);
      final jiggle = math.sin(t * math.pi * 4) * t * 0.24;
      stretchX += jiggle;
      stretchY -= jiggle * 0.85;
    }

    final blobPath = _organicSlimePath(r, blob.wobblePhase);

    canvas.save();
    canvas.translate(size.x * 0.5, size.y * 0.5);
    canvas.scale(stretchX, stretchY);

    _fillPaint.color = baseColor.withValues(alpha: 0.86);
    canvas.drawPath(blobPath, _fillPaint);

    _innerGlowPaint.color = Color.lerp(
      baseColor,
      const Color(0xFFFFFFFF),
      0.38,
    )!.withValues(alpha: 0.5);
    canvas.drawCircle(Offset(-r * 0.12, -r * 0.14), r * 0.52, _innerGlowPaint);

    canvas.drawPath(blobPath, _outlinePaint);

    // Glossy wet jelly highlights so it reads unmistakably as squishy slime!
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-r * 0.28, -r * 0.30),
        width: r * 0.42,
        height: r * 0.22,
      ),
      _glossPaint,
    );
    canvas.drawCircle(Offset(r * 0.26, -r * 0.10), r * 0.10, _glossPaint);

    canvas.restore();
  }

  static Path _organicSlimePath(double radius, double phase) {
    const lobes = 8;
    final pts = <Offset>[];
    for (var i = 0; i < lobes; i++) {
      final angle = i * 2 * math.pi / lobes;
      final ripple = 1.0 + 0.14 * math.sin(angle * 3 + phase);
      pts.add(Offset.fromDirection(angle, radius * ripple));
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
}

/// Renders the giant friendly Whale gliding across the reef during Whale Parade.
class WhaleParadeComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates a Whale Parade component driven by [controller].
  WhaleParadeComponent({
    required this.controller,
    required this.nightness,
  }) : super(
         anchor: Anchor.center,
         position: controller.whalePosition.toVector2(),
         size: OceanReefTuning.whaleSize.toVector2(),
         priority: 22,
       );

  /// Controller providing Whale Parade phase and coordinates.
  final OceanReefController controller;

  /// Current Wind-Down dim factor (`0` day, `1` night).
  final double Function() nightness;

  @override
  String get spriteAssetFile => WorldAssets.oceanWhale;

  @override
  void update(double dt) {
    super.update(dt);
    final pos = controller.whalePosition;
    position.setValues(pos.dx, pos.dy);
  }

  @override
  void render(Canvas canvas) {
    if (controller.phase != OceanReefPhase.whaleParade) return;
    final t = controller.whaleProgress;
    final pitch = math.cos(t * math.pi * 3) * 0.08;

    canvas.save();
    canvas.translate(size.x * 0.5, size.y * 0.5);
    canvas.rotate(pitch);
    canvas.translate(-size.x * 0.5, -size.y * 0.5);
    renderSpriteOrFallback(canvas, nightness: nightness(), keepAspect: true);
    canvas.restore();
  }
}
