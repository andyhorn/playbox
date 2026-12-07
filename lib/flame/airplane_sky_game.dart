import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

const List<Color> _rainbowSparkleColors = [
  Color(0xFFFF5252),
  Color(0xFFFFAB40),
  Color(0xFFFFEB3B),
  Color(0xFF69F0AE),
  Color(0xFF40C4FF),
  Color(0xFFE040FB),
];

const List<Offset> _skyCelebrationOrigins = [
  Offset(360, 290),
  Offset(683, 240),
  Offset(1010, 300),
  Offset(510, 560),
  Offset(870, 540),
];

/// Flame 2D canvas rendering the Airplane Sky World.
class AirplaneSkyGame extends FlameGame {
  /// Creates an Airplane Sky canvas driven by [controller] at fixed virtual resolution.
  AirplaneSkyGame({
    required this.controller,
    this.skyColor = const Color(0xFF81D4FA),
    this.horizonColor = const Color(0xFFE1F5FE),
  }) : super(
          camera: stage.createWorldStageCamera(
            viewportSize: controller.viewportSize,
          ),
        );

  /// Night sky background color used during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  /// Pure-Dart Airplane Sky simulation controller.
  final AirplaneSkyController controller;

  /// Upper daytime sky color.
  final Color skyColor;

  /// Lower daytime horizon glow color.
  final Color horizonColor;

  StreamSubscription<AirplaneSkyEffectEvent>? _effectsSubscription;
  late AirplaneToyComponent _airplaneComponent;

  /// Whether every bundled 2D sprite in Airplane Sky has finished decoding.
  bool get hasAllSpritesLoaded => isLoaded && _airplaneComponent.hasSprite;

  @override
  Color backgroundColor() => controller.isSleeping ? nightSkyColor : skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;

    final backdrop = AirplaneSkyBackdrop(
      controller: controller,
      skyColor: skyColor,
      horizonColor: horizonColor,
    );
    final nightSky = stage.NightSkyComponent(
      viewportSize: size,
      isVisible: () => controller.isSleeping,
    );
    final targetsLayer = SkyTargetsLayer(controller: controller);
    _airplaneComponent = AirplaneToyComponent(controller: controller);

    world.add(backdrop);
    world.add(nightSky);
    world.add(targetsLayer);
    world.add(_airplaneComponent);

    _effectsSubscription = controller.effects.listen(_handleEffect);
    unawaited(preloadSprites());
  }

  /// Preloads every bundled 2D sprite used by the Airplane Sky World.
  Future<void> preloadSprites() async {
    await _airplaneComponent.ensureSpriteLoaded();
  }

  /// Handles a raw pointer down in widget-local coordinates.
  void handlePointerDown(int pointerId, Offset widgetPosition) {
    controller.handlePointerDown(pointerId, _toWorldOffset(widgetPosition));
  }

  /// Handles a raw pointer move in widget-local coordinates.
  void handlePointerMove(int pointerId, Offset widgetPosition) {
    controller.handlePointerMove(pointerId, _toWorldOffset(widgetPosition));
  }

  /// Releases pointer tracking for [pointerId].
  void handlePointerUp(int pointerId) {
    controller.handlePointerUp(pointerId);
  }

  /// Cancels pointer tracking for [pointerId].
  void handlePointerCancel(int pointerId) {
    controller.handlePointerCancel(pointerId);
  }

  Offset _toWorldOffset(Offset widgetPosition) {
    final converted = camera.globalToLocal(
      Vector2(widgetPosition.dx, widgetPosition.dy),
    );
    return Offset(converted.x, converted.y);
  }

  void _handleEffect(AirplaneSkyEffectEvent event) {
    switch (event.type) {
      case AirplaneSkyEffectType.cloudPuff:
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFFFFFFF),
            count: 14,
            lifespan: 0.65,
          ),
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFE1F5FE),
            count: 8,
            lifespan: 0.55,
          ),
        );
      case AirplaneSkyEffectType.starBurst:
        final count = event.subdued ? 5 : 10;
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFFFD54F),
            count: count,
            lifespan: 0.7,
          ),
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFFF80AB),
            count: event.subdued ? 4 : 8,
            lifespan: 0.6,
          ),
        );
      case AirplaneSkyEffectType.rainbowRingBurst:
        final perColor = event.subdued ? 3 : 6;
        for (final color in _rainbowSparkleColors) {
          world.add(
            stage.createBurstParticles(
              origin: event.position,
              color: color,
              count: perColor,
              lifespan: 0.72,
            ),
          );
        }
      case AirplaneSkyEffectType.barrelRoll:
        _airplaneComponent.playBarrelRollBounce();
        final trailOrigin = event.position.translate(-70, 0);
        world.add(
          stage.createBurstParticles(
            origin: trailOrigin,
            color: const Color(0xFFFFEE58),
            count: event.subdued ? 5 : 10,
            lifespan: 0.65,
          ),
        );
        world.add(
          stage.createBurstParticles(
            origin: trailOrigin,
            color: const Color(0xFF40C4FF),
            count: event.subdued ? 4 : 8,
            lifespan: 0.6,
          ),
        );
      case AirplaneSkyEffectType.skyCelebration:
        final perBurst = event.subdued ? 5 : 12;
        for (var i = 0; i < _skyCelebrationOrigins.length; i++) {
          final color = _rainbowSparkleColors[i % _rainbowSparkleColors.length];
          world.add(
            stage.createBurstParticles(
              origin: _skyCelebrationOrigins[i],
              color: color,
              count: perBurst,
              lifespan: 1.0,
            ),
          );
        }
      case AirplaneSkyEffectType.sleepyZzz:
        world.add(stage.createSleepyZzzParticles(origin: event.position));
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    controller.update(dt.clamp(0.0, 0.1));
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    super.onRemove();
  }
}

