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

  @override
  void update(double dt) {
    super.update(dt);
    final state = controller.toy(toyId);
    position.setValues(state.position.dx, state.position.dy);
    _flashElapsed += dt;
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
