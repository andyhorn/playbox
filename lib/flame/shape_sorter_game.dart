import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/shape_sorter_controller.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;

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
  }) : super(
          camera: stage.createWorldStageCamera(
            viewportSize: controller.viewportSize,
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

  StreamSubscription<ShapeSorterEffectEvent>? _effectsSubscription;
  final List<ShapeCutoutComponent> _cutoutComponents = [];
  final List<ShapePieceComponent> _pieceComponents = [];
  ShapeCelebrationOverlayComponent? _celebrationOverlay;

  /// Normalized progress (`0.0..1.0`) through the active 3-of-3 celebration.
  double get celebrationProgress =>
      _celebrationOverlay?.celebrationProgress ?? controller.celebrationProgress;

  @override
  Color backgroundColor() => controller.isSleeping ? nightSkyColor : skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;

    world.add(
      ShapeSorterBoardComponent(
        controller: controller,
        boardColor: boardColor,
      )..priority = 1,
    );

    for (var i = 0; i < ShapeSorterController.shapesPerBoard; i++) {
      final cutout = ShapeCutoutComponent(slotIndex: i, controller: controller)
        ..priority = 5;
      _cutoutComponents.add(cutout);
      world.add(cutout);
    }

    for (var i = 0; i < ShapeSorterController.shapesPerBoard; i++) {
      final piece = ShapePieceComponent(slotIndex: i, controller: controller)
        ..priority = 10;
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
      stage.NightSkyComponent(
        viewportSize: size,
        isVisible: () => controller.isSleeping,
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
            targetScale: Vector2(1.16, 0.90),
          );
        }
        final shapeColor = event.shape != null
            ? ShapeSorterController.colorForShape(event.shape!)
            : const Color(0xFFFFD54F);
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFFFD54F),
            count: event.subdued ? 6 : 16,
            lifespan: 0.7,
          )..priority = 30,
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: shapeColor,
            count: event.subdued ? 5 : 12,
            lifespan: 0.65,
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
          world.add(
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
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFFFF8E1),
            count: 8,
            lifespan: 0.45,
          )..priority = 30,
        );
      case ShapeSorterEffectType.boardCelebration:
        final burstCount = event.subdued ? 7 : 16;
        for (var i = 0; i < controller.cutouts.length; i++) {
          final cutout = controller.cutouts[i];
          world.add(
            stage.createBurstParticles(
              origin: cutout.position,
              color: ShapeSorterController.colorForShape(cutout.shape),
              count: burstCount,
              lifespan: 0.95,
            )..priority = 30,
          );
          world.add(
            stage.createBurstParticles(
              origin: cutout.position.translate(0, -24),
              color: const Color(0xFFFFD54F),
              count: event.subdued ? 5 : 12,
              lifespan: 1.0,
            )..priority = 30,
          );
        }
        for (final component in _pieceComponents) {
          stage.playBounceEffect(
            component,
            targetScale: Vector2(1.14, 0.90),
            duration: 0.18,
            reverseDuration: 0.18,
          );
        }
      case ShapeSorterEffectType.sleepyZzz:
        world.add(
          stage.createSleepyZzzParticles(origin: event.position)..priority = 30,
        );
    }
  }

  @override
  void update(double dt) {
    controller.tick();
    super.update(dt);
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    super.onRemove();
  }
}

/// Chunky wooden play board with upper cutout deck and recessed lower shape tray.
class ShapeSorterBoardComponent extends Component {
  /// Creates the wooden board backdrop synchronized with [controller].
  ShapeSorterBoardComponent({
    required this.controller,
    required this.boardColor,
  });

  /// Shape Sorter controller supplying Wind-Down sleep state.
  final ShapeSorterController controller;

  /// Base daytime wood frame color.
  final Color boardColor;

  static const Rect _outerBoardRect = Rect.fromLTWH(108, 168, 1150, 770);
  static const Rect _innerFaceRect = Rect.fromLTWH(132, 192, 1102, 722);
  static const Rect _trayRect = Rect.fromLTWH(160, 594, 1046, 286);

