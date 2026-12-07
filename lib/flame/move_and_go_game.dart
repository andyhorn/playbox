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

/// Flame 2D canvas rendering the Move & Go adventure path, obstacle cues, and animated runner.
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

  /// Default daytime sky color for the Move & Go adventure course.
  static const Color defaultSkyColor = Color(0xFF81D4FA);

  /// Default daytime meadow color flanking the adventure path.
  static const Color defaultGroundColor = Color(0xFF66BB6A);

  /// Night sky background color rendered during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  /// Pure-Dart Move & Go Activity controller.
  final MoveAndGoController controller;

  /// Daytime sky backdrop color.
  final Color skyColor;

  /// Daytime meadow ground color.
  final Color groundColor;

  StreamSubscription<MoveAndGoEffectEvent>? _effectsSubscription;
  late stage.NightSkyComponent _nightSky;
  late AdventurePathBackdrop _backdrop;
  late MoveAndGoObstacleComponent _obstacleComponent;
  late TrailRunnerComponent _runnerComponent;
  final Set<int> _activePointers = {};

  /// Animated trail runner component rendered on the adventure path.
  TrailRunnerComponent get runnerComponent => _runnerComponent;

  /// Animated obstacle and directional badge component on the adventure path.
  MoveAndGoObstacleComponent get obstacleComponent => _obstacleComponent;

  @override
  Color backgroundColor() => controller.isSleeping ? nightSkyColor : skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final size = controller.viewportSize;

    _nightSky = stage.NightSkyComponent(
      viewportSize: size,
      isVisible: () => controller.isSleeping,
    );
    _backdrop = AdventurePathBackdrop(
      controller: controller,
      groundColor: groundColor,
    );
    _obstacleComponent = MoveAndGoObstacleComponent(controller: controller);
    _runnerComponent = TrailRunnerComponent(controller: controller);

    world.add(_nightSky);
    world.add(_backdrop);
    world.add(_obstacleComponent);
    world.add(_runnerComponent);

    _effectsSubscription = controller.effects.listen(_handleEffect);
  }

  /// Handles a raw pointer press on the Flame canvas in widget-local coordinates.
  void handlePointerDown(int pointerId, Offset widgetPosition) {
    _activePointers.add(pointerId);
    final worldPoint = _toWorldOffset(widgetPosition);
    if (controller.isSleeping) {
      controller.interactDuringSleep(position: worldPoint);
      return;
    }
    if (controller.isRunnerHit(worldPoint)) {
      controller.tapCharacter(position: worldPoint);
    }
  }

  /// Releases raw pointer tracking for [pointerId].
  void handlePointerUp(int pointerId) {
    _activePointers.remove(pointerId);
  }

  /// Cancels raw pointer tracking for [pointerId].
  void handlePointerCancel(int pointerId) {
    _activePointers.remove(pointerId);
  }

  Offset _toWorldOffset(Offset widgetPosition) {
    final converted = camera.globalToLocal(
      Vector2(widgetPosition.dx, widgetPosition.dy),
    );
    return Offset(converted.x, converted.y);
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
      case MoveAndGoEffectType.characterBounce:
        _runnerComponent.playBounce();
        _obstacleComponent.triggerPulse();
        world.add(
          stage.createBurstParticles(
            origin: event.position.translate(0, -40),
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
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    super.onRemove();
  }
}

/// Scrolling colorful meadow, clouds, trees, and perspective adventure trail backdrop.
class AdventurePathBackdrop extends Component {
  /// Creates the Move & Go adventure trail backdrop bound to [controller].
  AdventurePathBackdrop({
    required this.controller,
    required this.groundColor,
  });

  /// Move & Go controller providing viewport size and Wind-Down sleep state.
  final MoveAndGoController controller;

  /// Daytime meadow grass color.
  final Color groundColor;

  double _scrollOffset = 0;
  double _cloudOffset = 0;

  @override
  void update(double dt) {
    super.update(dt);
    if (controller.isSleeping) return;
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

    _renderHills(canvas, size, horizonY, sleeping);
    _renderMeadow(canvas, size, horizonY, sleeping);
    _renderAdventurePath(canvas, size, horizonY, sleeping);
    _renderTrees(canvas, size, horizonY, sleeping);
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

  void _renderAdventurePath(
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
      ..moveTo(cx - 110, horizonY)
      ..lineTo(cx + 110, horizonY)
      ..lineTo(cx + 390, size.height)
      ..lineTo(cx - 390, size.height)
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

  void _renderTrees(Canvas canvas, Size size, double horizonY, bool sleeping) {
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

    const treePositions = [
      (Offset(170, 440), 1.05),
      (Offset(320, 395), 0.78),
      (Offset(1050, 395), 0.78),
      (Offset(1200, 445), 1.08),
    ];

    for (final (pos, scale) in treePositions) {
      final trunkRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: pos.translate(0, 34 * scale),
          width: 26 * scale,
          height: 68 * scale,
        ),
        Radius.circular(8 * scale),
      );
      canvas.drawRRect(trunkRect, trunkPaint);
      canvas.drawRRect(trunkRect, outlinePaint);

      final canopyCenter = pos.translate(0, -14 * scale);
      canvas.drawCircle(canopyCenter, 46 * scale, canopyPaint);
      canvas.drawCircle(
        canopyCenter.translate(-22 * scale, 12 * scale),
        32 * scale,
        canopyPaint,
      );
      canvas.drawCircle(
        canopyCenter.translate(22 * scale, 12 * scale),
        32 * scale,
        canopyPaint,
      );
      canvas.drawCircle(
        canopyCenter.translate(-8 * scale, -10 * scale),
        22 * scale,
        highlightPaint,
      );
    }
  }
}

/// Animated visual obstacle and floating directional arrow badge synchronized with each Prompt.
class MoveAndGoObstacleComponent extends PositionComponent {
  /// Creates the obstacle and arrow cue component bound to [controller].
  MoveAndGoObstacleComponent({required this.controller})
      : super(
          anchor: Anchor.center,
          position: Vector2(683, 470),
          size: Vector2(560, 280),
        );

  /// Move & Go controller supplying active Prompt direction and phase.
  final MoveAndGoController controller;

  double _elapsed = 0;
  double _pulseBoost = 0;

  /// Triggers an extra visual highlight pop on the floating directional badge.
  void triggerPulse() {
    _pulseBoost = 1.0;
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
    final reacting = controller.isReacting;
    final pulse = 1.0 + math.sin(_elapsed * 6.5) * 0.06 + _pulseBoost * 0.14;

    canvas.save();
    if (reacting) {
      canvas.translate(0, 26);
      canvas.scale(0.92, 0.92);
    }

    switch (direction) {
      case MoveDirection.left:
        _renderSideBarrier(canvas, onRightSide: true);
      case MoveDirection.right:
        _renderSideBarrier(canvas, onRightSide: false);
      case MoveDirection.up:
        _renderLogAndPuddle(canvas);
      case MoveDirection.down:
        _renderOverhangingBranch(canvas);
    }

    _renderDirectionBadge(
      canvas,
      direction: direction,
      center: Offset(size.x / 2, 54),
      scale: pulse,
    );
    canvas.restore();
  }

  void _renderSideBarrier(Canvas canvas, {required bool onRightSide}) {
    final obstacleX = onRightSide ? size.x * 0.72 : size.x * 0.28;
    const baseY = 212.0;

    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;

    final boulderRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(obstacleX, baseY), width: 132, height: 84),
      const Radius.circular(34),
    );
    canvas.drawRRect(boulderRect, Paint()..color = const Color(0xFF90A4AE));
    canvas.drawRRect(boulderRect, outlinePaint);

    final conePath = Path()
      ..moveTo(obstacleX, baseY - 96)
      ..lineTo(obstacleX + 34, baseY - 24)
      ..lineTo(obstacleX - 34, baseY - 24)
      ..close();
    canvas.drawPath(conePath, Paint()..color = const Color(0xFFFF7043));
    canvas.drawPath(conePath, outlinePaint);

    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(obstacleX, baseY - 52),
        width: 36,
        height: 12,
      ),
      Paint()..color = const Color(0xFFFFFFFF),
    );
  }

  void _renderLogAndPuddle(Canvas canvas) {
    final cx = size.x / 2;
    const baseY = 226.0;

    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, baseY + 14), width: 320, height: 52),
      Paint()..color = const Color(0xFF4FC3F7),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - 46, baseY + 8),
        width: 90,
        height: 16,
      ),
      Paint()..color = const Color(0xB3E1F5FE),
    );

    final logRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, baseY - 12), width: 270, height: 54),
      const Radius.circular(24),
    );
    canvas.drawRRect(logRect, Paint()..color = const Color(0xFF8D6E63));
    canvas.drawRRect(
      logRect,
      Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    canvas.drawCircle(
      Offset(cx - 110, baseY - 12),
      18,
      Paint()..color = const Color(0xFFD7CCC8),
    );
    canvas.drawCircle(
      Offset(cx + 55, baseY - 34),
      16,
      Paint()..color = const Color(0xFF66BB6A),
    );
  }

  void _renderOverhangingBranch(Canvas canvas) {
    final cx = size.x / 2;
    const archY = 148.0;

    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;

    final branchRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, archY), width: 410, height: 42),
      const Radius.circular(20),
    );
    canvas.drawRRect(branchRect, Paint()..color = const Color(0xFF795548));
    canvas.drawRRect(branchRect, outlinePaint);

    final leafPaint = Paint()..color = const Color(0xFF43A047);
    final flowerPaint = Paint()..color = const Color(0xFFFFCA28);
    for (var i = -3; i <= 3; i++) {
      final lx = cx + i * 54.0;
      final ly = archY + (i.isEven ? -18.0 : 20.0);
      canvas.drawCircle(Offset(lx, ly), 28, leafPaint);
      canvas.drawCircle(Offset(lx, ly), 28, outlinePaint);
      if (i.isOdd) {
        canvas.drawCircle(Offset(lx, ly), 9, flowerPaint);
      }
    }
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

