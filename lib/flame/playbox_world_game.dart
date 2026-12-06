import 'package:flame/camera.dart';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart';
import 'package:playbox/controllers/world_controller.dart';

/// Flame 2D canvas rendering an active Playbox World at a fixed virtual resolution.
class PlayboxWorldGame extends FlameGame {
  PlayboxWorldGame({required this.controller})
      : super(
          camera: CameraComponent.withFixedResolution(
            width: controller.viewportSize.width,
            height: controller.viewportSize.height,
            viewfinder: Viewfinder()..anchor = Anchor.topLeft,
          ),
        );

  final WorldController controller;

  @override
  Color backgroundColor() => controller.definition.skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;
    final groundHeight = size.height * 0.30;

    world.add(
      RectangleComponent(
        position: Vector2(0, size.height - groundHeight),
        size: Vector2(size.width, groundHeight),
        paint: Paint()..color = controller.definition.groundColor,
      ),
    );
  }
}
