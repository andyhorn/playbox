import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:playbox/coloring/coloring_pages.dart';
import 'package:playbox/coloring/crayon_wax_texture.dart';
import 'package:playbox/controllers/coloring_controller.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ui/storybook_palette.dart';
import 'package:playbox/worlds/world_assets.dart';

const Color _deepWalnut = StorybookPalette.deepWalnut;
const Color _nightOutline = Color(0xFF2B3544);

/// Flame 2D canvas rendering the Warm Picture-Book magic inside-the-lines Coloring stage.
class ColoringGame extends FlameGame {
  /// Creates a Coloring Flame canvas driven by [controller].
  ColoringGame({
    required this.controller,
    this.skyColor = const Color(0xFFFDEBD0),
  })  : _fade = WindDownFade(isSleeping: () => controller.isSleeping),
        super(
         camera: createCoverStageCamera(virtualSize: controller.viewportSize),
        );

  /// Night sky background color used during Wind-Down.
  static const Color nightSkyColor = stage.nightSkyColor;

  /// Pure-Dart Coloring controller owning pages, strokes, palette, and sleep state.
  final ColoringController controller;

  /// Daytime warm playroom table fallback color.
  final Color skyColor;

  final WindDownFade _fade;
  ColoringPlaymatComponent? _playmat;
  StreamSubscription<ColoringEffectEvent>? _effectsSubscription;

  /// The Wind-Down fade driving this stage's dimming, for tests.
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
    final size = controller.viewportSize;

    final playmat = ColoringPlaymatComponent(
      size: size,
      fallbackColor: skyColor,
      nightness: () => _fade.nightness,
    )..priority = 0;
    _playmat = playmat;
    world.add(playmat);

    world.add(
      ColoringSheetComponent(
        controller: controller,
        nightness: () => _fade.nightness,
      )..priority = 5,
    );

    world.add(
      stage.SleepAtmosphereComponent(
        viewportSize: size,
        nightness: () => _fade.nightness,
      )..priority = 24,
    );

    world.add(
      stage.NightSkyComponent(
        viewportSize: size,
        opacity: () => _fade.nightness,
        veilColor: nightSkyColor.withValues(alpha: 0.28),
      )..priority = 25,
    );

    _effectsSubscription = controller.effects.listen(_handleEffect);
  }

  /// Preloads the bundled linen playmat sprite.
  Future<void> preloadSprites() async {
    await _playmat?.ensureSpriteLoaded();
  }

  /// Whether the playmat sprite has finished decoding and is ready to render.
  bool get hasPlaymatSpriteLoaded => _playmat?.hasSprite ?? false;

  /// Handles a raw pointer down in widget-local coordinates.
  void handlePointerDown(int pointerId, Offset widgetPosition) {
    controller.handlePointerDown(
      pointerId,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Handles a raw pointer move in widget-local coordinates.
  void handlePointerMove(int pointerId, Offset widgetPosition) {
    controller.handlePointerMove(
      pointerId,
      stage.toWorldStageOffset(camera, widgetPosition),
    );
  }

  /// Handles a raw pointer release in widget-local coordinates.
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

  void _handleEffect(ColoringEffectEvent event) {
    switch (event.type) {
      case ColoringEffectType.crayonDab:
        world.add(
          stage.createBurstParticles(
            origin: event.position,
            color: event.color ?? StorybookPalette.marigoldOchre,
            count: event.subdued ? 3 : 5,
            lifespan: 0.32,
          )..priority = 30,
        );
      case ColoringEffectType.regionCompleted:
        world.add(
          stage.createFloatingStarParticles(
            origin: event.position,
            count: event.subdued ? 3 : 6,
            lifespan: 1.0,
          )..priority = 30,
        );
      case ColoringEffectType.pageCelebration:
        final paper = ColoringPageCatalog.paperRect;
        final starCount = event.subdued ? 5 : 10;
        for (final xFraction in const [0.25, 0.5, 0.75]) {
          world.add(
            stage.createFloatingStarParticles(
              origin: Offset(
                paper.left + paper.width * xFraction,
                paper.top + paper.height * 0.45,
              ),
              count: starCount,
              lifespan: 1.5,
            )..priority = 30,
          );
        }
      case ColoringEffectType.pageTransition:
        world.add(
          stage.createRisingParticles(
            origin: event.position,
            color: StorybookPalette.paperCream,
            count: event.subdued ? 3 : 6,
            lifespan: 0.55,
          )..priority = 30,
        );
      case ColoringEffectType.sleepyZzz:
        world.add(
          stage.createSleepyZzzParticles(origin: event.position)..priority = 30,
        );
    }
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
}

/// Soft woven linen playmat backdrop beneath the sketchbook coloring page.
class ColoringPlaymatComponent extends PositionComponent
    with HasGameReference<FlameGame> {
  /// Creates the full-stage playmat dimmed smoothly by [nightness].
  ColoringPlaymatComponent({
    required Size size,
    required this.fallbackColor,
    required this.nightness,
  }) : super(size: Vector2(size.width, size.height));

  /// Fallback daytime fill when the bundled playmat PNG is unavailable.
  final Color fallbackColor;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  Sprite? _sprite;
  Future<void>? _spriteLoadFuture;

  /// Whether the playmat sprite has finished loading.
  bool get hasSprite => _sprite != null;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    unawaited(ensureSpriteLoaded());
  }

  /// Ensures the playmat backdrop image is decoded and cached on this component.
  Future<void> ensureSpriteLoaded() {
    return _spriteLoadFuture ??= _loadSprite();
  }

  Future<void> _loadSprite() async {
    try {
      final image = await game.images.load(WorldAssets.shapeSorterPlaymat);
      if (!isRemoved) {
        _sprite = Sprite(image);
      }
    } catch (_) {
      // Headless tests fall back cleanly to [fallbackColor].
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
      return;
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.x, size.y),
      Paint()..color = Color.lerp(fallbackColor, stage.nightSkyColor, dim)!,
    );
  }
}

