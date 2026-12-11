import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/rive_slot_owner.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/worlds/world_assets.dart';

const Color _outlineColor = Color(0xFF5A4032);

/// Returns the bright high-contrast accent color for [direction].
Color moveDirectionAccentColor(MoveDirection direction) => switch (direction) {
      MoveDirection.left => const Color(0xFF29B6F6),
      MoveDirection.right => const Color(0xFFFF7043),
      MoveDirection.up => const Color(0xFF66BB6A),
      MoveDirection.down => const Color(0xFFAB47BC),
    };

/// Flame 2D canvas rendering the Move & Go adventure path, approaching obstacles, and rear-facing runner.
class MoveAndGoGame extends FlameGame with RiveSlotOwner {
  /// Creates a Move & Go Flame canvas driven by [controller].
  MoveAndGoGame({
    required this.controller,
    this.skyColor = defaultSkyColor,
    this.groundColor = defaultGroundColor,
    this.riveActors = const NoRiveActorPort(),
  }) : _fade = WindDownFade(isSleeping: () => controller.isSleeping),
       super(
         camera: stage.createWorldStageCamera(
           viewportSize: controller.viewportSize,
         ),
       );

  /// Default daytime sky color for the Forest Trail course.
  static const Color defaultSkyColor = Color(0xFF81D4FA);

  /// Crisp daytime sky color for the City Street course.
  static const Color citySkyColor = Color(0xFF90CAF9);

  /// Default daytime meadow color flanking the Forest Trail.
  static const Color defaultGroundColor = Color(0xFF66BB6A);

  /// Night sky background color rendered during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  /// Pure-Dart Move & Go Activity controller.
  final MoveAndGoController controller;

  /// Daytime sky backdrop color for Forest Trail.
  final Color skyColor;

  /// Daytime meadow ground color for Forest Trail.
  final Color groundColor;

  /// Supplies Rive files for Actors; defaults to showing the Flame fallback.
  final RiveActorPort riveActors;

  StreamSubscription<MoveAndGoEffectEvent>? _effectsSubscription;
  final WindDownFade _fade;
  late stage.NightSkyComponent _nightSky;
  late stage.SleepAtmosphereComponent _sleepAtmosphere;
  late AdventurePathBackdrop _backdrop;
  late MoveAndGoObstacleComponent _obstacleComponent;
  late TrailRunnerComponent _runnerComponent;
  late RiveActorSlot<TrailRunnerComponent> _runnerSlot;

  /// Smooth Wind-Down twilight progress for this Activity stage.
  WindDownFade get fade => _fade;

  /// Scrolling scenic path backdrop component.
  AdventurePathBackdrop get backdrop => _backdrop;

  /// Animated rear-facing trail runner fallback component rendered on the path.
  TrailRunnerComponent get runnerComponent => _runnerComponent;

  /// Rive Actor slot hosting the Move & Go runner and its Flame fallback.
  RiveActorSlot<TrailRunnerComponent> get runnerSlot => _runnerSlot;

  /// Animated perspective-approaching obstacle component.
  MoveAndGoObstacleComponent get obstacleComponent => _obstacleComponent;

  /// Whether the painted Forest Trail backdrop sprite has decoded.
  bool get hasForestBackdropLoaded => _backdrop.hasForestSpriteLoaded;

  /// Whether the painted City Street backdrop sprite has decoded.
  bool get hasCityBackdropLoaded => _backdrop.hasCitySpriteLoaded;

  /// Number of obstacle sprites currently loaded for Move & Go.
  int get loadedObstacleSpriteCount => _obstacleComponent.loadedSpriteCount;

  /// Preloads the bundled Move & Go sprites and binds them once decoded.
  Future<void> preloadSprites() async {
    try {
      await Future.wait([
        for (final file in WorldAssets.moveAndGoSpriteFiles) images.load(file),
      ]);
      if (!isMounted) return;
      _backdrop.bindSprites(
        forestBackdrop: Sprite(images.fromCache(WorldAssets.moveForestBackdrop)),
        cityBackdrop: Sprite(images.fromCache(WorldAssets.moveCityBackdrop)),
        forestPine: Sprite(images.fromCache(WorldAssets.moveForestPine)),
        cityShop: Sprite(images.fromCache(WorldAssets.moveCityShop)),
      );
      _obstacleComponent.bindSprites({
        MoveAndGoObstacleKind.forestBoulder: Sprite(
          images.fromCache(WorldAssets.moveObstacleBoulder),
        ),
        MoveAndGoObstacleKind.forestLog: Sprite(
          images.fromCache(WorldAssets.moveObstacleLog),
        ),
        MoveAndGoObstacleKind.forestBranch: Sprite(
          images.fromCache(WorldAssets.moveObstacleBranch),
        ),
        MoveAndGoObstacleKind.forestLogArch: Sprite(
          images.fromCache(WorldAssets.moveObstacleLogArch),
        ),
        MoveAndGoObstacleKind.cityCar: Sprite(
          images.fromCache(WorldAssets.moveObstacleCar),
        ),
        MoveAndGoObstacleKind.cityPet: Sprite(
          images.fromCache(WorldAssets.moveObstaclePet),
        ),
        MoveAndGoObstacleKind.cityAwning: Sprite(
          images.fromCache(WorldAssets.moveObstacleAwning),
        ),
        MoveAndGoObstacleKind.cityTrafficLight: Sprite(
          images.fromCache(WorldAssets.moveObstacleTrafficLight),
        ),
        MoveAndGoObstacleKind.cityPerson: Sprite(
          images.fromCache(WorldAssets.moveObstaclePerson),
        ),
      });
    } on Object {
      // Headless or asset-free test environments fall back to procedural art.
    }
  }

  @override
  Color backgroundColor() {
    if (controller.isSleeping) return nightSkyColor;
    return controller.environment == MoveAndGoEnvironment.cityStreet
        ? citySkyColor
        : skyColor;
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;

    _nightSky = stage.NightSkyComponent(
      viewportSize: size,
      isVisible: () => _fade.nightness > 0.001,
      opacity: () => _fade.nightness,
    )..priority = 0;
    _backdrop = AdventurePathBackdrop(
      controller: controller,
      groundColor: groundColor,
      nightness: () => _fade.nightness,
    )..priority = 5;
    _obstacleComponent = MoveAndGoObstacleComponent(controller: controller)
      ..priority = 10;
    _runnerComponent = TrailRunnerComponent(controller: controller);
    _runnerSlot = RiveActorSlot<TrailRunnerComponent>(
      port: riveActors,
      contract: RiveActorContracts.moveRunner,
      fallback: _runnerComponent,
      position: Vector2(
        controller.runnerPosition.dx,
        controller.runnerPosition.dy,
      ),
      size: Vector2(220, 260),
      syncs: [
        RiveBoolSync('isSleeping', () => controller.isSleeping),
        RiveEnumSync<RunnerPose>('pose', () => controller.runnerPose),
        RiveNumberSync('reactionProgress', () => controller.reactionProgress),
      ],
    )..priority = 20;
    _sleepAtmosphere = stage.SleepAtmosphereComponent(
      viewportSize: size,
      nightness: () => _fade.nightness,
    )..priority = 40;

    world.add(_nightSky);
    world.add(_backdrop);
    world.add(_obstacleComponent);
    world.add(_runnerSlot);
    world.add(_sleepAtmosphere);

    unawaited(preloadSprites());
    _effectsSubscription = controller.effects.listen(_handleEffect);
  }

  /// Handles a raw pointer press on the Flame canvas in widget-local coordinates.
  void handlePointerDown(Offset widgetPosition) {
    final worldPoint = stage.toWorldStageOffset(camera, widgetPosition);
    if (controller.isSleeping) {
      controller.interactDuringSleep(position: worldPoint);
      return;
    }
    if (controller.isRunnerHit(worldPoint)) {
      controller.tapRunner(position: worldPoint);
    }
  }

  void _triggerRunnerBounce({Vector2? targetScale}) {
    _runnerSlot.fireTrigger(
      'bounce',
      orElse: (runner) => runner.playBounce(targetScale: targetScale),
    );
  }

  void _handleEffect(MoveAndGoEffectEvent event) {
    switch (event.type) {
      case MoveAndGoEffectType.promptCue:
      case MoveAndGoEffectType.promptNudge:
        break;
      case MoveAndGoEffectType.stepReward:
        _triggerRunnerBounce();
        final accent = moveDirectionAccentColor(
          event.direction ?? controller.currentDirection,
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(0, -30),
            color: accent,
            count: event.subdued ? 6 : 16,
            lifespan: 0.65,
          ),
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(0, -50),
            color: const Color(0xFFFFD54F),
            count: event.subdued ? 4 : 12,
            lifespan: 0.6,
          ),
        );
      case MoveAndGoEffectType.gentleWiggle:
        _triggerRunnerBounce(targetScale: Vector2(1.08, 0.94));
      case MoveAndGoEffectType.runnerBounce:
        _triggerRunnerBounce();
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(0, -40),
            color: const Color(0xFFFFEE58),
            count: event.subdued ? 4 : 10,
            lifespan: 0.5,
          ),
        );
      case MoveAndGoEffectType.stumbleBonk:
        _triggerRunnerBounce(targetScale: Vector2(1.18, 0.82));
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(0, -55),
            color: const Color(0xFFFFD54F),
            count: event.subdued ? 5 : 12,
            lifespan: 0.6,
          ),
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(0, -30),
            color: const Color(0xFFE0F7FA),
            count: event.subdued ? 4 : 10,
            lifespan: 0.5,
          ),
        );
      case MoveAndGoEffectType.jumpBackUp:
        _triggerRunnerBounce(targetScale: Vector2(0.88, 1.16));
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(0, -40),
            color: const Color(0xFF29B6F6),
            count: event.subdued ? 5 : 12,
            lifespan: 0.55,
          ),
        );
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(0, -55),
            color: const Color(0xFFFFEE58),
            count: event.subdued ? 4 : 10,
            lifespan: 0.5,
          ),
        );
      case MoveAndGoEffectType.rainbowCelebration:
        _triggerRunnerBounce(targetScale: Vector2(1.18, 0.86));
        world.add(
          stage.createFloatingStarParticles(
            origin: event.position.translate(0, -100),
            count: event.subdued ? 6 : 12,
            lifespan: 1.8,
          ),
        );
      case MoveAndGoEffectType.sleepyZzz:
        world.add(stage.createSleepyZzzParticles(origin: event.position));
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    controller.update(dt);
    _fade.advance(dt);
    // Once a dodged obstacle passes the runner, sort it in front toward the camera.
    _obstacleComponent.priority = controller.obstacleProgress > 1.02 ? 30 : 10;
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    super.onRemove();
  }
}

