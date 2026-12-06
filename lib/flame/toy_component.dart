import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:playbox/controllers/world_controller.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/worlds/sandbox_definition.dart';

/// Draggable and tappable Flame component representing a Playbox Toy.
class ToyComponent extends PositionComponent
    with DragCallbacks, TapCallbacks, PaddedHitbox {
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
        _renderFireTruck(canvas, state, sleeping);
      case ToyId.waterHose:
        _renderWaterHose(canvas, sleeping);
      case ToyId.ladder:
        _renderLadder(canvas, state, sleeping);
      case ToyId.excavator:
        _renderExcavator(canvas, state, sleeping);
      case ToyId.dumpTruck:
        _renderDumpTruck(canvas, state, sleeping);
      case ToyId.crane:
        _renderCrane(canvas, state, sleeping);
    }

    if (sleeping) {
      _renderSleepCue(canvas);
    }
  }

  void _renderFireTruck(Canvas canvas, ToyState state, bool sleeping) {
    final bodyPaint = Paint()
      ..color = sleeping ? const Color(0xFF7B1F1F) : const Color(0xFFE53935);
    final cabPaint = Paint()
      ..color = sleeping ? const Color(0xFF8C2D2D) : const Color(0xFFD32F2F);
    final windowPaint = Paint()
      ..color = sleeping ? const Color(0xFF546E7A) : const Color(0xFFBBDEFB);
    final stripePaint = Paint()
      ..color = sleeping ? const Color(0xFF9E8A55) : const Color(0xFFFFD54F);
    final wheelPaint = Paint()..color = const Color(0xFF263238);
    final hubPaint = Paint()..color = const Color(0xFFCFD8DC);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(12, 34, size.x - 76, size.y - 54),
        const Radius.circular(14),
      ),
      bodyPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.x - 78, 44, 66, size.y - 64),
        const Radius.circular(12),
      ),
      cabPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.x - 66, 54, 42, 30),
        const Radius.circular(6),
      ),
      windowPaint,
    );
    canvas.drawRect(Rect.fromLTWH(20, 74, size.x - 94, 12), stripePaint);

    final wheelY = size.y - 18;
    for (final wheelX in [56.0, size.x - 52]) {
      canvas.drawCircle(Offset(wheelX, wheelY), 22, wheelPaint);
      canvas.drawCircle(Offset(wheelX, wheelY), 10, hubPaint);
    }

    final flashOn = state.isReacting && ((_flashElapsed * 8).floor().isEven);
    final beaconPaint = Paint()
      ..color = flashOn
          ? const Color(0xFFFFEB3B)
          : (sleeping ? const Color(0xFF5C4B3B) : const Color(0xFFFF8F00));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.x - 62, 22, 28, 16),
        const Radius.circular(6),
      ),
      beaconPaint,
    );
    if (flashOn) {
      canvas.drawCircle(
        Offset(size.x - 48, 30),
        28,
        Paint()..color = const Color(0x66FFEB3B),
      );
    }
  }

  void _renderWaterHose(Canvas canvas, bool sleeping) {
    final hosePaint = Paint()
      ..color = sleeping ? const Color(0xFF1F5B78) : const Color(0xFF0288D1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;
    final nozzlePaint = Paint()
      ..color = sleeping ? const Color(0xFF8C7A42) : const Color(0xFFFFB300);

    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(size.x / 2 - 14, size.y / 2 + 8),
        width: 72,
        height: 52,
      ),
      0.3,
      5.4,
      false,
      hosePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.x - 28, size.y / 2 - 4),
          width: 38,
          height: 22,
        ),
        const Radius.circular(6),
      ),
      nozzlePaint,
    );
  }

  void _renderLadder(Canvas canvas, ToyState state, bool sleeping) {
    final railPaint = Paint()
      ..color = sleeping ? const Color(0xFF7A8B94) : const Color(0xFFECEFF1)
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    final rungPaint = Paint()
      ..color = sleeping ? const Color(0xFF5E6D75) : const Color(0xFFB0BEC5)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;

    final leftX = size.x / 2 - 22;
    final rightX = size.x / 2 + 22;
    final topY = state.isRaised ? -55.0 : 12.0;
    final bottomY = size.y - 10;

    canvas.drawLine(Offset(leftX, topY), Offset(leftX, bottomY), railPaint);
    canvas.drawLine(Offset(rightX, topY), Offset(rightX, bottomY), railPaint);

    for (var y = topY + 22; y < bottomY - 10; y += 28) {
      canvas.drawLine(Offset(leftX, y), Offset(rightX, y), rungPaint);
    }
  }

  void _renderExcavator(Canvas canvas, ToyState state, bool sleeping) {
    final yellowPaint = Paint()
      ..color = sleeping ? const Color(0xFF9C7618) : const Color(0xFFF9A825);
    final cabPaint = Paint()
      ..color = sleeping ? const Color(0xFF7B5B14) : const Color(0xFFFBC02D);
    final windowPaint = Paint()
      ..color = sleeping ? const Color(0xFF455A64) : const Color(0xFFB3E5FC);
    final treadPaint = Paint()..color = const Color(0xFF37474F);
    final steelPaint = Paint()
      ..color = sleeping ? const Color(0xFF546E7A) : const Color(0xFF78909C)
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(20, size.y - 40, size.x - 90, 32),
        const Radius.circular(16),
      ),
      treadPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(28, 46, 94, 62),
        const Radius.circular(12),
      ),
      yellowPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(56, 54, 52, 34),
        const Radius.circular(8),
      ),
      cabPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(64, 60, 36, 22),
        const Radius.circular(5),
      ),
      windowPaint,
    );

    final boomPath = Path()
      ..moveTo(116, 74)
      ..lineTo(156, 28)
      ..lineTo(size.x - 24, 68);
    canvas.drawPath(boomPath, steelPaint);

    canvas.drawArc(
      Rect.fromCenter(center: Offset(size.x - 20, 82), width: 38, height: 34),
      0.2,
      2.6,
      true,
      treadPaint,
    );
  }

  void _renderDumpTruck(Canvas canvas, ToyState state, bool sleeping) {
    final yellowPaint = Paint()
      ..color = sleeping ? const Color(0xFF9C7618) : const Color(0xFFF9A825);
    final cabPaint = Paint()
      ..color = sleeping ? const Color(0xFF7B5B14) : const Color(0xFFFFB300);
    final windowPaint = Paint()
      ..color = sleeping ? const Color(0xFF455A64) : const Color(0xFFB3E5FC);
    final wheelPaint = Paint()..color = const Color(0xFF263238);
    final hubPaint = Paint()..color = const Color(0xFFCFD8DC);

    canvas.save();
    if (state.isReacting) {
      canvas.translate(28, 84);
      canvas.rotate(-0.42);
      canvas.translate(-28, -84);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(16, 36, 118, 52),
        const Radius.circular(10),
      ),
      yellowPaint,
    );
    for (var i = 0; i < state.loadCount; i++) {
      drawExcavationLoot(
        canvas,
        Offset(42.0 + i * 28, 32),
        index: i,
        sleeping: sleeping,
      );
    }
    canvas.restore();

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(138, 44, 64, 52),
        const Radius.circular(12),
      ),
      cabPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(152, 52, 38, 24),
        const Radius.circular(6),
      ),
      windowPaint,
    );
    canvas.drawRect(Rect.fromLTWH(20, 90, size.x - 36, 14), wheelPaint);

    final wheelY = size.y - 20;
    for (final wheelX in [56.0, size.x - 48]) {
      canvas.drawCircle(Offset(wheelX, wheelY), 22, wheelPaint);
      canvas.drawCircle(Offset(wheelX, wheelY), 10, hubPaint);
    }
  }

  void _renderCrane(Canvas canvas, ToyState state, bool sleeping) {
    final mastPaint = Paint()
      ..color = sleeping ? const Color(0xFF9C7618) : const Color(0xFFFFB300);
    final cablePaint = Paint()
      ..color = const Color(0xFF37474F)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final hookPaint = Paint()
      ..color = sleeping ? const Color(0xFF546E7A) : const Color(0xFF78909C);
    final blockPaint = Paint()
      ..color = sleeping ? const Color(0xFF9E3A24) : const Color(0xFFFF7043);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(34, size.y - 34, 88, 26),
        const Radius.circular(10),
      ),
      hookPaint,
    );
    canvas.drawRect(Rect.fromLTWH(64, 34, 24, size.y - 68), mastPaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(24, 22, size.x - 32, 22),
        const Radius.circular(8),
      ),
      mastPaint,
    );

    final hookX = size.x - 36;
    final hookY = state.isReacting ? 128.0 : 105.0;
    canvas.drawLine(Offset(hookX, 44), Offset(hookX, hookY), cablePaint);
    canvas.drawCircle(Offset(hookX, hookY), 10, hookPaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(hookX, hookY + 24), width: 38, height: 28),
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
    final top = 6.0;
    final zPath = Path()
      ..moveTo(cx - 8, top - 14)
      ..lineTo(cx + 6, top - 14)
      ..lineTo(cx - 8, top)
      ..lineTo(cx + 6, top);
    canvas.drawPath(zPath, zPaint);
  }
}
