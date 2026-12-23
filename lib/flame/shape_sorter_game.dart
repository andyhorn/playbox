import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:playbox/controllers/shape_sorter_controller.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

const Color _deepWalnut = Color(0xFF5A4032);
const Color _nightOutline = Color(0xFF2B3544);

Color _dimColorByNightness(Color dayColor, double nightness) {
  if (nightness <= 0) return dayColor;
  final dimmed = stage.dimGroundForWindDown(dayColor);
  return Color.lerp(dayColor, dimmed, nightness.clamp(0.0, 1.0))!;
}

/// Builds a chunky, toddler-friendly vector [Path] for [shape] centered in [size].
Path buildSorterShapePath(SorterShapeKind shape, Size size) {
  final cx = size.width / 2;
  final cy = size.height / 2;
  final radius = math.min(size.width, size.height) * 0.43;

  return switch (shape) {
    SorterShapeKind.circle => Path()
      ..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: radius)),
    SorterShapeKind.square => Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, cy),
            width: radius * 1.82,
            height: radius * 1.82,
          ),
          const Radius.circular(22),
        ),
      ),
    SorterShapeKind.triangle => _buildRoundedPolygonPath(
        [
          Offset(cx, cy - radius * 1.02),
          Offset(cx + radius * 1.02, cy + radius * 0.84),
          Offset(cx - radius * 1.02, cy + radius * 0.84),
        ],
        cornerFraction: 0.14,
      ),
    SorterShapeKind.star => stage.buildStarPath(
        Offset(cx, cy + 4),
        outerRadius: radius * 1.08,
        innerRadius: radius * 0.50,
      ),
    SorterShapeKind.heart => _buildHeartPath(
        center: Offset(cx, cy),
        radius: radius,
      ),
    SorterShapeKind.diamond => _buildRoundedPolygonPath(
        [
          Offset(cx, cy - radius * 1.06),
          Offset(cx + radius * 0.90, cy),
          Offset(cx, cy + radius * 1.06),
          Offset(cx - radius * 0.90, cy),
        ],
        cornerFraction: 0.14,
      ),
    SorterShapeKind.hexagon => _buildHexagonPath(
        center: Offset(cx, cy),
        radius: radius,
      ),
    SorterShapeKind.moon => _buildCrescentMoonPath(
        center: Offset(cx, cy),
        radius: radius,
      ),
    SorterShapeKind.cloud => _buildCloudPath(
        center: Offset(cx, cy),
        radius: radius,
      ),
    SorterShapeKind.flower => _buildFlowerPath(
        center: Offset(cx, cy),
        radius: radius,
      ),
    SorterShapeKind.plus => _buildPlusPath(
        center: Offset(cx, cy),
        radius: radius,
      ),
    SorterShapeKind.oval => Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: radius * 2.15,
          height: radius * 1.25,
        ),
      ),
  };
}

Path _buildHexagonPath({
  required Offset center,
  required double radius,
}) {
  final outer = radius * 1.04;
  final vertices = [
    for (var i = 0; i < 6; i++)
      Offset(
        center.dx + math.cos(i * math.pi / 3) * outer,
        center.dy + math.sin(i * math.pi / 3) * outer,
      ),
  ];
  return _buildRoundedPolygonPath(vertices, cornerFraction: 0.14);
}

Path _buildCrescentMoonPath({
  required Offset center,
  required double radius,
}) {
  final outerCircle = Path()
    ..addOval(
      Rect.fromCircle(
        center: center.translate(-radius * 0.04, 0),
        radius: radius * 0.96,
      ),
    );
  final innerCutout = Path()
    ..addOval(
      Rect.fromCircle(
        center: center.translate(radius * 0.42, -radius * 0.16),
        radius: radius * 0.80,
      ),
    );
  return Path.combine(PathOperation.difference, outerCircle, innerCutout);
}

Path _buildCloudPath({
  required Offset center,
  required double radius,
}) {
  var cloud = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          center.dx - radius * 0.78,
          center.dy + radius * 0.10,
          center.dx + radius * 0.78,
          center.dy + radius * 0.60,
        ),
        Radius.circular(radius * 0.25),
      ),
    );
  final puffs = [
    (offset: Offset(-radius * 0.56, radius * 0.16), r: radius * 0.44),
    (offset: Offset(-radius * 0.20, -radius * 0.14), r: radius * 0.52),
    (offset: Offset(radius * 0.28, -radius * 0.06), r: radius * 0.44),
    (offset: Offset(radius * 0.58, radius * 0.18), r: radius * 0.42),
  ];
  for (final puff in puffs) {
    final puffPath = Path()
      ..addOval(
        Rect.fromCircle(center: center + puff.offset, radius: puff.r),
      );
    cloud = Path.combine(PathOperation.union, cloud, puffPath);
  }
  return cloud;
}

Path _buildFlowerPath({
  required Offset center,
  required double radius,
}) {
  var flower = Path()
    ..addOval(Rect.fromCircle(center: center, radius: radius * 0.46));
  const petalCount = 5;
  final petalDistance = radius * 0.60;
  final petalRadius = radius * 0.42;
  for (var i = 0; i < petalCount; i++) {
    final angle = -math.pi / 2 + i * (2 * math.pi / petalCount);
    final petalCenter = Offset(
      center.dx + math.cos(angle) * petalDistance,
      center.dy + math.sin(angle) * petalDistance,
    );
    final petalPath = Path()
      ..addOval(Rect.fromCircle(center: petalCenter, radius: petalRadius));
    flower = Path.combine(PathOperation.union, flower, petalPath);
  }
  return flower;
}

