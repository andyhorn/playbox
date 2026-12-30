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

/// One continuous inside-the-lines stroke bound to a single region.
class ColoringStroke {
  /// Creates a stroke bound to [regionId] starting at [initialPoint].
  ColoringStroke({
    required this.id,
    required this.regionId,
    required this.color,
    required this.strokeWidth,
    required this.tool,
    required Offset initialPoint,
  }) : _points = [initialPoint];

  /// Monotonically increasing identifier for renderer path caching.
  final int id;

  /// Identifier of the [ColoringRegion] this stroke is clipped to.
  final String regionId;

  /// Paint color (or paper cream when [tool] is the Eraser).
  final Color color;

  /// Brush diameter in virtual stage units, fixed by [tool].
  final double strokeWidth;

  /// Tool used to draw this stroke.
  final ColoringTool tool;

  /// Whether this stroke erases colour back to clean paper.
  bool get isEraser => tool.isEraser;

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

  /// Deep copy preserving identity and every point, for undo snapshots.
  ColoringStroke _copy() {
    final copy = ColoringStroke(
      id: id,
      regionId: regionId,
      color: color,
      strokeWidth: strokeWidth,
      tool: tool,
      initialPoint: _points.first,
    );
    for (var i = 1; i < _points.length; i++) {
      copy._addPoint(_points[i]);
    }
    return copy;
  }
}

/// A solid Fill of [color] applied to a whole region by the Bucket Tool.
///
/// A Fill is the region's base artwork: it replaces every stroke already in
/// the region and is rendered clipped to the region path, underneath any
/// strokes drawn afterwards and underneath outlines and ink details.
class ColoringFill {
  /// Creates a Fill bound to [regionId] in [color].
  const ColoringFill({
    required this.id,
    required this.regionId,
    required this.color,
  });

  /// Monotonically increasing identifier.
  final int id;

  /// Identifier of the [ColoringRegion] this Fill fills.
  final String regionId;

  /// Fill colour, snapshotted from the selected Colour when tapped.
  final Color color;
}

class _RegionCoverageGrid {
  _RegionCoverageGrid({required this.samplePoints});

  final List<Offset> samplePoints;
}

class _PageArtworkState {
  final List<ColoringStroke> strokes = [];
  final List<ColoringFill> fills = [];
  final Map<String, Set<int>> coveredSamples = {};
  final Set<String> completedRegions = {};
  bool hasCelebrated = false;

  void clear() {
    strokes.clear();
    fills.clear();
    coveredSamples.clear();
    completedRegions.clear();
    hasCelebrated = false;
  }
}

/// Immutable deep copy of a page's artwork and coverage state, captured
/// before a stroke or Fill so [ColoringController.undo] can restore the
/// exact prior state — including strokes a Fill replaced.
class _PageArtworkSnapshot {
  const _PageArtworkSnapshot({
    required this.strokes,
    required this.fills,
    required this.coveredSamples,
    required this.completedRegions,
    required this.hasCelebrated,
  });

  final List<ColoringStroke> strokes;
  final List<ColoringFill> fills;
  final Map<String, Set<int>> coveredSamples;
  final Set<String> completedRegions;
  final bool hasCelebrated;
}

