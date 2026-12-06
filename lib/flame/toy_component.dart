import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:playbox/controllers/world_controller.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/playbox_world_game.dart';
import 'package:playbox/worlds/sandbox_definition.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Draggable and tappable Flame component representing a Playbox Toy.
class ToyComponent extends PositionComponent
    with
        DragCallbacks,
        TapCallbacks,
        PaddedHitbox,
        HasGameReference<PlayboxWorldGame>,
        BundledSprite {
  ToyComponent({
    required this.toyId,
    required this.controller,
  }) : super(anchor: Anchor.center) {
    final state = controller.toy(toyId);
    position = Vector2(state.position.dx, state.position.dy);
    size = Vector2(state.definition.size.width, state.definition.size.height);
  }

  final ToyId toyId;
  final WorldController controller;

  int? _activePointerId;
  double _flashElapsed = 0;
  bool _wasReacting = false;

  @override
  String get spriteAssetFile => WorldAssets.toySpriteFile(toyId);

  @override
  void update(double dt) {
    super.update(dt);
    final state = controller.toy(toyId);
    position.setValues(state.position.dx, state.position.dy);
    _flashElapsed += dt;
    if (state.isReacting && !_wasReacting) {
      playReactionTween(
        this,
        state.definition.reactionAnimation,
        bounceScale: Vector2(1.14, 0.88),
      );
    }
    _wasReacting = state.isReacting;
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    _activePointerId ??= event.pointerId;
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    if (_activePointerId != event.pointerId) return;
    final state = controller.toy(toyId);
    final delta = event.localDelta;
    controller.moveToy(
      toyId,
      Offset(state.position.dx + delta.x, state.position.dy + delta.y),
    );
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    if (_activePointerId == event.pointerId) {
      _activePointerId = null;
    }
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    if (_activePointerId == event.pointerId) {
      _activePointerId = null;
    }
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (_activePointerId != null) return;
    controller.tapToy(toyId);
  }

  @override
  void render(Canvas canvas) {
    final state = controller.toy(toyId);
    final sleeping = controller.isSleeping;

    switch (toyId) {
      case ToyId.fireTruck:
        renderSpriteOrFallback(canvas, sleeping: sleeping, fallbackRadius: 18);
        if (state.isReacting) _renderFireTruckBeaconFlash(canvas);
      case ToyId.ladder:
        if (state.isRaised) _renderLadderExtension(canvas, sleeping);
        renderSpriteOrFallback(canvas, sleeping: sleeping, fallbackRadius: 18);
      case ToyId.dumpTruck:
        _renderDumpTruck(canvas, state, sleeping);
      case ToyId.crane:
        renderSpriteOrFallback(canvas, sleeping: sleeping, fallbackRadius: 18);
        _renderCraneHookBlock(canvas, state, sleeping);
      case ToyId.waterHose:
      case ToyId.excavator:
        renderSpriteOrFallback(canvas, sleeping: sleeping, fallbackRadius: 18);
    }

    if (sleeping) {
      _renderSleepCue(canvas);
    }
  }

  void _renderDumpTruck(Canvas canvas, ToyState state, bool sleeping) {
    final shouldTilt = state.isReacting;
    if (shouldTilt) {
      canvas.save();
      canvas.translate(size.x * 0.35, size.y * 0.72);
      canvas.rotate(-0.22);
      canvas.translate(-size.x * 0.35, -size.y * 0.72);
    }

    renderSpriteOrFallback(canvas, sleeping: sleeping, fallbackRadius: 18);
    for (var i = 0; i < state.loadCount; i++) {
      drawExcavationLoot(
        canvas,
        Offset(42.0 + i * 28, 30),
        index: i,
        sleeping: sleeping,
      );
    }

    if (shouldTilt) {
      canvas.restore();
    }
  }

  void _renderLadderExtension(Canvas canvas, bool sleeping) {
    final railPaint = Paint()
      ..color = sleeping ? const Color(0xFF7A8B94) : const Color(0xFFECEFF1)
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    final rungPaint = Paint()
      ..color = sleeping ? const Color(0xFF5E6D75) : const Color(0xFFB0BEC5)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;

    final leftX = size.x * 0.34;
    final rightX = size.x * 0.66;
    const topY = -62.0;
    const joinY = 24.0;

    canvas.drawLine(Offset(leftX, topY), Offset(leftX, joinY), railPaint);
    canvas.drawLine(Offset(rightX, topY), Offset(rightX, joinY), railPaint);
    for (var y = topY + 20; y < joinY; y += 26) {
      canvas.drawLine(Offset(leftX, y), Offset(rightX, y), rungPaint);
    }
  }

  void _renderFireTruckBeaconFlash(Canvas canvas) {
    if (!(_flashElapsed * 8).floor().isEven) return;
    final center = Offset(size.x * 0.77, size.y * 0.17);
    canvas.drawCircle(center, 26, Paint()..color = const Color(0x66FFEB3B));
    canvas.drawCircle(center, 11, Paint()..color = const Color(0xFFFFEB3B));
  }

  void _renderCraneHookBlock(Canvas canvas, ToyState state, bool sleeping) {
    final hookX = size.x * 0.82;
    final blockY = state.isReacting ? size.y * 0.56 : size.y * 0.49;
    final blockPaint = Paint()
      ..color = sleeping ? const Color(0xFF9E3A24) : const Color(0xFFFF7043);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(hookX, blockY), width: 34, height: 24),
        const Radius.circular(6),
      ),
      blockPaint,
    );
  }

  void _renderSleepCue(Canvas canvas) {
    final zPaint = Paint()
      ..color = const Color(0xFFFFF59D)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final cx = size.x / 2;
    const top = 6.0;
    final zPath = Path()
      ..moveTo(cx - 8, top - 14)
      ..lineTo(cx + 6, top - 14)
      ..lineTo(cx - 8, top)
      ..lineTo(cx + 6, top);
    canvas.drawPath(zPath, zPaint);
  }
}