Path _buildPlusPath({
  required Offset center,
  required double radius,
}) {
  final barLength = radius * 1.92;
  final barThickness = radius * 0.74;
  final corner = Radius.circular(radius * 0.24);
  final horizontalBar = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center,
          width: barLength,
          height: barThickness,
        ),
        corner,
      ),
    );
  final verticalBar = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center,
          width: barThickness,
          height: barLength,
        ),
        corner,
      ),
    );
  return Path.combine(PathOperation.union, horizontalBar, verticalBar);
}

Path _buildRoundedPolygonPath(
  List<Offset> vertices, {
  required double cornerFraction,
}) {
  final path = Path();
  final count = vertices.length;
  for (var i = 0; i < count; i++) {
    final prev = vertices[(i - 1 + count) % count];
    final current = vertices[i];
    final next = vertices[(i + 1) % count];

    final start = Offset.lerp(current, prev, cornerFraction)!;
    final end = Offset.lerp(current, next, cornerFraction)!;

    if (i == 0) {
      path.moveTo(start.dx, start.dy);
    } else {
      path.lineTo(start.dx, start.dy);
    }
    path.quadraticBezierTo(current.dx, current.dy, end.dx, end.dy);
  }
  path.close();
  return path;
}

Path _buildHeartPath({
  required Offset center,
  required double radius,
}) {
  final cx = center.dx;
  final cy = center.dy;
  final topDipY = cy - radius * 0.34;
  final bottomY = cy + radius * 0.96;

  return Path()
    ..moveTo(cx, bottomY)
    ..cubicTo(
      cx - radius * 1.25,
      cy + radius * 0.28,
      cx - radius * 1.15,
      cy - radius * 0.96,
      cx,
      topDipY,
    )
    ..cubicTo(
      cx + radius * 1.15,
      cy - radius * 0.96,
      cx + radius * 1.25,
      cy + radius * 0.28,
      cx,
      bottomY,
    )
    ..close();
}

/// Flame 2D canvas rendering the chunky wooden Shape Sorter Activity.
class ShapeSorterGame extends FlameGame {
  /// Creates a Shape Sorter Flame canvas driven by [controller].
  ShapeSorterGame({
    required this.controller,
    this.skyColor = const Color(0xFFFFE0B2),
    this.boardColor = const Color(0xFFD7A86E),
  })  : _fade = WindDownFade(isSleeping: () => controller.isSleeping),
        super(
          camera: createCoverStageCamera(
            virtualSize: controller.viewportSize,
          ),
        );

  /// Night sky background color used during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  /// Pure-Dart Shape Sorter Activity controller.
  final ShapeSorterController controller;

  /// Daytime warm playroom backdrop color.
  final Color skyColor;

  /// Daytime wooden board frame color.
  final Color boardColor;

  final WindDownFade _fade;
  ShapeSorterPlaymatComponent? _playmat;
  StreamSubscription<ShapeSorterEffectEvent>? _effectsSubscription;
  final List<ShapeCutoutComponent> _cutoutComponents = [];
  final List<ShapePieceComponent> _pieceComponents = [];
  ShapeCelebrationOverlayComponent? _celebrationOverlay;

  /// The Wind-Down fade driving this Activity's dimming, for tests.
  @visibleForTesting
  WindDownFade get fade => _fade;

