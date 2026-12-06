import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:playbox/controllers/world_controller.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/playbox_world_game.dart';
import 'package:playbox/worlds/sandbox_definition.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Interactive Flame component representing a fixed World Hotspot.
class HotspotComponent extends PositionComponent
    with
        TapCallbacks,
        PaddedHitbox,
        HasGameReference<PlayboxWorldGame>,
        BundledSprite {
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

  @override
  String get spriteAssetFile => WorldAssets.hotspotSpriteFile(hotspotId);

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
        if (state.isActive) {
          _renderCatInTree(canvas, sleeping);
        }
      case HotspotId.fireHydrant:
      case HotspotId.trafficCone:
        renderSpriteOrFallback(canvas, sleeping: sleeping, fallbackRadius: 14);
      case HotspotId.dirtMounds:
        _renderDirtMounds(canvas, state, sleeping);
      case HotspotId.blockPad:
        _renderBlockPad(canvas, state, sleeping);
    }
  }

  void _renderCatInTree(Canvas canvas, bool sleeping) {
    final targetWidth = size.x * 0.64;
    final targetHeight = size.y * 0.50;
    final topLeft = Vector2(
      (size.x - targetWidth) / 2,
      (size.y - targetHeight) / 2,
    );
    if (hasSprite) {
      renderSpriteOrFallback(
        canvas,
        sleeping: sleeping,
        position: topLeft,
        renderSize: Vector2(targetWidth, targetHeight),
      );
      return;
    }
    drawTabbyCat(
      canvas,
      Offset(size.x / 2, size.y / 2),
      sleeping: sleeping,
    );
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

    final flickerScale = 1.0 + math.sin(_elapsed * 10) * 0.04;
    canvas.save();
    canvas.translate(cx, bottom);
    canvas.scale(1.0, flickerScale);
    canvas.translate(-cx, -bottom);
    renderSpriteOrFallback(canvas, sleeping: sleeping, fallbackRadius: 14);
    canvas.restore();
  }

  void _renderDirtMounds(Canvas canvas, HotspotState state, bool sleeping) {
    final cx = size.x / 2;
    final bottom = size.y - 16;
    final pitPaint = Paint()
      ..color = sleeping ? const Color(0xFF3E2723) : const Color(0xFFA1887F);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, bottom), width: 178, height: 28),
      pitPaint,
    );

    if (state.isActive) {
      renderSpriteOrFallback(canvas, sleeping: sleeping, fallbackRadius: 14);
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
    renderSpriteOrFallback(canvas, sleeping: sleeping, fallbackRadius: 14);

    final blockColors = sleeping
        ? const [Color(0xFF9E3A24), Color(0xFF1E5D8B), Color(0xFF356B38)]
        : const [Color(0xFFFF7043), Color(0xFF29B6F6), Color(0xFF66BB6A)];

    final cx = size.x / 2;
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
}
