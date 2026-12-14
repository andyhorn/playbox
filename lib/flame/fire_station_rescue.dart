import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flame/particles.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

/// Draw priority of the room behind the house's window.
const int fireStationHouseRoomPriority = -2;

/// Draw priority of a rescuee waiting behind the house's window: above the
/// room, below the house front.
const int fireStationRescueeInWindowPriority = -1;

/// The house at the house fire Rescue Site. The rescuee waits behind its
/// window, which is cut out of the sprite.
class RescueHouseComponent extends PositionComponent
    with
        HasVisibility,
        HasGameReference<FlameGame>,
        SpriteLoader,
        BundledSprite {
  /// Creates the house over [FireStationController.houseRect], dimmed by
  /// [nightness]. It hides while [activeSite] is another Rescue Site.
  RescueHouseComponent({required this.nightness, required this.activeSite})
    : super(
        position: FireStationController.houseRect.topLeft.toVector2(),
        size: FireStationController.houseRect.size.toVector2(),
      );

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  /// Returns the Rescue Site of the Rescue under way, or null.
  final RescueSiteKind? Function() activeSite;

  @override
  String get spriteAssetFile => WorldAssets.fireStationHouse;

  @override
  void update(double dt) {
    super.update(dt);
    isVisible = _isHouseSiteShowing(activeSite());
  }

  @override
  void render(Canvas canvas) {
    renderSpriteOrFallback(canvas, nightness: nightness());
  }
}

/// The dim room seen through the house's window, behind the rescuee.
class RescueHouseRoomComponent extends PositionComponent with HasVisibility {
  /// Creates the room behind [FireStationController.houseWindowRect], dimmed
  /// by [nightness]. It hides while [activeSite] is another Rescue Site.
  RescueHouseRoomComponent({required this.nightness, required this.activeSite})
    : super(
        position: FireStationController.houseWindowRect.topLeft.toVector2(),
        size: FireStationController.houseWindowRect.size.toVector2(),
        priority: fireStationHouseRoomPriority,
      );

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  /// Returns the Rescue Site of the Rescue under way, or null.
  final RescueSiteKind? Function() activeSite;

  static const Color _room = Color(0xFF5A4A44);

  @override
  void update(double dt) {
    super.update(dt);
    isVisible = _isHouseSiteShowing(activeSite());
  }

  @override
  void render(Canvas canvas) {
    final room = (Offset.zero & size.toSize()).inflate(4);
    canvas.drawRect(room, Paint()..color = nightTintColor(_room, nightness()));
  }
}

bool _isHouseSiteShowing(RescueSiteKind? site) =>
    site == null || site == RescueSiteKind.houseFire;

/// The tree at the cat tree Rescue Site. The kitten waits on its branch,
/// where the ladder's tip reaches at full lift.
class CatTreeComponent extends PositionComponent
    with
        HasVisibility,
        HasGameReference<FlameGame>,
        SpriteLoader,
        BundledSprite {
  /// Creates the tree over [FireStationController.catTreeRect], dimmed by
  /// [nightness]. It shows only while [activeSite] is the cat tree.
  CatTreeComponent({required this.nightness, required this.activeSite})
    : super(
        position: FireStationController.catTreeRect.topLeft.toVector2(),
        size: FireStationController.catTreeRect.size.toVector2(),
      );

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  /// Returns the Rescue Site of the Rescue under way, or null.
  final RescueSiteKind? Function() activeSite;

  @override
  String get spriteAssetFile => WorldAssets.fireStationCatTree;

  @override
  void update(double dt) {
    super.update(dt);
    isVisible = activeSite() == RescueSiteKind.catTree;
  }

  @override
  void render(Canvas canvas) {
    renderSpriteOrFallback(canvas, nightness: nightness());
  }
}

/// One flame on the house. It flickers, shrinks with the flame's strength
/// and disappears once it is out.
class HouseFlameComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates the drawing of [flame], dimmed by [nightness].
  HouseFlameComponent({required this.flame, required this.nightness})
    : super(
        position: flame.position.toVector2(),
        size: HouseFlame.hitSize.toVector2(),
        anchor: Anchor.center,
      );

  /// The controller's flame this component draws.
  final HouseFlame flame;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  static const double _smallestScale = 0.3;

  double _time = 0;

  @override
  String get spriteAssetFile => WorldAssets.fireStationFlame;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    if (flame.isOut || !hasSprite) return;
    final grow = _smallestScale + (1 - _smallestScale) * flame.strength;
    final flicker = 1 + 0.06 * math.sin(_time * 11);
    final width = size.x * 0.6 * grow;
    final height = size.y * 0.85 * grow * flicker;
    final baseY = size.y * 0.9;
    renderSpriteOrFallback(
      canvas,
      nightness: nightness(),
      position: Vector2((size.x - width) / 2, baseY - height),
      renderSize: Vector2(width, height),
      keepAspect: true,
    );
  }
}