  /// Normalized progress (`0.0..1.0`) through the active 3-of-3 celebration.
  double get celebrationProgress =>
      _celebrationOverlay?.celebrationProgress ?? controller.celebrationProgress;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    applyCoverStageZoom(camera, size, virtualSize: controller.viewportSize);
  }

  @override
  Color backgroundColor() =>
      Color.lerp(skyColor, nightSkyColor, _fade.nightness) ?? skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;

    final playmat = ShapeSorterPlaymatComponent(
      size: size,
      fallbackColor: skyColor,
      nightness: () => _fade.nightness,
    )..priority = 0;
    _playmat = playmat;
    world.add(playmat);

    world.add(
      ShapeSorterBoardComponent(
        controller: controller,
        boardColor: boardColor,
        nightness: () => _fade.nightness,
      )..priority = 1,
    );

    for (var i = 0; i < ShapeSorterController.shapesPerBoard; i++) {
      final cutout = ShapeCutoutComponent(
        slotIndex: i,
        controller: controller,
        nightness: () => _fade.nightness,
      )..priority = 5;
      _cutoutComponents.add(cutout);
      world.add(cutout);
    }

    for (var i = 0; i < ShapeSorterController.shapesPerBoard; i++) {
      final piece = ShapePieceComponent(
        slotIndex: i,
        controller: controller,
        nightness: () => _fade.nightness,
      )..priority = 10;
      _pieceComponents.add(piece);
      world.add(piece);
    }

    final celebrationOverlay = ShapeCelebrationOverlayComponent(
      controller: controller,
      viewportSize: size,
    )..priority = 22;
    _celebrationOverlay = celebrationOverlay;
    world.add(celebrationOverlay);

    world.add(
      stage.SleepAtmosphereComponent(
        viewportSize: size,
        nightness: () => _fade.nightness,
      )..priority = 24,
    );

    world.add(
      stage.NightSkyComponent(
        viewportSize: size,
        opacity: () => _fade.nightness,
        veilColor: nightSkyColor.withValues(alpha: 0.28),
      )..priority = 25,
    );

    _effectsSubscription = controller.effects.listen(_handleEffect);
  }

  /// Handles a raw pointer down in widget-local coordinates.
  void handlePointerDown(int pointerId, Offset widgetPosition) {
    controller.handlePointerDown(
      pointerId,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Handles a raw pointer move in widget-local coordinates.
  void handlePointerMove(int pointerId, Offset widgetPosition) {
    controller.handlePointerMove(
      pointerId,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Handles a raw pointer release in widget-local coordinates.
  void handlePointerUp(int pointerId, Offset widgetPosition) {
    controller.handlePointerUp(
      pointerId,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Handles raw pointer cancellation for [pointerId].
  void handlePointerCancel(int pointerId) {
    controller.handlePointerCancel(pointerId);
  }

  ShapePieceComponent? _pieceComponentFor(SorterShapeKind? shape) {
    if (shape == null) return null;
    for (final component in _pieceComponents) {
      if (component.currentPiece.shape == shape) {
        return component;
      }
    }
    return null;
  }

  void _handleEffect(ShapeSorterEffectEvent event) {
    switch (event.type) {
      case ShapeSorterEffectType.shapeSnapped:
        final pieceComponent = _pieceComponentFor(event.shape);
        if (pieceComponent != null) {
          pieceComponent.cancelBounceBack();
          stage.playBounceEffect(
            pieceComponent,
            targetScale: Vector2(1.14, 0.92),
          );
        }
        world.add(
          stage.createFloatingStarParticles(
            origin: event.position,
            count: event.subdued ? 4 : 8,
            lifespan: 0.9,
          )..priority = 30,
        );
      case ShapeSorterEffectType.shapeHintBounce:
      case ShapeSorterEffectType.cutoutHintPulse:
        final pieceComponent = _pieceComponentFor(event.shape);
        if (pieceComponent != null) {
          stage.playBounceEffect(
            pieceComponent,
            targetScale: Vector2(1.16, 0.88),
          );
        }
        if (event.targetPosition != null) {
          stage.addCappedParticle(
            world,
            stage.createRisingParticles(
              origin: event.targetPosition!,
              color: const Color(0xFFFFE082),
              count: 5,
              lifespan: 0.65,
            )..priority = 30,
          );
        }
      case ShapeSorterEffectType.shapeBounceBack:
        final pieceComponent = _pieceComponentFor(event.shape);
        if (pieceComponent != null) {
          pieceComponent.startBounceBack(from: event.position);
        }
        stage.addCappedParticle(
          world,
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFFFF8E1),
            count: 8,
            lifespan: 0.45,
          )..priority = 30,
        );
      case ShapeSorterEffectType.boardCelebration:
        final starCount = event.subdued ? 5 : 10;
        for (var i = 0; i < controller.cutouts.length; i++) {
          final cutout = controller.cutouts[i];
          world.add(
            stage.createFloatingStarParticles(
              origin: cutout.position.translate(0, -18),
              count: starCount,
              lifespan: 1.35,
            )..priority = 30,
          );
        }
        for (final component in _pieceComponents) {
          stage.playBounceEffect(
            component,
            targetScale: Vector2(1.12, 0.92),
            duration: 0.22,
            reverseDuration: 0.22,
          );
        }
      case ShapeSorterEffectType.sleepyZzz:
        stage.addCappedParticle(
          world,
          stage.createSleepyZzzParticles(origin: event.position)..priority = 30,
        );
    }
  }

  /// Preloads the bundled playmat sprite used by Shape Sorter.
  Future<void> preloadSprites() async {
    await _playmat?.ensureSpriteLoaded();
  }

  /// Whether the playmat sprite has finished decoding and is ready to render.
  bool get hasPlaymatSpriteLoaded => _playmat?.hasSprite ?? false;

  @override
  void update(double dt) {
    controller.tick();
    _fade.advance(dt);
    super.update(dt);
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    super.onRemove();
  }
}

/// Soft woven linen playmat backdrop beneath the wooden puzzle board.
class ShapeSorterPlaymatComponent extends PositionComponent
    with HasGameReference<FlameGame> {
  /// Creates the full-stage playmat dimmed smoothly by [nightness].
  ShapeSorterPlaymatComponent({
    required Size size,
    required this.fallbackColor,
    required this.nightness,
  }) : super(size: Vector2(size.width, size.height));

  /// Fallback daytime fill if the bundled playmat PNG is unavailable.
  final Color fallbackColor;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  Sprite? _sprite;
  Future<void>? _spriteLoadFuture;

  /// Whether the playmat sprite has finished loading.
  bool get hasSprite => _sprite != null;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    unawaited(ensureSpriteLoaded());
  }

  /// Ensures the playmat backdrop image is decoded and cached on this component.
  Future<void> ensureSpriteLoaded() {
    return _spriteLoadFuture ??= _loadSprite();
  }

  Future<void> _loadSprite() async {
    try {
      final image = await game.images.load(WorldAssets.shapeSorterPlaymat);
      if (!isRemoved) {
        _sprite = Sprite(image);
      }
    } catch (_) {
      // Headless or mock-bundle tests fall back cleanly to [fallbackColor].
    }
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final sprite = _sprite;
    if (sprite != null) {
      sprite.render(
        canvas,
        size: size,
        overridePaint: nightTintPaint(dim, const Color(0xFF4A5A7A)),
      );
      return;
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.x, size.y),
      Paint()..color = Color.lerp(fallbackColor, stage.nightSkyColor, dim)!,
    );
  }
}

/// Chunky wooden play board with upper cutout deck and recessed lower shape tray.
class ShapeSorterBoardComponent extends Component {
  /// Creates the wooden board backdrop synchronized with [controller].
  ShapeSorterBoardComponent({
    required this.controller,
    required this.boardColor,
    required this.nightness,
  });

  /// Shape Sorter controller supplying Wind-Down sleep state.
  final ShapeSorterController controller;

  /// Base daytime wood frame color.
  final Color boardColor;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  static const Rect _outerBoardRect = Rect.fromLTWH(173, 168, 1020, 704);
  static const Rect _innerFaceRect = Rect.fromLTWH(197, 192, 972, 656);
  static const Rect _trayRect = Rect.fromLTWH(225, 548, 916, 266);

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final birchFrame = Color.lerp(boardColor, const Color(0xFFD8B07E), 0.55)!;

    final frameColor = _dimColorByNightness(birchFrame, dim);
    final faceColor = _dimColorByNightness(const Color(0xFFF6E7CC), dim);
    final trayColor = _dimColorByNightness(const Color(0xFFE7C79B), dim);
    final outlineColor = Color.lerp(_deepWalnut, _nightOutline, dim)!;
    final grainColor = Color.lerp(
      const Color(0xFFD4AD7A),
      const Color(0xFF90A4AE),
      dim,
    )!.withValues(alpha: 0.30 - dim * 0.18);

    // Soft grounded shadow under the wooden board resting on the linen playmat.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        _outerBoardRect.translate(0, 12),
        const Radius.circular(46),
      ),
      Paint()..color = _deepWalnut.withValues(alpha: 0.18),
    );

    // Outer birch wooden rim.
    final outerRRect = RRect.fromRectAndRadius(
      _outerBoardRect,
      const Radius.circular(44),
    );
    canvas.drawRRect(outerRRect, Paint()..color = frameColor);
    canvas.drawRRect(
      outerRRect,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5,
    );

    // Warm cream-birch play surface.
    final innerRRect = RRect.fromRectAndRadius(
      _innerFaceRect,
      const Radius.circular(32),
    );
    canvas.drawRRect(innerRRect, Paint()..color = faceColor);

    // Subtle wooden grain lines across the board face.
    final grainPaint = Paint()
      ..color = grainColor
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    for (final y in const [234.0, 298.0, 412.0, 488.0]) {
      canvas.drawLine(Offset(240, y), Offset(1126, y), grainPaint);
    }

    // Recessed lower tray for the 3 draggable shapes.
    final trayRRect = RRect.fromRectAndRadius(
      _trayRect,
      const Radius.circular(30),
    );
    canvas.drawRRect(trayRRect, Paint()..color = trayColor);
    canvas.drawRRect(
      trayRRect,
      Paint()
        ..color = outlineColor.withValues(alpha: 0.50)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5,
    );

    // Decorative wooden corner pegs.
    final pegPaint = Paint()
      ..color = _dimColorByNightness(const Color(0xFFC08A52), dim);
    for (final peg in const [
      Offset(221, 216),
      Offset(1145, 216),
      Offset(221, 824),
      Offset(1145, 824),
    ]) {
      canvas.drawCircle(peg, 10, pegPaint);
    }
  }
}