double _zeroNightness() => 0;

/// Scrolling Forest Trail and City Street perspective backdrop that pauses on stumble and sleep.
class AdventurePathBackdrop extends Component {
  /// Creates the Move & Go scrolling backdrop bound to [controller].
  AdventurePathBackdrop({
    required this.controller,
    required this.groundColor,
    this.nightness = _zeroNightness,
  });

  /// Move & Go controller providing viewport size, environment, movement, and sleep state.
  final MoveAndGoController controller;

  /// Daytime meadow grass color for Forest Trail.
  final Color groundColor;

  /// Current Wind-Down twilight amount in `[0, 1]`.
  final double Function() nightness;

  Sprite? _forestBackdropSprite;
  Sprite? _cityBackdropSprite;
  Sprite? _forestPineSprite;
  Sprite? _cityShopSprite;
  double _scrollDistance = 0;

  /// Whether the painted Forest Trail backdrop sprite is bound.
  bool get hasForestSpriteLoaded => _forestBackdropSprite != null;

  /// Whether the painted City Street backdrop sprite is bound.
  bool get hasCitySpriteLoaded => _cityBackdropSprite != null;

  /// Binds the decoded painted Move & Go backdrop and roadside prop sprites.
  void bindSprites({
    required Sprite forestBackdrop,
    required Sprite cityBackdrop,
    required Sprite forestPine,
    required Sprite cityShop,
  }) {
    _forestBackdropSprite = forestBackdrop;
    _cityBackdropSprite = cityBackdrop;
    _forestPineSprite = forestPine;
    _cityShopSprite = cityShop;
  }
  double _cloudOffset = 0;

  /// Continuous monotonic forward scroll distance along the adventure path.
  double get scrollDistance => _scrollDistance;

  /// Current normalized forward scroll offset in `[0.0, 1.0)`.
  double get scrollOffset => _scrollDistance % 1.0;

  @override
  void update(double dt) {
    super.update(dt);
    if (!controller.isPathMoving) return;
    _scrollDistance += dt * 1.4;
    _cloudOffset = (_cloudOffset + dt * 18.0) % 1600.0;
  }

  double _scrollFadeAlpha(double t) {
    if (t < 0.20) {
      return (t / 0.20).clamp(0.0, 1.0);
    }
    if (t > 0.88) {
      return ((1.0 - t) / 0.12).clamp(0.0, 1.0);
    }
    return 1.0;
  }

  Color _withAlpha(Color color, double alpha) {
    return color.withValues(alpha: (color.a * alpha).clamp(0.0, 1.0));
  }

  @override
  void render(Canvas canvas) {
    final size = controller.viewportSize;
    final sleeping = controller.isSleeping;
    final horizonY = size.height * 0.36;

    final useForestSprite =
        controller.environment == MoveAndGoEnvironment.forestTrail &&
        _forestBackdropSprite != null;
    final useCitySprite =
        controller.environment == MoveAndGoEnvironment.cityStreet &&
        _cityBackdropSprite != null;

    if (useForestSprite) {
      _forestBackdropSprite!.render(
        canvas,
        size: Vector2(size.width, size.height),
        overridePaint: nightTintPaint(nightness(), spriteNightTint),
      );
      _renderForestPath(canvas, size, horizonY, sleeping);
      _renderScrollingTrees(canvas, size, horizonY, sleeping);
      return;
    }

    if (useCitySprite) {
      // Shift city backdrop slightly upward so its avenue horizon aligns with horizonY.
      _cityBackdropSprite!.render(
        canvas,
        position: Vector2(0, -135),
        size: Vector2(size.width, size.height + 135),
        overridePaint: nightTintPaint(nightness(), spriteNightTint),
      );
      _renderCityRoadDashes(canvas, size, horizonY, sleeping);
      _renderScrollingCityBuildings(canvas, size, horizonY, sleeping);
      return;
    }

    if (!sleeping) {
      _renderSun(canvas, size);
      _renderClouds(canvas, size);
    }

    switch (controller.environment) {
      case MoveAndGoEnvironment.forestTrail:
        _renderForestBackdrop(canvas, size, horizonY, sleeping);
      case MoveAndGoEnvironment.cityStreet:
        _renderCityBackdrop(canvas, size, horizonY, sleeping);
    }
  }

  void _renderSun(Canvas canvas, Size size) {
    final sunCenter = Offset(size.width * 0.18, size.height * 0.16);
    canvas.drawCircle(sunCenter, 68, Paint()..color = const Color(0x44FFE082));
    canvas.drawCircle(sunCenter, 46, Paint()..color = const Color(0xFFFFD54F));
  }