/// Gently scrolling daytime sky gradient, glowing sun, and parallax cloud bank.
class AirplaneSkyBackdrop extends Component {
  /// Creates the scrolling Airplane Sky backdrop driven by [controller].
  AirplaneSkyBackdrop({
    required this.controller,
    required this.skyColor,
    required this.horizonColor,
  });

  /// Airplane Sky controller supplying scroll offset and Wind-Down sleep state.
  final AirplaneSkyController controller;

  /// Upper daytime sky color.
  final Color skyColor;

  /// Lower daytime horizon color.
  final Color horizonColor;

  @override
  void render(Canvas canvas) {
    final size = controller.viewportSize;
    final sleeping = controller.isSleeping;

    if (sleeping) {
      _renderNightBackdrop(canvas, size);
      return;
    }

    final skyRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final skyPaint = Paint()
      ..shader = Gradient.linear(
        Offset.zero,
        Offset(0, size.height),
        [skyColor, const Color(0xFFB3E5FC), horizonColor],
        const [0.0, 0.62, 1.0],
      );
    canvas.drawRect(skyRect, skyPaint);

    // Warm sunlit glow well clear of top-right Parent Gate.
    const sunCenter = Offset(1045, 185);
    canvas.drawCircle(
      sunCenter,
      98,
      Paint()..color = const Color(0x33FFF59D),
    );
    canvas.drawCircle(
      sunCenter,
      62,
      Paint()..color = const Color(0xFFFFEE58),
    );
    canvas.drawCircle(
      sunCenter,
      46,
      Paint()..color = const Color(0xFFFFF9C4),
    );

    _renderParallaxClouds(
      canvas,
      size: size,
      scroll: controller.skyScrollOffset * 0.25,
      baseY: 250,
      spacing: 460,
      scale: 0.72,
      color: const Color(0x88FFFFFF),
    );
    _renderParallaxCloudBank(
      canvas,
      size: size,
      scroll: controller.skyScrollOffset * 0.55,
      baseY: size.height - 68,
      color: const Color(0xDDFFFFFF),
      shadowColor: const Color(0x66B3E5FC),
    );
  }

  void _renderNightBackdrop(Canvas canvas, Size size) {
    final nightHorizon = stage.dimGroundForWindDown(horizonColor);
    final skyRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final paint = Paint()
      ..shader = Gradient.linear(
        Offset.zero,
        Offset(0, size.height),
        [AirplaneSkyGame.nightSkyColor, const Color(0xFF152A42), nightHorizon],
        const [0.0, 0.75, 1.0],
      );
    canvas.drawRect(skyRect, paint);

    _renderParallaxCloudBank(
      canvas,
      size: size,
      scroll: controller.skyScrollOffset * 0.4,
      baseY: size.height - 62,
      color: const Color(0x44263B59),
      shadowColor: const Color(0x331B2A41),
    );
  }