/// Warm-outlined recessed silhouette cutout rendered along the upper board row.
class ShapeCutoutComponent extends PositionComponent {
  /// Creates a silhouette cutout component for board [slotIndex].
  ShapeCutoutComponent({
    required this.slotIndex,
    required this.controller,
    required this.nightness,
  }) : super(anchor: Anchor.center) {
    final cutout = controller.cutouts[slotIndex];
    position = Vector2(cutout.position.dx, cutout.position.dy);
    size = Vector2(188, 188);
  }

  /// Index into [ShapeSorterController.cutouts].
  final int slotIndex;

  /// Shape Sorter controller supplying cutout shape, hint pulse, and sleep state.
  final ShapeSorterController controller;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  double _elapsed = 0;
  SorterShapeKind? _cachedShape;
  double _cachedWidth = double.nan;
  double _cachedHeight = double.nan;
  Path? _cachedPath;

  Path _shapePathFor(SorterShapeKind shape) {
    if (_cachedPath == null ||
        _cachedShape != shape ||
        _cachedWidth != size.x ||
        _cachedHeight != size.y) {
      _cachedShape = shape;
      _cachedWidth = size.x;
      _cachedHeight = size.y;
      _cachedPath = buildSorterShapePath(shape, Size(size.x, size.y));
    }
    return _cachedPath!;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    final cutout = controller.cutouts[slotIndex];
    position.setValues(cutout.position.dx, cutout.position.dy);

    final isHinted = !controller.isSleeping &&
        !cutout.isFilled &&
        controller.hintedCutoutShape == cutout.shape;
    if (isHinted) {
      final pulse = 1.0 + math.sin(_elapsed * 11) * 0.08;
      scale.setValues(pulse, pulse);
    } else {
      scale.setValues(1.0, 1.0);
    }
  }