  void _renderClouds(Canvas canvas, Size size) {
    final cloudPaint = Paint()..color = const Color(0xE6FFFFFF);
    const anchors = [
      Offset(280, 120),
      Offset(740, 95),
      Offset(1180, 145),
    ];
    for (final anchor in anchors) {
      final x = ((anchor.dx + _cloudOffset) % (size.width + 240)) - 120;
      final y = anchor.dy;
      canvas.drawCircle(Offset(x, y), 34, cloudPaint);
      canvas.drawCircle(Offset(x + 32, y - 10), 40, cloudPaint);
      canvas.drawCircle(Offset(x + 68, y), 32, cloudPaint);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 16, y, 100, 32),
          const Radius.circular(16),
        ),
        cloudPaint,
      );
    }
  }

  void _renderForestBackdrop(
    Canvas canvas,
    Size size,
    double horizonY,
    bool sleeping,
  ) {
    _renderHills(canvas, size, horizonY, sleeping);
    _renderMeadow(canvas, size, horizonY, sleeping);
    _renderForestPath(canvas, size, horizonY, sleeping);
    _renderScrollingTrees(canvas, size, horizonY, sleeping);
  }

  void _renderHills(Canvas canvas, Size size, double horizonY, bool sleeping) {
    final farHillColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFF81C784))
        : const Color(0xFF81C784);
    final farHillPaint = Paint()..color = farHillColor;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.22, horizonY + 12),
        width: 640,
        height: 220,
      ),
      farHillPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.78, horizonY + 18),
        width: 720,
        height: 240,
      ),
      farHillPaint,
    );
  }

  void _renderMeadow(Canvas canvas, Size size, double horizonY, bool sleeping) {
    final meadowColor =
        sleeping ? stage.dimGroundForWindDown(groundColor) : groundColor;
    canvas.drawRect(
      Rect.fromLTWH(0, horizonY, size.width, size.height - horizonY),
      Paint()..color = meadowColor,
    );
  }

  void _renderForestPath(
    Canvas canvas,
    Size size,
    double horizonY,
    bool sleeping,
  ) {
    final cx = size.width / 2;
    final pathFill = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFFE6CFA8))
        : const Color(0xFFE6CFA8);
    final pathBorder = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFFC49A6C))
        : const Color(0xFFC49A6C);

    final trail = Path()
      ..moveTo(cx - 105, horizonY)
      ..lineTo(cx + 105, horizonY)
      ..lineTo(cx + 410, size.height)
      ..lineTo(cx - 410, size.height)
      ..close();

    canvas.drawPath(trail, Paint()..color = pathFill);
    canvas.drawPath(
      trail,
      Paint()
        ..color = pathBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10,
    );

    final stripeColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFFFFF3E0))
        : const Color(0xAAFFF8E1);

    for (var i = 0; i < 6; i++) {
      final t = (i / 6.0 + scrollOffset / 6.0) % 1.0;
      final alpha = _scrollFadeAlpha(t);
      if (alpha <= 0.01) continue;
      final curvedT = t * t;
      final y = horizonY + 18 + curvedT * (size.height - horizonY + 36);
      final w = 16 + curvedT * 64;
      final h = 6 + curvedT * 20;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, y), width: w, height: h),
          Radius.circular(h / 2),
        ),
        Paint()..color = _withAlpha(stripeColor, alpha),
      );
    }
  }

  void _renderScrollingTrees(
    Canvas canvas,
    Size size,
    double horizonY,
    bool sleeping,
  ) {
    final cx = size.width / 2;
    const canopyPalette = [
      (Color(0xFF43A047), Color(0xFF66BB6A)),
      (Color(0xFF388E3C), Color(0xFF66BB6A)),
      (Color(0xFF4CAF50), Color(0xFF81C784)),
    ];
    final baseTrunkColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFF795548))
        : const Color(0xFF795548);

    const slots = 5;
    final baseIndex = _scrollDistance.floor();
    for (var k = 0; k < slots; k++) {
      final itemIndex = baseIndex - k;
      final t = ((_scrollDistance - itemIndex) / slots).clamp(0.0, 1.0);
      final alpha = _scrollFadeAlpha(t);
      if (alpha <= 0.01) continue;

      final depth = t * t;
      final baseY = horizonY + 8 + depth * (size.height - horizonY + 260);
      final scale = 0.16 + depth * 1.38;
      final roadProgress = (baseY - horizonY) / (size.height - horizonY);
      final roadHalfWidth = 105 + roadProgress * 305;
      final lateralOffset = roadHalfWidth + 95 * scale;

      final trunkPaint = Paint()..color = _withAlpha(baseTrunkColor, alpha);
      final outlinePaint = Paint()
        ..color = _withAlpha(_outlineColor, alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * scale.clamp(0.45, 1.25);

      final shopSprite = _cityShopSprite;
      if (shopSprite != null) {
        final shopW = 190 * scale;
        final shopH = 268 * scale;
        final lateralOffset = roadHalfWidth + 145 * scale;
        final spritePaint = nightTintPaint(nightness(), spriteNightTint)
          ..color = Color.fromRGBO(255, 255, 255, alpha);
        for (final side in const [-1.0, 1.0]) {
          shopSprite.render(
            canvas,
            position: Vector2(cx + side * lateralOffset, baseY + 16 * scale),
            size: Vector2(shopW, shopH),
            anchor: Anchor.bottomCenter,
            overridePaint: spritePaint,
          );
        }
        continue;
      }

      for (final side in const [-1.0, 1.0]) {
        final paletteIdx = ((itemIndex + (side > 0 ? 1 : 0)) % 3 + 3) % 3;
        final (rawCanopy, rawHighlight) = canopyPalette[paletteIdx];
        final canopyColor =
            sleeping ? stage.dimGroundForWindDown(rawCanopy) : rawCanopy;
        final highlightColor = sleeping
            ? stage.dimGroundForWindDown(rawHighlight)
            : rawHighlight;
        final canopyPaint = Paint()..color = _withAlpha(canopyColor, alpha);
        final highlightPaint = Paint()
          ..color = _withAlpha(highlightColor, alpha);

        final pos = Offset(cx + side * lateralOffset, baseY - 34 * scale);
        final pineSprite = _forestPineSprite;
        if (pineSprite != null) {
          final w = 156 * scale;
          final h = 204 * scale;
          final spritePaint = nightTintPaint(nightness(), spriteNightTint)
            ..color = Color.fromRGBO(255, 255, 255, alpha);
          pineSprite.render(
            canvas,
            position: Vector2(pos.dx, baseY + 46 * scale),
            size: Vector2(w, h),
            anchor: Anchor.bottomCenter,
            overridePaint: spritePaint,
          );
          continue;
        }
        final trunkRect = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: pos.translate(0, 34 * scale),
            width: 24 * scale,
            height: 64 * scale,
          ),
          Radius.circular(7 * scale),
        );
        canvas.drawRRect(trunkRect, trunkPaint);
        canvas.drawRRect(trunkRect, outlinePaint);

        final canopyCenter = pos.translate(0, -12 * scale);
        canvas.drawCircle(canopyCenter, 44 * scale, canopyPaint);
        canvas.drawCircle(
          canopyCenter.translate(-20 * scale, 12 * scale),
          30 * scale,
          canopyPaint,
        );
        canvas.drawCircle(
          canopyCenter.translate(20 * scale, 12 * scale),
          30 * scale,
          canopyPaint,
        );
        canvas.drawCircle(
          canopyCenter.translate(-8 * scale, -10 * scale),
          20 * scale,
          highlightPaint,
        );
      }
    }
  }

  void _renderCityBackdrop(
    Canvas canvas,
    Size size,
    double horizonY,
    bool sleeping,
  ) {
    _renderCitySkyline(canvas, size, horizonY, sleeping);
    _renderCitySidewalks(canvas, size, horizonY, sleeping);
    _renderCityRoad(canvas, size, horizonY, sleeping);
    _renderScrollingCityBuildings(canvas, size, horizonY, sleeping);
  }

  void _renderCitySkyline(
    Canvas canvas,
    Size size,
    double horizonY,
    bool sleeping,
  ) {
    const skylineSpecs = [
      (60.0, 120.0, 145.0, Color(0xFFB0BEC5)),
      (190.0, 110.0, 195.0, Color(0xFF90A4AE)),
      (310.0, 130.0, 155.0, Color(0xFFA5D6A7)),
      (450.0, 100.0, 210.0, Color(0xFF9FA8DA)),
      (570.0, 125.0, 160.0, Color(0xFFB0BEC5)),
      (710.0, 115.0, 185.0, Color(0xFFFFCC80)),
      (840.0, 135.0, 150.0, Color(0xFF90A4AE)),
      (990.0, 110.0, 205.0, Color(0xFF80CBC4)),
      (1120.0, 125.0, 165.0, Color(0xFFB0BEC5)),
      (1255.0, 110.0, 140.0, Color(0xFF9FA8DA)),
    ];

    final windowColor =
        sleeping ? const Color(0xFFFFF176) : const Color(0x99FFFFFF);
    final windowPaint = Paint()..color = windowColor;

    for (final (left, width, height, rawColor) in skylineSpecs) {
      final fillColor =
          sleeping ? stage.dimGroundForWindDown(rawColor) : rawColor;
      final rect = Rect.fromLTWH(left, horizonY - height + 10, width, height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        Paint()..color = fillColor,
      );

      final cols = math.max(2, (width / 32).floor());
      final rows = math.max(3, (height / 36).floor());
      for (var r = 0; r < rows; r++) {
        for (var c = 0; c < cols; c++) {
          final wx = left + 14 + c * 28.0;
          final wy = rect.top + 16 + r * 30.0;
          if (wx + 14 < rect.right - 8 && wy + 16 < horizonY - 8) {
            canvas.drawRect(Rect.fromLTWH(wx, wy, 14, 16), windowPaint);
          }
        }
      }
    }
  }

  void _renderCitySidewalks(
    Canvas canvas,
    Size size,
    double horizonY,
    bool sleeping,
  ) {
    final sidewalkColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFFCFD8DC))
        : const Color(0xFFCFD8DC);
    canvas.drawRect(
      Rect.fromLTWH(0, horizonY, size.width, size.height - horizonY),
      Paint()..color = sidewalkColor,
    );
  }

  void _renderCityRoad(
    Canvas canvas,
    Size size,
    double horizonY,
    bool sleeping,
  ) {
    final cx = size.width / 2;
    final asphaltColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFF546E7A))
        : const Color(0xFF546E7A);
    final curbColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFFECEFF1))
        : const Color(0xFFECEFF1);

    final road = Path()
      ..moveTo(cx - 105, horizonY)
      ..lineTo(cx + 105, horizonY)
      ..lineTo(cx + 420, size.height)
      ..lineTo(cx - 420, size.height)
      ..close();

    canvas.drawPath(road, Paint()..color = asphaltColor);
    canvas.drawPath(
      road,
      Paint()
        ..color = curbColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );

    _renderCityRoadDashes(canvas, size, horizonY, sleeping);
  }

  void _renderCityRoadDashes(
    Canvas canvas,
    Size size,
    double horizonY,
    bool sleeping,
  ) {
    final cx = size.width / 2;
    final scrollOffset = _scrollDistance % 1.0;
    final dashColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFFFFD54F))
        : const Color(0xFFE6C888);

    for (var i = 0; i < 6; i++) {
      final t = (i / 6.0 + scrollOffset / 6.0) % 1.0;
      final alpha = _scrollFadeAlpha(t);
      if (alpha <= 0.01) continue;
      final curvedT = t * t;
      final y = horizonY + 18 + curvedT * (size.height - horizonY + 42);
      final w = 8 + curvedT * 18;
      final h = 10 + curvedT * 46;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, y), width: w, height: h),
          Radius.circular(w / 2),
        ),
        Paint()..color = _withAlpha(dashColor, alpha),
      );
    }
  }

  void _renderScrollingCityBuildings(
    Canvas canvas,
    Size size,
    double horizonY,
    bool sleeping,
  ) {
    final cx = size.width / 2;
    const facadePalette = [
      Color(0xFFFF8A65),
      Color(0xFF4DB6AC),
      Color(0xFFFFD54F),
      Color(0xFF9575CD),
    ];
    final baseWindowColor =
        sleeping ? const Color(0xFFFFF59D) : const Color(0xFFE1F5FE);
    final baseLampPostColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFF37474F))
        : const Color(0xFF37474F);
    final baseLampGlowColor =
        sleeping ? const Color(0xFFFFF59D) : const Color(0xFFFFF9C4);

    const slots = 5;
    final baseIndex = _scrollDistance.floor();
    for (var k = 0; k < slots; k++) {
      final itemIndex = baseIndex - k;
      final t = ((_scrollDistance - itemIndex) / slots).clamp(0.0, 1.0);
      final alpha = _scrollFadeAlpha(t);
      if (alpha <= 0.01) continue;

      final depth = t * t;
      final baseY = horizonY + 8 + depth * (size.height - horizonY + 260);
      final scale = 0.16 + depth * 1.38;
      final roadProgress = (baseY - horizonY) / (size.height - horizonY);
      final roadHalfWidth = 105 + roadProgress * 315;

      final outlinePaint = Paint()
        ..color = _withAlpha(_outlineColor, alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * scale.clamp(0.45, 1.25);

      final shopSprite = _cityShopSprite;
      if (shopSprite != null) {
        final shopW = 190 * scale;
        final shopH = 268 * scale;
        final lateralOffset = roadHalfWidth + 145 * scale;
        final spritePaint = nightTintPaint(nightness(), spriteNightTint)
          ..color = Color.fromRGBO(255, 255, 255, alpha);
        for (final side in const [-1.0, 1.0]) {
          shopSprite.render(
            canvas,
            position: Vector2(cx + side * lateralOffset, baseY + 16 * scale),
            size: Vector2(shopW, shopH),
            anchor: Anchor.bottomCenter,
            overridePaint: spritePaint,
          );
        }
        continue;
      }
      final windowPaint = Paint()..color = _withAlpha(baseWindowColor, alpha);
      final lampPostPaint = Paint()
        ..color = _withAlpha(baseLampPostColor, alpha)
        ..strokeWidth = 7 * scale.clamp(0.35, 1.35)
        ..strokeCap = StrokeCap.round;
      final lampGlowPaint = Paint()
        ..color = _withAlpha(baseLampGlowColor, alpha);

      for (final side in const [-1.0, 1.0]) {
        // Streetlamp right along the sidewalk curb
        final lampX = cx + side * (roadHalfWidth + 30 * scale);
        final lampTopY = baseY - 102 * scale;
        canvas.drawLine(
          Offset(lampX, baseY),
          Offset(lampX, lampTopY),
          lampPostPaint,
        );
        canvas.drawCircle(
          Offset(lampX - side * 12 * scale, lampTopY),
          10 * scale,
          lampGlowPaint,
        );

        // Cheerful colorful shopfront/building behind the sidewalk with stable per-building color
        final paletteIdx = ((itemIndex + (side > 0 ? 2 : 0)) % 4 + 4) % 4;
        final rawColor = facadePalette[paletteIdx];
        final facadeColor =
            sleeping ? stage.dimGroundForWindDown(rawColor) : rawColor;
        final bWidth = 128 * scale;
        final bHeight = 148 * scale;
        final bx = cx + side * (roadHalfWidth + 128 * scale);
        final buildingRect = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(bx, baseY - bHeight / 2),
            width: bWidth,
            height: bHeight,
          ),
          Radius.circular(10 * scale),
        );
        canvas.drawRRect(
          buildingRect,
          Paint()..color = _withAlpha(facadeColor, alpha),
        );
        canvas.drawRRect(buildingRect, outlinePaint);

        // Windows on facade
        for (var row = 0; row < 2; row++) {
          for (var col = -1; col <= 1; col += 2) {
            final wx = bx + col * 28 * scale;
            final wy = baseY - bHeight + (34 + row * 42) * scale;
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(
                  center: Offset(wx, wy),
                  width: 24 * scale,
                  height: 26 * scale,
                ),
                Radius.circular(4 * scale),
              ),
              windowPaint,
            );
          }
        }
      }
    }
  }
}

