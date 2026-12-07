import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;

const Color _outlineColor = Color(0xFF263238);

const List<Color> _rainbowPalette = [
  Color(0xFFFF5252),
  Color(0xFFFFB300),
  Color(0xFF66BB6A),
  Color(0xFF29B6F6),
  Color(0xFFAB47BC),
];

/// Returns the bright high-contrast accent color for [direction].
Color moveDirectionAccentColor(MoveDirection direction) => switch (direction) {
      MoveDirection.left => const Color(0xFF29B6F6),
      MoveDirection.right => const Color(0xFFFF7043),
      MoveDirection.up => const Color(0xFF66BB6A),
      MoveDirection.down => const Color(0xFFAB47BC),
    };

/// Flame 2D canvas rendering the Move & Go adventure path, approaching obstacles, and rear-facing runner.
class MoveAndGoGame extends FlameGame {
  /// Creates a Move & Go Flame canvas driven by [controller].
  MoveAndGoGame({
    required this.controller,
    this.skyColor = defaultSkyColor,
    this.groundColor = defaultGroundColor,
  }) : super(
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

  StreamSubscription<MoveAndGoEffectEvent>? _effectsSubscription;
  late stage.NightSkyComponent _nightSky;
  late AdventurePathBackdrop _backdrop;
  late MoveAndGoObstacleComponent _obstacleComponent;
  late TrailRunnerComponent _runnerComponent;

  /// Scrolling scenic path backdrop component.
  AdventurePathBackdrop get backdrop => _backdrop;

  /// Animated rear-facing trail runner component rendered on the path.
  TrailRunnerComponent get runnerComponent => _runnerComponent;

  /// Animated perspective-approaching obstacle and directional badge component.
  MoveAndGoObstacleComponent get obstacleComponent => _obstacleComponent;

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
      isVisible: () => controller.isSleeping,
    )..priority = 0;
    _backdrop = AdventurePathBackdrop(
      controller: controller,
      groundColor: groundColor,
    )..priority = 5;
    _obstacleComponent = MoveAndGoObstacleComponent(controller: controller)
      ..priority = 10;
    _runnerComponent = TrailRunnerComponent(controller: controller)
      ..priority = 20;

    world.add(_nightSky);
    world.add(_backdrop);
    world.add(_obstacleComponent);
    world.add(_runnerComponent);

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

  void _handleEffect(MoveAndGoEffectEvent event) {
    switch (event.type) {
      case MoveAndGoEffectType.promptCue:
      case MoveAndGoEffectType.promptNudge:
        _obstacleComponent.triggerPulse();
      case MoveAndGoEffectType.stepReward:
        _runnerComponent.playBounce();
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
        _runnerComponent.playBounce(targetScale: Vector2(1.08, 0.94));
        _obstacleComponent.triggerPulse();
      case MoveAndGoEffectType.runnerBounce:
        _runnerComponent.playBounce();
        if (controller.isPrompting) {
          _obstacleComponent.triggerPulse();
        }
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(0, -40),
            color: const Color(0xFFFFEE58),
            count: event.subdued ? 4 : 10,
            lifespan: 0.5,
          ),
        );
      case MoveAndGoEffectType.stumbleBonk:
        _runnerComponent.playBounce(targetScale: Vector2(1.18, 0.82));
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
        _runnerComponent.playBounce(targetScale: Vector2(0.88, 1.16));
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
        _runnerComponent.playBounce(targetScale: Vector2(1.18, 0.86));
        final countPerColor = event.subdued ? 3 : 9;
        for (var i = 0; i < _rainbowPalette.length; i++) {
          final spreadX = (i - 2) * 110.0;
          world.add(
            stage.createBurstParticles(
              origin: event.position.translate(spreadX, -120),
              color: _rainbowPalette[i],
              count: countPerColor,
              lifespan: 0.95,
            ),
          );
        }
      case MoveAndGoEffectType.sleepyZzz:
        world.add(stage.createSleepyZzzParticles(origin: event.position));
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    controller.update(dt);
    // Once a dodged obstacle passes the runner, sort it in front toward the camera.
    _obstacleComponent.priority = controller.obstacleProgress > 1.02 ? 30 : 10;
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    super.onRemove();
  }
}