/// Cheerful animated trail runner character rendered with exaggerated movement poses.
class TrailRunnerComponent extends PositionComponent {
  /// Creates the trail runner character component driven by [controller].
  TrailRunnerComponent({required this.controller})
      : super(
          anchor: Anchor.center,
          position: Vector2(
            controller.runnerPosition.dx,
            controller.runnerPosition.dy,
          ),
          size: Vector2(220, 260),
        );

  /// Move & Go controller supplying runner pose, position, and sleep state.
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
    final shadowScale = pose == RunnerPose.jumpUp ? 0.65 : 1.0;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + offsetX, size.y - 24),
        width: 118 * shadowScale,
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
    } else {
      _renderAwakeRunner(canvas, pose);
    }

    canvas.restore();

    if (sleeping) {
      stage.renderSleepCue(canvas, centerX: cx, top: 34);
    }
  }

  (double, double, double, double) _poseTransform(RunnerPose pose) {
    final jogBob = math.sin(_elapsed * 11.0).abs() * -10.0;
    return switch (pose) {
      RunnerPose.jogging => (0.0, jogBob, math.sin(_elapsed * 5.5) * 0.04, 1.0),
      RunnerPose.dodgeLeft => (-170.0, -24.0, -0.22, 1.02),
      RunnerPose.dodgeRight => (170.0, -24.0, 0.22, 1.02),
      RunnerPose.jumpUp => (0.0, -145.0, math.sin(_elapsed * 14.0) * 0.06, 1.12),
      RunnerPose.duckDown => (0.0, 48.0, 0.0, 0.68),
      RunnerPose.wiggleLeft => (-34.0, -6.0, -0.14, 0.96),
      RunnerPose.wiggleRight => (34.0, -6.0, 0.14, 0.96),
      RunnerPose.wiggleUp => (0.0, -32.0, 0.0, 1.06),
      RunnerPose.wiggleDown => (0.0, 18.0, 0.0, 0.86),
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

  void _renderAwakeRunner(Canvas canvas, RunnerPose pose) {
    final outline = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final stride = math.sin(_elapsed * 11.0);
    final armRaise =
        pose == RunnerPose.jumpUp || pose == RunnerPose.celebrateDance;

    // Legs & sneakers
    final legPaint = Paint()
      ..color = const Color(0xFF1E88E5)
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;
    final shoePaint = Paint()..color = const Color(0xFFFF5252);

    final leftFoot = Offset(-22, 64 + stride * 12);
    final rightFoot = Offset(22, 64 - stride * 12);
    canvas.drawLine(const Offset(-16, 20), leftFoot, legPaint);
    canvas.drawLine(const Offset(16, 20), rightFoot, legPaint);
    canvas.drawOval(
      Rect.fromCenter(center: leftFoot.translate(-4, 6), width: 34, height: 18),
      shoePaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: rightFoot.translate(4, 6), width: 34, height: 18),
      shoePaint,
    );

    // Arms
    final armPaint = Paint()
      ..color = const Color(0xFFFFCC80)
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;
    final leftHand = armRaise
        ? const Offset(-58, -56)
        : Offset(-54, 4 - stride * 16);
    final rightHand = armRaise
        ? const Offset(58, -56)
        : Offset(54, 4 + stride * 16);
    canvas.drawLine(const Offset(-30, -14), leftHand, armPaint);
    canvas.drawLine(const Offset(30, -14), rightHand, armPaint);

    // Sporty jersey torso
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, -4), width: 78, height: 74),
      const Radius.circular(28),
    );
    canvas.drawRRect(torsoRect, Paint()..color = const Color(0xFFFFCA28));
    canvas.drawRRect(torsoRect, outline);

    // Star emblem on jersey
    canvas.drawCircle(
      const Offset(0, -4),
      14,
      Paint()..color = const Color(0xFFFF5252),
    );

    // Head
    canvas.drawCircle(
      const Offset(0, -68),
      44,
      Paint()..color = const Color(0xFFFFCC80),
    );
    canvas.drawCircle(const Offset(0, -68), 44, outline);

    // Cheerful green explorer headband
    final bandRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, -90), width: 84, height: 22),
      const Radius.circular(11),
    );
    canvas.drawRRect(bandRect, Paint()..color = const Color(0xFF43A047));
    canvas.drawRRect(bandRect, outline);

    // Happy eyes & cheeks
    final eyePaint = Paint()..color = _outlineColor;
    canvas.drawCircle(const Offset(-15, -68), 6, eyePaint);
    canvas.drawCircle(const Offset(15, -68), 6, eyePaint);
    canvas.drawCircle(
      const Offset(-13, -70),
      2,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    canvas.drawCircle(
      const Offset(17, -70),
      2,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    canvas.drawCircle(
      const Offset(-25, -56),
      7,
      Paint()..color = const Color(0x66FF5252),
    );
    canvas.drawCircle(
      const Offset(25, -56),
      7,
      Paint()..color = const Color(0x66FF5252),
    );

    // Big cheerful smile
    final smilePath = Path()
      ..moveTo(-14, -54)
      ..quadraticBezierTo(0, -40, 14, -54);
    canvas.drawPath(smilePath, outline);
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