/// Perspective-approaching themed obstacle synchronized with each Prompt.
class MoveAndGoObstacleComponent extends PositionComponent {
  /// Creates the approaching obstacle component bound to [controller].
  MoveAndGoObstacleComponent({required this.controller})
      : super(
          anchor: Anchor.topLeft,
          position: Vector2.zero(),
          size: Vector2(
            controller.viewportSize.width,
            controller.viewportSize.height,
          ),
        );

  /// Horizon baseline Y where obstacles first appear at `obstacleProgress == 0.0`.
  static const double horizonObstacleY = 382.0;

  /// Runner feet baseline Y where obstacles arrive at `obstacleProgress == 1.0`.
  static const double runnerContactY = 646.0;

  /// Minimum scale of a distant obstacle at the horizon.
  static const double horizonScale = 0.22;

  /// Full scale of an obstacle arriving at the runner.
  static const double arrivalScale = 1.05;

  /// Move & Go controller supplying active Prompt direction, obstacle kind, and approach progress.
  final MoveAndGoController controller;

  Map<MoveAndGoObstacleKind, Sprite> _sprites = const {};
  double _elapsed = 0;

  /// Number of obstacle sprites currently bound for rendering.
  int get loadedSpriteCount => _sprites.length;

  /// Binds decoded obstacle [sprites] keyed by [MoveAndGoObstacleKind].
  void bindSprites(Map<MoveAndGoObstacleKind, Sprite> sprites) {
    _sprites = sprites;
  }

  /// Current world Y coordinate of the approaching obstacle's ground contact point.
  double get currentObstacleY =>
      horizonObstacleY + _depthFor(controller.obstacleProgress) *
          (runnerContactY - horizonObstacleY);

  /// Current perspective scale of the approaching obstacle.
  double get currentObstacleScale =>
      horizonScale + _depthFor(controller.obstacleProgress) *
          (arrivalScale - horizonScale);

  double _depthFor(double progress) {
    if (progress <= 1.0) {
      final p = progress.clamp(0.0, 1.0);
      return 0.35 * p + 0.65 * p * p;
    }
    return 1.0 + (progress - 1.0) * 1.65;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    if (controller.isSleeping || controller.isCelebrating) return;

    final direction = controller.currentDirection;
    final kind = controller.currentObstacleKind;
    final cx = size.x / 2;

    final obstacleAlpha = _computeObstacleAlpha();
    if (obstacleAlpha > 0.01) {
      final obstacleY = currentObstacleY;
      final obstacleScale = currentObstacleScale;
      final nudgeAside = controller.isStumbled
          ? (direction == MoveDirection.left ? 40.0 : -40.0) *
              controller.stumblePhaseProgress
          : 0.0;

      canvas.save();
      if (obstacleAlpha < 0.99) {
        canvas.saveLayer(
          Rect.fromLTWH(0, 0, size.x, size.y),
          Paint()..color = Color.fromRGBO(255, 255, 255, obstacleAlpha),
        );
      }
      final swayY = controller.isStumbled ? 0.0 : math.sin(_elapsed * 2.4) * 1.8;
      canvas.translate(cx + nudgeAside, obstacleY + swayY);
      canvas.scale(obstacleScale, obstacleScale);

      final obstacleSprite = _sprites[kind];
      if (obstacleSprite != null) {
        _renderObstacleSprite(
          canvas,
          kind,
          obstacleSprite,
          onRightSide: direction == MoveDirection.left,
        );
      } else {
        switch (kind) {
          case MoveAndGoObstacleKind.forestLog:
            _renderForestLog(canvas);
          case MoveAndGoObstacleKind.forestBranch:
            _renderForestBranch(canvas);
          case MoveAndGoObstacleKind.forestLogArch:
            _renderForestLogArch(canvas);
          case MoveAndGoObstacleKind.forestBoulder:
            _renderForestBoulder(
              canvas,
              onRightSide: direction == MoveDirection.left,
            );
          case MoveAndGoObstacleKind.cityCar:
            _renderCityCar(
              canvas,
              onRightSide: direction == MoveDirection.left,
            );
          case MoveAndGoObstacleKind.cityPerson:
            _renderCityPerson(
              canvas,
              onRightSide: direction == MoveDirection.left,
            );
          case MoveAndGoObstacleKind.cityPet:
            _renderCityPet(canvas);
          case MoveAndGoObstacleKind.cityAwning:
            _renderCityAwning(canvas);
          case MoveAndGoObstacleKind.cityTrafficLight:
            _renderCityTrafficLight(canvas);
        }
      }

      if (obstacleAlpha < 0.99) {
        canvas.restore();
      }
      canvas.restore();
    }
  }

  double _computeObstacleAlpha() {
    if (controller.isStumbled) {
      if (controller.runnerPose == RunnerPose.jumpingBackUp) return 0.0;
      return (1.0 - controller.stumblePhaseProgress * 1.6).clamp(0.0, 0.75);
    }
    final p = controller.obstacleProgress;
    if (p < 0.08) {
      return (0.45 + (p / 0.08) * 0.55).clamp(0.0, 1.0);
    }
    if (p > 1.05) {
      return (1.0 - (p - 1.05) / 0.35).clamp(0.0, 1.0);
    }
    return 1.0;
  }

  void _renderObstacleSprite(
    Canvas canvas,
    MoveAndGoObstacleKind kind,
    Sprite sprite, {
    required bool onRightSide,
  }) {
    final sideX = onRightSide ? 116.0 : -116.0;
    final (pos, spriteSize, anchor, flipX) = switch (kind) {
      MoveAndGoObstacleKind.forestBoulder => (
          Vector2(sideX, 8),
          Vector2(210, 166),
          Anchor.bottomCenter,
          false,
        ),
      MoveAndGoObstacleKind.forestLog => (
          Vector2(0, 12),
          Vector2(300, 164),
          Anchor.bottomCenter,
          false,
        ),
      MoveAndGoObstacleKind.forestBranch => (
          Vector2(0, -172),
          Vector2(360, 154),
          Anchor.center,
          false,
        ),
      MoveAndGoObstacleKind.forestLogArch => (
          Vector2(0, 14),
          Vector2(340, 185),
          Anchor.bottomCenter,
          false,
        ),
      MoveAndGoObstacleKind.cityCar => (
          Vector2(sideX, 8),
          Vector2(236, 138),
          Anchor.bottomCenter,
          onRightSide,
        ),
      MoveAndGoObstacleKind.cityPet => (
          Vector2(0, 10),
          Vector2(180, 187),
          Anchor.bottomCenter,
          false,
        ),
      MoveAndGoObstacleKind.cityAwning => (
          Vector2(0, -172),
          Vector2(360, 220),
          Anchor.center,
          false,
        ),
      MoveAndGoObstacleKind.cityTrafficLight => (
          Vector2(0, 10),
          Vector2(106, 250),
          Anchor.bottomCenter,
          false,
        ),
      MoveAndGoObstacleKind.cityPerson => (
          Vector2(sideX, 8),
          Vector2(119, 220),
          Anchor.bottomCenter,
          false,
        ),
    };

    if (flipX) {
      canvas.save();
      canvas.translate(pos.x, pos.y);
      canvas.scale(-1, 1);
      sprite.render(canvas, size: spriteSize, anchor: anchor);
      canvas.restore();
    } else {
      sprite.render(canvas, position: pos, size: spriteSize, anchor: anchor);
    }
  }