class _CachedStrokePath {
  _CachedStrokePath({required this.pointCount, required this.path});

  final int pointCount;
  final Path path;
}

class _CachedWaxSegmentPaths {
  _CachedWaxSegmentPaths({required this.pointCount, required this.segments});

  final int pointCount;
  final List<Path> segments;
}

/// Renders the sketchbook paper sheet, clipped magic inside-the-lines crayon
/// strokes, crisp Warm Picture-Book outlines, and charming detail ink lines.
class ColoringSheetComponent extends Component {
  /// Creates the coloring sheet synchronized with [controller].
  ColoringSheetComponent({required this.controller, required this.nightness});

  /// Coloring controller supplying the active page and strokes.
  final ColoringController controller;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  final Map<int, _CachedStrokePath> _strokePathCache = {};
  final Map<int, _CachedWaxSegmentPaths> _waxSegmentPathCache = {};
  ColoringPageId? _lastRenderedPageId;
  double _elapsed = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  Path _pathForStroke(ColoringStroke stroke) {
    final cached = _strokePathCache[stroke.id];
    if (cached != null && cached.pointCount == stroke.pointCount) {
      return cached.path;
    }

    final pts = stroke.points;
    final path = Path();
    if (pts.length == 1) {
      path.moveTo(pts.first.dx, pts.first.dy);
    } else if (pts.length == 2) {
      path
        ..moveTo(pts[0].dx, pts[0].dy)
        ..lineTo(pts[1].dx, pts[1].dy);
    } else {
      path.moveTo(pts.first.dx, pts.first.dy);
      for (var i = 1; i < pts.length - 1; i++) {
        final mid = Offset(
          (pts[i].dx + pts[i + 1].dx) / 2,
          (pts[i].dy + pts[i + 1].dy) / 2,
        );
        path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
      }
      path.lineTo(pts.last.dx, pts.last.dy);
    }

    _strokePathCache[stroke.id] = _CachedStrokePath(
      pointCount: stroke.pointCount,
      path: path,
    );
    return path;
  }

