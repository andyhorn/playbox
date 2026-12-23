import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:playbox/controllers/color_sort_controller.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/shape_sorter_game.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/worlds/world_assets.dart';

const Color _deepWalnut = Color(0xFF5A4032);
const Color _nightOutline = Color(0xFF2B3544);
const Color _gold = Color(0xFFE9B44C);
const Color _cream = Color(0xFFFAF4E6);

Color _dimColorByNightness(Color dayColor, double nightness) {
  if (nightness <= 0) return dayColor;
  final dimmed = stage.dimGroundForWindDown(dayColor);
  return Color.lerp(dayColor, dimmed, nightness.clamp(0.0, 1.0))!;
}

/// Flame game for the Color Sort World.
///
/// Mirrors [ShapeSorterGame]: a cover-stage camera over the virtual
/// `1366×1024` viewport, painted meadow backdrop with watercolor buckets on
/// the grass, floating colorful pieces in the sky, tap-to-hint, gentle
/// bounce-back, a calm batch celebration, and Wind-Down dimming via
/// [WindDownFade].
class ColorSortGame extends FlameGame {
  /// Creates a Color Sort game driven by [controller].
  ColorSortGame({
    required this.controller,
    this.skyColor = const Color(0xFFCDE4EE),
    this.boardColor = const Color(0xFFA8BD88),
  }) : _fade = WindDownFade(isSleeping: () => controller.isSleeping),
       super(
         camera: createCoverStageCamera(virtualSize: controller.viewportSize),
       );

  /// Controller driving piece and bin state.
  final ColorSortController controller;

  /// Daytime sky color used behind the playmat fallback.
  final Color skyColor;

  /// Daytime board color used for the tray panel.
  final Color boardColor;

  final WindDownFade _fade;

  ColorSortPlaymatComponent? _playmat;
  StreamSubscription<ColorSortEffectEvent>? _effectsSubscription;
  final List<ColorSortBinComponent> _binComponents = [];
  final List<ColorSortPieceComponent> _pieceComponents = [];
  final Map<SortColor, Sprite> _bucketSprites = {};
  Future<void>? _bucketLoadFuture;
  ColorSortCelebrationOverlayComponent? _celebrationOverlay;

  /// Returns the bucket sprite filename for [color].
  static String bucketSpriteFileFor(SortColor color) => switch (color) {
    SortColor.red => WorldAssets.colorSortBucketRed,
    SortColor.blue => WorldAssets.colorSortBucketBlue,
    SortColor.yellow => WorldAssets.colorSortBucketYellow,
    SortColor.green => WorldAssets.colorSortBucketGreen,
  };

  /// Night sky color shared with the other Worlds.
  static const Color nightSkyColor = stage.nightSkyColor;

  /// Normalized progress through the active batch celebration, if any.
  double get celebrationProgress =>
      _celebrationOverlay?.celebrationProgress ??
      controller.celebrationProgress;