  @override
  void render(Canvas canvas) {
    final cutout = controller.cutouts[slotIndex];
    final dim = nightness();
    final sleeping = controller.isSleeping;
    final isHinted =
        !sleeping && !cutout.isFilled && controller.hintedCutoutShape == cutout.shape;
    final path = _shapePathFor(cutout.shape);

    if (isHinted) {
      final glowPulse = 0.50 + 0.30 * math.sin(_elapsed * 7).abs();
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFE9B44C).withValues(alpha: 0.42 * glowPulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 28
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFAF4E6).withValues(alpha: 0.78 * glowPulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Recessed silhouette interior (smoothly dimmed with Wind-Down).
    final fillColor = Color.lerp(
      const Color(0xFF7D583B).withValues(alpha: 0.40),
      const Color(0xFF1F2B38).withValues(alpha: 0.72),
      dim,
    )!;
    canvas.drawPath(path, Paint()..color = fillColor);

    // Subtle inner top bevel shadow for carved-wood cutout look.
    canvas.save();
    canvas.clipPath(path);
    canvas.translate(0, 7);
    canvas.drawPath(
      path,
      Paint()
        ..color = _deepWalnut.withValues(alpha: 0.16 + dim * 0.08)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );
    canvas.restore();

    // Warm Deep Walnut outline framing the silhouette.
    final baseStroke = Color.lerp(_deepWalnut, _nightOutline, dim)!;
    final strokeColor = isHinted ? const Color(0xFFD48B28) : baseStroke;
    canvas.drawPath(
      path,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.5
        ..strokeJoin = StrokeJoin.round,
    );
  }
}

/// Chunky tactile wooden shape block rendered in the tray, under a finger, or snapped above.
class ShapePieceComponent extends PositionComponent {
  /// Creates a wooden shape piece component for board [slotIndex].
  ShapePieceComponent({
    required this.slotIndex,
    required this.controller,
    required this.nightness,
  }) : super(anchor: Anchor.center) {
    final piece = controller.pieces[slotIndex];
    position = Vector2(piece.position.dx, piece.position.dy);
    size = Vector2(184, 184);
  }

  /// Index into [ShapeSorterController.pieces].
  final int slotIndex;

  /// Shape Sorter controller supplying piece position, drag, hint, and sleep state.
  final ShapeSorterController controller;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  static const double _draggedScale = 1.16;
  static const double _bounceBackDuration = 0.26;

  double _elapsed = 0;
  double _celebrationElapsed = 0;
  Offset? _bounceBackOrigin;
  double _bounceBackElapsed = 0;
  SorterShapeKind? _cachedShape;
  double _cachedWidth = double.nan;
  double _cachedHeight = double.nan;
  Path? _cachedPath;

  Path _shapePathFor(SorterShapeKind shape) {
    if (_cachedPath == null ||
        _cachedShape != shape ||
        _cachedWidth != size.x ||
        _cachedHeight != size.y) {
      _cachedShape = shape;
      _cachedWidth = size.x;
      _cachedHeight = size.y;
      _cachedPath = buildSorterShapePath(shape, Size(size.x, size.y));
    }
    return _cachedPath!;
  }

  /// Returns the current [ShapePiece] snapshot for this slot.
  ShapePiece get currentPiece => controller.pieces[slotIndex];

  /// Animates a smooth bounce-back return from [from] to the piece's tray spot.
  void startBounceBack({required Offset from}) {
    _bounceBackOrigin = from;
    _bounceBackElapsed = 0;
  }

