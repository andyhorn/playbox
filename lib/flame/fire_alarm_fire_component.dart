import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/fire_alarm_controller.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/worlds/world_assets.dart';

/// One burning [AlarmFire]: a pulsing flame sprite that shrinks with the fire.
class FireAlarmFireComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates the flame for [fire].
  FireAlarmFireComponent({required this.fire})
    : super(
        anchor: Anchor.center,
        position: Vector2(fire.position.dx, fire.position.dy),
        size: Vector2(136, 146),
      );

  /// The fire this flame shows.
  final AlarmFire fire;

  double _elapsed = 0;

  @override
  String get spriteAssetFile => WorldAssets.popupFlamesSprite;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    final cx = size.x / 2;
    final cy = size.y * 0.56;
    final bottom = size.y - 10;
    final phase = _elapsed * 7 + fire.slotIndex * 1.1;
    final pulse = 1.0 + math.sin(phase) * 0.06;

    canvas.save();
    canvas.translate(cx, bottom);
    canvas.scale(fire.scale);
    canvas.translate(-cx, -bottom);

    canvas.drawCircle(
      Offset(cx, cy),
      56 * pulse,
      Paint()..color = const Color(0x44FFAB00),
    );
    canvas.drawCircle(
      Offset(cx, cy),
      38 * pulse,
      Paint()..color = const Color(0x66FFD54F),
    );

    canvas.save();
    canvas.translate(cx, bottom);
    canvas.scale(1.0 + math.sin(phase * 0.8) * 0.03, pulse);
    canvas.translate(-cx, -bottom);
    renderSpriteOrFallback(
      canvas,
      nightness: 0,
      fallbackRadius: 14,
      keepAspect: true,
    );
    canvas.restore();
    canvas.restore();
  }
}