  /// The Wind-Down fade driving nightness.
  @visibleForTesting
  WindDownFade get fade => _fade;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    applyCoverStageZoom(camera, size, virtualSize: controller.viewportSize);
  }

  @override
  Color backgroundColor() =>
      Color.lerp(skyColor, nightSkyColor, _fade.nightness) ?? skyColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _playmat = ColorSortPlaymatComponent(
      size: controller.viewportSize,
      fallbackColor: skyColor,
      nightness: () => _fade.nightness,
    );
    world.add(_playmat!);
    unawaited(_ensureBucketSpritesLoaded());
    for (var i = 0; i < ColorSortController.binsPerBatch; i++) {
      final component = ColorSortBinComponent(
        slotIndex: i,
        controller: controller,
        bucketSpriteFor: (color) => _bucketSprites[color],
        nightness: () => _fade.nightness,
      );
      _binComponents.add(component);
      world.add(component);
      world.add(
        ColorSortBucketFrontComponent(
          parentBin: component,
          bucketSpriteFor: (color) => _bucketSprites[color],
          nightness: () => _fade.nightness,
        ),
      );
    }
    for (var i = 0; i < ColorSortController.piecesPerBatch; i++) {
      final component = ColorSortPieceComponent(
        slotIndex: i,
        controller: controller,
        nightness: () => _fade.nightness,
      );
      _pieceComponents.add(component);
      world.add(component);
    }
    _celebrationOverlay = ColorSortCelebrationOverlayComponent(
      controller: controller,
      viewportSize: controller.viewportSize,
    );
    world.add(_celebrationOverlay!);
    world.add(
      stage.SleepAtmosphereComponent(
        viewportSize: controller.viewportSize,
        nightness: () => _fade.nightness,
      )..priority = 24,
    );
    world.add(
      stage.NightSkyComponent(
        viewportSize: controller.viewportSize,
        opacity: () => _fade.nightness,
        veilColor: nightSkyColor.withValues(alpha: 0.28),
      )..priority = 25,
    );
    _effectsSubscription = controller.effects.listen(_handleEffect);
  }

  @override
  void update(double dt) {
    controller.tick();
    _fade.advance(dt);
    super.update(dt);
  }

  @override
  void onRemove() {
    _effectsSubscription?.cancel();
    super.onRemove();
  }

  /// Handles a raw pointer down for [pointerId] at [widgetPosition].
  void handlePointerDown(int pointerId, Offset widgetPosition) {
    controller.handlePointerDown(
      pointerId,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Handles raw pointer movement for [pointerId] at [widgetPosition].
  void handlePointerMove(int pointerId, Offset widgetPosition) {
    controller.handlePointerMove(
      pointerId,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Handles raw pointer release for [pointerId] at [widgetPosition].
  void handlePointerUp(int pointerId, Offset widgetPosition) {
    controller.handlePointerUp(
      pointerId,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Handles raw pointer cancellation for [pointerId].
  void handlePointerCancel(int pointerId) {
    controller.handlePointerCancel(pointerId);
  }

  /// Loads the painted meadow backdrop and all four bucket sprites.
  Future<void> preloadSprites() async {
    await Future.wait([
      ?_playmat?.ensureSpriteLoaded(),
      _ensureBucketSpritesLoaded(),
    ]);
  }

  /// Whether the painted meadow backdrop sprite has loaded.
  bool get hasPlaymatSpriteLoaded => _playmat?.hasSprite ?? false;

  /// Whether all four colored bucket sprites have loaded.
  bool get hasAllBucketSpritesLoaded =>
      SortColor.values.every(_bucketSprites.containsKey);

  Future<void> _ensureBucketSpritesLoaded() {
    return _bucketLoadFuture ??= _loadBucketSprites();
  }

  Future<void> _loadBucketSprites() async {
    await Future.wait([
      for (final color in SortColor.values)
        () async {
          try {
            final image = await images.load(bucketSpriteFileFor(color));
            if (!isRemoved) {
              _bucketSprites[color] = Sprite(image);
            }
          } catch (_) {
            // Fall back to procedural bucket drawing.
          }
        }(),
    ]);
  }

  ColorSortPieceComponent? _pieceComponentById(int? id) {
    if (id == null) return null;
    for (final component in _pieceComponents) {
      if (component.currentPiece.id == id) return component;
    }
    return null;
  }

  ColorSortBinComponent? _binComponentFor(SortColor color) {
    for (final component in _binComponents) {
      if (component.currentBin.color == color) return component;
    }
    return null;
  }

  void _playHintBounceForPiece(int? pieceId, Offset particleOrigin) {
    final pieceComponent = _pieceComponentById(pieceId);
    if (pieceComponent != null) {
      stage.playBounceEffect(
        pieceComponent,
        targetScale: Vector2(1.16, 0.88),
      );
    }
    world.add(
      stage.createRisingParticles(
        origin: particleOrigin,
        color: const Color(0xFFFFE082),
        count: 5,
        lifespan: 0.65,
      )..priority = 30,
    );
  }

  void _handleEffect(ColorSortEffectEvent event) {
    switch (event.type) {
      case ColorSortEffectType.pieceSorted:
        final pieceComponent = _pieceComponentById(event.pieceId);
        pieceComponent?.cancelBounceBack();
        if (pieceComponent != null) {
          stage.playBounceEffect(
            pieceComponent,
            targetScale: Vector2(1.14, 0.92),
          );
        }
        world.add(
          stage.createFloatingStarParticles(
            origin: event.position,
            count: event.subdued ? 4 : 8,
            lifespan: 0.9,
          )..priority = 30,
        );
      case ColorSortEffectType.pieceHintBounce:
        final target = event.targetPosition;
        final pieceComponent = _pieceComponentById(event.pieceId);
        if (pieceComponent != null) {
          stage.playBounceEffect(
            pieceComponent,
            targetScale: Vector2(1.16, 0.88),
          );
        }
        if (target != null) {
          world.add(
            stage.createRisingParticles(
              origin: target,
              color: const Color(0xFFFFE082),
              count: 5,
              lifespan: 0.65,
            )..priority = 30,
          );
        }
      case ColorSortEffectType.binHintPulse:
        final target = event.targetPosition;
        if (target != null) {
          _playHintBounceForPiece(event.pieceId, target);
        } else if (event.color != null) {
          final binComponent = _binComponentFor(event.color!);
          if (binComponent != null) {
            stage.playBounceEffect(
              binComponent,
              targetScale: Vector2(1.06, 0.94),
            );
          }
        }
      case ColorSortEffectType.pieceBounceBack:
        final pieceComponent = _pieceComponentById(event.pieceId);
        pieceComponent?.startBounceBack(from: event.position);
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: const Color(0xFFFFF8E1),
            count: 8,
            lifespan: 0.45,
          )..priority = 30,
        );
      case ColorSortEffectType.batchCelebration:
        final starCount = event.subdued ? 5 : 10;
        for (final bin in controller.bins) {
          world.add(
            stage.createFloatingStarParticles(
              origin: bin.position.translate(0, -18),
              count: starCount,
              lifespan: 1.35,
            )..priority = 30,
          );
        }
        for (final pieceComponent in _pieceComponents) {
          stage.playBounceEffect(
            pieceComponent,
            targetScale: Vector2(1.12, 0.92),
            duration: 0.22,
            reverseDuration: 0.22,
          );
        }
      case ColorSortEffectType.sleepyZzz:
        world.add(
          stage.createSleepyZzzParticles(origin: event.position)..priority = 30,
        );
    }
  }
}

/// Painted playmat covering the full virtual viewport, falling back to a
/// solid [fallbackColor] when the sprite cannot load.
class ColorSortPlaymatComponent extends PositionComponent
    with HasGameReference<FlameGame> {
  /// Creates a playmat sized [size] dimmed by [nightness].
  ColorSortPlaymatComponent({
    required Size size,
    required this.fallbackColor,
    required this.nightness,
  }) : super(size: Vector2(size.width, size.height));

  /// Daytime color drawn behind the playmat when the sprite is unavailable.
  final Color fallbackColor;

  /// Current Wind-Down nightness, `0.0` (day) to `1.0` (full night).
  final double Function() nightness;

  Sprite? _sprite;
  Future<void>? _spriteLoadFuture;

  /// Whether the painted playmat sprite has loaded.
  bool get hasSprite => _sprite != null;

  @override
  Future<void> onLoad() async {
    unawaited(ensureSpriteLoaded());
  }

  /// Loads the playmat sprite once, falling back silently when unavailable.
  Future<void> ensureSpriteLoaded() {
    return _spriteLoadFuture ??= _loadSprite();
  }

  Future<void> _loadSprite() async {
    try {
      final image = await game.images.load(WorldAssets.colorSortBackdrop);
      if (!isRemoved) {
        _sprite = Sprite(image);
      }
    } catch (_) {
      // Fall back to the solid fallback color.
    }
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final sprite = _sprite;
    if (sprite != null) {
      sprite.render(
        canvas,
        size: size,
        overridePaint: nightTintPaint(dim, const Color(0xFF4A5A7A)),
      );
    } else {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.x, size.y),
        Paint()..color = Color.lerp(fallbackColor, stage.nightSkyColor, dim)!,
      );
    }
  }
}

/// Subtle recessed panel behind the 3×3 piece tray.
class ColorSortTrayComponent extends Component {
  /// Creates a tray panel for [controller] tinted by [boardColor].
  ColorSortTrayComponent({
    required this.controller,
    required this.boardColor,
    required this.nightness,
  });

  /// Controller owning the tray layout.
  final ColorSortController controller;

  /// Daytime board color for the panel.
  final Color boardColor;

  /// Current Wind-Down nightness.
  final double Function() nightness;

  static final Rect _trayRect = Rect.fromLTWH(268, 515, 830, 450);

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final trayPaint = Paint()
      ..color = _dimColorByNightness(
        Color.lerp(boardColor, const Color(0xFFD8B07E), 0.55)!,
        dim,
      );
    canvas.drawRRect(
      RRect.fromRectAndRadius(_trayRect, const Radius.circular(30)),
      trayPaint,
    );
    final outlinePaint = Paint()
      ..color = _dimColorByNightness(_deepWalnut, dim).withValues(alpha: 0.50)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(_trayRect, const Radius.circular(30)),
      outlinePaint,
    );
  }
}