/// Pure-Dart controller for the Playbox Coloring experience.
///
/// Tracks first-pointer-only magic inside-the-lines strokes, remembers
/// artwork per page during the session, tracks per-region coverage for
/// gentle celebrations, and honors Quiet Mode and Wind-Down sleep.
class ColoringController extends ChangeNotifier {
  /// Creates a Coloring controller backed by [audio], [clock], and [parentSettings].
  ColoringController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    List<ColoringPageDefinition>? pages,
    List<ColoringColour>? colours,
  })  : _parentSettings = parentSettings,
        _pages = List.unmodifiable(pages ?? ColoringPageCatalog.pages),
        _colours = List.unmodifiable(colours ?? ColoringPalette.all),
        _isSleeping = parentSettings.windDownActive {
    assert(_pages.isNotEmpty, 'ColoringController requires at least one page');
    assert(
      _colours.isNotEmpty,
      'ColoringController requires at least one colour',
    );
    _parentSettings.addListener(_handleParentSettingsChanged);
  }

  /// Fixed virtual landscape viewport size for the Coloring canvas.
  static const Size defaultViewportSize = Size(1366, 1024);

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
  final List<ColoringColour> _colours;

  final Map<ColoringPageId, _PageArtworkState> _artworkByPage = {};
  final Map<ColoringPageId, Map<String, _RegionCoverageGrid>> _gridsByPage = {};
  final Map<ColoringPageId, List<_PageArtworkSnapshot>> _undoStackByPage = {};
  ColoringStroke? _activeStroke;
  int? _activePointerId;

  /// First non-Bucket pointer down, claimed until it lifts or cancels,
  /// even when it missed every Region and started no stroke.
  int? _claimedPointerId;
  _PageArtworkSnapshot? _pendingUndoSnapshot;
  final StreamController<ColoringEffectEvent> _effectsController =
      StreamController<ColoringEffectEvent>.broadcast(sync: true);

  int _currentPageIndex = 0;
  ColoringTool _selectedTool = ColoringTool.crayon;
  int _selectedColourIndex = 0;
  int _nextStrokeId = 1;
  int _nextFillId = 1;
  int _completedPagesCount = 0;
  DateTime? _lastStrokeCueAt;
  DateTime? _celebrationEndsAt;
  bool _isSleeping;
  bool _nextSleepCueIsChime = false;

  /// Fixed virtual landscape viewport size for the Coloring stage.
  Size get viewportSize => defaultViewportSize;

  /// All available coloring pages in book order.
  List<ColoringPageDefinition> get pages => _pages;

  /// All available Tools, in tray order.
  List<ColoringTool> get tools => ColoringTool.values;

  /// All available Colours in tray order.
  List<ColoringColour> get colours => _colours;

  /// Index of the currently visible page in [pages].
  int get currentPageIndex => _currentPageIndex;

  /// Currently visible coloring page definition.
  ColoringPageDefinition get currentPage => _pages[_currentPageIndex];

  /// Currently selected Tool.
  ColoringTool get selectedTool => _selectedTool;

  /// Index of the currently selected Colour in [colours].
  int get selectedColourIndex => _selectedColourIndex;

  /// Currently selected Colour.
  ColoringColour get selectedColour => _colours[_selectedColourIndex];

  /// Immutable view of strokes currently drawn on [currentPage].
  List<ColoringStroke> get currentPageStrokes =>
      List.unmodifiable(_artworkFor(currentPage.id).strokes);

  /// Immutable view of Fills currently drawn on [currentPage].
  List<ColoringFill> get currentPageFills =>
      List.unmodifiable(_artworkFor(currentPage.id).fills);

  /// Whether any strokes have been drawn on [currentPage].
  bool get hasAnyStrokesOnCurrentPage =>
      _artworkFor(currentPage.id).strokes.isNotEmpty;

  /// Whether any strokes or Fills have been drawn on [currentPage].
  bool get hasAnyArtworkOnCurrentPage {
    final artwork = _artworkFor(currentPage.id);
    return artwork.strokes.isNotEmpty || artwork.fills.isNotEmpty;
  }

  /// Whether the first pointer is currently drawing a stroke.
  bool get hasActiveStroke => _activeStroke != null;

  /// Whether [currentPage] has a completed stroke or Fill to undo.
  bool get canUndo => _undoStackByPage[currentPage.id]?.isNotEmpty ?? false;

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
    final covered =
        _artworkFor(currentPage.id).coveredSamples[regionId]?.length ?? 0;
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

  /// Selects [tool] independently of the selected Colour.
  void selectTool(ColoringTool tool) {
    if (_isSleeping) return;
    if (_selectedTool == tool) return;
    _selectedTool = tool;
    _announceSelectionChange();
  }

  /// Selects the Colour at [index] independently of the selected Tool.
  void selectColour(int index) {
    if (_isSleeping) return;
    if (index < 0 || index >= _colours.length) return;
    if (_selectedColourIndex == index) return;
    _selectedColourIndex = index;
    _announceSelectionChange();
  }

  /// Plays the pick cue and notifies listeners after a Tool or Colour
  /// selection change.
  void _announceSelectionChange() {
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

  /// Restores the current page to the state before its most recent
  /// completed stroke or Fill, step by step. A no-op when the page has no
  /// history or a stroke is in progress; silent and available while
  /// sleeping. There is no redo.
  ///
  /// Deliberate: Undo is blocked while a stroke is in progress rather
  /// than restoring a snapshot underneath it. Restoring a snapshot would
  /// replace the artwork list the in-progress stroke is being appended
  /// to and wipe its incrementally applied coverage, so the stroke
  /// could not be left untouched. Only completed marks are ever undone.
  void undo() {
    if (_activeStroke != null) return;
    final stack = _undoStackByPage[currentPage.id];
    if (stack == null || stack.isEmpty) return;
    _restoreSnapshot(stack.removeLast());
    _celebrationEndsAt = null;
    notifyListeners();
  }

  /// Clears all strokes on the current page so the child can start fresh.
  void clearCurrentPage() {
    if (_isSleeping) return;
    _cancelActiveStroke();
    _celebrationEndsAt = null;
    _artworkFor(currentPage.id).clear();
    _undoStackByPage.remove(currentPage.id);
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
  ///
  /// First-pointer-only: the first pointer down claims input until it
  /// lifts or cancels — for every Tool, on a Region hit or a miss — so any
  /// further pointer down/move/up/cancel is ignored entirely. The Bucket
  /// Fill itself is instantaneous on pointer down and holds no active
  /// stroke, but the pointer that triggered it still holds the claim
  /// until it lifts.
  void handlePointerDown(int pointerId, Offset stagePosition) {
    if (_isSleeping) {
      _interactDuringSleep(stagePosition);
      return;
    }
    if (_claimedPointerId != null || _activeStroke != null) return;

    _claimedPointerId = pointerId;

    final region = hitTestRegion(stagePosition);
    if (region == null) {
      // A miss applies nothing, but the claim above still blocks other
      // pointers until this one lifts or cancels.
      return;
    }

    if (_selectedTool.isBucket) {
      _applyBucketFill(region);
      return;
    }

    // Capture the pre-stroke state now; it becomes an undo step only
    // when the stroke completes on lift or cancel.
    _pendingUndoSnapshot = _snapshotArtwork(currentPage.id);

    final tool = _selectedTool;
    final strokeWidth = tool.strokeWidth;
    if (strokeWidth == null) return; // Unreachable: Bucket handled above.
    final stroke = ColoringStroke(
      id: _nextStrokeId++,
      regionId: region.id,
      color: tool.isEraser ? ColoringPaper.paperCream : selectedColour.color,
      strokeWidth: strokeWidth,
      tool: tool,
      initialPoint: stagePosition,
    );

    _activeStroke = stroke;
    _activePointerId = pointerId;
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

    if (!tool.isEraser) {
      _effectsController.add(
        ColoringEffectEvent(
          type: ColoringEffectType.crayonDab,
          position: stagePosition,
          color: stroke.color,
          subdued: isQuietMode,
        ),
      );
    }

    notifyListeners();
  }

  /// Applies a Bucket Fill to [region] immediately on pointer down.
  ///
  /// The Fill replaces every stroke and previous Fill in the region with a
  /// solid Fill of the current Colour. Subject regions complete at 100%
  /// coverage through the existing celebration path; background regions
  /// fill without counting toward page celebration. No active stroke is
  /// held, so the following move/up events draw nothing.
  void _applyBucketFill(ColoringRegion region) {
    // A Fill completes on pointer down, so record its undo step now:
    // the snapshot holds the strokes it is about to replace.
    final pageId = currentPage.id;
    _pushUndoSnapshot(pageId, _snapshotArtwork(pageId));
    final artwork = _artworkFor(currentPage.id);
    artwork.strokes.removeWhere((stroke) => stroke.regionId == region.id);
    artwork.fills.removeWhere((fill) => fill.regionId == region.id);
    artwork.fills.add(
      ColoringFill(
        id: _nextFillId++,
        regionId: region.id,
        color: selectedColour.color,
      ),
    );

    if (!region.isBackground) {
      final grid = _coverageGridsFor(currentPage)[region.id];
      if (grid != null && grid.samplePoints.isNotEmpty) {
        artwork.coveredSamples[region.id] = <int>{
          for (var i = 0; i < grid.samplePoints.length; i++) i,
        };
      }
      if (artwork.completedRegions.add(region.id)) {
        _effectsController.add(
          ColoringEffectEvent(
            type: ColoringEffectType.regionCompleted,
            position: region.path.getBounds().center,
            color: selectedColour.color,
            subdued: isQuietMode,
          ),
        );
      }
    } else {
      artwork.coveredSamples.remove(region.id);
    }

    _audio.play(SoundCue.bucketFill, intensity: SoundIntensity.standard);
    _finishPointerInteraction();
  }

  /// Handles raw pointer move for [pointerId] at [stagePosition] in virtual stage space.
  void handlePointerMove(int pointerId, Offset stagePosition) {
    final stroke = _activeStroke;
    if (stroke == null || pointerId != _activePointerId) return;
    if (!_appendStrokePoint(stroke, stagePosition)) return;
    notifyListeners();
  }

  /// Handles raw pointer release for [pointerId] at optional [stagePosition].
  void handlePointerUp(int pointerId, [Offset? stagePosition]) {
    if (pointerId != _activePointerId || _activeStroke == null) {
      if (pointerId == _claimedPointerId) _claimedPointerId = null;
      return;
    }
    final stroke = _activeStroke!;
    _finalizeActiveStroke(currentPage.id);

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
    if (pointerId != _activePointerId || _activeStroke == null) {
      if (pointerId == _claimedPointerId) _claimedPointerId = null;
      return;
    }
    _finalizeActiveStroke(currentPage.id);
    _finishPointerInteraction();
  }

  /// Cancels any in-progress stroke, discarding it and restoring the
  /// pre-stroke snapshot (artwork and coverage) without pushing an undo
  /// step, and releases the first-pointer claim. Used when a stroke is
  /// interrupted by a page flip, Clear Page, or sleep, so a partial
  /// stroke never becomes artwork or history.
  void _cancelActiveStroke() {
    _claimedPointerId = null;
    final stroke = _activeStroke;
    final pending = _pendingUndoSnapshot;
    _activeStroke = null;
    _activePointerId = null;
    _pendingUndoSnapshot = null;
    if (stroke == null) return;
    if (pending != null) {
      _restoreSnapshot(pending);
    } else {
      _artworkFor(currentPage.id).strokes.remove(stroke);
    }
  }

  /// Finalizes any active stroke on [pageId], pushing its pre-stroke
  /// snapshot as an undo step, and releases the first-pointer claim.
  void _finalizeActiveStroke(ColoringPageId pageId) {
    _claimedPointerId = null;
    if (_activeStroke == null) return;
    _activeStroke = null;
    _activePointerId = null;
    final pending = _pendingUndoSnapshot;
    _pendingUndoSnapshot = null;
    if (pending != null) {
      _pushUndoSnapshot(pageId, pending);
    }
  }

  _PageArtworkSnapshot _snapshotArtwork(ColoringPageId id) {
    final artwork = _artworkFor(id);
    return _PageArtworkSnapshot(
      strokes: artwork.strokes.map((stroke) => stroke._copy()).toList(),
      fills: List.of(artwork.fills),
      coveredSamples: {
        for (final entry in artwork.coveredSamples.entries)
          entry.key: Set.of(entry.value),
      },
      completedRegions: Set.of(artwork.completedRegions),
      hasCelebrated: artwork.hasCelebrated,
    );
  }

  void _pushUndoSnapshot(ColoringPageId pageId, _PageArtworkSnapshot snapshot) {
    _undoStackByPage
        .putIfAbsent(pageId, () => <_PageArtworkSnapshot>[])
        .add(snapshot);
  }

  void _restoreSnapshot(_PageArtworkSnapshot snapshot) {
    final artwork = _artworkFor(currentPage.id);
    artwork.strokes
      ..clear()
      ..addAll(snapshot.strokes.map((stroke) => stroke._copy()));
    artwork.fills
      ..clear()
      ..addAll(snapshot.fills);
    artwork.coveredSamples
      ..clear()
      ..addAll({
        for (final entry in snapshot.coveredSamples.entries)
          entry.key: Set.of(entry.value),
      });
    artwork.completedRegions
      ..clear()
      ..addAll(snapshot.completedRegions);
    artwork.hasCelebrated = snapshot.hasCelebrated;
  }

  /// Advances celebration expiry against [Clock.now].
  void tick() {
    if (_celebrationEndsAt != null &&
        !_clock.now().isBefore(_celebrationEndsAt!)) {
      _celebrationEndsAt = null;
      notifyListeners();
    }
  }

  void _switchPage(int nextIndex) {
    if (nextIndex == _currentPageIndex) return;
    // Flipping cancels an in-progress stroke: it is discarded, not
    // committed, and does not become an undo step.
    _cancelActiveStroke();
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
    if (_parentSettings.windDownActive && _activeStroke == null) {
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
    final covered = artwork.coveredSamples.putIfAbsent(
      region.id,
      () => <int>{},
    );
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
        for (
          var y = bounds.top + coverageSampleStep / 2;
            y <= bounds.bottom;
          y += coverageSampleStep
        ) {
          for (
            var x = bounds.left + coverageSampleStep / 2;
              x <= bounds.right;
            x += coverageSampleStep
          ) {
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
    final cue = _nextSleepCueIsChime
        ? SoundCue.windDownChime
        : SoundCue.windDownYawn;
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
    // Sleep cancels an in-progress stroke: it is discarded, not
    // committed, and does not become an undo step.
    _cancelActiveStroke();
  }

  void _handleParentSettingsChanged() {
    final windDownActive = _parentSettings.windDownActive;
    if (windDownActive) {
      if (_isSleeping) return;
      if (_activeStroke != null) {
        // Defer dimming to sleep until the child lifts their finger.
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