  @override
  void render(Canvas canvas) {
    final sleeping = controller.isSleeping;

    final frameColor =
        sleeping ? stage.dimGroundForWindDown(boardColor) : boardColor;
    final faceColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFFF7E1BE))
        : const Color(0xFFF7E1BE);
    final trayColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFFE5BF8F))
        : const Color(0xFFE5BF8F);
    final outlineColor =
        sleeping ? const Color(0xFF1A222E) : const Color(0xFF4E342E);
    final grainColor =
        (sleeping ? const Color(0xFF90A4AE) : const Color(0xFFD9B282))
            .withValues(alpha: sleeping ? 0.12 : 0.32);

    // Soft grounded shadow under the wooden board.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        _outerBoardRect.translate(0, 14),
        const Radius.circular(46),
      ),
      Paint()..color = const Color(0xFF3E2723).withValues(alpha: 0.22),
    );

    // Outer wooden rim.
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
        ..strokeWidth = 7,
    );

    // Warm maple play surface.
    final innerRRect = RRect.fromRectAndRadius(
      _innerFaceRect,
      const Radius.circular(32),
    );
    canvas.drawRRect(innerRRect, Paint()..color = faceColor);

    // Subtle wooden grain lines across the board face.
    final grainPaint = Paint()
      ..color = grainColor
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (final y in const [240.0, 310.0, 440.0, 520.0]) {
      canvas.drawLine(Offset(175, y), Offset(1190, y), grainPaint);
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
        ..color = outlineColor.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );

    // Decorative wooden corner pegs.
    final pegPaint = Paint()
      ..color = sleeping
          ? stage.dimGroundForWindDown(const Color(0xFFB57B45))
          : const Color(0xFFB57B45);
    for (final peg in const [
      Offset(156, 216),
      Offset(1210, 216),
      Offset(156, 892),
      Offset(1210, 892),
    ]) {
      canvas.drawCircle(peg, 10, pegPaint);
    }
  }
}

/// Dark-outlined recessed silhouette cutout rendered along the upper board row.
class ShapeCutoutComponent extends PositionComponent {
  /// Creates a silhouette cutout component for board [slotIndex].
  ShapeCutoutComponent({
    required this.slotIndex,
    required this.controller,
  }) : super(anchor: Anchor.center) {
    final cutout = controller.cutouts[slotIndex];
    position = Vector2(cutout.position.dx, cutout.position.dy);
    size = Vector2(188, 188);
  }

  /// Index into [ShapeSorterController.cutouts].
  final int slotIndex;

  /// Shape Sorter controller supplying cutout shape, hint pulse, and sleep state.
  final ShapeSorterController controller;

  double _elapsed = 0;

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
    final sleeping = controller.isSleeping;
    final isHinted =
        !sleeping && !cutout.isFilled && controller.hintedCutoutShape == cutout.shape;
    final path = buildSorterShapePath(cutout.shape, Size(size.x, size.y));

    if (isHinted) {
      final glowPulse = 0.55 + 0.35 * math.sin(_elapsed * 11).abs();
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFD54F).withValues(alpha: 0.45 * glowPulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 30
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFF176).withValues(alpha: 0.85 * glowPulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Recessed silhouette interior.
    final fillColor = sleeping
        ? const Color(0xFF1F2B38).withValues(alpha: 0.72)
        : const Color(0xFF8D633A).withValues(alpha: 0.44);
    canvas.drawPath(path, Paint()..color = fillColor);

    // Subtle inner top bevel shadow for carved-wood cutout look.
    canvas.save();
    canvas.clipPath(path);
    canvas.translate(0, 7);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF3E2723).withValues(alpha: sleeping ? 0.25 : 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );
    canvas.restore();

    // Bold dark outline framing the silhouette.
    final strokeColor = sleeping
        ? const Color(0xFF37474F)
        : isHinted
            ? const Color(0xFFFF8F00)
            : const Color(0xFF3E2723);
    canvas.drawPath(
      path,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeJoin = StrokeJoin.round,
    );
  }
}

/// Chunky draggable colorful shape piece rendered in the tray, under a finger, or snapped above.
class ShapePieceComponent extends PositionComponent {
  /// Creates a colorful shape piece component for board [slotIndex].
  ShapePieceComponent({
    required this.slotIndex,
    required this.controller,
  }) : super(anchor: Anchor.center) {
    final piece = controller.pieces[slotIndex];
    position = Vector2(piece.position.dx, piece.position.dy);
    size = Vector2(184, 184);
  }

  /// Index into [ShapeSorterController.pieces].
  final int slotIndex;