/// Open color-matched bucket resting on the grass for one dealt color.
class ColorSortBinComponent extends PositionComponent {
  /// Creates a bucket component for the bin at [slotIndex].
  ColorSortBinComponent({
    required this.slotIndex,
    required this.controller,
    required this.bucketSpriteFor,
    required this.nightness,
  }) : super(anchor: Anchor.center) {
    final bin = controller.bins[slotIndex];
    position = Vector2(bin.position.dx, bin.position.dy);
    size = Vector2(280, 290);
    priority = 5;
  }

  /// Index into [controller.bins].
  final int slotIndex;

  /// Controller owning bin state.
  final ColorSortController controller;

  /// Lookup returning the loaded bucket sprite for a [SortColor], if ready.
  final Sprite? Function(SortColor color) bucketSpriteFor;

  /// Current Wind-Down nightness.
  final double Function() nightness;

  double _elapsed = 0;

  /// Bin currently rendered by this component.
  ColorSortBin get currentBin => controller.bins[slotIndex];

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    final bin = currentBin;
    position.setValues(bin.position.dx, bin.position.dy);
    final isHinted =
        !controller.isSleeping && controller.hintedBinColor == bin.color;
    if (isHinted) {
      final pulse = 1.0 + math.sin(_elapsed * 11) * 0.06;
      scale.setValues(pulse, pulse);
    } else {
      scale.setValues(1.0, 1.0);
    }
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final bin = currentBin;
    final color = ColorSortController.colorForSortColor(bin.color);
    final center = Offset(size.x / 2, size.y / 2);
    final isHinted =
        !controller.isSleeping && controller.hintedBinColor == bin.color;

