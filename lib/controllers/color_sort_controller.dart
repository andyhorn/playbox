import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/shape_sorter_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';

/// Core-4 palette for Color Sort. Orange and purple are a later expansion:
/// with only these four, the red/orange and purple/blue confusion pairs do
/// not exist, so no deal-time color exclusion is needed.
enum SortColor {
  /// Bright red bin color.
  red,

  /// Bright blue bin color.
  blue,

  /// Bright yellow bin color.
  yellow,

  /// Bright green bin color.
  green,
}

/// Spoken name cue for [color], played when a colored piece is tapped.
SoundCue voiceCueForSortColor(SortColor color) => switch (color) {
  SortColor.red => SoundCue.voiceColorRed,
  SortColor.blue => SoundCue.voiceColorBlue,
  SortColor.yellow => SoundCue.voiceColorYellow,
  SortColor.green => SoundCue.voiceColorGreen,
};

/// Visual effect types emitted by [ColorSortController] for the Flame canvas.
enum ColorSortEffectType {
  /// Sparkle burst emitted when a piece settles into its matching-color bin.
  pieceSorted,

  /// Gentle bounce and highlight emitted when a loose piece is tapped to hint
  /// its matching bin.
  pieceHintBounce,

  /// Gentle pulse emitted when an unfilled bin is tapped to hint a loose
  /// piece of that color.
  binHintPulse,

  /// Soft playful puff emitted when a piece bounces back to its tray spot.
  pieceBounceBack,

  /// Cheerful multi-color celebration burst when all nine pieces are sorted.
  batchCelebration,

  /// Rising Wind-Down sleep Zzz particles emitted on any tap during sleep.
  sleepyZzz,
}

/// Transient visual effect event emitted by [ColorSortController].
class ColorSortEffectEvent {
  /// Creates a Color Sort visual effect event at [position].
  const ColorSortEffectEvent({
    required this.type,
    required this.position,
    this.targetPosition,
    this.color,
    this.pieceId,
    this.subdued = false,
  });

  /// Kind of visual effect to spawn.
  final ColorSortEffectType type;

  /// Origin coordinate in virtual space.
  final Offset position;

  /// Optional destination coordinate (for example, the tray spot on
  /// bounce-back, or the hinted bin / piece).
  final Offset? targetPosition;

  /// Optional color associated with this effect for bin or piece targeting.
  final SortColor? color;

  /// Optional piece identifier associated with this effect for exact
  /// component targeting on the canvas.
  final int? pieceId;

  /// Whether Quiet Mode asks the canvas to soften celebratory sparkles.
  final bool subdued;
}

/// Open color-matched basket target positioned along the upper row.
class ColorSortBin {
  /// Creates a bin for [color] at [position] holding [sortedCount] pieces.
  const ColorSortBin({
    required this.color,
    required this.position,
    required this.sortedCount,
  });

  /// Color this bin accepts.
  final SortColor color;

  /// Center coordinate in virtual space.
  final Offset position;

  /// Number of pieces already settled into this bin.
  final int sortedCount;

  /// Whether every piece of [color] has settled into this bin.
  bool get isFull => sortedCount >= ColorSortController.piecesPerBin;

  /// Returns a copy of this bin with an updated [sortedCount].
  ColorSortBin copyWith({int? sortedCount}) {
    return ColorSortBin(
      color: color,
      position: position,
      sortedCount: sortedCount ?? this.sortedCount,
    );
  }
}

/// Draggable colorful piece displayed in the lower tray or settled in a bin.
class ColorSortPiece {
  /// Creates a piece for [color] anchored at [trayPosition].
  const ColorSortPiece({
    required this.id,
    required this.color,
    required this.shape,
    required this.trayPosition,
    required this.position,
    required this.isSorted,
    required this.isDragged,
  });

  /// Stable piece identifier (`0..8`) within the current batch.
  final int id;

  /// Color that decides which bin accepts this piece.
  final SortColor color;

  /// Visual shape only — decoration, never the matching key.
  final SorterShapeKind shape;

  /// Home center coordinate in the lower 3×3 tray.
  final Offset trayPosition;

  /// Current rendered center coordinate in virtual space.
  final Offset position;

  /// Whether this piece has already settled into its matching-color bin.
  final bool isSorted;

  /// Whether a child's finger is currently grabbing/dragging this piece.
  final bool isDragged;