  /// Cancels any active bounce-back visual tween.
  void cancelBounceBack() {
    _bounceBackOrigin = null;
    _bounceBackElapsed = 0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    final piece = currentPiece;

    if (piece.isDragged) {
      cancelBounceBack();
      _celebrationElapsed = 0;
      angle = 0;
      priority = 20;
      position.setValues(piece.position.dx, piece.position.dy);
      scale.setValues(_draggedScale, _draggedScale);
      return;
    }

    if (controller.isSleeping || piece.isMatched) {
      cancelBounceBack();
    }

    final isCelebratingMatch =
        controller.isCelebrating && !controller.isSleeping && piece.isMatched;

    if (isCelebratingMatch) {
      _celebrationElapsed += dt;
      final hopWave = math.sin(_celebrationElapsed * 9.5 + slotIndex * 0.45).abs();
      final bobOffsetY = -hopWave * 22.0;
      position.setValues(piece.position.dx, piece.position.dy + bobOffsetY);
      angle = math.sin(_celebrationElapsed * 8.5 + slotIndex * 0.5) * 0.16;
      priority = 8;

      if (children.whereType<ScaleEffect>().isEmpty) {
        final danceScale = 1.0 + hopWave * 0.10;
        scale.setValues(danceScale, danceScale);
      }
      return;
    }

    _celebrationElapsed = 0;
    angle = 0;

    if (_bounceBackOrigin != null) {
      _bounceBackElapsed += dt;
      final t = (_bounceBackElapsed / _bounceBackDuration).clamp(0.0, 1.0);
      final eased = 1 - math.pow(1 - t, 3).toDouble();
      final interpolated = Offset.lerp(_bounceBackOrigin!, piece.trayPosition, eased)!;
      position.setValues(interpolated.dx, interpolated.dy);
      priority = 12;
      if (t >= 1.0) {
        cancelBounceBack();
      }
    } else {
      position.setValues(piece.position.dx, piece.position.dy);
      priority = piece.isMatched ? 8 : 10;
    }

    // Only manage scale directly when no ScaleEffect bounce tween is running.
    if (children.whereType<ScaleEffect>().isEmpty) {
      final isHinted = !controller.isSleeping &&
          !piece.isMatched &&
          controller.hintedTrayShape == piece.shape;
      if (isHinted) {
        final pulse = 1.0 + math.sin(_elapsed * 11) * 0.08;
        scale.setValues(pulse, pulse);
      } else {
        scale.setValues(1.0, 1.0);
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final piece = currentPiece;
    final dim = nightness();
    final sleeping = controller.isSleeping;
    final path = _shapePathFor(piece.shape);

    final isHinted =
        !sleeping && !piece.isMatched && controller.hintedTrayShape == piece.shape;
    if (isHinted) {
      final glowPulse = 0.50 + 0.30 * math.sin(_elapsed * 7).abs();
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFE9B44C).withValues(alpha: 0.45 * glowPulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 26
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Calm warm-gold celebration halo behind each matched shape.
    final isCelebratingMatch =
        controller.isCelebrating && !sleeping && piece.isMatched;
    if (isCelebratingMatch) {
      final haloPulse =
          0.60 + 0.30 * math.sin(_celebrationElapsed * 6 + slotIndex).abs();
      final quietScale = controller.isQuietMode ? 0.55 : 1.0;
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFE9B44C)
              .withValues(alpha: 0.40 * haloPulse * quietScale)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 28
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFAF4E6)
              .withValues(alpha: 0.72 * haloPulse * quietScale)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Elevated warm drop shadow while dragged, subtle shadow when resting in tray.
    if (!piece.isMatched) {
      final shadowOffset = piece.isDragged ? const Offset(0, 15) : const Offset(0, 6);
      final shadowAlpha = piece.isDragged ? 0.24 : 0.16;
      canvas.save();
      canvas.translate(shadowOffset.dx, shadowOffset.dy);
      canvas.drawPath(
        path,
        Paint()..color = _deepWalnut.withValues(alpha: shadowAlpha),
      );
      canvas.restore();
    }

    // Hand-painted wooden block fill (smoothly dimmed during Wind-Down).
    final fillColor = _dimColorByNightness(piece.color, dim);
    canvas.drawPath(path, Paint()..color = fillColor);

    // Soft wooden block bevels: upper-left sunlit highlight & lower-right warm shade.
    if (dim < 0.85) {
      final bevelFade = 1.0 - dim;
      canvas.save();
      canvas.clipPath(path);
      canvas.translate(-7, -9);
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFFDF7).withValues(alpha: 0.28 * bevelFade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14,
      );
      canvas.translate(14, 18);
      canvas.drawPath(
        path,
        Paint()
          ..color = _deepWalnut.withValues(alpha: 0.12 * bevelFade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10,
      );
      canvas.restore();
    }

    // Warm Deep Walnut edge outline.
    canvas.drawPath(
      path,
      Paint()
        ..color = Color.lerp(_deepWalnut, _nightOutline, dim)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.5
        ..strokeJoin = StrokeJoin.round,
    );

    if (sleeping || dim >= 0.5) {
      stage.renderClosedSleepEyes(
        canvas,
        leftCenter: Offset(size.x * 0.40, size.y * 0.50),
        rightCenter: Offset(size.x * 0.60, size.y * 0.50),
        radius: 10.0,
        strokeWidth: 4.5,
        color: const Color(0xFFE0E6EE).withValues(alpha: 0.85),
      );
      stage.renderSleepCue(canvas, centerX: size.x / 2, top: 18);
    }
  }
}

class _HeroCelebrationStar {
  const _HeroCelebrationStar({
    required this.target,
    required this.outerRadius,
    required this.delay,
    required this.spinRate,
  });

  final Offset target;
  final double outerRadius;
  final double delay;
  final double spinRate;
}

class _PaperStarPiece {
  const _PaperStarPiece({
    required this.startX,
    required this.startY,
    required this.riseDistance,
    required this.swayAmplitude,
    required this.swayFrequency,
    required this.phase,
    required this.spinSpeed,
    required this.size,
    required this.color,
  });

  final double startX;
  final double startY;
  final double riseDistance;
  final double swayAmplitude;
  final double swayFrequency;
  final double phase;
  final double spinSpeed;
  final double size;
  final Color color;
}

/// Calm Warm Picture-Book celebration overlay rendered during 3-of-3 board completion.
class ShapeCelebrationOverlayComponent extends Component {
  /// Creates a celebration overlay covering [viewportSize] driven by [controller].
  ShapeCelebrationOverlayComponent({
    required this.controller,
    required this.viewportSize,
  }) : _paperStars = _buildPaperStars(viewportSize);

  /// Number of gentle floating paper stars rendered in normal mode.
  static const int fullPaperStarCount = 24;

  /// Reduced floating paper star count rendered when Quiet Mode is enabled.
  static const int quietPaperStarCount = 12;

  static const List<Color> _paperStarPalette = [
    Color(0xFFE9B44C),
    Color(0xFFFAF4E6),
    Color(0xFFD9533F),
    Color(0xFF9BC8DE),
    Color(0xFF7BA674),
    Color(0xFFF2E6CE),
  ];

  static const List<_HeroCelebrationStar> _heroStars = [
    _HeroCelebrationStar(
      target: Offset(195, 225),
      outerRadius: 32,
      delay: 0.04,
      spinRate: -1.1,
    ),
    _HeroCelebrationStar(
      target: Offset(355, 136),
      outerRadius: 38,
      delay: 0.02,
      spinRate: 1.25,
    ),
    _HeroCelebrationStar(
      target: Offset(520, 104),
      outerRadius: 34,
      delay: 0.06,
      spinRate: -1.3,
    ),
    _HeroCelebrationStar(
      target: Offset(683, 92),
      outerRadius: 42,
      delay: 0.0,
      spinRate: 1.0,
    ),
    _HeroCelebrationStar(
      target: Offset(846, 104),
      outerRadius: 34,
      delay: 0.06,
      spinRate: 1.3,
    ),
    _HeroCelebrationStar(
      target: Offset(1011, 136),
      outerRadius: 38,
      delay: 0.02,
      spinRate: -1.25,
    ),
    _HeroCelebrationStar(
      target: Offset(1171, 225),
      outerRadius: 32,
      delay: 0.04,
      spinRate: 1.1,
    ),
  ];

  /// Shape Sorter controller supplying celebration, sleep, and Quiet Mode state.
  final ShapeSorterController controller;

  /// Virtual viewport size (`1366x1024`) covered by the celebration visuals.
  final Size viewportSize;

  final List<_PaperStarPiece> _paperStars;
  double _elapsed = 0;

  /// Whether the celebration overlay is currently visible on screen.
  bool get isCelebrationVisible =>
      controller.isCelebrating && !controller.isSleeping;

  /// Normalized celebration progress (`0.0..1.0`), combining controller clock and frame dt.
  double get celebrationProgress {
    if (!isCelebrationVisible) return 0.0;
    final totalSeconds =
        ShapeSorterController.boardCelebrationDuration.inMicroseconds /
            Duration.microsecondsPerSecond;
    final dtProgress =
        totalSeconds > 0 ? (_elapsed / totalSeconds).clamp(0.0, 1.0) : 1.0;
    return math.max(controller.celebrationProgress, dtProgress);
  }

  /// Number of active floating paper stars rendered on the current frame.
  int get activePaperStarCount {
    if (!isCelebrationVisible) return 0;
    return controller.isQuietMode ? quietPaperStarCount : fullPaperStarCount;
  }

  static List<_PaperStarPiece> _buildPaperStars(Size viewportSize) {
    final rng = math.Random(2026);
    return List.generate(fullPaperStarCount, (index) {
      final laneX = (index + 0.5) / fullPaperStarCount * viewportSize.width;
      final jitterX = (rng.nextDouble() - 0.5) * 48;
      return _PaperStarPiece(
        startX: (laneX + jitterX).clamp(48.0, viewportSize.width - 48.0),
        startY: viewportSize.height * (0.48 + rng.nextDouble() * 0.34),
        riseDistance: 220.0 + rng.nextDouble() * 190.0,
        swayAmplitude: 14.0 + rng.nextDouble() * 22.0,
        swayFrequency: 1.4 + rng.nextDouble() * 1.3,
        phase: rng.nextDouble() * math.pi * 2,
        spinSpeed: (rng.nextBool() ? 1 : -1) * (1.1 + rng.nextDouble() * 1.4),
        size: 14.0 + rng.nextDouble() * 10.0,
        color: _paperStarPalette[index % _paperStarPalette.length],
      );
    });
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isCelebrationVisible) {
      _elapsed += dt;
    } else {
      _elapsed = 0;
    }
  }

  @override
  void render(Canvas canvas) {
    if (!isCelebrationVisible) return;

    final progress = celebrationProgress;
    final bloomT = (progress / 0.24).clamp(0.0, 1.0);
    final bloom = 1.0 - math.pow(1.0 - bloomT, 3).toDouble();
    final fadeOut = progress > 0.74
        ? (1.0 - (progress - 0.74) / 0.26).clamp(0.0, 1.0)
        : 1.0;
    final envelope = bloom * fadeOut;
    final quietFactor = controller.isQuietMode ? 0.55 : 1.0;

    _renderSunburst(
      canvas,
      progress: progress,
      bloom: bloom,
      alphaScale: envelope * quietFactor,
    );
    _renderHeroStars(
      canvas,
      progress: progress,
      fadeOut: fadeOut,
      quietFactor: quietFactor,
    );
    _renderFloatingPaperStars(
      canvas,
      progress: progress,
      fadeOut: fadeOut,
    );
  }

  void _renderSunburst(
    Canvas canvas, {
    required double progress,
    required double bloom,
    required double alphaScale,
  }) {
    final center = Offset(
      viewportSize.width / 2,
      ShapeSorterController.defaultCutoutCenters.first.dy,
    );

    // Warm translucent cream-ochre radial bloom.
    final haloRadius = 420.0 * (0.65 + 0.35 * bloom);
    canvas.drawCircle(
      center,
      haloRadius,
      Paint()
        ..color = const Color(0xFFFAF4E6).withValues(alpha: 0.18 * alphaScale),
    );

    // 12 calmly rotating warm sunburst rays.
    const rayCount = 12;
    final rayLength = 520.0 * bloom;
    const halfSpread = 0.105;
    final baseRotation = progress * 0.22;
    final rayPaint = Paint()
      ..color = const Color(0xFFE9B44C).withValues(alpha: 0.14 * alphaScale);

    for (var i = 0; i < rayCount; i++) {
      final angle = baseRotation + i * (math.pi * 2 / rayCount);
      final leftAngle = angle - halfSpread;
      final rightAngle = angle + halfSpread;
      final rayPath = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + math.cos(leftAngle) * rayLength,
          center.dy + math.sin(leftAngle) * rayLength,
        )
        ..lineTo(
          center.dx + math.cos(rightAngle) * rayLength,
          center.dy + math.sin(rightAngle) * rayLength,
        )
        ..close();
      canvas.drawPath(rayPath, rayPaint);
    }
  }