    // Soft contact shadow planted on the grass beneath the bucket.
    final shadowRect = Rect.fromCenter(
      center: Offset(center.dx, size.y - 18),
      width: 170,
      height: 36,
    );
    canvas.drawOval(
      shadowRect,
      Paint()..color = _deepWalnut.withValues(alpha: 0.22 * (1 - dim * 0.5)),
    );

    if (isHinted) {
      final glowPulse = 0.55 + 0.35 * math.sin(_elapsed * 7).abs();
      final haloRect = Rect.fromCenter(
        center: center.translate(0, 12),
        width: 256,
        height: 274,
      );
      canvas.drawOval(
        haloRect,
        Paint()..color = _gold.withValues(alpha: 0.38 * glowPulse),
      );
      canvas.drawOval(
        haloRect.deflate(20),
        Paint()..color = _cream.withValues(alpha: 0.45 * glowPulse),
      );
    }

    final sprite = bucketSpriteFor(bin.color);
    if (sprite != null) {
      final aspect = sprite.srcSize.x / sprite.srcSize.y;
      final drawHeight = size.y - 10;
      final drawWidth = drawHeight * aspect;
      sprite.render(
        canvas,
        position: Vector2((size.x - drawWidth) / 2, 0),
        size: Vector2(drawWidth, drawHeight),
        overridePaint: nightTintPaint(dim, const Color(0xFF4A5A7A)),
      );
      return;
    }

    // Procedural fallback when the bucket sprite has not loaded yet.
    final outerRect = Rect.fromCenter(
      center: center,
      width: size.x,
      height: size.y - 40,
    );
    final innerRect = outerRect.deflate(20);

    final interiorPaint = Paint()
      ..color = _dimColorByNightness(
        Color.lerp(color, const Color(0xFFFFFFFF), 0.82)!,
        dim,
      );
    canvas.drawRRect(
      RRect.fromRectAndRadius(innerRect, const Radius.circular(26)),
      interiorPaint,
    );

    final rimPaint = Paint()
      ..color = _dimColorByNightness(color, dim)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(outerRect, const Radius.circular(36)),
      rimPaint,
    );

    final outlinePaint = Paint()
      ..color = Color.lerp(_deepWalnut, _nightOutline, dim)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(outerRect, const Radius.circular(36)),
      outlinePaint,
    );
  }
}

/// Front lip and body slice of a painted bucket, drawn above settled pieces
/// (`priority = 9`) so sorted items look tucked *inside* the bucket opening.
class ColorSortBucketFrontComponent extends PositionComponent {
  /// Creates a front-rim overlay synced to [parentBin].
  ColorSortBucketFrontComponent({
    required this.parentBin,
    required this.bucketSpriteFor,
    required this.nightness,
  }) : super(anchor: Anchor.center) {
    position = parentBin.position.clone();
    size = parentBin.size.clone();
    priority = 9;
  }

  /// Backing bucket component whose transform this overlay mirrors.
  final ColorSortBinComponent parentBin;

  /// Lookup returning the loaded bucket sprite for a [SortColor], if ready.
  final Sprite? Function(SortColor color) bucketSpriteFor;