  void _renderForestBoulder(Canvas canvas, {required bool onRightSide}) {
    final obstacleX = onRightSide ? 116.0 : -116.0;
    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(obstacleX, 4), width: 158, height: 32),
      Paint()..color = const Color(0x33000000),
    );

    // Forest bush beside boulder
    final bushX = obstacleX + (onRightSide ? 42.0 : -42.0);
    canvas.drawCircle(
      Offset(bushX, -28),
      36,
      Paint()..color = const Color(0xFF43A047),
    );
    canvas.drawCircle(Offset(bushX, -28), 36, outlinePaint);

    // Chunky gray-blue boulder
    final boulderRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(obstacleX, -38), width: 136, height: 84),
      const Radius.circular(36),
    );
    canvas.drawRRect(boulderRect, Paint()..color = const Color(0xFF90A4AE));
    canvas.drawRRect(boulderRect, outlinePaint);

    // Facet highlight
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(obstacleX - 24, -56),
        width: 42,
        height: 20,
      ),
      Paint()..color = const Color(0x66ECEFF1),
    );

    // Small mossy stone perched naturally beside the boulder
    final pebbleX = obstacleX + (onRightSide ? -44.0 : 44.0);
    final pebbleRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(pebbleX, -14), width: 46, height: 30),
      const Radius.circular(14),
    );
    canvas.drawRRect(pebbleRect, Paint()..color = const Color(0xFF78909C));
    canvas.drawRRect(pebbleRect, outlinePaint);

    // Natural woodland moss cushion & leaf tuft on top of the boulder
    canvas.drawOval(
      Rect.fromCenter(center: Offset(obstacleX + 10, -78), width: 68, height: 22),
      Paint()..color = const Color(0xFF66BB6A),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(obstacleX + 10, -78), width: 68, height: 22),
      outlinePaint,
    );
    final leftLeaf = Path()
      ..moveTo(obstacleX + 6, -84)
      ..quadraticBezierTo(obstacleX - 18, -110, obstacleX - 28, -90)
      ..quadraticBezierTo(obstacleX - 12, -80, obstacleX + 6, -84)
      ..close();
    final rightLeaf = Path()
      ..moveTo(obstacleX + 12, -84)
      ..quadraticBezierTo(obstacleX + 32, -114, obstacleX + 44, -92)
      ..quadraticBezierTo(obstacleX + 26, -80, obstacleX + 12, -84)
      ..close();
    final leafPaint = Paint()..color = const Color(0xFF43A047);
    canvas.drawPath(leftLeaf, leafPaint);
    canvas.drawPath(leftLeaf, outlinePaint);
    canvas.drawPath(rightLeaf, leafPaint);
    canvas.drawPath(rightLeaf, outlinePaint);
  }

  void _renderForestLog(Canvas canvas) {
    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;

    // Splashy puddle beneath log
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 8), width: 340, height: 52),
      Paint()..color = const Color(0xFF4FC3F7),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-52, 2), width: 96, height: 16),
      Paint()..color = const Color(0xB3E1F5FE),
    );

    // Fallen mossy log
    final logRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, -24), width: 290, height: 56),
      const Radius.circular(26),
    );
    canvas.drawRRect(logRect, Paint()..color = const Color(0xFF8D6E63));
    canvas.drawRRect(logRect, outlinePaint);

    // Wood end grain
    canvas.drawCircle(
      const Offset(-118, -24),
      19,
      Paint()..color = const Color(0xFFD7CCC8),
    );
    canvas.drawCircle(
      const Offset(-118, -24),
      9,
      Paint()
        ..color = const Color(0xFF8D6E63)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Moss tufts & cute mushroom
    canvas.drawCircle(
      const Offset(54, -48),
      17,
      Paint()..color = const Color(0xFF66BB6A),
    );
    canvas.drawCircle(
      const Offset(78, -44),
      13,
      Paint()..color = const Color(0xFF81C784),
    );
    canvas.drawRect(
      Rect.fromCenter(center: const Offset(-26, -54), width: 10, height: 14),
      Paint()..color = const Color(0xFFFFF8E1),
    );
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(-26, -60), width: 28, height: 22),
      math.pi,
      math.pi,
      true,
      Paint()..color = const Color(0xFFFF5252),
    );
  }

  void _renderForestBranch(Canvas canvas) {
    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final barkPaint = Paint()..color = const Color(0xFF6D4C41);
    final barkLightPaint = Paint()..color = const Color(0xFF8D6E63);
    final mossPaint = Paint()..color = const Color(0xFF66BB6A);
    final deepLeafPaint = Paint()..color = const Color(0xFF2E7D32);
    final leafPaint = Paint()..color = const Color(0xFF43A047);
    final brightLeafPaint = Paint()..color = const Color(0xFF81C784);
    final flowerPaint = Paint()..color = const Color(0xFFFFCA28);

    // Ground shadows under both chunky woodland tree trunks
    for (final side in const [-196.0, 196.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(side, 6), width: 92, height: 24),
        Paint()..color = const Color(0x33000000),
      );
    }

    // Two chunky mossy tree trunks flanking the trail with flared roots
    for (final side in const [-196.0, 196.0]) {
      final trunkPath = Path()
        ..moveTo(side - 34, 4)
        ..quadraticBezierTo(side - 26, -24, side - 24, -158)
        ..lineTo(side + 24, -158)
        ..quadraticBezierTo(side + 26, -24, side + 34, 4)
        ..close();
      canvas.drawPath(trunkPath, barkPaint);
      canvas.drawPath(trunkPath, outlinePaint);

      // Bark grain lines
      final grainPaint = Paint()
        ..color = const Color(0xFF4E342E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(side - 8, -22),
        Offset(side - 6, -118),
        grainPaint,
      );
      canvas.drawLine(
        Offset(side + 9, -40),
        Offset(side + 7, -130),
        grainPaint,
      );

      // Moss patch hugging the trunk base
      canvas.drawOval(
        Rect.fromCenter(center: Offset(side, -12), width: 52, height: 22),
        mossPaint,
      );
    }

    // Thick gnarled overhanging tree bough spanning across at head height
    final boughPath = Path()
      ..moveTo(-214, -152)
      ..quadraticBezierTo(-96, -172, 0, -156)
      ..quadraticBezierTo(104, -142, 214, -156)
      ..lineTo(214, -122)
      ..quadraticBezierTo(98, -110, 0, -124)
      ..quadraticBezierTo(-102, -138, -214, -118)
      ..close();
    canvas.drawPath(boughPath, barkLightPaint);
    canvas.drawPath(boughPath, outlinePaint);

    // Subtle knot on the bough
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-46, -140), width: 22, height: 12),
      Paint()
        ..color = const Color(0xFF4E342E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Hanging leafy vines dangling slightly to head height with big clear gap below
    final vinePaint = Paint()
      ..color = const Color(0xFF2E7D32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    for (final vx in const [-128.0, -44.0, 48.0, 126.0]) {
      final sway = math.sin(_elapsed * 3.0 + vx * 0.03) * 4.0;
      final vinePath = Path()
        ..moveTo(vx, -126)
        ..quadraticBezierTo(vx + sway, -114, vx + sway * 1.4, -104);
      canvas.drawPath(vinePath, vinePaint);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(vx + sway * 1.4, -102),
          width: 18,
          height: 11,
        ),
        brightLeafPaint,
      );
    }

    // Lush layered foliage canopy along the overhanging bough
    for (var i = -3; i <= 3; i++) {
      final lx = i * 58.0;
      final ly = -164 + (i.isEven ? -10.0 : 4.0);
      canvas.drawCircle(Offset(lx, ly), 34, deepLeafPaint);
      canvas.drawCircle(Offset(lx, ly), 34, outlinePaint);
    }
    for (var i = -3; i <= 3; i++) {
      final lx = i * 54.0 + (i.isEven ? 6.0 : -6.0);
      final ly = -146 + (i.isEven ? -8.0 : 12.0);
      canvas.drawCircle(Offset(lx, ly), 27, leafPaint);
      canvas.drawCircle(Offset(lx, ly), 27, outlinePaint);
      if (i.isOdd) {
        canvas.drawCircle(Offset(lx, ly - 2), 8, flowerPaint);
      } else {
        canvas.drawCircle(Offset(lx - 7, ly - 8), 10, brightLeafPaint);
      }
    }
  }

  void _renderForestLogArch(Canvas canvas) {
    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final rockPaint = Paint()..color = const Color(0xFF78909C);
    final rockHighlight = Paint()..color = const Color(0xFFB0BEC5);
    final logPaint = Paint()..color = const Color(0xFF8D6E63);
    final logShadowPaint = Paint()..color = const Color(0xFF5D4037);
    final mossPaint = Paint()..color = const Color(0xFF66BB6A);
    final fernPaint = Paint()..color = const Color(0xFF43A047);

    // Ground shadows under left and right rocky banks
    for (final side in const [-192.0, 192.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(side, 6), width: 120, height: 28),
        Paint()..color = const Color(0x33000000),
      );
    }

    // Left and right mossy rocky banks supporting the fallen hollow log arch
    for (final side in const [-1.0, 1.0]) {
      final bx = side * 192.0;
      final bankPath = Path()
        ..moveTo(bx - side * 42, 4)
        ..quadraticBezierTo(bx - side * 52, -76, bx - side * 24, -124)
        ..lineTo(bx + side * 46, -124)
        ..quadraticBezierTo(bx + side * 62, -56, bx + side * 54, 4)
        ..close();
      canvas.drawPath(bankPath, rockPaint);
      canvas.drawPath(bankPath, outlinePaint);

      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(bx - side * 12, -52),
          width: 34,
          height: 18,
        ),
        rockHighlight,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(bx, -118), width: 82, height: 22),
        mossPaint,
      );
    }

    // Arched fallen hollow tree trunk spanning overhead with a clear tunnel gap below
    final archPath = Path()
      ..moveTo(-216, -114)
      ..quadraticBezierTo(0, -196, 216, -114)
      ..lineTo(202, -78)
      ..quadraticBezierTo(0, -142, -202, -78)
      ..close();
    canvas.drawPath(archPath, logPaint);
    canvas.drawPath(archPath, outlinePaint);

    // Darker underside curve emphasizing the open tunnel clearance underneath
    final undersideArc = Path()
      ..moveTo(-194, -84)
      ..quadraticBezierTo(0, -146, 194, -84);
    canvas.drawPath(
      undersideArc,
      Paint()
        ..color = logShadowPaint.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );

    // Wood end-grain rings at the broken left end of the fallen log
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-209, -96), width: 22, height: 38),
      Paint()..color = const Color(0xFFD7CCC8),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-209, -96), width: 22, height: 38),
      outlinePaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-209, -96), width: 10, height: 18),
      Paint()
        ..color = const Color(0xFF8D6E63)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Bark streaks curving along the arch
    final barkLinePaint = Paint()
      ..color = const Color(0xFF5D4037)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(0, -40), width: 290, height: 205),
      math.pi * 1.18,
      math.pi * 0.28,
      false,
      barkLinePaint,
    );
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(0, -32), width: 280, height: 195),
      math.pi * 1.54,
      math.pi * 0.28,
      false,
      barkLinePaint,
    );

    // Woodland moss, hanging ferns, and cute spotted red mushrooms on top of the arch
    for (final (mx, my, r) in const [
      (-86.0, -144.0, 20.0),
      (-60.0, -150.0, 16.0),
      (56.0, -148.0, 22.0),
      (84.0, -142.0, 16.0),
    ]) {
      canvas.drawCircle(Offset(mx, my), r, mossPaint);
      canvas.drawCircle(Offset(mx, my), r, outlinePaint);
    }

    // Hanging fern fronds on either side of the arch crown
    for (final (fx, fy, dir) in const [
      (-118.0, -124.0, -1.0),
      (116.0, -124.0, 1.0),
    ]) {
      final fern = Path()
        ..moveTo(fx, fy)
        ..quadraticBezierTo(fx + dir * 24, fy + 10, fx + dir * 18, fy + 26)
        ..quadraticBezierTo(fx + dir * 4, fy + 16, fx, fy)
        ..close();
      canvas.drawPath(fern, fernPaint);
      canvas.drawPath(fern, outlinePaint);
    }

    // Two cheerful woodland mushrooms perched atop the arch
    for (final (shroomX, shroomY, scale) in const [
      (-12.0, -158.0, 1.0),
      (22.0, -154.0, 0.78),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(shroomX, shroomY - 6 * scale),
            width: 12 * scale,
            height: 18 * scale,
          ),
          Radius.circular(4 * scale),
        ),
        Paint()..color = const Color(0xFFFFF8E1),
      );
      final capRect = Rect.fromCenter(
        center: Offset(shroomX, shroomY - 14 * scale),
        width: 34 * scale,
        height: 26 * scale,
      );
      canvas.drawArc(
        capRect,
        math.pi,
        math.pi,
        true,
        Paint()..color = const Color(0xFFFF5252),
      );
      canvas.drawArc(capRect, math.pi, math.pi, true, outlinePaint);
      canvas.drawCircle(
        Offset(shroomX - 5 * scale, shroomY - 21 * scale),
        3.5 * scale,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      canvas.drawCircle(
        Offset(shroomX + 6 * scale, shroomY - 19 * scale),
        2.8 * scale,
        Paint()..color = const Color(0xFFFFFFFF),
      );
    }
  }

  void _renderCityCar(Canvas canvas, {required bool onRightSide}) {
    final x = onRightSide ? 118.0 : -118.0;
    final bodyColor =
        onRightSide ? const Color(0xFFFF5252) : const Color(0xFF29B6F6);
    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, 6), width: 176, height: 30),
      Paint()..color = const Color(0x44000000),
    );

    // Tires
    final tirePaint = Paint()..color = const Color(0xFF263238);
    for (final tx in [x - 56.0, x + 56.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(tx, -16), width: 32, height: 36),
          const Radius.circular(10),
        ),
        tirePaint,
      );
    }

    // Side mirrors
    for (final mx in [x - 76.0, x + 76.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(mx, -82), width: 22, height: 14),
          const Radius.circular(6),
        ),
        Paint()..color = bodyColor,
      );
    }

    // Cabin / roof
    final roofRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x, -98), width: 118, height: 64),
      const Radius.circular(24),
    );
    canvas.drawRRect(roofRect, Paint()..color = bodyColor);
    canvas.drawRRect(roofRect, outlinePaint);

    // Windshield with diagonal highlight
    final windshieldRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x, -98), width: 92, height: 38),
      const Radius.circular(12),
    );
    canvas.drawRRect(windshieldRect, Paint()..color = const Color(0xFFB3E5FC));
    canvas.drawRRect(windshieldRect, outlinePaint);
    canvas.drawLine(
      Offset(x - 24, -110),
      Offset(x - 8, -86),
      Paint()
        ..color = const Color(0xAAFFFFFF)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );

    // Main hood & body
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x, -50), width: 162, height: 64),
      const Radius.circular(20),
    );
    canvas.drawRRect(bodyRect, Paint()..color = bodyColor);
    canvas.drawRRect(bodyRect, outlinePaint);

    // Cheerful round headlights
    final headlightPaint = Paint()..color = const Color(0xFFFFF176);
    for (final hx in [x - 52.0, x + 52.0]) {
      canvas.drawCircle(Offset(hx, -52), 14, headlightPaint);
      canvas.drawCircle(Offset(hx, -52), 14, outlinePaint);
    }

    // Silver grille & front bumper
    final grilleRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x, -46), width: 52, height: 22),
      const Radius.circular(8),
    );
    canvas.drawRRect(grilleRect, Paint()..color = const Color(0xFFECEFF1));
    canvas.drawRRect(grilleRect, outlinePaint);
  }

  void _renderCityPerson(Canvas canvas, {required bool onRightSide}) {
    final x = onRightSide ? 114.0 : -114.0;
    final walkBob = math.sin(_elapsed * 7.5) * 4.0;
    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, 4), width: 92, height: 22),
      Paint()..color = const Color(0x33000000),
    );

    // Legs & sneakers
    final pantsPaint = Paint()
      ..color = const Color(0xFF3949AB)
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(x - 14, -46 + walkBob),
      Offset(x - 16, -6),
      pantsPaint,
    );
    canvas.drawLine(
      Offset(x + 14, -46 + walkBob),
      Offset(x + 16, -6),
      pantsPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x - 18, -4), width: 26, height: 14),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x + 18, -4), width: 26, height: 14),
      Paint()..color = const Color(0xFFFFFFFF),
    );

    // Bright yellow shopping tote bag in hand
    final bagX = x + (onRightSide ? -46.0 : 46.0);
    final bagRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(bagX, -42 + walkBob), width: 32, height: 34),
      const Radius.circular(6),
    );
    canvas.drawRRect(bagRect, Paint()..color = const Color(0xFFFFCA28));
    canvas.drawRRect(bagRect, outlinePaint);

    // Colorful sweater torso
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x, -80 + walkBob), width: 62, height: 64),
      const Radius.circular(22),
    );
    canvas.drawRRect(torsoRect, Paint()..color = const Color(0xFF26A69A));
    canvas.drawRRect(torsoRect, outlinePaint);
    canvas.drawLine(
      Offset(x - 26, -80 + walkBob),
      Offset(x + 26, -80 + walkBob),
      Paint()
        ..color = const Color(0xFFFFF176)
        ..strokeWidth = 10,
    );

    // Friendly head & smiling face
    final headCenter = Offset(x, -134 + walkBob);
    canvas.drawCircle(headCenter, 30, Paint()..color = const Color(0xFFFFCC80));
    canvas.drawCircle(headCenter, 30, outlinePaint);
    canvas.drawCircle(
      headCenter.translate(-10, -4),
      4,
      Paint()..color = _outlineColor,
    );
    canvas.drawCircle(
      headCenter.translate(10, -4),
      4,
      Paint()..color = _outlineColor,
    );
    final smile = Path()
      ..moveTo(headCenter.dx - 10, headCenter.dy + 8)
      ..quadraticBezierTo(
        headCenter.dx,
        headCenter.dy + 18,
        headCenter.dx + 10,
        headCenter.dy + 8,
      );
    canvas.drawPath(smile, outlinePaint);

    // Cheerful striped sun beanie / hat
    final hatPath = Path()
      ..addArc(
        Rect.fromCenter(
          center: headCenter.translate(0, -10),
          width: 62,
          height: 44,
        ),
        math.pi,
        math.pi,
      )
      ..close();
    canvas.drawPath(hatPath, Paint()..color = const Color(0xFFEC407A));
    canvas.drawPath(hatPath, outlinePaint);
    canvas.drawCircle(
      headCenter.translate(0, -34),
      8,
      Paint()..color = const Color(0xFFFFF176),
    );
  }

  void _renderCityPet(Canvas canvas) {
    final trot = math.sin(_elapsed * 10.0);
    final bobY = trot.abs() * -8.0;
    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 6), width: 174, height: 28),
      Paint()..color = const Color(0x33000000),
    );

    // Wagging tail
    final tailWag = math.sin(_elapsed * 14.0) * 14.0;
    canvas.drawLine(
      Offset(-66, -48 + bobY),
      Offset(-92 + tailWag * 0.3, -84 + bobY + tailWag * 0.4),
      Paint()
        ..color = const Color(0xFFFFB74D)
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round,
    );

    // Trotting paws
    final pawPaint = Paint()
      ..color = const Color(0xFFFFB74D)
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(-44, -30 + bobY),
      Offset(-52 + trot * 10, -4),
      pawPaint,
    );
    canvas.drawLine(
      Offset(-18, -30 + bobY),
      Offset(-14 - trot * 10, -4),
      pawPaint,
    );
    canvas.drawLine(
      Offset(28, -30 + bobY),
      Offset(22 + trot * 10, -4),
      pawPaint,
    );
    canvas.drawLine(
      Offset(52, -30 + bobY),
      Offset(58 - trot * 10, -4),
      pawPaint,
    );

    // Plump golden spotted puppy body
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, -44 + bobY), width: 140, height: 58),
      const Radius.circular(28),
    );
    canvas.drawRRect(bodyRect, Paint()..color = const Color(0xFFFFCA28));
    canvas.drawRRect(bodyRect, outlinePaint);

    // Cute brown puppy spots
    canvas.drawCircle(
      Offset(-22, -48 + bobY),
      15,
      Paint()..color = const Color(0xFF8D6E63),
    );
    canvas.drawCircle(
      Offset(12, -36 + bobY),
      11,
      Paint()..color = const Color(0xFF8D6E63),
    );

    // Red collar & shiny gold tag
    canvas.drawLine(
      Offset(48, -62 + bobY),
      Offset(58, -32 + bobY),
      Paint()
        ..color = const Color(0xFFFF5252)
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(60, -26 + bobY),
      7,
      Paint()..color = const Color(0xFFFFEE58),
    );

    // Puppy head, floppy ears, nose, happy tongue
    final headCenter = Offset(72, -68 + bobY);
    canvas.drawCircle(headCenter, 34, Paint()..color = const Color(0xFFFFCA28));
    canvas.drawCircle(headCenter, 34, outlinePaint);

    // Floppy brown ear
    final earRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: headCenter.translate(-22, 6),
        width: 24,
        height: 44,
      ),
      const Radius.circular(12),
    );
    canvas.drawRRect(earRect, Paint()..color = const Color(0xFF8D6E63));
    canvas.drawRRect(earRect, outlinePaint);

    // Friendly eye, dark nose, pink tongue
    canvas.drawCircle(
      headCenter.translate(8, -8),
      5.5,
      Paint()..color = _outlineColor,
    );
    canvas.drawCircle(
      headCenter.translate(28, -2),
      7,
      Paint()..color = _outlineColor,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: headCenter.translate(20, 16),
        width: 12,
        height: 16,
      ),
      Paint()..color = const Color(0xFFFF80AB),
    );
  }

  void _renderCityAwning(Canvas canvas) {
    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Ground shadows under both cafe canopy poles
    for (final side in const [-198.0, 198.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(side, 6), width: 66, height: 20),
        Paint()..color = const Color(0x33000000),
      );
    }

    // Red-and-white striped sidewalk cafe poles with round finial caps and bases
    for (final side in const [-198.0, 198.0]) {
      final baseRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(side, -6), width: 42, height: 16),
        const Radius.circular(6),
      );
      canvas.drawRRect(baseRect, Paint()..color = const Color(0xFF455A64));
      canvas.drawRRect(baseRect, outlinePaint);

      final poleRect = Rect.fromCenter(
        center: Offset(side, -92),
        width: 22,
        height: 164,
      );
      canvas.drawRect(poleRect, Paint()..color = const Color(0xFFFFFFFF));
      for (var band = 0; band < 5; band++) {
        final by = -168.0 + band * 32.0;
        canvas.drawRect(
          Rect.fromLTWH(side - 11, by, 22, 16),
          Paint()..color = const Color(0xFFFF5252),
        );
      }
      canvas.drawRect(poleRect, outlinePaint);

      // Decorative gold pole finial cap
      canvas.drawCircle(
        Offset(side, -180),
        13,
        Paint()..color = const Color(0xFFFFD54F),
      );
      canvas.drawCircle(Offset(side, -180), 13, outlinePaint);
    }

    // Festive red-and-white striped sidewalk cafe canopy with scalloped valance at head height
    const stripeCount = 8;
    const totalWidth = 416.0;
    const stripeWidth = totalWidth / stripeCount;
    const canopyTop = -176.0;
    const canopyBottom = -126.0;
    const valanceRadius = stripeWidth / 2;

    for (var i = 0; i < stripeCount; i++) {
      final sx = -totalWidth / 2 + i * stripeWidth;
      final fillColor = i.isEven
          ? const Color(0xFFFF5252)
          : const Color(0xFFFFFFFF);
      final shadeColor = i.isEven
          ? const Color(0xFFE53935)
          : const Color(0xFFECEFF1);

      // Sloped upper awning stripe
      canvas.drawRect(
        Rect.fromLTWH(sx, canopyTop, stripeWidth, canopyBottom - canopyTop),
        Paint()..color = fillColor,
      );

      // Scalloped hanging valance lobe right at head height (y ~ -115..-126)
      final lobeRect = Rect.fromCircle(
        center: Offset(sx + valanceRadius, canopyBottom),
        radius: valanceRadius * 0.65,
      );
      canvas.drawArc(lobeRect, 0, math.pi, true, Paint()..color = shadeColor);
      canvas.drawArc(lobeRect, 0, math.pi, false, outlinePaint);

      if (i > 0) {
        canvas.drawLine(
          Offset(sx, canopyTop),
          Offset(sx, canopyBottom),
          Paint()
            ..color = const Color(0x55263238)
            ..strokeWidth = 2.5,
        );
      }
    }

    // Crisp outer frame & top header bar of the cafe canopy
    canvas.drawRect(
      const Rect.fromLTWH(
        -totalWidth / 2,
        canopyTop,
        totalWidth,
        canopyBottom - canopyTop,
      ),
      outlinePaint,
    );
    final headerRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-totalWidth / 2 - 6, canopyTop - 10, totalWidth + 12, 14),
      const Radius.circular(6),
    );
    canvas.drawRRect(headerRect, Paint()..color = const Color(0xFFFFD54F));
    canvas.drawRRect(headerRect, outlinePaint);
  }

  void _renderCityTrafficLight(Canvas canvas) {
    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final steelPaint = Paint()..color = const Color(0xFF78909C);
    final darkSteelPaint = Paint()..color = const Color(0xFF455A64);

    // Ground shadows under left and right gantry poles
    for (final side in const [-198.0, 198.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(side, 6), width: 70, height: 20),
        Paint()..color = const Color(0x33000000),
      );
    }

    // Left and right metallic city signal gantry poles with concrete footings
    for (final side in const [-198.0, 198.0]) {
      final footing = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(side, -9), width: 46, height: 22),
        const Radius.circular(6),
      );
      canvas.drawRRect(footing, Paint()..color = const Color(0xFFB0BEC5));
      canvas.drawRRect(footing, outlinePaint);

      final poleRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(side, -98), width: 22, height: 164),
        const Radius.circular(6),
      );
      canvas.drawRRect(poleRect, steelPaint);
      canvas.drawRRect(poleRect, outlinePaint);
    }

    // Yellow-and-black striped horizontal overhead gantry beam
    const beamRect = Rect.fromLTWH(-210, -176, 420, 26);
    final beamRRect = RRect.fromRectAndRadius(
      beamRect,
      const Radius.circular(8),
    );
    canvas.save();
    canvas.clipRRect(beamRRect);
    canvas.drawRect(beamRect, Paint()..color = const Color(0xFFFFCA28));
    final stripePaint = Paint()..color = const Color(0xFF263238);
    for (var sx = -230.0; sx <= 230.0; sx += 38.0) {
      final diag = Path()
        ..moveTo(sx, -178)
        ..lineTo(sx + 18, -178)
        ..lineTo(sx + 4, -148)
        ..lineTo(sx - 14, -148)
        ..close();
      canvas.drawPath(diag, stripePaint);
    }
    canvas.restore();
    canvas.drawRRect(beamRRect, outlinePaint);

    // Chunky central horizontal traffic light housing hanging right over the lane at head height
    final housingRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, -138), width: 174, height: 64),
      const Radius.circular(18),
    );
    canvas.drawRRect(housingRect, darkSteelPaint);
    canvas.drawRRect(housingRect, outlinePaint);

    // Three bright glowing traffic signal lenses: red, yellow, green
    const lights = [
      (-52.0, Color(0xFFFF5252), Color(0x66FF5252)),
      (0.0, Color(0xFFFFD54F), Color(0x66FFD54F)),
      (52.0, Color(0xFF66BB6A), Color(0x6666BB6A)),
    ];
    for (final (lx, color, glow) in lights) {
      final center = Offset(lx, -138);
      // Soft glowing halo
      canvas.drawCircle(center, 25, Paint()..color = glow);
      // Signal lens
      canvas.drawCircle(center, 18, Paint()..color = color);
      canvas.drawCircle(center, 18, outlinePaint);
      // Glossy reflection dot
      canvas.drawCircle(
        center.translate(-5, -5),
        5,
        Paint()..color = const Color(0xAAFFFFFF),
      );
      // Dark hood visor arch over each lens
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: 21),
        math.pi * 1.12,
        math.pi * 0.76,
        false,
        Paint()
          ..color = _outlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      );
    }
  }
}