  /// Shape Sorter controller supplying piece position, drag, hint, and sleep state.
  final ShapeSorterController controller;

  static const double _draggedScale = 1.16;
  static const double _bounceBackDuration = 0.26;

  double _elapsed = 0;
  double _celebrationElapsed = 0;
  Offset? _bounceBackOrigin;
  double _bounceBackElapsed = 0;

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
    final sleeping = controller.isSleeping;
    final path = buildSorterShapePath(piece.shape, Size(size.x, size.y));

    final isHinted =
        !sleeping && !piece.isMatched && controller.hintedTrayShape == piece.shape;
    if (isHinted) {
      final glowPulse = 0.55 + 0.35 * math.sin(_elapsed * 11).abs();
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFD54F).withValues(alpha: 0.5 * glowPulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 28
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Warm pulsing golden celebration halo behind each matched shape.
    final isCelebratingMatch =
        controller.isCelebrating && !sleeping && piece.isMatched;
    if (isCelebratingMatch) {
      final haloPulse =
          0.65 + 0.35 * math.sin(_celebrationElapsed * 10 + slotIndex).abs();
      final quietScale = controller.isQuietMode ? 0.55 : 1.0;
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFD54F)
              .withValues(alpha: 0.48 * haloPulse * quietScale)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 34
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFF176)
              .withValues(alpha: 0.85 * haloPulse * quietScale)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 16
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Elevated drop shadow while dragged, subtle shadow when resting in tray.
    if (!piece.isMatched) {
      final shadowOffset = piece.isDragged ? const Offset(0, 16) : const Offset(0, 7);
      final shadowAlpha = piece.isDragged ? 0.28 : 0.18;
      canvas.save();
      canvas.translate(shadowOffset.dx, shadowOffset.dy);
      canvas.drawPath(
        path,
        Paint()..color = const Color(0xFF263238).withValues(alpha: shadowAlpha),
      );
      canvas.restore();
    }

    // High-contrast shape fill (softly dimmed during Wind-Down sleep).
    final fillColor = sleeping
        ? stage.dimGroundForWindDown(piece.color)
        : piece.color;
    canvas.drawPath(path, Paint()..color = fillColor);