  /// Current Wind-Down nightness.
  final double Function() nightness;

  @override
  void update(double dt) {
    super.update(dt);
    position.setFrom(parentBin.position);
    scale.setFrom(parentBin.scale);
  }

  @override
  void render(Canvas canvas) {
    final sprite = bucketSpriteFor(parentBin.currentBin.color);
    if (sprite == null) return;

    final dim = nightness();
    final aspect = sprite.srcSize.x / sprite.srcSize.y;
    final drawHeight = size.y - 10;
    final drawWidth = drawHeight * aspect;
    final left = (size.x - drawWidth) / 2;
    final right = left + drawWidth;
    final sideY = drawHeight * 0.38;
    final controlY = drawHeight * 0.51;

    final frontClip = Path()
      ..moveTo(left, sideY)
      ..quadraticBezierTo(left + drawWidth / 2, controlY, right, sideY)
      ..lineTo(right, drawHeight)
      ..lineTo(left, drawHeight)
      ..close();

    canvas.save();
    canvas.clipPath(frontClip);
    sprite.render(
      canvas,
      position: Vector2(left, 0),
      size: Vector2(drawWidth, drawHeight),
      overridePaint: nightTintPaint(dim, const Color(0xFF4A5A7A)),
    );
    canvas.restore();
  }
}

/// Draggable colorful piece drawn from [buildSorterShapePath].
class ColorSortPieceComponent extends PositionComponent {
  /// Creates a piece component for the piece at [slotIndex].
  ColorSortPieceComponent({
    required this.slotIndex,
    required this.controller,
    required this.nightness,
  }) : super(anchor: Anchor.center) {
    final piece = controller.pieces[slotIndex];
    position = Vector2(piece.position.dx, piece.position.dy);
    size = Vector2(136, 136);
    priority = 10;
  }

  /// Index into [controller.pieces].
  final int slotIndex;

  /// Controller owning piece state.
  final ColorSortController controller;

  /// Current Wind-Down nightness.
  final double Function() nightness;

  static const double _draggedScale = 1.16;
  static const double _bounceBackDuration = 0.26;

  double _elapsed = 0;
  double _celebrationElapsed = 0;
  Offset? _bounceBackOrigin;
  double _bounceBackElapsed = 0;

  /// Piece currently rendered by this component.
  ColorSortPiece get currentPiece => controller.pieces[slotIndex];

  /// Starts a bounce-back tween from [from] toward the piece's tray spot.
  void startBounceBack({required Offset from}) {
    _bounceBackOrigin = from;
    _bounceBackElapsed = 0;
  }

