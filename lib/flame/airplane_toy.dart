import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

const Offset _propellerHub = Offset(0.5, 0.53);
const double _propellerTurnsPerSecond = 1.5;
const double _propellerMinScale = 0.1;
const double _contrailAlpha = 0.6;

/// Playable Airplane Toy component with bundled sprite, spinning propeller,
/// nose-pitch tilt, barrel roll, and Wind-Down sleep eyes.
///
/// It doesn't set its own position: its parent places it.
class AirplaneToyComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates the Airplane Toy component driven by [controller].
  ///
  /// [nightness] returns the 0-1 Wind-Down dimming.
  AirplaneToyComponent({required this.controller, required this.nightness})
    : super(anchor: Anchor.center) {
    size = Vector2(
      controller.airplaneSize.width,
      controller.airplaneSize.height,
    );
    propeller = AirplanePropellerComponent(
      size: size.clone(),
      nightness: nightness,
    );
    add(propeller);
  }

  /// Airplane Sky controller supplying flight pose, barrel roll, and sleep state.
  final AirplaneSkyController controller;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  /// The spinning propeller drawn over the plane.
  late final AirplanePropellerComponent propeller;

  double _elapsed = 0.0;

  @override
  String get spriteAssetFile => WorldAssets.airplaneSprite;

  @override
  Future<void> ensureSpriteLoaded() async {
    await Future.wait([
      super.ensureSpriteLoaded(),
      propeller.ensureSpriteLoaded(),
    ]);
  }

  /// Plays a joyful squash-and-stretch bounce tween when tapped for a barrel roll.
  void playBarrelRollBounce() {
    stage.playBounceEffect(
      this,
      targetScale: Vector2(1.18, 0.86),
      duration: 0.16,
      reverseDuration: 0.2,
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    final rollRadians = controller.barrelRollProgress * math.pi * 2;
    angle = controller.airplanePitchRadians + rollRadians;
  }

  @override
  void render(Canvas canvas) {
    _renderContrailWisps(canvas);

    renderSpriteOrFallback(
      canvas,
      nightness: nightness(),
      fallbackRadius: 24,
      keepAspect: true,
    );

    if (controller.isSleeping) _renderSleepFace(canvas);
  }

  void _renderSleepFace(Canvas canvas) {
    stage.renderClosedSleepEyes(
      canvas,
      leftCenter: Offset(size.x * 0.61, size.y * 0.45),
      rightCenter: Offset(size.x * 0.72, size.y * 0.45),
      radius: 9.0,
      strokeWidth: 3.5,
      color: const Color(0xFF1A2332),
    );
    stage.renderSleepCue(canvas, centerX: size.x * 0.56, top: 8);
  }

  void _renderContrailWisps(Canvas canvas) {
    final wispAlpha = _contrailAlpha * (1 - nightness().clamp(0.0, 1.0));
    final puffPaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: wispAlpha);
    final bob = math.sin(_elapsed * 12) * 3.0;
    final speedFactor =
        (controller.airplaneHorizontalVelocity /
                AirplaneSkyController.maxFollowSpeed)
            .clamp(-1.0, 1.0);
    final trailStretch = 1.0 + speedFactor * 0.35;
    canvas.drawCircle(
      Offset(-18 * trailStretch, size.y * 0.54 + bob),
      11,
      puffPaint,
    );
    canvas.drawCircle(
      Offset(-44 * trailStretch, size.y * 0.56 - bob),
      8,
      puffPaint,
    );
    canvas.drawCircle(
      Offset(-66 * trailStretch, size.y * 0.54 + bob * 0.6),
      5.5,
      puffPaint,
    );
  }
}

/// The plane's propeller blades, drawn over the plane and spun by squashing
/// their height about the hub.
///
/// Seen from the side, a spinning propeller looks like blades that grow and
/// shrink, so the height follows a cosine rather than rotating in the picture.
/// By night it stops and rests with both blades showing.
class AirplanePropellerComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates a propeller covering a plane box of [size], dimmed by [nightness].
  AirplanePropellerComponent({required Vector2 size, required this.nightness})
    : super(
        anchor: Anchor(_propellerHub.dx, _propellerHub.dy),
        size: size,
        position: Vector2(size.x * _propellerHub.dx, size.y * _propellerHub.dy),
      );

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  double _phase = 0.0;

  @override
  String get spriteAssetFile => WorldAssets.airplanePropellerSprite;

  @override
  void update(double dt) {
    super.update(dt);
    final night = nightness().clamp(0.0, 1.0);
    _phase += dt * _propellerTurnsPerSecond * (1 - night);
    final spinning = math.max(
      _propellerMinScale,
      math.cos(_phase * 2 * math.pi).abs(),
    );
    scale.y = spinning * (1 - night) + night;
  }

  @override
  void render(Canvas canvas) {
    if (!hasSprite) return;
    renderSpriteOrFallback(canvas, nightness: nightness(), keepAspect: true);
  }
}