    // Subtle chunky-block highlight along upper-left edge when awake.
    if (!sleeping) {
      canvas.save();
      canvas.clipPath(path);
      canvas.translate(-8, -10);
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 16,
      );
      canvas.restore();
    }

    // Crisp thick dark charcoal outline.
    canvas.drawPath(
      path,
      Paint()
        ..color = sleeping ? const Color(0xFF1A222E) : const Color(0xFF263238)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeJoin = StrokeJoin.round,
    );

    if (sleeping) {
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

class _ConfettiPiece {
  const _ConfettiPiece({
    required this.startX,
    required this.startY,
    required this.fallDistance,
    required this.swayAmplitude,
    required this.swayFrequency,
    required this.phase,
    required this.spinSpeed,
    required this.size,
    required this.color,
    required this.isStar,
  });

  final double startX;
  final double startY;
  final double fallDistance;
  final double swayAmplitude;
  final double swayFrequency;
  final double phase;
  final double spinSpeed;
  final double size;
  final Color color;
  final bool isStar;
}

/// Full-board joyful celebration overlay rendered during 3-of-3 board completion.
class ShapeCelebrationOverlayComponent extends Component {
  /// Creates a celebration overlay covering [viewportSize] driven by [controller].
  ShapeCelebrationOverlayComponent({
    required this.controller,
    required this.viewportSize,
  }) : _confetti = _buildConfettiPieces(viewportSize);

  /// Number of confetti ribbons and mini-stars rendered in normal mode.
  static const int fullConfettiCount = 44;

  /// Reduced confetti count rendered when Quiet Mode is enabled.
  static const int quietConfettiCount = 22;

  static const List<Color> _rainbowColors = [
    Color(0xFFEF5350),
    Color(0xFFFFA726),
    Color(0xFFFFEE58),
    Color(0xFF66BB6A),
    Color(0xFF42A5F5),
    Color(0xFFAB47BC),
  ];

  static const List<Color> _confettiPalette = [
    Color(0xFFE53935),
    Color(0xFF1E88E5),
    Color(0xFFFFCA28),
    Color(0xFF8E24AA),
    Color(0xFFEC407A),
    Color(0xFF43A047),
    Color(0xFFFB8C00),
    Color(0xFF29B6F6),
  ];

  static const List<_HeroCelebrationStar> _heroStars = [
    _HeroCelebrationStar(
      target: Offset(195, 225),
      outerRadius: 34,
      delay: 0.04,
      spinRate: -2.2,
    ),
    _HeroCelebrationStar(
      target: Offset(355, 136),
      outerRadius: 40,
      delay: 0.02,
      spinRate: 2.5,
    ),
    _HeroCelebrationStar(
      target: Offset(520, 104),
      outerRadius: 36,
      delay: 0.06,
      spinRate: -2.8,
    ),
    _HeroCelebrationStar(
      target: Offset(683, 92),
      outerRadius: 46,
      delay: 0.0,
      spinRate: 2.1,
    ),
    _HeroCelebrationStar(
      target: Offset(846, 104),
      outerRadius: 36,
      delay: 0.06,
      spinRate: 2.8,
    ),
    _HeroCelebrationStar(
      target: Offset(1011, 136),
      outerRadius: 40,
      delay: 0.02,
      spinRate: -2.5,
    ),
    _HeroCelebrationStar(
      target: Offset(1171, 225),
      outerRadius: 34,
      delay: 0.04,
      spinRate: 2.2,
    ),
  ];

  /// Shape Sorter controller supplying celebration, sleep, and Quiet Mode state.
  final ShapeSorterController controller;

  /// Virtual viewport size (`1366x1024`) covered by the celebration visuals.
  final Size viewportSize;

  final List<_ConfettiPiece> _confetti;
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

  /// Number of active falling confetti pieces rendered on the current frame.
  int get activeConfettiCount {
    if (!isCelebrationVisible) return 0;
    return controller.isQuietMode ? quietConfettiCount : fullConfettiCount;
  }

  static List<_ConfettiPiece> _buildConfettiPieces(Size viewportSize) {
    final rng = math.Random(2026);
    return List.generate(fullConfettiCount, (index) {
      final laneX = (index + 0.5) / fullConfettiCount * viewportSize.width;
      final jitterX = (rng.nextDouble() - 0.5) * 44;
      return _ConfettiPiece(
        startX: (laneX + jitterX).clamp(36.0, viewportSize.width - 36.0),
        startY: -70.0 - rng.nextDouble() * 190.0,
        fallDistance: viewportSize.height * (0.85 + rng.nextDouble() * 0.45),
        swayAmplitude: 18.0 + rng.nextDouble() * 34.0,
        swayFrequency: 2.0 + rng.nextDouble() * 2.5,
        phase: rng.nextDouble() * math.pi * 2,
        spinSpeed: (rng.nextBool() ? 1 : -1) * (4.0 + rng.nextDouble() * 5.0),
        size: 13.0 + rng.nextDouble() * 10.0,
        color: _confettiPalette[index % _confettiPalette.length],
        isStar: index % 3 == 0,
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
    final bloomT = (progress / 0.20).clamp(0.0, 1.0);
    final bloom = 1.0 - math.pow(1.0 - bloomT, 3).toDouble();
    final fadeOut = progress > 0.78
        ? (1.0 - (progress - 0.78) / 0.22).clamp(0.0, 1.0)
        : 1.0;
    final envelope = bloom * fadeOut;
    final quietFactor = controller.isQuietMode ? 0.55 : 1.0;

    _renderSunburst(
      canvas,
      progress: progress,
      bloom: bloom,
      alphaScale: envelope * quietFactor,
    );
    _renderRainbowArch(
      canvas,
      bloom: bloom,
      alphaScale: envelope * quietFactor,
    );
    _renderHeroStars(
      canvas,
      progress: progress,
      fadeOut: fadeOut,
      quietFactor: quietFactor,
    );
    _renderConfetti(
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

    // Warm translucent golden radial bloom.
    final haloRadius = 430.0 * (0.65 + 0.35 * bloom);
    canvas.drawCircle(
      center,
      haloRadius,
      Paint()
        ..color = const Color(0xFFFFE082).withValues(alpha: 0.16 * alphaScale),
    );

    // 12 gently rotating radiant golden sunbeam wedges.
    const rayCount = 12;
    final rayLength = 540.0 * bloom;
    const halfSpread = 0.105;
    final baseRotation = progress * 0.48;
    final rayPaint = Paint()
      ..color = const Color(0xFFFFD54F).withValues(alpha: 0.15 * alphaScale);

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

  void _renderRainbowArch(
    Canvas canvas, {
    required double bloom,
    required double alphaScale,
  }) {
    final archCenter = Offset(viewportSize.width / 2, 540);
    const startAngle = math.pi * 1.12;
    const fullSweep = math.pi * 0.76;
    final sweep = fullSweep * bloom;
    if (sweep <= 0.01) return;

    for (var i = 0; i < _rainbowColors.length; i++) {
      final radius = 466.0 - i * 19.0;
      final rect = Rect.fromCircle(center: archCenter, radius: radius);
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        Paint()
          ..color = _rainbowColors[i].withValues(alpha: 0.38 * alphaScale)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 17
          ..strokeCap = StrokeCap.round,
      );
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
      final localT = ((progress - star.delay) / 0.28).clamp(0.0, 1.0);
      if (localT <= 0.0) continue;

      final eased = 1.0 - math.pow(1.0 - localT, 3).toDouble();
      final pos = Offset.lerp(origin, star.target, eased)!;
      final overshoot =
          localT < 0.75 ? 1.0 + math.sin(localT / 0.75 * math.pi) * 0.22 : 1.0;
      final starScale = (eased * overshoot * (0.85 + 0.15 * fadeOut)).clamp(
        0.0,
        1.35,
      );
      final alpha = (eased * fadeOut * quietFactor).clamp(0.0, 1.0);
      final rotation = progress * star.spinRate;

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(rotation);
      canvas.scale(starScale, starScale);

      // Soft warm golden glow halo behind each celebration star.
      canvas.drawCircle(
        Offset.zero,
        star.outerRadius * 1.18,
        Paint()
          ..color = const Color(0xFFFFE082).withValues(alpha: 0.32 * alpha),
      );

      final outerPath = stage.buildStarPath(
        Offset.zero,
        outerRadius: star.outerRadius,
        innerRadius: star.outerRadius * 0.48,
      );
      canvas.drawPath(
        outerPath,
        Paint()..color = const Color(0xFFFFCA28).withValues(alpha: alpha),
      );
      canvas.drawPath(
        outerPath,
        Paint()
          ..color = const Color(0xFF4E342E).withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5
          ..strokeJoin = StrokeJoin.round,
      );

      // Bright white gleaming center star.
      final innerPath = stage.buildStarPath(
        Offset.zero,
        outerRadius: star.outerRadius * 0.44,
        innerRadius: star.outerRadius * 0.22,
      );
      canvas.drawPath(
        innerPath,
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.88 * alpha),
      );

      canvas.restore();
    }
  }

  void _renderConfetti(
    Canvas canvas, {
    required double progress,
    required double fadeOut,
  }) {
    final count = activeConfettiCount;
    final baseAlpha = (controller.isQuietMode ? 0.52 : 0.94) * fadeOut;
    if (count == 0 || baseAlpha <= 0.01) return;

    for (var i = 0; i < count; i++) {
      final piece = _confetti[i];
      final x = piece.startX +
          math.sin(progress * math.pi * piece.swayFrequency + piece.phase) *
              piece.swayAmplitude;
      final y = piece.startY + progress * piece.fallDistance;
      if (y < -40 || y > viewportSize.height + 40) continue;

      final spin = progress * piece.spinSpeed + piece.phase;
      final flipY = 0.38 + 0.62 * math.cos(spin * 1.4).abs();

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(spin);

      if (piece.isStar) {
        final starPath = stage.buildStarPath(
          Offset.zero,
          outerRadius: piece.size * 0.65,
          innerRadius: piece.size * 0.31,
        );
        canvas.drawPath(
          starPath,
          Paint()..color = piece.color.withValues(alpha: baseAlpha),
        );
        canvas.drawPath(
          starPath,
          Paint()
            ..color = const Color(0xFF3E2723).withValues(alpha: baseAlpha * 0.65)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0
            ..strokeJoin = StrokeJoin.round,
        );
      } else {
        canvas.scale(1.0, flipY);
        final ribbonRect = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: piece.size * 1.35,
            height: piece.size * 0.58,
          ),
          const Radius.circular(4),
        );
        canvas.drawRRect(
          ribbonRect,
          Paint()..color = piece.color.withValues(alpha: baseAlpha),
        );
      }

      canvas.restore();
    }
  }
}