  /// Cancels any in-progress bounce-back tween.
  void cancelBounceBack() {
    _bounceBackOrigin = null;
    _bounceBackElapsed = 0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    final piece = currentPiece;
    final hasScaleEffect = children.whereType<ScaleEffect>().isNotEmpty;

    if (piece.isDragged) {
      cancelBounceBack();
      _celebrationElapsed = 0;
      angle = 0;
      priority = 20;
      position.setValues(piece.position.dx, piece.position.dy);
      if (!hasScaleEffect) scale.setValues(_draggedScale, _draggedScale);
      return;
    }

    if (controller.isSleeping || piece.isSorted) {
      cancelBounceBack();
    }

    if (controller.isCelebrating && !controller.isSleeping && piece.isSorted) {
      _celebrationElapsed += dt;
      final hopWave = math
          .sin(_celebrationElapsed * 9.5 + slotIndex * 0.45)
          .abs();
      position.setValues(piece.position.dx, piece.position.dy - hopWave * 22.0);
      angle = math.sin(_celebrationElapsed * 8.5 + slotIndex * 0.5) * 0.16;
      priority = 8;
      if (!hasScaleEffect) {
        final danceScale = 0.54 * (1.0 + hopWave * 0.12);
        scale.setValues(danceScale, danceScale);
      }
      return;
    }

    if (_bounceBackOrigin != null) {
      _bounceBackElapsed += dt;
      final t = (_bounceBackElapsed / _bounceBackDuration)
          .clamp(0.0, 1.0)
          .toDouble();
      final eased = (1 - math.pow(1 - t, 3)).toDouble();
      final interpolated = Offset.lerp(
        _bounceBackOrigin!,
        piece.trayPosition,
        eased,
      )!;
      position.setValues(interpolated.dx, interpolated.dy);
      priority = 12;
      if (t >= 1.0) cancelBounceBack();
      return;
    }

    final isFloating = !piece.isSorted && !controller.isSleeping;
    if (isFloating) {
      final bob = math.sin(_elapsed * 1.9 + slotIndex * 1.37) * 8.0;
      position.setValues(piece.position.dx, piece.position.dy + bob);
      angle = math.sin(_elapsed * 1.3 + slotIndex * 0.9) * 0.05;
    } else {
      position.setValues(piece.position.dx, piece.position.dy);
      angle = 0;
    }
    priority = piece.isSorted ? 8 : 10;
    if (!hasScaleEffect) {
      final baseScale = piece.isSorted ? 0.54 : 1.0;
      final isHinted =
          !controller.isSleeping && controller.hintedPieceId == piece.id;
      if (isHinted) {
        final pulse = baseScale * (1.0 + math.sin(_elapsed * 11) * 0.08);
        scale.setValues(pulse, pulse);
      } else {
        scale.setValues(baseScale, baseScale);
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final piece = currentPiece;
    final color = ColorSortController.colorForSortColor(piece.color);
    final path = buildSorterShapePath(piece.shape, Size(size.x, size.y));
    final isHinted =
        !controller.isSleeping && controller.hintedPieceId == piece.id;

    if (isHinted) {
      final glowPulse = 0.50 + 0.30 * math.sin(_elapsed * 7).abs();
      final goldGlow = Paint()
        ..color = _gold.withValues(alpha: 0.45 * glowPulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, goldGlow);
    }

    if (controller.isCelebrating && !controller.isSleeping && piece.isSorted) {
      final haloPulse =
          0.60 + 0.30 * math.sin(_celebrationElapsed * 6 + slotIndex).abs();
      final quietScale = controller.isQuietMode ? 0.55 : 1.0;
      final goldHalo = Paint()
        ..color = _gold.withValues(alpha: 0.40 * haloPulse * quietScale)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 28
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, goldHalo);
      final creamHalo = Paint()
        ..color = _cream.withValues(alpha: 0.72 * haloPulse * quietScale)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, creamHalo);
    }

    if (piece.isDragged) {
      canvas.save();
      canvas.translate(0, 15);
      canvas.drawPath(
        path,
        Paint()..color = _deepWalnut.withValues(alpha: 0.24),
      );
      canvas.restore();
    } else if (!piece.isSorted) {
      canvas.save();
      canvas.translate(0, 5);
      canvas.drawPath(
        path,
        Paint()..color = _deepWalnut.withValues(alpha: 0.12),
      );
      canvas.restore();
    }

    canvas.drawPath(path, Paint()..color = _dimColorByNightness(color, dim));

    if (dim < 0.85) {
      final bevelFade = 1 - (dim / 0.85);
      canvas.save();
      canvas.clipPath(path);
      canvas.translate(-7, -9);
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFFDF7).withValues(alpha: 0.28 * bevelFade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14,
      );
      canvas.translate(14, 18);
      canvas.drawPath(
        path,
        Paint()
          ..color = _deepWalnut.withValues(alpha: 0.12 * bevelFade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10,
      );
      canvas.restore();
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = Color.lerp(_deepWalnut, _nightOutline, dim)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.5
        ..strokeJoin = StrokeJoin.round,
    );

    if (controller.isSleeping || dim >= 0.5) {
      stage.renderClosedSleepEyes(
        canvas,
        leftCenter: Offset(size.x * 0.40, size.y * 0.50),
        rightCenter: Offset(size.x * 0.60, size.y * 0.50),
        radius: 10.0,
        strokeWidth: 4.5,
        color: const Color(0xFFE0E6EE).withValues(alpha: 0.85),
      );
      stage.renderSleepCue(canvas, centerX: size.x / 2, top: 18);
    }
  }
}

/// Calm sunburst, hero-star, and floating paper-star celebration overlay.
class ColorSortCelebrationOverlayComponent extends Component {
  /// Creates a celebration overlay for [controller].
  ColorSortCelebrationOverlayComponent({
    required this.controller,
    required this.viewportSize,
  }) : _paperStars = _buildPaperStars(viewportSize) {
    priority = 22;
  }

  /// Controller driving celebration state.
  final ColorSortController controller;

  /// Virtual viewport size of the stage.
  final Size viewportSize;

  static const int _fullPaperStarCount = 24;
  static const int _quietPaperStarCount = 12;

  static const List<Color> _paperStarPalette = [
    Color(0xFFE9B44C),
    Color(0xFFFAF4E6),
    Color(0xFFD9533F),
    Color(0xFF9BC8DE),
    Color(0xFF7BA674),
    Color(0xFFF2E6CE),
  ];

