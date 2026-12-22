import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/fire_map_flow.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

/// The Fire Truck Toy: flashing beacon while driving or reacting, a bounce,
/// and the sleep cue in Wind-Down.
class FireAlarmTruckComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates the truck driven by [flow], dimmed by [nightness].
  FireAlarmTruckComponent({required this.flow, required this.nightness})
    : super(anchor: Anchor.center) {
    final truckSize = flow.controller.truckSize;
    size = Vector2(truckSize.width, truckSize.height);
  }

  /// Flow supplying the phase, and through its controller the reaction and
  /// sleep state.
  final FireMapFlow flow;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  double _flashElapsed = 0;

  @override
  String get spriteAssetFile => WorldAssets.fireTruckSprite;

  /// Plays a playful squash-and-stretch bounce on the Fire Truck.
  void playBounce() {
    stage.playBounceEffect(this);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _flashElapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    final controller = flow.controller;
    final sleeping = controller.isSleeping;
    renderSpriteOrFallback(
      canvas,
      nightness: nightness(),
      fallbackRadius: 18,
      keepAspect: true,
    );
    final lightsOn =
        controller.isTruckReacting || flow.phase == FireMapPhase.driving;
    if (!sleeping && lightsOn) _renderBeaconFlash(canvas);
    if (sleeping) stage.renderSleepCue(canvas, centerX: size.x / 2);
  }

  void _renderBeaconFlash(Canvas canvas) {
    if (!(_flashElapsed * 8).floor().isEven) return;
    final spriteRect = fittedSpriteRect(Offset.zero & size.toSize());
    final center = Offset(
      spriteRect.left + spriteRect.width * 0.74,
      spriteRect.top + spriteRect.height * 0.13,
    );
    canvas.drawCircle(center, 28, Paint()..color = const Color(0x66FFEB3B));
    canvas.drawCircle(center, 12, Paint()..color = const Color(0xFFFFEB3B));
  }
}
