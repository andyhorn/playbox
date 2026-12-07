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
    SorterShapeKind.star => _buildStarPath(
        center: Offset(cx, cy + 4),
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
  };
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

Path _buildStarPath({
  required Offset center,
  required double outerRadius,
  required double innerRadius,
}) {
  const points = 5;
  final path = Path();
  for (var i = 0; i < points * 2; i++) {
    final angle = -math.pi / 2 + i * math.pi / points;
    final r = i.isEven ? outerRadius : innerRadius;
    final x = center.dx + math.cos(angle) * r;
    final y = center.dy + math.sin(angle) * r;
    if (i == 0) {
      path.moveTo(x, y);
    } else {
      path.lineTo(x, y);
    }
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

  @override
  Color backgroundColor() => controller.isSleeping ? nightSkyColor : skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;

    world.add(
      stage.NightSkyComponent(
        viewportSize: size,
        isVisible: () => controller.isSleeping,
      )..priority = 0,
    );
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

    _effectsSubscription = controller.effects.listen(_handleEffect);
  }

  /// Handles a raw pointer down in widget-local coordinates.
  void handlePointerDown(int pointerId, Offset widgetPosition) {
    controller.handlePointerDown(pointerId, _toWorldOffset(widgetPosition));
  }

  /// Handles a raw pointer move in widget-local coordinates.
  void handlePointerMove(int pointerId, Offset widgetPosition) {
    controller.handlePointerMove(pointerId, _toWorldOffset(widgetPosition));
  }

  /// Handles a raw pointer release in widget-local coordinates.
  void handlePointerUp(int pointerId, Offset widgetPosition) {
    controller.handlePointerUp(pointerId, _toWorldOffset(widgetPosition));
  }

  /// Handles raw pointer cancellation for [pointerId].
  void handlePointerCancel(int pointerId) {
    controller.handlePointerCancel(pointerId);
  }

  Offset _toWorldOffset(Offset widgetPosition) {
    final converted = camera.globalToLocal(
      Vector2(widgetPosition.dx, widgetPosition.dy),
    );
    return Offset(converted.x, converted.y);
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
        final pieceComponent = _pieceComponentFor(event.shape);
        if (pieceComponent != null) {
          stage.playBounceEffect(
            pieceComponent,
            targetScale: Vector2(1.15, 0.88),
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
    super.update(dt);
    controller.tick();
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
      priority = 20;
      position.setValues(piece.position.dx, piece.position.dy);
      scale.setValues(_draggedScale, _draggedScale);
      return;
    }

    if (controller.isSleeping || piece.isMatched) {
      cancelBounceBack();
    }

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
      _renderSleepingEyes(canvas);
      stage.renderSleepCue(canvas, centerX: size.x / 2, top: 18);
    }
  }

  void _renderSleepingEyes(Canvas canvas) {
    final eyePaint = Paint()
      ..color = const Color(0xFFE0E6EE).withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;

    final leftEye = Rect.fromCenter(
      center: Offset(size.x * 0.40, size.y * 0.50),
      width: 20,
      height: 12,
    );
    final rightEye = Rect.fromCenter(
      center: Offset(size.x * 0.60, size.y * 0.50),
      width: 20,
      height: 12,
    );
    canvas.drawArc(leftEye, 0.15 * math.pi, 0.7 * math.pi, false, eyePaint);
    canvas.drawArc(rightEye, 0.15 * math.pi, 0.7 * math.pi, false, eyePaint);
  }
}