  final List<_HeroCelebrationStar> _heroStars = [
    _HeroCelebrationStar(
      target: Offset(195, 120),
      outerRadius: 38,
      delay: 0.0,
      spinRate: 1.1,
    ),
    _HeroCelebrationStar(
      target: Offset(363, 92),
      outerRadius: 34,
      delay: 0.02,
      spinRate: -1.0,
    ),
    _HeroCelebrationStar(
      target: Offset(683, 96),
      outerRadius: 42,
      delay: 0.04,
      spinRate: 1.2,
    ),
    _HeroCelebrationStar(
      target: Offset(1003, 92),
      outerRadius: 34,
      delay: 0.02,
      spinRate: -1.0,
    ),
    _HeroCelebrationStar(
      target: Offset(1171, 120),
      outerRadius: 38,
      delay: 0.0,
      spinRate: 1.1,
    ),
    _HeroCelebrationStar(
      target: Offset(240, 225),
      outerRadius: 32,
      delay: 0.06,
      spinRate: -1.3,
    ),
    _HeroCelebrationStar(
      target: Offset(1126, 225),
      outerRadius: 32,
      delay: 0.06,
      spinRate: 1.3,
    ),
  ];

  final List<_PaperStarPiece> _paperStars;
  double _elapsed = 0;

  static List<_PaperStarPiece> _buildPaperStars(Size viewportSize) {
    final rng = math.Random(2026);
    return [
      for (var i = 0; i < _fullPaperStarCount; i++)
        _PaperStarPiece(
          startX: (i + 0.5) * viewportSize.width / _fullPaperStarCount,
          startY: viewportSize.height * (0.48 + rng.nextDouble() * 0.34),
          riseDistance: 220 + rng.nextDouble() * 190,
          swayAmplitude: 14 + rng.nextDouble() * 22,
          swayFrequency: 1.6 + rng.nextDouble() * 1.4,
          phase: rng.nextDouble() * math.pi * 2,
          spinSpeed: (rng.nextDouble() * 2 - 1) * 2.2,
          size: 14 + rng.nextDouble() * 10,
          color: _paperStarPalette[i % _paperStarPalette.length],
        ),
    ];
  }

  /// Whether the celebration is currently visible.
  bool get isCelebrationVisible =>
      controller.isCelebrating && !controller.isSleeping;

  /// Normalized progress (`0.0..1.0`) through the celebration window.
  double get celebrationProgress {
    if (!isCelebrationVisible) return 0.0;
    final totalSeconds =
        ColorSortController.batchCelebrationDuration.inMicroseconds /
        Duration.microsecondsPerSecond;
    final dtProgress = totalSeconds <= 0 ? 1.0 : (_elapsed / totalSeconds);
    return math.max(controller.celebrationProgress, dtProgress.clamp(0.0, 1.0));
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed = isCelebrationVisible ? _elapsed + dt : 0;
  }

  @override
  void render(Canvas canvas) {
    if (!isCelebrationVisible) return;
    final progress = celebrationProgress;
    final bloomT = (progress / 0.24).clamp(0.0, 1.0);
    final bloom = (1 - math.pow(1 - bloomT, 3)).toDouble();
    final fadeOut = progress > 0.74
        ? (1 - (progress - 0.74) / 0.26).clamp(0.0, 1.0).toDouble()
        : 1.0;
    final envelope = bloom * fadeOut;
    final quietFactor = controller.isQuietMode ? 0.55 : 1.0;
    final alphaScale = envelope * quietFactor;

    _renderSunburst(canvas, progress, bloom, alphaScale);
    _renderHeroStars(canvas, progress, fadeOut, alphaScale);
    _renderFloatingPaperStars(canvas, progress, fadeOut);
  }

