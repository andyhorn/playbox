import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/coloring/coloring_pages.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';

/// Visual effect types emitted by [ColoringController] for the Flame canvas.
enum ColoringEffectType {
  /// Gentle crayon sparkle burst emitted when starting a stroke inside a region.
  crayonDab,

  /// Soft mini-celebration burst the first time a region becomes richly colored.
  regionCompleted,

  /// Joyful floating-star celebration once every subject region is colored.
  pageCelebration,

  /// Soft paper puff emitted when flipping to another page or clearing a page.
  pageTransition,

  /// Rising Wind-Down sleep Zzz particles emitted on taps during sleep.
  sleepyZzz,
}

/// Transient visual effect event emitted by [ColoringController].
class ColoringEffectEvent {
  /// Creates a coloring effect event at [position].
  const ColoringEffectEvent({
    required this.type,
    required this.position,
    this.color,
    this.subdued = false,
  });

  /// Kind of visual effect to spawn.
  final ColoringEffectType type;

  /// Origin coordinate in virtual `1366×1024` stage space.
  final Offset position;

  /// Optional crayon color tint for sparkle particles.
  final Color? color;

  /// Whether Quiet Mode asks the canvas to soften celebratory sparkles.
  final bool subdued;
}

/// One continuous inside-the-lines crayon (or eraser) stroke bound to a single region.
class ColoringStroke {
  /// Creates a stroke bound to [regionId] starting at [initialPoint].
  ColoringStroke({
    required this.id,
    required this.regionId,
    required this.color,
    required this.strokeWidth,
    required Offset initialPoint,
    this.isEraser = false,
  }) : _points = [initialPoint];

  /// Monotonically increasing identifier for renderer path caching.
  final int id;

  /// Identifier of the [ColoringRegion] this stroke is clipped to.
  final String regionId;

  /// Crayon paint color (or paper cream when [isEraser] is true).
  final Color color;

  /// Brush diameter in virtual stage units.
  final double strokeWidth;

  /// Whether this stroke erases pigment back to clean paper.
  final bool isEraser;

  final List<Offset> _points;

  /// Points along the stroke in virtual stage coordinates.
  List<Offset> get points => List.unmodifiable(_points);

  /// Current number of points in this stroke.
  int get pointCount => _points.length;

  /// Most recent point appended to this stroke.
  Offset get lastPoint => _points.last;

  void _addPoint(Offset point) {
    _points.add(point);
  }
}

class _RegionCoverageGrid {
  _RegionCoverageGrid({required this.samplePoints});

  final List<Offset> samplePoints;
}

class _PageArtworkState {
  final List<ColoringStroke> strokes = [];
  final Map<String, Set<int>> coveredSamples = {};
  final Set<String> completedRegions = {};
  bool hasCelebrated = false;

  void clear() {
    strokes.clear();
    coveredSamples.clear();
    completedRegions.clear();
    hasCelebrated = false;
  }
}