/// Cheerful rear-facing animated trail runner with backpack, directional moves, and stumble recovery.
class TrailRunnerComponent extends PositionComponent {
  /// Creates the behind-the-runner component driven by [controller].
  TrailRunnerComponent({required this.controller})
      : super(
          anchor: Anchor.center,
          position: Vector2(
            controller.runnerPosition.dx,
            controller.runnerPosition.dy,
          ),
          size: Vector2(220, 260),
        );

  /// Move & Go controller supplying runner pose, reaction/stumble progress, and sleep state.
  final MoveAndGoController controller;

  double _elapsed = 0;

  /// Plays a lively squash-and-stretch bounce tween on the trail runner.
  void playBounce({Vector2? targetScale}) {
    stage.playBounceEffect(
      this,
      targetScale: targetScale ?? Vector2(1.14, 0.88),
      duration: 0.14,
      reverseDuration: 0.16,
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    final pose = controller.runnerPose;
    final sleeping = controller.isSleeping;
    final cx = size.x / 2;
    final cy = size.y * 0.56;

    final (offsetX, offsetY, tilt, squashY) = _poseTransform(pose);
    final jumpAltitude = offsetY < 0 ? (-offsetY / 160.0).clamp(0.0, 1.0) : 0.0;
    final shadowScale = 1.0 - jumpAltitude * 0.45;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + offsetX, size.y - 24),
        width: 122 * shadowScale,
        height: 28 * shadowScale,
      ),
      Paint()..color = const Color(0x33000000),
    );

    canvas.save();
    canvas.translate(cx + offsetX, cy + offsetY);
    canvas.rotate(tilt);
    canvas.scale(1.0 / math.sqrt(squashY), squashY);

    if (pose == RunnerPose.celebrateDance) {
      _renderRainbowHalo(canvas);
    }

    if (sleeping) {
      _renderSleepingRunner(canvas);
    } else if (pose == RunnerPose.fallenRubbingHead) {
      _renderFallenRubbingHeadRunner(canvas);
    } else {
      _renderRearFacingRunner(canvas, pose);
    }

    canvas.restore();

    if (sleeping) {
      stage.renderSleepCue(canvas, centerX: cx, top: 34);
    }
  }

  (double, double, double, double) _poseTransform(RunnerPose pose) {
    final jogBob = math.sin(_elapsed * 11.0).abs() * -10.0;
    final reactArc = math.sin(
      controller.reactionProgress.clamp(0.0, 1.0) * math.pi,
    );
    // Keep a generous hold near the peak so dodging/jumping/ducking reads boldly.
    final reactWeight = controller.isReacting
        ? math.max(0.55, reactArc)
        : 1.0;
    final jumpBackArc = math.sin(
      controller.stumblePhaseProgress.clamp(0.0, 1.0) * math.pi,
    );

    return switch (pose) {
      RunnerPose.jogging => (0.0, jogBob, math.sin(_elapsed * 5.5) * 0.04, 1.0),
      RunnerPose.dodgeLeft => (
          -178.0 * reactWeight,
          -26.0 * reactArc,
          -0.24 * reactWeight,
          1.02,
        ),
      RunnerPose.dodgeRight => (
          178.0 * reactWeight,
          -26.0 * reactArc,
          0.24 * reactWeight,
          1.02,
        ),
      RunnerPose.jumpUp => (
          0.0,
          -158.0 * reactWeight,
          math.sin(_elapsed * 14.0) * 0.05,
          1.12,
        ),
      RunnerPose.duckDown => (
          0.0,
          48.0 * reactWeight,
          0.0,
          1.0 - 0.34 * reactWeight,
        ),
      RunnerPose.wiggleLeft => (-34.0, -6.0, -0.14, 0.96),
      RunnerPose.wiggleRight => (34.0, -6.0, 0.14, 0.96),
      RunnerPose.wiggleUp => (0.0, -32.0, 0.0, 1.06),
      RunnerPose.wiggleDown => (0.0, 18.0, 0.0, 0.86),
      RunnerPose.fallenRubbingHead => (
          0.0,
          52.0,
          -0.12 + math.sin(_elapsed * 6.0) * 0.03,
          0.92,
        ),
      RunnerPose.jumpingBackUp => (
          0.0,
          -105.0 * jumpBackArc,
          0.0,
          1.0 + 0.14 * jumpBackArc,
        ),
      RunnerPose.celebrateDance => (
          math.sin(_elapsed * 12.0) * 28.0,
          -math.sin(_elapsed * 10.0).abs() * 58.0,
          math.sin(_elapsed * 12.0) * 0.18,
          1.05,
        ),
      RunnerPose.sleeping => (0.0, 34.0, 0.0, 0.92),
    };
  }

  void _renderRainbowHalo(Canvas canvas) {
    canvas.drawCircle(
      const Offset(0, -18),
      106,
      Paint()..color = const Color(0x22FFF3C4),
    );
    canvas.drawCircle(
      const Offset(0, -18),
      84,
      Paint()..color = const Color(0x33FFE08A),
    );
  }

  void _renderRearFacingRunner(Canvas canvas, RunnerPose pose) {
    final outline = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final stride = math.sin(_elapsed * 11.0);
    final armRaise = pose == RunnerPose.jumpUp ||
        pose == RunnerPose.jumpingBackUp ||
        pose == RunnerPose.celebrateDance;
    final ducking = pose == RunnerPose.duckDown;

    // Legs & sneakers seen from behind (alternating heel kick!)
    final legPaint = Paint()
      ..color = const Color(0xFF1E88E5)
      ..strokeWidth = 19
      ..strokeCap = StrokeCap.round;
    final shoePaint = Paint()..color = const Color(0xFFFF5252);
    final solePaint = Paint()..color = const Color(0xFFFFF8E1);

    final leftLift = pose == RunnerPose.jumpUp ? -14.0 : stride * 14.0;
    final rightLift = pose == RunnerPose.jumpUp ? -14.0 : -stride * 14.0;
    final leftFoot = Offset(-21, 64 + leftLift);
    final rightFoot = Offset(21, 64 + rightLift);

    canvas.drawLine(const Offset(-16, 20), leftFoot, legPaint);
    canvas.drawLine(const Offset(16, 20), rightFoot, legPaint);

    // Back of sneakers with crisp sole heel pad visible when kicking back
    for (final (foot, kickedUp) in [
      (leftFoot, leftLift < 0),
      (rightFoot, rightLift < 0),
    ]) {
      final shoeRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: foot.translate(0, 6), width: 32, height: 22),
        const Radius.circular(10),
      );
      canvas.drawRRect(shoeRect, shoePaint);
      canvas.drawRRect(shoeRect, outline);
      if (kickedUp) {
        canvas.drawOval(
          Rect.fromCenter(center: foot.translate(0, 9), width: 22, height: 11),
          solePaint,
        );
      }
    }

    // Pumping arms seen from behind (opposite phase to legs)
    final sleevePaint = Paint()
      ..color = const Color(0xFFFFCA28)
      ..strokeWidth = 17
      ..strokeCap = StrokeCap.round;
    final handPaint = Paint()..color = const Color(0xFFFFCC80);

    final leftHand = armRaise
        ? const Offset(-58, -56)
        : ducking
            ? const Offset(-48, 8)
            : Offset(-52, 4 - stride * 18);
    final rightHand = armRaise
        ? const Offset(58, -56)
        : ducking
            ? const Offset(48, 8)
            : Offset(52, 4 + stride * 18);

    canvas.drawLine(const Offset(-30, -14), leftHand, sleevePaint);
    canvas.drawLine(const Offset(30, -14), rightHand, sleevePaint);
    canvas.drawCircle(leftHand, 9, handPaint);
    canvas.drawCircle(rightHand, 9, handPaint);

    // Sporty yellow hoodie jacket torso (rear view)
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, -4), width: 80, height: 76),
      const Radius.circular(28),
    );
    canvas.drawRRect(torsoRect, Paint()..color = const Color(0xFFFFCA28));
    canvas.drawRRect(torsoRect, outline);

    // Folded hoodie collar on the back of the neck
    final hoodRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, -34), width: 58, height: 22),
      const Radius.circular(11),
    );
    canvas.drawRRect(hoodRect, Paint()..color = const Color(0xFF26A69A));
    canvas.drawRRect(hoodRect, outline);

    // Adventure backpack worn on their back (unmistakable behind-the-runner cue!)
    _renderAdventureBackpack(canvas, outline, centerOffset: Offset.zero);

    // Back of head (ears on sides, warm brown hair tufts, green explorer cap back)
    _renderBackOfHead(
      canvas,
      outline,
      center: Offset(0, ducking ? -56 : -68),
    );
  }

  void _renderFallenRubbingHeadRunner(Canvas canvas) {
    final outline = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Legs kicked out comically to the sides on the stopped path
    final legPaint = Paint()
      ..color = const Color(0xFF1E88E5)
      ..strokeWidth = 19
      ..strokeCap = StrokeCap.round;
    final shoePaint = Paint()..color = const Color(0xFFFF5252);
    final solePaint = Paint()..color = const Color(0xFFFFF8E1);

    const leftFoot = Offset(-64, 42);
    const rightFoot = Offset(66, 36);
    canvas.drawLine(const Offset(-16, 22), leftFoot, legPaint);
    canvas.drawLine(const Offset(16, 22), rightFoot, legPaint);

    for (final foot in const [leftFoot, rightFoot]) {
      final shoeRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: foot, width: 32, height: 24),
        const Radius.circular(10),
      );
      canvas.drawRRect(shoeRect, shoePaint);
      canvas.drawRRect(shoeRect, outline);
      canvas.drawOval(
        Rect.fromCenter(center: foot, width: 18, height: 12),
        solePaint,
      );
    }

    // Left arm propped down on the path for balance
    final sleevePaint = Paint()
      ..color = const Color(0xFFFFCA28)
      ..strokeWidth = 17
      ..strokeCap = StrokeCap.round;
    final handPaint = Paint()..color = const Color(0xFFFFCC80);
    canvas.drawLine(const Offset(-30, -4), const Offset(-54, 34), sleevePaint);
    canvas.drawCircle(const Offset(-54, 34), 9, handPaint);

    // Sitting torso + slightly askew adventure backpack
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, -4), width: 78, height: 70),
      const Radius.circular(28),
    );
    canvas.drawRRect(torsoRect, Paint()..color = const Color(0xFFFFCA28));
    canvas.drawRRect(torsoRect, outline);
    _renderAdventureBackpack(
      canvas,
      outline,
      centerOffset: const Offset(-4, 2),
    );

    // Back of head
    _renderBackOfHead(canvas, outline, center: const Offset(0, -64));

    // Right arm raised behind head rubbing back-and-forth!
    final rubWave = math.sin(_elapsed * 14.0) * 10.0;
    final elbow = const Offset(48, -42);
    final rubHand = Offset(12 + rubWave, -74);
    final rubArmPath = Path()
      ..moveTo(30, -14)
      ..lineTo(elbow.dx, elbow.dy)
      ..lineTo(rubHand.dx, rubHand.dy);
    canvas.drawPath(
      rubArmPath,
      Paint()
        ..color = const Color(0xFFFFCA28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(rubHand, 10, handPaint);
    canvas.drawCircle(rubHand, 10, outline);

    // Orbiting comical cartoon stars above head
    for (var i = 0; i < 3; i++) {
      final angle = _elapsed * 4.5 + i * (math.pi * 2 / 3);
      final starCenter = Offset(
        math.cos(angle) * 44.0,
        -122.0 + math.sin(angle) * 12.0,
      );
      final starPath = stage.buildStarPath(
        starCenter,
        outerRadius: 11,
        innerRadius: 5,
      );
      canvas.drawPath(starPath, Paint()..color = const Color(0xFFFFD54F));
      canvas.drawPath(
        starPath,
        Paint()
          ..color = _outlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  void _renderAdventureBackpack(
    Canvas canvas,
    Paint outline, {
    required Offset centerOffset,
  }) {
    final strapPaint = Paint()
      ..color = const Color(0xFF26A69A)
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    // Shoulder straps wrapping up over both shoulders
    canvas.drawLine(
      Offset(-28, -32) + centerOffset,
      Offset(-24, 18) + centerOffset,
      strapPaint,
    );
    canvas.drawLine(
      Offset(28, -32) + centerOffset,
      Offset(24, 18) + centerOffset,
      strapPaint,
    );

    // Main coral-red backpack body
    final packRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: const Offset(0, -2) + centerOffset,
        width: 58,
        height: 60,
      ),
      const Radius.circular(18),
    );
    canvas.drawRRect(packRect, Paint()..color = const Color(0xFFFF7043));
    canvas.drawRRect(packRect, outline);

    // Top backpack flap
    final flapRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: const Offset(0, -18) + centerOffset,
        width: 52,
        height: 22,
      ),
      const Radius.circular(10),
    );
    canvas.drawRRect(flapRect, Paint()..color = const Color(0xFFFF8A65));
    canvas.drawRRect(flapRect, outline);

    // Sunny yellow outer pocket & little star badge
    final pocketRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: const Offset(0, 12) + centerOffset,
        width: 40,
        height: 22,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(pocketRect, Paint()..color = const Color(0xFFFFD54F));
    canvas.drawRRect(pocketRect, outline);

    final starPath = stage.buildStarPath(
      const Offset(0, 12) + centerOffset,
      outerRadius: 7,
      innerRadius: 3.5,
    );
    canvas.drawPath(starPath, Paint()..color = const Color(0xFF29B6F6));
  }

  void _renderBackOfHead(
    Canvas canvas,
    Paint outline, {
    required Offset center,
  }) {
    final skinPaint = Paint()..color = const Color(0xFFFFCC80);
    final hairPaint = Paint()..color = const Color(0xFF6D4C41);

    // Ears peeking out on the left and right sides
    canvas.drawCircle(center.translate(-42, 4), 10, skinPaint);
    canvas.drawCircle(center.translate(-42, 4), 10, outline);
    canvas.drawCircle(center.translate(42, 4), 10, skinPaint);
    canvas.drawCircle(center.translate(42, 4), 10, outline);

    // Base head silhouette (lower nape skin visible beneath hair)
    canvas.drawCircle(center, 42, skinPaint);
    canvas.drawCircle(center, 42, outline);

    // Full back-of-head warm brown hair with cute tufts
    final hairRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center.translate(0, -4), width: 84, height: 74),
      const Radius.circular(36),
    );
    canvas.drawRRect(hairRect, hairPaint);
    canvas.drawCircle(center.translate(-22, 24), 12, hairPaint);
    canvas.drawCircle(center.translate(0, 28), 13, hairPaint);
    canvas.drawCircle(center.translate(22, 24), 12, hairPaint);
    canvas.drawCircle(center, 42, outline);

    // Bright green explorer cap seen from behind
    final capDome = Path()
      ..addArc(
        Rect.fromCenter(center: center.translate(0, -8), width: 88, height: 74),
        math.pi,
        math.pi,
      )
      ..close();
    canvas.drawPath(capDome, Paint()..color = const Color(0xFF43A047));
    canvas.drawPath(capDome, outline);

    // Cap back adjustment strap & opening notch
    canvas.drawArc(
      Rect.fromCenter(center: center.translate(0, -8), width: 32, height: 22),
      math.pi,
      math.pi,
      true,
      hairPaint,
    );
    final strapRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center.translate(0, -10), width: 38, height: 10),
      const Radius.circular(5),
    );
    canvas.drawRRect(strapRect, Paint()..color = const Color(0xFFFFCA28));
    canvas.drawRRect(strapRect, outline);

    // Top cap button
    canvas.drawCircle(
      center.translate(0, -44),
      6,
      Paint()..color = const Color(0xFFFFCA28),
    );
  }

  void _renderSleepingRunner(Canvas canvas) {
    final outline = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;

    final blanketRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, 18), width: 112, height: 58),
      const Radius.circular(28),
    );
    canvas.drawRRect(blanketRect, Paint()..color = const Color(0xFF5C6BC0));
    canvas.drawRRect(blanketRect, outline);

    canvas.drawCircle(
      const Offset(0, -24),
      38,
      Paint()..color = const Color(0xFFD7A87B),
    );
    canvas.drawCircle(const Offset(0, -24), 38, outline);

    // Peaceful closed eyes
    final leftEye = Path()
      ..moveTo(-20, -26)
      ..quadraticBezierTo(-13, -18, -6, -26);
    final rightEye = Path()
      ..moveTo(6, -26)
      ..quadraticBezierTo(13, -18, 20, -26);
    canvas.drawPath(leftEye, outline);
    canvas.drawPath(rightEye, outline);
  }
}