  /// Returns a copy of this piece with updated position or state flags.
  ColorSortPiece copyWith({
    Offset? trayPosition,
    Offset? position,
    bool? isSorted,
    bool? isDragged,
  }) {
    return ColorSortPiece(
      id: id,
      color: color,
      shape: shape,
      trayPosition: trayPosition ?? this.trayPosition,
      position: position ?? this.position,
      isSorted: isSorted ?? this.isSorted,
      isDragged: isDragged ?? this.isDragged,
    );
  }
}

/// Pure-Dart controller for the Color Sort World.
class ColorSortController extends ChangeNotifier {
  /// Creates a Color Sort controller backed by [audio], [clock], and
  /// [parentSettings].
  ColorSortController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    math.Random? random,
  }) : _parentSettings = parentSettings,
       _random = random ?? math.Random(),
       _isSleeping = parentSettings.windDownActive {
    _parentSettings.addListener(_handleParentSettingsChanged);
    _dealFreshBatch();
  }

  /// Fixed virtual landscape viewport size for the Color Sort canvas.
  static const Size defaultViewportSize = Size(1366, 1024);

  /// Number of bins presented on each batch.
  static const int binsPerBatch = 3;

  /// Number of pieces per color (and per bin) in each batch.
  static const int piecesPerBin = 3;

  /// Total pieces presented on each batch.
  static const int piecesPerBatch = binsPerBatch * piecesPerBin;

  /// Three lower-row bucket centers resting on the grassy clearing.
  static const List<Offset> defaultBinCenters = [
    Offset(363, 748),
    Offset(683, 748),
    Offset(1003, 748),
  ];

  /// Nine floating sky positions in a 3×3 layout above the buckets.
  static const List<Offset> defaultTrayCenters = [
    Offset(363, 195),
    Offset(683, 195),
    Offset(1003, 195),
    Offset(363, 330),
    Offset(683, 330),
    Offset(1003, 330),
    Offset(363, 465),
    Offset(683, 465),
    Offset(1003, 465),
  ];

  /// Settle slot offsets from a bucket center, tucked inside the open rim.
  static const List<Offset> settleSlotOffsets = [
    Offset(-34, -36),
    Offset(34, -36),
    Offset(0, -52),
  ];

  /// Radial magnetic snap distance around a matching-color bin center.
  static const double binSnapRadius = 90.0;

  /// Generous radial hit distance for grabbing a piece from the lower tray.
  static const double grabHitRadius = 125.0;

  /// Generous radial hit distance for tapping a bin directly for a hint.
  static const double binHitRadius = 125.0;

  /// Movement threshold separating a gentle tap hint from a drag gesture.
  static const double dragThreshold = 16.0;

  /// Duration a tap-to-hint bin or tray piece pulse remains active.
  static const Duration hintPulseDuration = Duration(milliseconds: 1100);

  /// Duration of the 9-of-9 batch completion celebration before dealing a
  /// new batch.
  static const Duration batchCelebrationDuration = Duration(milliseconds: 1500);

  /// Horizontal margin clamping dragged pieces inside the visible canvas.
  static const double _dragMarginX = 110.0;

  /// Top margin clamping dragged pieces below corner controls.
  static const double _dragMarginTop = 140.0;

  /// Bottom margin clamping dragged pieces above the bottom canvas edge.
  static const double _dragMarginBottom = 110.0;

  /// Returns the distinct high-contrast fill color assigned to [color],
  /// reusing the hue values already used by
  /// [ShapeSorterController.colorForShape].
  static Color colorForSortColor(SortColor color) {
    return switch (color) {
      SortColor.red => const Color(0xFFE53935),
      SortColor.blue => const Color(0xFF1E88E5),
      SortColor.yellow => const Color(0xFFFFCA28),
      SortColor.green => const Color(0xFF43A047),
    };
  }

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  final List<ColorSortBin> _bins = [];
  final List<ColorSortPiece> _pieces = [];
  final StreamController<ColorSortEffectEvent> _effectsController =
      StreamController<ColorSortEffectEvent>.broadcast(sync: true);

  int? _activeDragPointerId;
  int? _activeDragPieceId;
  Offset? _dragStartPosition;
  bool _hasDraggedBeyondThreshold = false;
  SortColor? _hintedBinColor;
  int? _hintedPieceId;
  DateTime? _hintEndsAt;
  bool _isCelebrating = false;
  int _completedBatches = 0;
  DateTime? _celebrationStartedAt;
  DateTime? _celebrationEndsAt;
  bool _isSleeping;
  bool _nextSleepCueIsChime = false;

  /// Fixed virtual landscape viewport size for the Color Sort canvas.
  Size get viewportSize => defaultViewportSize;

  /// Three open color-matched bins on the current batch.
  List<ColorSortBin> get bins => List.unmodifiable(_bins);

  /// Nine colorful pieces on the current batch.
  List<ColorSortPiece> get pieces => List.unmodifiable(_pieces);

  /// Number of pieces sorted so far on the current batch.
  int get sortedCount => _pieces.where((piece) => piece.isSorted).length;

  /// Currently grabbed or dragged piece id, or `null` when idle.
  int? get activeDragPieceId => _activeDragPieceId;

  /// Matching bin currently pulsing after tapping a loose piece, or `null`.
  SortColor? get hintedBinColor => _hintedBinColor;

  /// Loose piece currently pulsing after tapping an unfilled bin, or `null`.
  int? get hintedPieceId => _hintedPieceId;

  /// Whether the 9-of-9 batch completion celebration is currently playing.
  bool get isCelebrating => _isCelebrating;

  /// Normalized progress (`0.0..1.0`) through the active batch celebration
  /// window.
  double get celebrationProgress {
    if (!_isCelebrating || _isSleeping || _celebrationStartedAt == null) {
      return 0.0;
    }
    final elapsedMicros = _clock
        .now()
        .difference(_celebrationStartedAt!)
        .inMicroseconds;
    final totalMicros = batchCelebrationDuration.inMicroseconds;
    if (totalMicros <= 0) return 1.0;
    return (elapsedMicros / totalMicros).clamp(0.0, 1.0);
  }

  /// Whether Wind-Down sleep mode is currently active on the board.
  bool get isSleeping => _isSleeping;

  /// Whether Wind-Down has activated and is waiting for the active drag to
  /// finish.
  bool get isWindDownPending => _parentSettings.windDownActive && !_isSleeping;

  /// Whether Quiet Mode is currently enabled.
  bool get isQuietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects emitted by interactions.
  Stream<ColorSortEffectEvent> get effects => _effectsController.stream;

  /// Returns the current batch piece with [id].
  ColorSortPiece pieceForId(int id) {
    return _pieces.firstWhere((piece) => piece.id == id);
  }

  /// Returns the current batch bin accepting [color].
  ColorSortBin binForColor(SortColor color) {
    return _bins.firstWhere((bin) => bin.color == color);
  }

  /// Handles a raw pointer down for [pointerId] at [position] in virtual
  /// space.
  void handlePointerDown(int pointerId, Offset position) {
    if (_isSleeping) {
      _interactDuringSleep(position);
      return;
    }
    if (_isCelebrating) return;
    if (_activeDragPointerId != null) return;

    final hitIndex = _findClosestPieceIndex(position, sorted: false);
    if (hitIndex != null) {
      final piece = _pieces[hitIndex];
      _activeDragPointerId = pointerId;
      _activeDragPieceId = piece.id;
      _dragStartPosition = position;
      _hasDraggedBeyondThreshold = false;
      _pieces[hitIndex] = piece.copyWith(isDragged: true);
      notifyListeners();
      return;
    }

    // A full bin pulses first: settled pieces sit inside it, so a tap on
    // its center should read as a bin tap, not a piece tap.
    final binIndex = _findClosestBinIndex(position);
    if (binIndex != null && _bins[binIndex].isFull) {
      final bin = _bins[binIndex];
      _audio.play(SoundCue.shapeHintPop, intensity: SoundIntensity.standard);
      _effectsController.add(
        ColorSortEffectEvent(
          type: ColorSortEffectType.binHintPulse,
          position: bin.position,
          color: bin.color,
        ),
      );
      notifyListeners();
      return;
    }

    // For a partially filled bin, only treat the tap as a sorted-piece bounce
    // when it lands closer to that settled piece than to the bin center;
    // tapping the bin center or open interior hints an unsorted piece.
    final sortedIndex = _findClosestPieceIndex(position, sorted: true);
    if (sortedIndex != null) {
      final piece = _pieces[sortedIndex];
      final sortedDistance = (piece.position - position).distance;
      final binDistance = binIndex == null
          ? double.infinity
          : (_bins[binIndex].position - position).distance;
      if (sortedDistance < binDistance) {
        _audio.play(SoundCue.shapeHintPop, intensity: SoundIntensity.standard);
        _audio.play(
          voiceCueForSortColor(piece.color),
          intensity: SoundIntensity.spokenPrompt,
        );
        _effectsController.add(
          ColorSortEffectEvent(
            type: ColorSortEffectType.pieceHintBounce,
            position: piece.position,
            color: piece.color,
            pieceId: piece.id,
          ),
        );
        notifyListeners();
        return;
      }
    }

    if (binIndex == null) return;

    final bin = _bins[binIndex];

    final matchingPieceIndex = _findFirstUnsortedPieceIndexForColor(bin.color);
    if (matchingPieceIndex == null) return;
    final matchingPiece = _pieces[matchingPieceIndex];
    _hintedPieceId = matchingPiece.id;
    _hintedBinColor = null;
    _hintEndsAt = _clock.now().add(hintPulseDuration);
    _audio.play(SoundCue.shapeHintPop, intensity: SoundIntensity.standard);
    _effectsController.add(
      ColorSortEffectEvent(
        type: ColorSortEffectType.binHintPulse,
        position: bin.position,
        targetPosition: matchingPiece.trayPosition,
        color: bin.color,
        pieceId: matchingPiece.id,
      ),
    );
    notifyListeners();
  }

  /// Handles raw pointer movement for [pointerId] at [position] in virtual
  /// space.
  void handlePointerMove(int pointerId, Offset position) {
    if (_activeDragPointerId != pointerId || _activeDragPieceId == null) {
      return;
    }

    final dragStart = _dragStartPosition;
    if (!_hasDraggedBeyondThreshold &&
        dragStart != null &&
        (position - dragStart).distance >= dragThreshold) {
      _hasDraggedBeyondThreshold = true;
    }
    if (!_hasDraggedBeyondThreshold) return;

    final clamped = _clampDragPosition(position);
    final pieceIndex = _indexOfPiece(_activeDragPieceId!);
    _pieces[pieceIndex] = _pieces[pieceIndex].copyWith(position: clamped);

    if (_trySortActivePiece(clamped)) {
      return;
    }
    notifyListeners();
  }

  /// Handles raw pointer release for [pointerId] at optional [position] in
  /// virtual space.
  void handlePointerUp(int pointerId, [Offset? position]) {
    if (_activeDragPointerId != pointerId || _activeDragPieceId == null) {
      return;
    }

    final pieceId = _activeDragPieceId!;
    final pieceIndex = _indexOfPiece(pieceId);
    final piece = _pieces[pieceIndex];
    final releasePosition = position != null
        ? _clampDragPosition(position)
        : piece.position;

    if (!_hasDraggedBeyondThreshold) {
      final bin = binForColor(piece.color);
      _resetActivePieceToTray(pieceIndex);
      if (_parentSettings.windDownActive) {
        _enterSleepMode();
        notifyListeners();
        return;
      }
      _hintedBinColor = piece.color;
      _hintedPieceId = null;
      _hintEndsAt = _clock.now().add(hintPulseDuration);
      _audio.play(SoundCue.shapeHintPop, intensity: SoundIntensity.standard);
      _audio.play(
        voiceCueForSortColor(piece.color),
        intensity: SoundIntensity.spokenPrompt,
      );
      _effectsController.add(
        ColorSortEffectEvent(
          type: ColorSortEffectType.pieceHintBounce,
          position: piece.trayPosition,
          targetPosition: bin.position,
          color: piece.color,
          pieceId: piece.id,
        ),
      );
      notifyListeners();
      return;
    }

    if (_trySortActivePiece(releasePosition)) {
      return;
    }

    _resetActivePieceToTray(pieceIndex);
    _audio.play(SoundCue.shapeBounceBack, intensity: SoundIntensity.standard);
    _effectsController.add(
      ColorSortEffectEvent(
        type: ColorSortEffectType.pieceBounceBack,
        position: releasePosition,
        targetPosition: piece.trayPosition,
        color: piece.color,
        pieceId: piece.id,
      ),
    );
    if (_parentSettings.windDownActive) {
      _enterSleepMode();
    }
    notifyListeners();
  }

  /// Handles raw pointer cancellation for [pointerId].
  void handlePointerCancel(int pointerId) {
    if (_activeDragPointerId != pointerId || _activeDragPieceId == null) {
      return;
    }
    _resetActivePieceToTray(_indexOfPiece(_activeDragPieceId!));
    if (_parentSettings.windDownActive) {
      _enterSleepMode();
    }
    notifyListeners();
  }

  /// Advances hint pulse and batch celebration timers against
  /// [Clock.now].
  void tick() {
    final now = _clock.now();
    var changed = false;

    if (_hintEndsAt != null && !now.isBefore(_hintEndsAt!)) {
      _hintedBinColor = null;
      _hintedPieceId = null;
      _hintEndsAt = null;
      changed = true;
    }

    if (_isSleeping) {
      if (changed) notifyListeners();
      return;
    }

    if (_isCelebrating &&
        _celebrationEndsAt != null &&
        !now.isBefore(_celebrationEndsAt!)) {
      _isCelebrating = false;
      _celebrationStartedAt = null;
      _celebrationEndsAt = null;
      _dealFreshBatch();
      changed = true;
    }

    if (changed) {
      notifyListeners();
    }
  }

  void _interactDuringSleep(Offset position) {
    final cue = _nextSleepCueIsChime
        ? SoundCue.windDownChime
        : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, intensity: SoundIntensity.standard);
    _effectsController.add(
      ColorSortEffectEvent(
        type: ColorSortEffectType.sleepyZzz,
        position: position,
      ),
    );
  }

  int? _findClosestPieceIndex(Offset position, {required bool sorted}) {
    int? bestIndex;
    var bestDistance = grabHitRadius;
    for (var i = 0; i < _pieces.length; i++) {
      final piece = _pieces[i];
      if (piece.isSorted != sorted) continue;
      final distance = (piece.position - position).distance;
      if (distance <= bestDistance) {
        bestDistance = distance;
        bestIndex = i;
      }
    }
    return bestIndex;
  }

  void _resetActivePieceToTray(int pieceIndex) {
    final piece = _pieces[pieceIndex];
    _pieces[pieceIndex] = piece.copyWith(
      position: piece.trayPosition,
      isDragged: false,
    );
    _clearActiveDrag();
  }

  int? _findClosestBinIndex(Offset position) {
    int? bestIndex;
    var bestDistance = binHitRadius;
    for (var i = 0; i < _bins.length; i++) {
      final distance = (_bins[i].position - position).distance;
      if (distance <= bestDistance) {
        bestDistance = distance;
        bestIndex = i;
      }
    }
    return bestIndex;
  }

  int? _findFirstUnsortedPieceIndexForColor(SortColor color) {
    for (var i = 0; i < _pieces.length; i++) {
      if (_pieces[i].color == color && !_pieces[i].isSorted) return i;
    }
    return null;
  }

  int _indexOfPiece(int id) {
    return _pieces.indexWhere((piece) => piece.id == id);
  }

  int _indexOfBin(SortColor color) {
    return _bins.indexWhere((bin) => bin.color == color);
  }

  Offset _clampDragPosition(Offset position) {
    return Offset(
      position.dx.clamp(_dragMarginX, defaultViewportSize.width - _dragMarginX),
      position.dy.clamp(
        _dragMarginTop,
        defaultViewportSize.height - _dragMarginBottom,
      ),
    );
  }

  bool _trySortActivePiece(Offset position) {
    final pieceId = _activeDragPieceId;
    if (pieceId == null) return false;
    final piece = _pieces[_indexOfPiece(pieceId)];
    final binIndex = _indexOfBin(piece.color);
    final bin = _bins[binIndex];
    if (bin.isFull) return false;
    if ((position - bin.position).distance > binSnapRadius) {
      return false;
    }

    final settlePosition = bin.position + settleSlotOffsets[bin.sortedCount];
    _pieces[_indexOfPiece(pieceId)] = piece.copyWith(
      position: settlePosition,
      isSorted: true,
      isDragged: false,
    );
    _bins[binIndex] = bin.copyWith(sortedCount: bin.sortedCount + 1);
    _clearActiveDrag();
    _clearHints();

    _audio.play(SoundCue.shapeSnapChime, intensity: SoundIntensity.standard);
    _effectsController.add(
      ColorSortEffectEvent(
        type: ColorSortEffectType.pieceSorted,
        position: settlePosition,
        color: piece.color,
        pieceId: piece.id,
        subdued: isQuietMode,
      ),
    );

    if (_parentSettings.windDownActive) {
      _enterSleepMode();
    } else if (sortedCount >= piecesPerBatch) {
      _startBatchCelebration(_clock.now());
    }

    notifyListeners();
    return true;
  }

  void _startBatchCelebration(DateTime now) {
    _isCelebrating = true;
    _celebrationStartedAt = now;
    _celebrationEndsAt = now.add(batchCelebrationDuration);
    _audio.play(
      SoundCue.celebrationFanfare,
      intensity: SoundIntensity.loudAlert,
    );
    _audio.play(
      praiseCues[_completedBatches % praiseCues.length],
      intensity: SoundIntensity.spokenPrompt,
    );
    _completedBatches++;
    _effectsController.add(
      ColorSortEffectEvent(
        type: ColorSortEffectType.batchCelebration,
        position: Offset(
          defaultViewportSize.width / 2,
          defaultBinCenters.first.dy,
        ),
        subdued: isQuietMode,
      ),
    );
  }

  void _clearActiveDrag() {
    _activeDragPointerId = null;
    _activeDragPieceId = null;
    _dragStartPosition = null;
    _hasDraggedBeyondThreshold = false;
  }

  void _clearHints() {
    _hintedBinColor = null;
    _hintedPieceId = null;
    _hintEndsAt = null;
  }

  void _enterSleepMode() {
    _isSleeping = true;
    _isCelebrating = false;
    _celebrationStartedAt = null;
    _celebrationEndsAt = null;
    _clearHints();
  }

  void _dealFreshBatch() {
    final previousColors = _bins.map((bin) => bin.color).toSet();
    final freshPool =
        SortColor.values
            .where((color) => !previousColors.contains(color))
            .toList()
          ..shuffle(_random);
    final chosen = <SortColor>[...freshPool.take(binsPerBatch)];
    if (chosen.length < binsPerBatch) {
      final fallbackPool = previousColors.toList()..shuffle(_random);
      chosen.addAll(fallbackPool.take(binsPerBatch - chosen.length));
    }

    _bins
      ..clear()
      ..addAll([
        for (var i = 0; i < binsPerBatch; i++)
          ColorSortBin(
            color: chosen[i],
            position: defaultBinCenters[i],
            sortedCount: 0,
          ),
      ]);

    // Three pieces per dealt color, each with a random decorative shape.
    final dealt = <ColorSortPiece>[];
    var nextId = 0;
    for (final color in chosen) {
      for (var n = 0; n < piecesPerBin; n++) {
        dealt.add(
          ColorSortPiece(
            id: nextId++,
            color: color,
            shape: SorterShapeKind
                .values[_random.nextInt(SorterShapeKind.values.length)],
            trayPosition: Offset.zero,
            position: Offset.zero,
            isSorted: false,
            isDragged: false,
          ),
        );
      }
    }
    dealt.shuffle(_random);

    // Keep tray order shuffled, but deterministically swap any piece sitting
    // in the tray column directly beneath its own bin with a piece of another
    // color in a different column. Because bin colors are distinct and only 2
    // other pieces share the violating piece's color, a valid swap partner
    // always exists and strictly reduces the violation count.
    for (var i = 0; i < dealt.length; i++) {
      final bin = binForColor(dealt[i].color);
      if (defaultTrayCenters[i].dx != bin.position.dx) continue;
      final candidates = [
        for (var j = 0; j < dealt.length; j++)
          if (defaultTrayCenters[j].dx != defaultTrayCenters[i].dx &&
              dealt[j].color != dealt[i].color)
            j,
      ];
      final swapWith = candidates[_random.nextInt(candidates.length)];
      final piece = dealt[i];
      dealt[i] = dealt[swapWith];
      dealt[swapWith] = piece;
    }

    _pieces
      ..clear()
      ..addAll([
        for (var i = 0; i < piecesPerBatch; i++)
          dealt[i].copyWith(
            trayPosition: defaultTrayCenters[i],
            position: defaultTrayCenters[i],
          ),
      ]);
  }

  void _handleParentSettingsChanged() {
    final windDownActive = _parentSettings.windDownActive;
    if (windDownActive) {
      if (_isSleeping) return;
      if (_activeDragPointerId != null) {
        // Defer entering sleep until the child finishes the in-progress drag.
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
    _clearHints();
    if (_pieces.isEmpty || sortedCount >= piecesPerBatch) {
      _dealFreshBatch();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _parentSettings.removeListener(_handleParentSettingsChanged);
    _effectsController.close();
    super.dispose();
  }
}