  @override
  void render(Canvas canvas) {
    final dim = nightness();
    final page = controller.currentPage;
    final strokes = controller.currentPageStrokes;

    if (_lastRenderedPageId != page.id || strokes.isEmpty) {
      _strokePathCache.clear();
      _waxSegmentPathCache.clear();
      _lastRenderedPageId = page.id;
    }

    final paperRect = ColoringPageCatalog.paperRect;
    final artRect = ColoringPageCatalog.artRect;
    final paperColor = nightTintColor(StorybookPalette.paperCream, dim);
    final boardColor = nightTintColor(StorybookPalette.birchWood, dim);
    final outlineColor = Color.lerp(_deepWalnut, _nightOutline, dim)!;

    // Soft grounded shadow under the sketchbook.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        paperRect.inflate(14).translate(0, 14),
        const Radius.circular(36),
      ),
      Paint()..color = _deepWalnut.withValues(alpha: 0.20),
    );

    // Celebration golden halo when the child finishes all subject regions.
    if (controller.isCelebrating) {
      final pulse = 0.55 + 0.35 * math.sin(_elapsed * 7).abs();
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          paperRect.inflate(22),
          const Radius.circular(40),
        ),
        Paint()
          ..color = StorybookPalette.marigoldOchre.withValues(
            alpha: (controller.isQuietMode ? 0.28 : 0.50) * pulse,
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = 18,
      );
    }

    // Warm birch wooden sketchbook backing frame.
    final boardRRect = RRect.fromRectAndRadius(
      paperRect.inflate(14),
      const Radius.circular(34),
    );
    canvas.drawRRect(boardRRect, Paint()..color = boardColor);
    canvas.drawRRect(
      boardRRect,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5,
    );

    // Cream coloring-book paper page.
    final paperRRect = RRect.fromRectAndRadius(
      paperRect,
      const Radius.circular(28),
    );
    canvas.drawRRect(paperRRect, Paint()..color = paperColor);
    canvas.drawRRect(
      paperRRect,
      Paint()
        ..color = outlineColor.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Group strokes and fills by regionId for a single clean
    // back-to-front region pass.
    final strokesByRegion = <String, List<ColoringStroke>>{};
    for (final stroke in strokes) {
      strokesByRegion.putIfAbsent(stroke.regionId, () => []).add(stroke);
    }
    final fillsByRegion = <String, List<ColoringFill>>{};
    for (final fill in controller.currentPageFills) {
      fillsByRegion.putIfAbsent(fill.regionId, () => []).add(fill);
    }

    // Paint regions back-to-front. Each foreground region paints an opaque paper
    // base, clips its own crayon strokes strictly inside `region.path`, and
    // draws its crisp Warm Picture-Book outline on top so front shapes cleanly
    // occlude rear outlines without X-ray overlap.
    final basePaperPaint = Paint()..color = paperColor;
    final outlinePaint = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    for (final region in page.regions) {
      if (!region.isBackground) {
        canvas.drawPath(region.path, basePaperPaint);
      }
      // A Fill is the region's base content: paint it solid and clipped to
      // the region path, underneath strokes, outlines, and ink details.
      final regionFills = fillsByRegion[region.id];
      if (regionFills != null && regionFills.isNotEmpty) {
        canvas.save();
        canvas.clipPath(region.path);
        for (final fill in regionFills) {
          canvas.drawPath(
            region.path,
            Paint()..color = nightTintColor(fill.color, dim),
          );
        }
        canvas.restore();
      }
      final regionStrokes = strokesByRegion[region.id];
      if (regionStrokes != null && regionStrokes.isNotEmpty) {
        canvas.save();
        canvas.clipPath(region.path);
        for (final stroke in regionStrokes) {
          _renderStroke(canvas, stroke, paperColor, dim);
        }
        canvas.restore();
      }
      if (!region.isBackground) {
        canvas.drawPath(region.path, outlinePaint);
      }
    }

    // Subtle inset frame framing the art paper area.
    canvas.drawRRect(
      RRect.fromRectAndRadius(artRect, const Radius.circular(24)),
      Paint()
        ..color = outlineColor.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );

    // Charming non-colorable details (eyes, smiles, whiskers, panes) on top.
    page.paintDetails?.call(canvas, outlineColor, dim);

    // Cozy spiral sketchbook rings along the top edge.
    _renderSpiralRings(canvas, paperRect, outlineColor, dim);
  }

  void _renderStroke(
    Canvas canvas,
    ColoringStroke stroke,
    Color paperColor,
    double dim,
  ) {
    final drawColor = stroke.isEraser
        ? paperColor
        : nightTintColor(stroke.color, dim);
    // Only Crayon gets wax grain; Pencil, Marker, and the Eraser stay
    // clean and solid. Every non-eraser stroke keeps the soft white
    // highlight it had before Tools existed. Grain values are pure
    // functions of the stroke's stable id (see crayon_wax_texture.dart),
    // so they are identical every frame.
    final isCrayon = stroke.tool == ColoringTool.crayon;
    // Crayon takes a slightly reduced base alpha so the grain overlay
    // reads as wax rather than a second solid pass; other strokes keep
    // their original base alphas.
    final baseAlpha = isCrayon
        ? 0.78
        : stroke.isEraser
            ? 1.0
            : (stroke.pointCount == 1 ? 0.92 : 0.90);

    if (stroke.pointCount == 1) {
      final pt = stroke.points.first;
      final radius = stroke.strokeWidth / 2;
      canvas.drawCircle(
        pt,
        radius,
        Paint()..color = drawColor.withValues(alpha: baseAlpha),
      );
      if (isCrayon) {
        final grain = crayonWaxDotGrain(stroke.id);
        canvas.drawCircle(
          pt + grain.offset * radius,
          radius * grain.radiusFactor,
          Paint()..color = drawColor.withValues(alpha: grain.alpha),
        );
      }
      if (!stroke.isEraser) {
        canvas.drawCircle(
          pt.translate(-3, -3),
          stroke.strokeWidth * 0.26,
          Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.16),
        );
      }
      return;
    }

    final path = _pathForStroke(stroke);
    final basePaint = Paint()
      ..color = drawColor.withValues(alpha: baseAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke.strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, basePaint);

    if (isCrayon) {
      // Wax grain: repaint the same quadratic path segment-by-segment
      // (partitioned in crayon_wax_texture.dart, so geometry and region
      // clipping are unchanged) with a deterministic alpha/width per
      // segment, giving subtle variable opacity along the stroke.
      final segments = _waxSegmentPathsFor(stroke);
      for (var i = 0; i < segments.length; i++) {
        canvas.drawPath(
          segments[i],
          Paint()
            ..color = drawColor.withValues(
              alpha: crayonWaxSegmentAlpha(stroke.id, i),
            )
            ..style = PaintingStyle.stroke
            ..strokeWidth =
                stroke.strokeWidth * crayonWaxSegmentWidthFactor(stroke.id, i)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
    }

    // Subtle soft highlight along the core of every non-eraser stroke,
    // as before Tools existed; only the wax grain is Crayon-only.
    if (!stroke.isEraser) {
      final highlightPaint = Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.15)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke.strokeWidth * 0.45
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, highlightPaint);
    }
  }

  List<Path> _waxSegmentPathsFor(ColoringStroke stroke) {
    final cached = _waxSegmentPathCache[stroke.id];
    if (cached != null && cached.pointCount == stroke.pointCount) {
      return cached.segments;
    }
    final segments = crayonWaxSegmentPaths(stroke.points);
    _waxSegmentPathCache[stroke.id] = _CachedWaxSegmentPaths(
      pointCount: stroke.pointCount,
      segments: segments,
    );
    return segments;
  }

  void _renderSpiralRings(
    Canvas canvas,
    Rect paperRect,
    Color outlineColor,
    double dim,
  ) {
    final ringFill = nightTintColor(StorybookPalette.birchLedge, dim);
    final holeColor = outlineColor.withValues(alpha: 0.45);
    final ringStroke = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    const count = 8;
    final startX = paperRect.left + 90;
    final endX = paperRect.right - 90;
    final spacing = (endX - startX) / (count - 1);

    for (var i = 0; i < count; i++) {
      final x = startX + i * spacing;
      canvas.drawCircle(
        Offset(x, paperRect.top + 16),
        8,
        Paint()..color = holeColor,
      );
      final ringRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x, paperRect.top - 2),
          width: 14,
          height: 34,
        ),
        const Radius.circular(7),
      );
      canvas.drawRRect(ringRect, Paint()..color = ringFill);
      canvas.drawRRect(ringRect, ringStroke);
    }
  }
}