  void _renderSunburst(
    Canvas canvas,
    double progress,
    double bloom,
    double alphaScale,
  ) {
    final center = Offset(
      viewportSize.width / 2,
      ColorSortController.defaultBinCenters.first.dy,
    );
    canvas.drawCircle(
      center,
      420.0 * (0.65 + 0.35 * bloom),
      Paint()..color = _cream.withValues(alpha: 0.18 * alphaScale),
    );
    const rayCount = 12;
    const halfSpread = 0.105;
    final rayLength = 520.0 * bloom;
    final baseRotation = progress * 0.22;
    for (var i = 0; i < rayCount; i++) {
      final angle = baseRotation + i * (math.pi * 2 / rayCount);
      final tip =
          center +
          Offset(math.cos(angle) * rayLength, math.sin(angle) * rayLength);
      final left =
          center +
          Offset(
            math.cos(angle - halfSpread) * 40,
            math.sin(angle - halfSpread) * 40,
          );
      final right =
          center +
          Offset(
            math.cos(angle + halfSpread) * 40,
            math.sin(angle + halfSpread) * 40,
          );
      final rayPath = Path()
        ..moveTo(left.dx, left.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(right.dx, right.dy)
        ..close();
      canvas.drawPath(
        rayPath,
        Paint()..color = _gold.withValues(alpha: 0.14 * alphaScale),
      );
    }
  }

  void _renderHeroStars(
    Canvas canvas,
    double progress,
    double fadeOut,
    double alphaScale,
  ) {
    final origin = Offset(
      viewportSize.width / 2,
      ColorSortController.defaultBinCenters.first.dy,
    );
    for (final star in _heroStars) {
      final localT = ((progress - star.delay) / 0.32).clamp(0.0, 1.0);
      if (localT <= 0.0) continue;
      final eased = (1 - math.pow(1 - localT, 3)).toDouble();
      final position = Offset.lerp(origin, star.target, eased)!;
      final overshoot = localT < 0.75
          ? 1.0 + math.sin(localT / 0.75 * math.pi) * 0.16
          : 1.0;
      final starScale = (eased * overshoot * (0.85 + 0.15 * fadeOut)).clamp(
        0.0,
        1.25,
      );
      final alpha = (eased * fadeOut * (controller.isQuietMode ? 0.55 : 1.0))
          .clamp(0.0, 1.0)
          .toDouble();
      canvas.save();
      canvas.translate(position.dx, position.dy);
      canvas.rotate(progress * star.spinRate);
      canvas.scale(starScale, starScale);
      canvas.drawCircle(
        Offset.zero,
        star.outerRadius * 1.15,
        Paint()..color = _cream.withValues(alpha: 0.32 * alpha),
      );
      final starPath = stage.buildStarPath(
        Offset.zero,
        outerRadius: star.outerRadius,
        innerRadius: star.outerRadius * 0.48,
      );
      canvas.drawPath(
        starPath,
        Paint()..color = _gold.withValues(alpha: alpha),
      );
      canvas.drawPath(
        starPath,
        Paint()
          ..color = _deepWalnut.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.0,
      );
      final innerPath = stage.buildStarPath(
        Offset.zero,
        outerRadius: star.outerRadius * 0.44,
        innerRadius: star.outerRadius * 0.22,
      );
      canvas.drawPath(
        innerPath,
        Paint()..color = _cream.withValues(alpha: 0.85 * alpha),
      );
      canvas.restore();
    }
  }

  void _renderFloatingPaperStars(
    Canvas canvas,
    double progress,
    double fadeOut,
  ) {
    final count = controller.isQuietMode
        ? _quietPaperStarCount
        : _fullPaperStarCount;
    final baseAlpha = (controller.isQuietMode ? 0.50 : 0.88) * fadeOut;
    for (var i = 0; i < count; i++) {
      final piece = _paperStars[i];
      final x =
          piece.startX +
          math.sin(progress * math.pi * piece.swayFrequency + piece.phase) *
              piece.swayAmplitude;
      final y = piece.startY - progress * piece.riseDistance;
      if (y < -40 || y > viewportSize.height + 40) continue;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * piece.spinSpeed);
      final starPath = stage.buildStarPath(
        Offset.zero,
        outerRadius: piece.size * 0.72,
        innerRadius: piece.size * 0.34,
      );
      canvas.drawPath(
        starPath,
        Paint()..color = piece.color.withValues(alpha: baseAlpha),
      );
      canvas.drawPath(
        starPath,
        Paint()
          ..color = _deepWalnut.withValues(alpha: baseAlpha * 0.70)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      canvas.restore();
    }
  }
}

class _HeroCelebrationStar {
  const _HeroCelebrationStar({
    required this.target,
    required this.outerRadius,
    required this.delay,
    required this.spinRate,
  });

  final Offset target;
  final double outerRadius;
  final double delay;
  final double spinRate;
}

class _PaperStarPiece {
  const _PaperStarPiece({
    required this.startX,
    required this.startY,
    required this.riseDistance,
    required this.swayAmplitude,
    required this.swayFrequency,
    required this.phase,
    required this.spinSpeed,
    required this.size,
    required this.color,
  });

  final double startX;
  final double startY;
  final double riseDistance;
  final double swayAmplitude;
  final double swayFrequency;
  final double phase;
  final double spinSpeed;
  final double size;
  final Color color;
}