/// Pure-Dart controller for the Playbox Coloring experience.
///
/// Tracks per-pointer magic inside-the-lines strokes (so resting palms never
/// block drawing), remembers artwork per page during the session, tracks
/// per-region coverage for gentle celebrations, and honors Quiet Mode and
/// Wind-Down sleep.
class ColoringController extends ChangeNotifier {
  /// Creates a Coloring controller backed by [audio], [clock], and [parentSettings].
  ColoringController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    List<ColoringPageDefinition>? pages,
    List<ColoringSwatch>? palette,
  })  : _parentSettings = parentSettings,
        _pages = List.unmodifiable(pages ?? ColoringPageCatalog.pages),
        _palette = List.unmodifiable(palette ?? ColoringPalette.all),
        _isSleeping = parentSettings.windDownActive {
    assert(_pages.isNotEmpty, 'ColoringController requires at least one page');
    assert(
      _palette.isNotEmpty,
      'ColoringController requires at least one swatch',
    );
    _parentSettings.addListener(_handleParentSettingsChanged);
  }

  /// Fixed virtual landscape viewport size for the Coloring canvas.
  static const Size defaultViewportSize = Size(1366, 1024);

  /// Generous toddler-friendly crayon brush width in virtual stage pixels.
  static const double defaultCrayonWidth = 58.0;

  /// Slightly wider eraser brush width so wiping feels effortless.
  static const double defaultEraserWidth = 68.0;

  /// Minimum distance between consecutive stroke points to keep paths smooth.
  static const double minPointSpacing = 5.0;

  /// Grid step in virtual pixels used to estimate region coverage.
  static const double coverageSampleStep = 30.0;

  /// Fraction of a region's visible interior samples needed to mark it colored.
  static const double regionCompletionThreshold = 0.35;

  /// Minimum interval between soft crayon dab cues so rapid taps stay calm.
  static const Duration strokeCueCooldown = Duration(milliseconds: 140);

  /// Duration of the page-completion celebration highlight window.
  static const Duration celebrationDuration = Duration(milliseconds: 1600);

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final List<ColoringPageDefinition> _pages;
  final List<ColoringSwatch> _palette;

  final Map<ColoringPageId, _PageArtworkState> _artworkByPage = {};
  final Map<ColoringPageId, Map<String, _RegionCoverageGrid>> _gridsByPage = {};
  final Map<int, ColoringStroke> _activePointers = {};
  final StreamController<ColoringEffectEvent> _effectsController =
      StreamController<ColoringEffectEvent>.broadcast(sync: true);

  int _currentPageIndex = 0;
  int _selectedSwatchIndex = 0;
  int _nextStrokeId = 1;
  int _completedPagesCount = 0;
  DateTime? _lastStrokeCueAt;
  DateTime? _celebrationEndsAt;
  bool _isSleeping;
  bool _nextSleepCueIsChime = false;

  /// Fixed virtual landscape viewport size for the Coloring stage.
  Size get viewportSize => defaultViewportSize;

  /// All available coloring pages in book order.
  List<ColoringPageDefinition> get pages => _pages;

  /// All available crayons and eraser in tray order.
  List<ColoringSwatch> get palette => _palette;

  /// Index of the currently visible page in [pages].
  int get currentPageIndex => _currentPageIndex;

  /// Currently visible coloring page definition.
  ColoringPageDefinition get currentPage => _pages[_currentPageIndex];

  /// Index of the currently selected crayon or eraser in [palette].
  int get selectedSwatchIndex => _selectedSwatchIndex;

  /// Currently selected crayon or eraser swatch.
  ColoringSwatch get selectedSwatch => _palette[_selectedSwatchIndex];

  /// Immutable view of strokes currently drawn on [currentPage].
  List<ColoringStroke> get currentPageStrokes =>
      List.unmodifiable(_artworkFor(currentPage.id).strokes);

  /// Whether any strokes have been drawn on [currentPage].
  bool get hasAnyStrokesOnCurrentPage =>
      _artworkFor(currentPage.id).strokes.isNotEmpty;

  /// Whether at least one pointer is currently drawing a stroke.
  bool get hasActiveStroke => _activePointers.isNotEmpty;

  /// Number of foreground subject regions on [currentPage] that are colored.
  int get coloredSubjectRegionCount =>
      _artworkFor(currentPage.id).completedRegions.length;

  /// Total foreground subject regions on [currentPage].
  int get totalSubjectRegionCount => currentPage.subjectRegions.length;

  /// Whether [currentPage] has already celebrated completion since last clear.
  bool get hasCurrentPageCelebrated =>
      _artworkFor(currentPage.id).hasCelebrated;

  /// Whether the page-completion celebration highlight is currently active.
  bool get isCelebrating =>
      !_isSleeping &&
      _celebrationEndsAt != null &&
      _clock.now().isBefore(_celebrationEndsAt!);

  /// Whether Wind-Down sleep mode is currently active.
  bool get isSleeping => _isSleeping;

  /// Whether Wind-Down has activated and is waiting for an active stroke to end.
  bool get isWindDownPending => _parentSettings.windDownActive && !_isSleeping;

  /// Whether Quiet Mode is currently enabled.
  bool get isQuietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects emitted by interactions.
  Stream<ColoringEffectEvent> get effects => _effectsController.stream;

  /// Returns estimated color coverage (`0.0..1.0`) for [regionId] on [currentPage].
  double regionCoverage(String regionId) {
    final grids = _coverageGridsFor(currentPage);
    final grid = grids[regionId];
    if (grid == null || grid.samplePoints.isEmpty) return 0.0;
    final covered = _artworkFor(currentPage.id).coveredSamples[regionId]?.length ?? 0;
    return (covered / grid.samplePoints.length).clamp(0.0, 1.0);
  }

  /// Returns the front-most [ColoringRegion] containing [stagePosition], or `null`.
  ColoringRegion? hitTestRegion(Offset stagePosition) {
    final regions = currentPage.regions;
    for (var i = regions.length - 1; i >= 0; i--) {
      if (regions[i].path.contains(stagePosition)) {
        return regions[i];
      }
    }
    return null;
  }

  /// Selects crayon or eraser swatch at [index].
  void selectSwatch(int index) {
    if (_isSleeping) return;
    if (index < 0 || index >= _palette.length) return;
    if (_selectedSwatchIndex == index) return;
    _selectedSwatchIndex = index;
    _audio.play(SoundCue.crayonPick, intensity: SoundIntensity.standard);
    notifyListeners();
  }

  /// Flips to the next coloring page, wrapping from the last page back to the first.
  void nextPage() {
    if (_isSleeping) return;
    _switchPage((_currentPageIndex + 1) % _pages.length);
  }

  /// Flips to the previous coloring page, wrapping from the first page to the last.
  void previousPage() {
    if (_isSleeping) return;
    _switchPage((_currentPageIndex - 1 + _pages.length) % _pages.length);
  }

  /// Clears all crayon strokes on the current page so the child can start fresh.
  void clearCurrentPage() {
    if (_isSleeping) return;
    _activePointers.clear();
    _celebrationEndsAt = null;
    _artworkFor(currentPage.id).clear();
    if (_parentSettings.windDownActive) {
      _enterSleepMode();
    }
    _audio.play(SoundCue.coloringPageFlip, intensity: SoundIntensity.standard);
    _effectsController.add(
      ColoringEffectEvent(
        type: ColoringEffectType.pageTransition,
        position: ColoringPageCatalog.paperRect.center,
        subdued: isQuietMode,
      ),
    );
    notifyListeners();
  }

  /// Handles raw pointer down for [pointerId] at [stagePosition] in virtual stage space.
  void handlePointerDown(int pointerId, Offset stagePosition) {
    if (_isSleeping) {
      _interactDuringSleep(stagePosition);
      return;
    }

    final region = hitTestRegion(stagePosition);
    if (region == null) return;

    final swatch = selectedSwatch;
    final stroke = ColoringStroke(
      id: _nextStrokeId++,
      regionId: region.id,
      color: swatch.color,
      strokeWidth:
          swatch.isEraser ? defaultEraserWidth : defaultCrayonWidth,
      initialPoint: stagePosition,
      isEraser: swatch.isEraser,
    );

    _activePointers[pointerId] = stroke;
    _artworkFor(currentPage.id).strokes.add(stroke);
    _applyCoveragePoint(region, stagePosition, stroke);

    final now = _clock.now();
    if (_lastStrokeCueAt == null ||
        now.difference(_lastStrokeCueAt!) >= strokeCueCooldown) {
      _lastStrokeCueAt = now;
      _audio.play(
        SoundCue.crayonStroke,
        intensity: SoundIntensity.standard,
        volume: 0.72,
      );
    }

    if (!swatch.isEraser) {
      _effectsController.add(
        ColoringEffectEvent(
          type: ColoringEffectType.crayonDab,
          position: stagePosition,
          color: swatch.color,
          subdued: isQuietMode,
        ),
      );
    }

    notifyListeners();
  }

  /// Handles raw pointer move for [pointerId] at [stagePosition] in virtual stage space.
  void handlePointerMove(int pointerId, Offset stagePosition) {
    final stroke = _activePointers[pointerId];
    if (stroke == null) return;
    if (!_appendStrokePoint(stroke, stagePosition)) return;
    notifyListeners();
  }

  /// Handles raw pointer release for [pointerId] at optional [stagePosition].
  void handlePointerUp(int pointerId, [Offset? stagePosition]) {
    final stroke = _activePointers.remove(pointerId);
    if (stroke == null) return;

    if (stagePosition != null) {
      _appendStrokePoint(stroke, stagePosition);
    }

    _finishPointerInteraction();
  }

  bool _appendStrokePoint(ColoringStroke stroke, Offset stagePosition) {
    final previous = stroke.lastPoint;
    if ((stagePosition - previous).distance < minPointSpacing) return false;

    stroke._addPoint(stagePosition);
    final region = _regionById(currentPage, stroke.regionId);
    if (region != null) {
      _applyCoverageSegment(region, previous, stagePosition, stroke);
    }
    return true;
  }

  /// Handles raw pointer cancel for [pointerId].
  void handlePointerCancel(int pointerId) {
    if (_activePointers.remove(pointerId) == null) return;
    _finishPointerInteraction();
  }

  /// Advances celebration expiry against [Clock.now].
  void tick() {
    if (_celebrationEndsAt != null && !_clock.now().isBefore(_celebrationEndsAt!)) {
      _celebrationEndsAt = null;
      notifyListeners();
    }
  }

  void _switchPage(int nextIndex) {
    if (nextIndex == _currentPageIndex) return;
    _activePointers.clear();
    _celebrationEndsAt = null;
    _currentPageIndex = nextIndex;
    if (_parentSettings.windDownActive) {
      _enterSleepMode();
    }
    _audio.play(SoundCue.coloringPageFlip, intensity: SoundIntensity.standard);
    _effectsController.add(
      ColoringEffectEvent(
        type: ColoringEffectType.pageTransition,
        position: ColoringPageCatalog.paperRect.center,
        subdued: isQuietMode,
      ),
    );
    notifyListeners();
  }

  void _finishPointerInteraction() {
    if (_parentSettings.windDownActive && _activePointers.isEmpty) {
      _enterSleepMode();
      notifyListeners();
      return;
    }

    _checkPageCelebration();
    notifyListeners();
  }

  void _applyCoverageSegment(
    ColoringRegion region,
    Offset start,
    Offset end,
    ColoringStroke stroke,
  ) {
    final distance = (end - start).distance;
    final step = stroke.strokeWidth * 0.4;
    final steps = math.max(1, (distance / step).ceil());
    for (var i = 1; i <= steps; i++) {
      final pt = Offset.lerp(start, end, i / steps)!;
      _applyCoveragePoint(region, pt, stroke);
    }
  }

  void _applyCoveragePoint(
    ColoringRegion region,
    Offset point,
    ColoringStroke stroke,
  ) {
    if (region.isBackground) return;
    final grids = _coverageGridsFor(currentPage);
    final grid = grids[region.id];
    if (grid == null || grid.samplePoints.isEmpty) return;

    final artwork = _artworkFor(currentPage.id);
    final covered = artwork.coveredSamples.putIfAbsent(region.id, () => <int>{});
    final radius = stroke.strokeWidth * 0.55;
    final radiusSq = radius * radius;

    for (var i = 0; i < grid.samplePoints.length; i++) {
      final sample = grid.samplePoints[i];
      final dx = sample.dx - point.dx;
      final dy = sample.dy - point.dy;
      if (dx * dx + dy * dy <= radiusSq) {
        if (stroke.isEraser) {
          covered.remove(i);
        } else {
          covered.add(i);
        }
      }
    }

    final thresholdCount = math.max(
      1,
      (grid.samplePoints.length * regionCompletionThreshold).ceil(),
    );
    if (!stroke.isEraser &&
        covered.length >= thresholdCount &&
        artwork.completedRegions.add(region.id)) {
      _effectsController.add(
        ColoringEffectEvent(
          type: ColoringEffectType.regionCompleted,
          position: region.path.getBounds().center,
          color: stroke.color,
          subdued: isQuietMode,
        ),
      );
    } else if (stroke.isEraser && covered.length < thresholdCount) {
      artwork.completedRegions.remove(region.id);
    }
  }

  void _checkPageCelebration() {
    final artwork = _artworkFor(currentPage.id);
    if (artwork.hasCelebrated) return;
    final subjectCount = totalSubjectRegionCount;
    if (subjectCount == 0) return;
    if (artwork.completedRegions.length < subjectCount) return;

    artwork.hasCelebrated = true;
    _celebrationEndsAt = _clock.now().add(celebrationDuration);
    _audio.play(
      SoundCue.celebrationFanfare,
      intensity: SoundIntensity.loudAlert,
    );
    _audio.play(
      praiseCues[_completedPagesCount % praiseCues.length],
      intensity: SoundIntensity.spokenPrompt,
    );
    _completedPagesCount++;
    _effectsController.add(
      ColoringEffectEvent(
        type: ColoringEffectType.pageCelebration,
        position: ColoringPageCatalog.paperRect.center,
        subdued: isQuietMode,
      ),
    );
  }

  _PageArtworkState _artworkFor(ColoringPageId id) {
    return _artworkByPage.putIfAbsent(id, _PageArtworkState.new);
  }

  ColoringRegion? _regionById(ColoringPageDefinition page, String regionId) {
    for (final region in page.regions) {
      if (region.id == regionId) return region;
    }
    return null;
  }

  Map<String, _RegionCoverageGrid> _coverageGridsFor(
    ColoringPageDefinition page,
  ) {
    return _gridsByPage.putIfAbsent(page.id, () {
      final result = <String, _RegionCoverageGrid>{};
      final regions = page.regions;
      for (var i = 0; i < regions.length; i++) {
        final region = regions[i];
        if (region.isBackground) continue;
        final bounds = region.path.getBounds();
        final samples = <Offset>[];
        for (var y = bounds.top + coverageSampleStep / 2;
            y <= bounds.bottom;
            y += coverageSampleStep) {
          for (var x = bounds.left + coverageSampleStep / 2;
              x <= bounds.right;
              x += coverageSampleStep) {
            final pt = Offset(x, y);
            if (!region.path.contains(pt)) continue;
            // Exclude points occluded by a front-most foreground region.
            var occluded = false;
            for (var j = i + 1; j < regions.length; j++) {
              if (regions[j].path.contains(pt)) {
                occluded = true;
                break;
              }
            }
            if (!occluded) {
              samples.add(pt);
            }
          }
        }
        // Fallback to center point for very narrow regions.
        if (samples.isEmpty) {
          samples.add(bounds.center);
        }
        result[region.id] = _RegionCoverageGrid(samplePoints: samples);
      }
      return result;
    });
  }

  void _interactDuringSleep(Offset position) {
    final cue =
        _nextSleepCueIsChime ? SoundCue.windDownChime : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, intensity: SoundIntensity.standard);
    _effectsController.add(
      ColoringEffectEvent(
        type: ColoringEffectType.sleepyZzz,
        position: position,
      ),
    );
  }

  void _enterSleepMode() {
    _isSleeping = true;
    _celebrationEndsAt = null;
    _activePointers.clear();
  }

  void _handleParentSettingsChanged() {
    final windDownActive = _parentSettings.windDownActive;
    if (windDownActive) {
      if (_isSleeping) return;
      if (_activePointers.isNotEmpty) {
        // Defer dimming to sleep until the child lifts their crayon finger.
        notifyListeners();
        return;
      }
      _enterSleepMode();
      notifyListeners();
      return;
    }

    if (!_isSleeping) {
      notifyListeners();
      return;
    }

    _isSleeping = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _parentSettings.removeListener(_handleParentSettingsChanged);
    _effectsController.close();
    super.dispose();
  }
}