  void _renderParallaxClouds(
    Canvas canvas, {
    required Size size,
    required double scroll,
    required double baseY,
    required double spacing,
    required double scale,
    required Color color,
  }) {
    final paint = Paint()..color = color;
    final offset = scroll % spacing;
    for (var x = -spacing; x <= size.width + spacing; x += spacing) {
      final cx = x - offset;
      final cy = baseY + math.sin((x / spacing) * 1.7) * 32;
      canvas.drawCircle(Offset(cx, cy), 46 * scale, paint);
      canvas.drawCircle(Offset(cx - 42 * scale, cy + 12 * scale), 34 * scale, paint);
      canvas.drawCircle(Offset(cx + 44 * scale, cy + 10 * scale), 36 * scale, paint);
    }
  }

  void _renderParallaxCloudBank(
    Canvas canvas, {
    required Size size,
    required double scroll,
    required double baseY,
    required Color color,
    required Color shadowColor,
  }) {
    const spacing = 220.0;
    final offset = scroll % spacing;
    final shadowPaint = Paint()..color = shadowColor;
    final fillPaint = Paint()..color = color;

    for (var x = -spacing; x <= size.width + spacing * 2; x += spacing) {
      final cx = x - offset;
      canvas.drawCircle(Offset(cx, baseY + 14), 108, shadowPaint);
      canvas.drawCircle(Offset(cx + 95, baseY + 28), 92, shadowPaint);
    }
    for (var x = -spacing; x <= size.width + spacing * 2; x += spacing) {
      final cx = x - offset;
      canvas.drawCircle(Offset(cx, baseY + 26), 104, fillPaint);
      canvas.drawCircle(Offset(cx + 100, baseY + 38), 88, fillPaint);
    }
  }
}

/// Renders active drifting fluffy clouds, floating golden stars, and glowing rainbow rings.
class SkyTargetsLayer extends Component {
  /// Creates a sky Hotspots renderer driven by [controller].
  SkyTargetsLayer({required this.controller});

  /// Airplane Sky controller supplying active drifting sky Hotspots.
  final AirplaneSkyController controller;

