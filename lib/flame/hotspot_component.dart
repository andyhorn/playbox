import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:playbox/controllers/world_controller.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/worlds/sandbox_definition.dart';

/// Interactive Flame component representing a fixed World Hotspot.
class HotspotComponent extends PositionComponent
    with TapCallbacks, PaddedHitbox {
  HotspotComponent({
    required this.hotspotId,
    required this.controller,
  }) : super(anchor: Anchor.center) {
    final def = controller.hotspot(hotspotId).definition;
    position = Vector2(def.position.dx, def.position.dy);
    size = Vector2(def.size.width, def.size.height);
  }

  final HotspotId hotspotId;
  final WorldController controller;
  double _elapsed = 0;
  bool _wasReacting = false;

  /// Plays a playful squash-and-stretch bounce tween on the Hotspot.
  void playBounce() => playReactionTween(this, ReactionAnimation.bounce);

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    final state = controller.hotspot(hotspotId);
    if (state.isReacting && !_wasReacting) {
      playReactionTween(this, state.definition.reactionAnimation);
    }
    _wasReacting = state.isReacting;
  }

  @override
  void onTapUp(TapUpEvent event) {
    controller.tapHotspot(hotspotId);
  }

  @override
  void render(Canvas canvas) {
    final state = controller.hotspot(hotspotId);
    final sleeping = controller.isSleeping;

    switch (hotspotId) {
      case HotspotId.popupFlames:
        _renderPopupFlames(canvas, state, sleeping);
      case HotspotId.catInTree:
        _renderCatInTree(canvas, state, sleeping);
      case HotspotId.fireHydrant:
        _renderFireHydrant(canvas, sleeping);
      case HotspotId.dirtMounds:
        _renderDirtMounds(canvas, state, sleeping);
      case HotspotId.blockPad:
        _renderBlockPad(canvas, state, sleeping);
      case HotspotId.trafficCone:
        _renderTrafficCone(canvas, sleeping);
    }
  }

  void _renderPopupFlames(Canvas canvas, HotspotState state, bool sleeping) {
    final cx = size.x / 2;
    final bottom = size.y - 10;

    final ashPaint = Paint()
      ..color = sleeping ? const Color(0xFF455A64) : const Color(0xFF5D4037);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, bottom), width: 105, height: 24),
      ashPaint,
    );

    if (!state.isActive) return;

    final flicker = math.sin(_elapsed * 10) * 6;
    final outerColor =
        sleeping ? const Color(0xFFAD5D1B) : const Color(0xFFFF5722);
    final innerColor =
        sleeping ? const Color(0xFFC79A3B) : const Color(0xFFFFC107);

    final outerFlame = Path()
      ..moveTo(cx - 46, bottom - 4)
      ..quadraticBezierTo(cx - 56, bottom - 76, cx - 10 + flicker, 14)
      ..quadraticBezierTo(cx + 54, bottom - 70, cx + 46, bottom - 4)
      ..close();
    canvas.drawPath(outerFlame, Paint()..color = outerColor);

    final innerFlame = Path()
      ..moveTo(cx - 24, bottom - 6)
      ..quadraticBezierTo(cx - 26, bottom - 46, cx - flicker * 0.5, 48)
      ..quadraticBezierTo(cx + 26, bottom - 46, cx + 24, bottom - 6)
      ..close();
    canvas.drawPath(innerFlame, Paint()..color = innerColor);
  }

  void _renderCatInTree(Canvas canvas, HotspotState state, bool sleeping) {
    if (!state.isActive) return;
    drawTabbyCat(
      canvas,
      Offset(size.x / 2, size.y / 2),
      sleeping: sleeping,
    );
  }

  void _renderFireHydrant(Canvas canvas, bool sleeping) {
    final cx = size.x / 2;
    final bodyPaint = Paint()
      ..color = sleeping ? const Color(0xFF7B241C) : const Color(0xFFE53935);
    final metalPaint = Paint()
      ..color = sleeping ? const Color(0xFF78909C) : const Color(0xFFCFD8DC);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, size.y - 16), width: 72, height: 20),
        const Radius.circular(8),
      ),
      metalPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, size.y / 2 + 6), width: 48, height: 74),
        const Radius.circular(12),
      ),
      bodyPaint,
    );
    canvas.drawCircle(Offset(cx, size.y / 2 - 30), 26, bodyPaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, size.y / 2 - 58), width: 18, height: 14),
        const Radius.circular(4),
      ),
      metalPaint,
    );
    canvas.drawCircle(Offset(cx - 30, size.y / 2 - 4), 10, metalPaint);
    canvas.drawCircle(Offset(cx + 30, size.y / 2 - 4), 10, metalPaint);
  }

  void _renderDirtMounds(Canvas canvas, HotspotState state, bool sleeping) {
    final pitPaint = Paint()
      ..color = sleeping ? const Color(0xFF3E2723) : const Color(0xFFA1887F);
    final moundPaint = Paint()
      ..color = sleeping ? const Color(0xFF4E342E) : const Color(0xFF8D6E63);
    final highlightMoundPaint = Paint()
      ..color = sleeping ? const Color(0xFF5D4037) : const Color(0xFFA1785B);

    final cx = size.x / 2;
    final bottom = size.y - 16;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, bottom), width: 178, height: 28),
      pitPaint,
    );

    if (state.isActive) {
      final backMound = Path()
        ..moveTo(cx - 86, bottom)
        ..quadraticBezierTo(cx - 24, 16, cx + 38, bottom)
        ..close();
      final frontMound = Path()
        ..moveTo(cx - 28, bottom)
        ..quadraticBezierTo(cx + 30, 26, cx + 86, bottom)
        ..close();
      canvas.drawPath(backMound, moundPaint);
      canvas.drawPath(frontMound, highlightMoundPaint);
    }

    for (var i = 0; i < state.count; i++) {
      drawExcavationLoot(
        canvas,
        Offset(cx - 44 + i * 44, bottom - 12),
        index: i,
        sleeping: sleeping,
      );
    }
  }

  void _renderBlockPad(Canvas canvas, HotspotState state, bool sleeping) {
    final padPaint = Paint()
      ..color = sleeping ? const Color(0xFF455A64) : const Color(0xFF90A4AE);
    final blockColors = sleeping
        ? const [Color(0xFF9E3A24), Color(0xFF1E5D8B), Color(0xFF356B38)]
        : const [Color(0xFFFF7043), Color(0xFF29B6F6), Color(0xFF66BB6A)];

    final cx = size.x / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, size.y - 14), width: 126, height: 22),
        const Radius.circular(8),
      ),
      padPaint,
    );

    for (var i = 0; i < state.count; i++) {
      final blockPaint = Paint()..color = blockColors[i % blockColors.length];
      final blockTop = size.y - 54 - i * 32.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, blockTop), width: 78 - i * 6, height: 30),
          const Radius.circular(6),
        ),
        blockPaint,
      );
    }
  }

  void _renderTrafficCone(Canvas canvas, bool sleeping) {
    final conePaint = Paint()
      ..color = sleeping ? const Color(0xFF9E4718) : const Color(0xFFFF6D00);
    final stripePaint = Paint()
      ..color = sleeping ? const Color(0xFFB0BEC5) : const Color(0xFFFFFFFF);

    final cx = size.x / 2;
    final bottom = size.y - 12;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, bottom), width: 72, height: 18),
        const Radius.circular(6),
      ),
      conePaint,
    );

    final conePath = Path()
      ..moveTo(cx - 26, bottom - 6)
      ..lineTo(cx - 8, 16)
      ..lineTo(cx + 8, 16)
      ..lineTo(cx + 26, bottom - 6)
      ..close();
    canvas.drawPath(conePath, conePaint);

    final stripe = Path()
      ..moveTo(cx - 18, bottom - 34)
      ..lineTo(cx - 13, bottom - 52)
      ..lineTo(cx + 13, bottom - 52)
      ..lineTo(cx + 18, bottom - 34)
      ..close();
    canvas.drawPath(stripe, stripePaint);
  }
}