/// Scrolling Forest Trail and City Street perspective backdrop that pauses on stumble and sleep.
class AdventurePathBackdrop extends Component {
  /// Creates the Move & Go scrolling backdrop bound to [controller].
  AdventurePathBackdrop({
    required this.controller,
    required this.groundColor,
  });

  /// Move & Go controller providing viewport size, environment, movement, and sleep state.
  final MoveAndGoController controller;

  /// Daytime meadow grass color for Forest Trail.
  final Color groundColor;

  double _scrollOffset = 0;
  double _cloudOffset = 0;

  /// Current normalized forward scroll offset in `[0.0, 1.0)`.
  double get scrollOffset => _scrollOffset;

  @override
  void update(double dt) {
    super.update(dt);
    if (!controller.isPathMoving) return;
    _scrollOffset = (_scrollOffset + dt * 1.4) % 1.0;
    _cloudOffset = (_cloudOffset + dt * 18.0) % 1600.0;
  }

  @override
  void render(Canvas canvas) {
    final size = controller.viewportSize;
    final sleeping = controller.isSleeping;
    final horizonY = size.height * 0.36;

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
        ? stage.dimGroundForWindDown(const Color(0xFFFFD180))
        : const Color(0xFFFFD180);
    final pathBorder = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFFD7A86E))
        : const Color(0xFFE6A250);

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
    final stripePaint = Paint()..color = stripeColor;

    for (var i = 0; i < 6; i++) {
      final t = (i / 6.0 + _scrollOffset / 6.0) % 1.0;
      final curvedT = t * t;
      final y = horizonY + 26 + curvedT * (size.height - horizonY - 40);
      final w = 22 + curvedT * 58;
      final h = 8 + curvedT * 18;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, y), width: w, height: h),
          Radius.circular(h / 2),
        ),
        stripePaint,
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
    final trunkColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFF795548))
        : const Color(0xFF795548);
    final canopyColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFF43A047))
        : const Color(0xFF43A047);
    final canopyHighlight = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFF66BB6A))
        : const Color(0xFF66BB6A);

    final trunkPaint = Paint()..color = trunkColor;
    final canopyPaint = Paint()..color = canopyColor;
    final highlightPaint = Paint()..color = canopyHighlight;
    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;

    const slots = 4;
    for (var i = 0; i < slots; i++) {
      final t = (i / slots + _scrollOffset / slots) % 1.0;
      final depth = t * t;
      final y = horizonY + 10 + depth * (size.height - horizonY - 60);
      final scale = 0.45 + depth * 0.95;
      final roadHalfWidth = 105 + depth * 305;
      final lateralOffset = roadHalfWidth + 95 * scale;

      for (final side in const [-1.0, 1.0]) {
        final pos = Offset(cx + side * lateralOffset, y - 34 * scale);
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

    // Scrolling dashed yellow center lane divider
    final dashColor = sleeping
        ? stage.dimGroundForWindDown(const Color(0xFFFFD54F))
        : const Color(0xFFFFD54F);
    final dashPaint = Paint()..color = dashColor;

    for (var i = 0; i < 6; i++) {
      final t = (i / 6.0 + _scrollOffset / 6.0) % 1.0;
      final curvedT = t * t;
      final y = horizonY + 24 + curvedT * (size.height - horizonY - 36);
      final w = 10 + curvedT * 16;
      final h = 14 + curvedT * 42;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, y), width: w, height: h),
          Radius.circular(w / 2),
        ),
        dashPaint,
      );
    }

    // Periodic white crosswalk stripes gliding along the asphalt
    final crosswalkT = (_scrollOffset + 0.5) % 1.0;
    final cwDepth = crosswalkT * crosswalkT;
    final cwY = horizonY + 30 + cwDepth * (size.height - horizonY - 50);
    final cwHalfWidth = 105 + cwDepth * 315;
    final cwPaint = Paint()
      ..color = sleeping
          ? stage.dimGroundForWindDown(const Color(0xCCFFFFFF))
          : const Color(0xCCFFFFFF);
    const barCount = 5;
    for (var b = 0; b < barCount; b++) {
      final frac = (b + 0.5) / barCount - 0.5;
      final bx = cx + frac * cwHalfWidth * 1.65;
      final bw = (cwHalfWidth * 0.2).clamp(12.0, 56.0);
      final bh = 8 + cwDepth * 26;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(bx, cwY), width: bw, height: bh),
          const Radius.circular(4),
        ),
        cwPaint,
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
    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final windowPaint = Paint()
      ..color = sleeping ? const Color(0xFFFFF59D) : const Color(0xFFE1F5FE);
    final lampPostPaint = Paint()
      ..color = sleeping
          ? stage.dimGroundForWindDown(const Color(0xFF37474F))
          : const Color(0xFF37474F)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final lampGlowPaint = Paint()
      ..color = sleeping ? const Color(0xFFFFF59D) : const Color(0xFFFFF9C4);

    const slots = 4;
    for (var i = 0; i < slots; i++) {
      final t = (i / slots + _scrollOffset / slots) % 1.0;
      final depth = t * t;
      final baseY = horizonY + 14 + depth * (size.height - horizonY - 50);
      final scale = 0.42 + depth * 0.92;
      final roadHalfWidth = 105 + depth * 315;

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

        // Cheerful colorful shopfront/building behind the sidewalk
        final rawColor = facadePalette[(i + (side > 0 ? 2 : 0)) % 4];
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
        canvas.drawRRect(buildingRect, Paint()..color = facadeColor);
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

/// Perspective-approaching themed obstacle and floating directional badge synchronized with each Prompt.
class MoveAndGoObstacleComponent extends PositionComponent {
  /// Creates the approaching obstacle and arrow cue component bound to [controller].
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

  double _elapsed = 0;
  double _pulseBoost = 0;

  /// Current world Y coordinate of the approaching obstacle's ground contact point.
  double get currentObstacleY =>
      horizonObstacleY + _depthFor(controller.obstacleProgress) *
          (runnerContactY - horizonObstacleY);

  /// Current perspective scale of the approaching obstacle.
  double get currentObstacleScale =>
      horizonScale + _depthFor(controller.obstacleProgress) *
          (arrivalScale - horizonScale);

  /// Triggers an extra visual highlight pop on the floating directional badge.
  void triggerPulse() {
    _pulseBoost = 1.0;
  }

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
    if (_pulseBoost > 0) {
      _pulseBoost = math.max(0.0, _pulseBoost - dt * 2.5);
    }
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
      canvas.translate(cx + nudgeAside, obstacleY);
      canvas.scale(obstacleScale, obstacleScale);

      switch (kind) {
        case MoveAndGoObstacleKind.forestLog:
          _renderForestLog(canvas);
        case MoveAndGoObstacleKind.forestBranch:
          _renderForestBranch(canvas);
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
      }

      if (obstacleAlpha < 0.99) {
        canvas.restore();
      }
      canvas.restore();
    }

    if (controller.isPrompting) {
      final pulse = 1.0 + math.sin(_elapsed * 6.5) * 0.06 + _pulseBoost * 0.14;
      _renderDirectionBadge(
        canvas,
        direction: direction,
        center: Offset(cx, 250),
        scale: pulse,
      );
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

    // Bright striped trail cone on top
    final conePath = Path()
      ..moveTo(obstacleX, -130)
      ..lineTo(obstacleX + 32, -62)
      ..lineTo(obstacleX - 32, -62)
      ..close();
    canvas.drawPath(conePath, Paint()..color = const Color(0xFFFF7043));
    canvas.drawPath(conePath, outlinePaint);
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(obstacleX, -88),
        width: 34,
        height: 11,
      ),
      Paint()..color = const Color(0xFFFFFFFF),
    );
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
      ..strokeWidth = 5;
    final woodPaint = Paint()..color = const Color(0xFF795548);

    // Side wooden posts holding the overhanging branch high enough to duck under
    for (final side in const [-190.0, 190.0]) {
      final postRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(side, -72), width: 28, height: 148),
        const Radius.circular(10),
      );
      canvas.drawRRect(postRect, woodPaint);
      canvas.drawRRect(postRect, outlinePaint);
    }

    // Overhanging leafy branch bar at head-height
    final branchRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, -138), width: 420, height: 42),
      const Radius.circular(20),
    );
    canvas.drawRRect(branchRect, woodPaint);
    canvas.drawRRect(branchRect, outlinePaint);

    final leafPaint = Paint()..color = const Color(0xFF43A047);
    final flowerPaint = Paint()..color = const Color(0xFFFFCA28);
    for (var i = -3; i <= 3; i++) {
      final lx = i * 54.0;
      final ly = -138 + (i.isEven ? -18.0 : 20.0);
      canvas.drawCircle(Offset(lx, ly), 28, leafPaint);
      canvas.drawCircle(Offset(lx, ly), 28, outlinePaint);
      if (i.isOdd) {
        canvas.drawCircle(Offset(lx, ly), 9, flowerPaint);
      }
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
      ..strokeWidth = 5;
    final polePaint = Paint()..color = const Color(0xFF37474F);

    // Left and right wrought-iron street poles
    for (final side in const [-196.0, 196.0]) {
      final postRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(side, -76), width: 20, height: 158),
        const Radius.circular(8),
      );
      canvas.drawRRect(postRect, polePaint);
      canvas.drawRRect(postRect, outlinePaint);
    }

    // Festive red-and-white striped cafe awning stretched overhead
    const stripeCount = 8;
    const totalWidth = 416.0;
    const stripeWidth = totalWidth / stripeCount;
    for (var i = 0; i < stripeCount; i++) {
      final sx = -totalWidth / 2 + i * stripeWidth;
      final color = i.isEven
          ? const Color(0xFFFF5252)
          : const Color(0xFFFFFFFF);
      final stripeRect = Rect.fromLTWH(sx, -172, stripeWidth, 54);
      canvas.drawRect(stripeRect, Paint()..color = color);
      canvas.drawCircle(
        Offset(sx + stripeWidth / 2, -118),
        stripeWidth / 2,
        Paint()..color = color,
      );
      canvas.drawCircle(
        Offset(sx + stripeWidth / 2, -118),
        stripeWidth / 2,
        outlinePaint,
      );
    }
    canvas.drawRect(
      const Rect.fromLTWH(-totalWidth / 2, -172, totalWidth, 54),
      outlinePaint,
    );
  }

  void _renderDirectionBadge(
    Canvas canvas, {
    required MoveDirection direction,
    required Offset center,
    required double scale,
  }) {
    final accent = moveDirectionAccentColor(direction);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale, scale);

    canvas.drawCircle(
      Offset.zero,
      58,
      Paint()..color = const Color(0x66FFEE58),
    );
    canvas.drawCircle(Offset.zero, 46, Paint()..color = accent);
    canvas.drawCircle(
      Offset.zero,
      46,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );

    final angle = switch (direction) {
      MoveDirection.right => 0.0,
      MoveDirection.down => math.pi / 2,
      MoveDirection.left => math.pi,
      MoveDirection.up => -math.pi / 2,
    };
    canvas.rotate(angle);

    final arrowPaint = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final arrowPath = Path()
      ..moveTo(-20, 0)
      ..lineTo(18, 0)
      ..moveTo(4, -15)
      ..lineTo(20, 0)
      ..lineTo(4, 15);
    canvas.drawPath(arrowPath, arrowPaint);

    canvas.restore();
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
    for (var i = 0; i < _rainbowPalette.length; i++) {
      canvas.drawCircle(
        const Offset(0, -18),
        104 - i * 8.0,
        Paint()
          ..color = _rainbowPalette[i].withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6,
      );
    }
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