  double _elapsed = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    if (controller.isSleeping) return;
    for (final target in controller.targets) {
      switch (target.kind) {
        case AirplaneSkyTargetKind.cloud:
          _renderCloud(canvas, target);
        case AirplaneSkyTargetKind.star:
          _renderGoldenStar(canvas, target);
        case AirplaneSkyTargetKind.rainbowRing:
          _renderRainbowRing(canvas, target);
      }
    }
  }

  void _renderCloud(Canvas canvas, SkyTarget target) {
    final c = target.position;
    final r = target.radius;
    final shadowPaint = Paint()..color = const Color(0xFFB3E5FC);
    final fillPaint = Paint()..color = const Color(0xFFFFFFFF);
    final outlinePaint = Paint()
      ..color = const Color(0x444FC3F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    // Soft underside shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: c.translate(0, r * 0.28),
        width: r * 2.15,
        height: r * 0.78,
      ),
      shadowPaint,
    );

    // Fluffy cloud puffs
    final puffs = [
      (Offset(-r * 0.62, r * 0.12), r * 0.56),
      (Offset(-r * 0.18, -r * 0.22), r * 0.66),
      (Offset(r * 0.34, -r * 0.12), r * 0.58),
      (Offset(r * 0.68, r * 0.16), r * 0.46),
    ];
    for (final (offset, radius) in puffs) {
      canvas.drawCircle(c + offset, radius, fillPaint);
      canvas.drawCircle(c + offset, radius, outlinePaint);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: c.translate(0, r * 0.16),
          width: r * 1.9,
          height: r * 0.66,
        ),
        Radius.circular(r * 0.33),
      ),
      fillPaint,
    );
  }

  void _renderGoldenStar(Canvas canvas, SkyTarget target) {
    final c = target.position;
    final pulse = 1.0 + math.sin(_elapsed * 5.0 + target.bobPhase) * 0.08;
    final outerRadius = target.radius * pulse;
    final innerRadius = outerRadius * 0.48;

    // Warm outer halo
    canvas.drawCircle(
      c,
      outerRadius * 1.32,
      Paint()..color = const Color(0x44FFE082),
    );
    canvas.drawCircle(
      c,
      outerRadius * 1.04,
      Paint()..color = const Color(0x66FFF59D),
    );

    final starPath = _buildStarPath(c, outerRadius, innerRadius);
    canvas.drawPath(starPath, Paint()..color = const Color(0xFFFFCA28));
    canvas.drawPath(
      starPath,
      Paint()
        ..color = const Color(0xFFFF8F00)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0
        ..strokeJoin = StrokeJoin.round,
    );

    final innerStarPath = _buildStarPath(c, outerRadius * 0.55, innerRadius * 0.55);
    canvas.drawPath(innerStarPath, Paint()..color = const Color(0xFFFFF59D));
  }

  Path _buildStarPath(Offset center, double outerRadius, double innerRadius) {
    final path = Path();
    const points = 5;
    for (var i = 0; i < points * 2; i++) {
      final radius = i.isEven ? outerRadius : innerRadius;
      final angle = -math.pi / 2 + (i * math.pi / points);
      final pt = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    return path;
  }

  void _renderRainbowRing(Canvas canvas, SkyTarget target) {
    final c = target.position;
    final pulse = 1.0 + math.sin(_elapsed * 4.0 + target.bobPhase) * 0.05;
    final rx = target.radius * 0.62 * pulse;
    final ry = target.radius * 1.08 * pulse;

    // Outer luminous glow
    canvas.drawOval(
      Rect.fromCenter(center: c, width: rx * 2 + 26, height: ry * 2 + 26),
      Paint()
        ..color = const Color(0x44FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22,
    );

    const bandColors = [
      Color(0xFFFF5252),
      Color(0xFFFFAB40),
      Color(0xFFFFEE58),
      Color(0xFF69F0AE),
      Color(0xFF40C4FF),
      Color(0xFFE040FB),
    ];

    for (var i = 0; i < bandColors.length; i++) {
      final inset = i * 5.0;
      final w = math.max(12.0, (rx - inset) * 2);
      final h = math.max(20.0, (ry - inset) * 2);
      canvas.drawOval(
        Rect.fromCenter(center: c, width: w, height: h),
        Paint()
          ..color = bandColors[i]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5,
      );
    }
  }
}

/// Playable Airplane Toy component with bundled sprite, nose-pitch tilt, barrel roll, and Wind-Down sleep eyes.
class AirplaneToyComponent extends PositionComponent
    with HasGameReference<FlameGame>, BundledSprite {
  /// Creates the Airplane Toy component driven by [controller].
  AirplaneToyComponent({required this.controller}) : super(anchor: Anchor.center) {
    position = Vector2(
      controller.airplanePosition.dx,
      controller.airplanePosition.dy,
    );
    size = Vector2(
      controller.airplaneSize.width,
      controller.airplaneSize.height,
    );
  }

  /// Airplane Sky controller supplying flight pose, barrel roll, and sleep state.
  final AirplaneSkyController controller;

  double _elapsed = 0.0;

  @override
  String get spriteAssetFile => WorldAssets.airplaneSprite;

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
    position.setValues(
      controller.airplanePosition.dx,
      controller.airplanePosition.dy,
    );
    final rollRadians = controller.barrelRollProgress * math.pi * 2;
    angle = controller.airplanePitchRadians + rollRadians;
  }

  @override
  void render(Canvas canvas) {
    final sleeping = controller.isSleeping;
    if (!sleeping) {
      _renderContrailWisps(canvas);
    }

    renderSpriteOrFallback(canvas, sleeping: sleeping, fallbackRadius: 24);

    if (sleeping) {
      _renderClosedSleepyEyes(canvas);
      stage.renderSleepCue(canvas, centerX: size.x * 0.56, top: 8);
    }
  }

  void _renderContrailWisps(Canvas canvas) {
    final puffPaint = Paint()..color = const Color(0x99FFFFFF);
    final bob = math.sin(_elapsed * 12) * 3.0;
    canvas.drawCircle(Offset(-18, size.y * 0.54 + bob), 11, puffPaint);
    canvas.drawCircle(Offset(-44, size.y * 0.56 - bob), 8, puffPaint);
    canvas.drawCircle(Offset(-66, size.y * 0.54 + bob * 0.6), 5.5, puffPaint);
  }

  void _renderClosedSleepyEyes(Canvas canvas) {
    final eyePaint = Paint()
      ..color = const Color(0xFF1A2332)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    // Gentle closed downward crescent eyes on the Airplane cockpit window.
    final leftEyeRect = Rect.fromCenter(
      center: Offset(size.x * 0.61, size.y * 0.45),
      width: 18,
      height: 12,
    );
    final rightEyeRect = Rect.fromCenter(
      center: Offset(size.x * 0.72, size.y * 0.45),
      width: 18,
      height: 12,
    );
    canvas.drawArc(leftEyeRect, 0.15 * math.pi, 0.7 * math.pi, false, eyePaint);
    canvas.drawArc(rightEyeRect, 0.15 * math.pi, 0.7 * math.pi, false, eyePaint);
  }
}