/// The picture bubble showing what needs help: a burning house or a cat in
/// a tree.
class NeedBubbleComponent extends PositionComponent
    with HasGameReference<FlameGame> {
  /// Creates a bubble that follows [bubble], hidden while it returns null,
  /// and dimmed by [nightness].
  NeedBubbleComponent({required this.bubble, required this.nightness})
    : super(size: Vector2.all(_diameter), anchor: Anchor.center);

  /// Returns the controller's need bubble, or null when none shows.
  final NeedBubble? Function() bubble;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  /// The icon image for each Rescue Site, relative to
  /// [WorldAssets.imagePrefix].
  static const Map<RescueSiteKind, String> iconFiles = {
    RescueSiteKind.houseFire: WorldAssets.fireStationNeedHouseFire,
    RescueSiteKind.catTree: WorldAssets.fireStationNeedCatTree,
  };

  static const double _diameter = 150;
  static const double _iconSize = 96;
  static const Color _fill = Color(0xFFFFFFFF);
  static const Color _outline = Color(0xFF5B6C8F);

  /// Whether the bubble is showing.
  bool get isVisible => bubble() != null;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    unawaited(game.images.loadAll(iconFiles.values.toList()));
  }

  /// Bounces the bubble in as it appears.
  void popIn() {
    scale = Vector2.all(0.6);
    add(
      ScaleEffect.to(
        Vector2.all(1),
        EffectController(duration: 0.25, curve: Curves.easeOutBack),
      ),
    );
  }

  /// Pulses the bubble once, for a help nudge.
  void pulse() {
    add(
      ScaleEffect.by(
        Vector2.all(1.15),
        EffectController(duration: 0.18, reverseDuration: 0.18),
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    final current = bubble();
    if (current != null) position = current.position.toVector2();
  }

  @override
  void render(Canvas canvas) {
    final current = bubble();
    if (current == null) return;
    final night = nightness();
    Paint paintOf(Color day) => Paint()..color = nightTintColor(day, night);
    final center = Offset(size.x / 2, size.y / 2);
    final radius = size.x / 2;
    final tail = Path()
      ..moveTo(center.dx - 18, size.y - 12)
      ..lineTo(center.dx, size.y + 24)
      ..lineTo(center.dx + 18, size.y - 12)
      ..close();
    final outline = paintOf(_outline)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;

    canvas
      ..drawPath(tail, paintOf(_fill))
      ..drawCircle(center, radius, paintOf(_fill))
      ..drawCircle(center, radius, outline);
    _drawIcon(canvas, center, iconFiles[current.site]!, night);
  }

  void _drawIcon(Canvas canvas, Offset center, String file, double night) {
    if (!game.images.containsKey(file)) return;
    final image = game.images.fromCache(file);
    final scale = math.min(_iconSize / image.width, _iconSize / image.height);
    final icon = Rect.fromCenter(
      center: center,
      width: image.width * scale,
      height: image.height * scale,
    );
    final source = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    canvas.drawImageRect(
      image,
      source,
      icon,
      nightTintPaint(night, spriteNightTint),
    );
  }
}

/// Hearts that burst up from a rescuee and fade out.
class RescueeHeartParticles extends ParticleSystemComponent {
  /// Creates a burst of hearts rising from [origin]; Quiet Mode's [subdued]
  /// burst has fewer, fainter hearts.
  RescueeHeartParticles({required Offset origin, required bool subdued})
    : super(
        position: origin.toVector2(),
        particle: _hearts(subdued: subdued, random: math.Random()),
      );

  /// Hearts in a full burst.
  static const int fullCount = 10;

  /// Hearts in a Quiet Mode burst.
  static const int subduedCount = 5;

  /// How opaque Quiet Mode hearts are.
  static const double subduedOpacity = stage.quietModeCelebrationOpacity;

  static const List<Color> _colors = [
    Color(0xFFF0627E),
    Color(0xFFFF8FA3),
    Color(0xFFE94B6A),
  ];

  static Particle _hearts({
    required bool subdued,
    required math.Random random,
  }) {
    final opacity = subdued ? subduedOpacity : 1.0;
    return Particle.generate(
      count: subdued ? subduedCount : fullCount,
      lifespan: 1.6,
      generator: (_) {
        final heart = _heartPath(10 + random.nextDouble() * 8);
        final color = _colors[random.nextInt(_colors.length)];
        final paint = Paint();
        final start = Vector2((random.nextDouble() - 0.5) * 40, -40);
        final end = Vector2(
          (random.nextDouble() - 0.5) * 220,
          -150 - random.nextDouble() * 120,
        );
        return MovingParticle(
          from: start,
          to: end,
          curve: Curves.easeOut,
          child: ComputedParticle(
            renderer: (canvas, particle) {
              final fade = 1 - particle.progress;
              paint.color = color.withValues(alpha: opacity * fade);
              canvas.drawPath(heart, paint);
            },
          ),
        );
      },
    );
  }

  static Path _heartPath(double radius) {
    final top = -radius * 0.34;
    final bottom = radius * 0.96;
    return Path()
      ..moveTo(0, bottom)
      ..cubicTo(
        -radius * 1.25,
        radius * 0.28,
        -radius * 1.15,
        -radius * 0.96,
        0,
        top,
      )
      ..cubicTo(
        radius * 1.15,
        -radius * 0.96,
        radius * 1.25,
        radius * 0.28,
        0,
        bottom,
      )
      ..close();
  }
}