  void _renderHeroStars(
    Canvas canvas, {
    required double progress,
    required double fadeOut,
    required double quietFactor,
  }) {
    final origin = Offset(
      viewportSize.width / 2,
      ShapeSorterController.defaultCutoutCenters.first.dy,
    );

    for (final star in _heroStars) {
      final localT = ((progress - star.delay) / 0.32).clamp(0.0, 1.0);
      if (localT <= 0.0) continue;

      final eased = 1.0 - math.pow(1.0 - localT, 3).toDouble();
      final pos = Offset.lerp(origin, star.target, eased)!;
      final overshoot =
          localT < 0.75 ? 1.0 + math.sin(localT / 0.75 * math.pi) * 0.16 : 1.0;
      final starScale = (eased * overshoot * (0.85 + 0.15 * fadeOut)).clamp(
        0.0,
        1.25,
      );
      final alpha = (eased * fadeOut * quietFactor).clamp(0.0, 1.0);
      final rotation = progress * star.spinRate;

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(rotation);
      canvas.scale(starScale, starScale);

      // Soft warm cream-gold glow behind each paper star.
      canvas.drawCircle(
        Offset.zero,
        star.outerRadius * 1.15,
        Paint()
          ..color = const Color(0xFFFAF4E6).withValues(alpha: 0.32 * alpha),
      );

      final outerPath = stage.buildStarPath(
        Offset.zero,
        outerRadius: star.outerRadius,
        innerRadius: star.outerRadius * 0.48,
      );
      canvas.drawPath(
        outerPath,
        Paint()..color = const Color(0xFFE9B44C).withValues(alpha: alpha),
      );
      canvas.drawPath(
        outerPath,
        Paint()
          ..color = _deepWalnut.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.0
          ..strokeJoin = StrokeJoin.round,
      );

      // Warm cream paper highlight inside each star.
      final innerPath = stage.buildStarPath(
        Offset.zero,
        outerRadius: star.outerRadius * 0.44,
        innerRadius: star.outerRadius * 0.22,
      );
      canvas.drawPath(
        innerPath,
        Paint()
          ..color = const Color(0xFFFAF4E6).withValues(alpha: 0.85 * alpha),
      );

      canvas.restore();
    }
  }

  void _renderFloatingPaperStars(
    Canvas canvas, {
    required double progress,
    required double fadeOut,
  }) {
    final count = activePaperStarCount;
    final baseAlpha = (controller.isQuietMode ? 0.50 : 0.88) * fadeOut;
    if (count == 0 || baseAlpha <= 0.01) return;

    for (var i = 0; i < count; i++) {
      final star = _paperStars[i];
      final x = star.startX +
          math.sin(progress * math.pi * star.swayFrequency + star.phase) *
              star.swayAmplitude;
      final y = star.startY - progress * star.riseDistance;
      if (y < -40 || y > viewportSize.height + 40) continue;

      final spin = progress * star.spinSpeed + star.phase;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(spin);

      final starPath = stage.buildStarPath(
        Offset.zero,
        outerRadius: star.size * 0.72,
        innerRadius: star.size * 0.34,
      );
      canvas.drawPath(
        starPath,
        Paint()..color = star.color.withValues(alpha: baseAlpha),
      );
      canvas.drawPath(
        starPath,
        Paint()
          ..color = _deepWalnut.withValues(alpha: baseAlpha * 0.70)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round,
      );

      canvas.restore();
    }
  }
}
