import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';

/// Unmistakable toddler geometric shapes in the Shape Sorter catalog.
enum SorterShapeKind {
  /// Round circle shape.
  circle,

  /// Chunky square shape.
  square,

  /// Equilateral triangle shape.
  triangle,

  /// Five-pointed star shape.
  star,

  /// Rounded heart shape.
  heart,

  /// Upright diamond shape.
  diamond,

  /// Chunky rounded six-sided hexagon shape.
  hexagon,

  /// Curved storybook crescent moon shape.
  moon,

  /// Puffy cartoon cloud shape.
  cloud,

  /// Chunky five-petal flower shape.
  flower,

  /// Chunky rounded plus shape.
  plus,

  /// Wide horizontal oval shape.
  oval,
}

/// Spoken name cue for [kind], played when that shape snaps into place.
SoundCue voiceCueForShape(SorterShapeKind kind) => switch (kind) {
      SorterShapeKind.circle => SoundCue.voiceShapeCircle,
      SorterShapeKind.square => SoundCue.voiceShapeSquare,
      SorterShapeKind.triangle => SoundCue.voiceShapeTriangle,
      SorterShapeKind.star => SoundCue.voiceShapeStar,
      SorterShapeKind.heart => SoundCue.voiceShapeHeart,
      SorterShapeKind.diamond => SoundCue.voiceShapeDiamond,
      SorterShapeKind.hexagon => SoundCue.voiceShapeHexagon,
      SorterShapeKind.moon => SoundCue.voiceShapeMoon,
      SorterShapeKind.cloud => SoundCue.voiceShapeCloud,
      SorterShapeKind.flower => SoundCue.voiceShapeFlower,
      SorterShapeKind.plus => SoundCue.voiceShapePlus,
      SorterShapeKind.oval => SoundCue.voiceShapeOval,
    };

/// Spoken praise cues rotated on each completed board.
const List<SoundCue> boardPraiseCues = [
  SoundCue.voicePraiseYouDidIt,
  SoundCue.voicePraiseNiceJob,
  SoundCue.voicePraiseWayToGo,
];

/// Visual effect types emitted by [ShapeSorterController] for the Flame canvas.
enum ShapeSorterEffectType {
  /// Sparkle burst emitted when a shape magnetically snaps into its cutout.
  shapeSnapped,

  /// Gentle bounce and highlight emitted when a tray shape is tapped for a hint.
  shapeHintBounce,

  /// Gentle pulse emitted when an unfilled cutout is tapped to hint its tray shape.
  cutoutHintPulse,

  /// Soft playful puff emitted when a mismatched shape bounces back to its tray.
  shapeBounceBack,

  /// Cheerful multi-color celebration burst when all three shapes match.
  boardCelebration,

  /// Rising Wind-Down sleep Zzz particles emitted on any tap during sleep.
  sleepyZzz,
}

/// Transient visual effect event emitted by [ShapeSorterController].
class ShapeSorterEffectEvent {
  /// Creates a Shape Sorter visual effect event at [position].
  const ShapeSorterEffectEvent({
    required this.type,
    required this.position,
    this.targetPosition,
    this.shape,
    this.subdued = false,
  });

  /// Kind of visual effect to spawn.
  final ShapeSorterEffectType type;

  /// Origin coordinate in virtual Activity space.
  final Offset position;

  /// Optional destination coordinate (for example, the tray spot on bounce-back).
  final Offset? targetPosition;

  /// Optional shape associated with this effect for color or component targeting.
  final SorterShapeKind? shape;

  /// Whether Quiet Mode asks the canvas to soften celebratory sparkles.
  final bool subdued;
}

/// Silhouette cutout target positioned along the upper row of the wooden board.
class ShapeCutout {
  /// Creates a silhouette cutout for [shape] at [position].
  const ShapeCutout({
    required this.shape,
    required this.position,
    required this.isFilled,
  });

  /// Shape accepted by this cutout.
  final SorterShapeKind shape;

  /// Center coordinate in virtual Activity space.
  final Offset position;

  /// Whether the matching shape has already snapped into this cutout.
  final bool isFilled;

  /// Returns a copy of this cutout with updated [isFilled] state.
  ShapeCutout copyWith({bool? isFilled}) {
    return ShapeCutout(
      shape: shape,
      position: position,
      isFilled: isFilled ?? this.isFilled,
    );
  }
}

/// Draggable colorful shape piece displayed in the lower tray or snapped above.
class ShapePiece {
  /// Creates a shape piece for [shape] anchored at [trayPosition].
  const ShapePiece({
    required this.shape,
    required this.color,
    required this.trayPosition,
    required this.position,
    required this.isMatched,
    required this.isDragged,
  });

  /// Geometric shape identity.
  final SorterShapeKind shape;

  /// High-contrast fill color for this shape.
  final Color color;

  /// Home center coordinate in the lower wooden tray.
  final Offset trayPosition;

  /// Current rendered center coordinate in virtual Activity space.
  final Offset position;

  /// Whether this shape has already snapped into its matching cutout.
  final bool isMatched;

  /// Whether a child's finger is currently grabbing/dragging this shape.
  final bool isDragged;

  /// Returns a copy of this piece with updated position or state flags.
  ShapePiece copyWith({
    Offset? position,
    bool? isMatched,
    bool? isDragged,
  }) {
    return ShapePiece(
      shape: shape,
      color: color,
      trayPosition: trayPosition,
      position: position ?? this.position,
      isMatched: isMatched ?? this.isMatched,
      isDragged: isDragged ?? this.isDragged,
    );
  }
}

/// Pure-Dart controller for the Shape Sorter Activity.
class ShapeSorterController extends ChangeNotifier {
  /// Creates a Shape Sorter controller backed by [audio], [clock], and [parentSettings].
  ShapeSorterController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    math.Random? random,
  })  : _parentSettings = parentSettings,
        _random = random ?? math.Random(),
        _isSleeping = parentSettings.windDownActive {
    _parentSettings.addListener(_handleParentSettingsChanged);
    _dealFreshBoard();
  }

  /// Fixed virtual landscape viewport size for the Shape Sorter canvas.
  static const Size defaultViewportSize = Size(1366, 1024);

  /// Number of shapes presented on each board.
  static const int shapesPerBoard = 3;

  /// Three upper-row cutout centers clear of the top-left Home and top-right Parent Gate.
  static const List<Offset> defaultCutoutCenters = [
    Offset(363, 338),
    Offset(683, 338),
    Offset(1003, 338),
  ];

  /// Three lower-tray resting centers aligned beneath the wooden board cutouts.
  static const List<Offset> defaultTrayCenters = [
    Offset(363, 681),
    Offset(683, 681),
    Offset(1003, 681),
  ];

  /// Radial magnetic snap distance around each matching cutout center.
  static const double magneticSnapRadius = 52.5;

  /// Generous radial hit distance for grabbing a shape from the lower tray.
  static const double grabHitRadius = 125.0;

  /// Generous radial hit distance for tapping a cutout directly for a hint.
  static const double cutoutHitRadius = 125.0;

  /// Movement threshold separating a gentle tap hint from a drag gesture.
  static const double dragThreshold = 16.0;

  /// Duration a tap-to-hint cutout or tray shape pulse remains active.
  static const Duration hintPulseDuration = Duration(milliseconds: 1100);

  /// Duration of the 3-of-3 board completion celebration before dealing a new board.
  static const Duration boardCelebrationDuration = Duration(milliseconds: 1500);

  /// Horizontal margin clamping dragged shapes inside the visible play canvas.
  static const double _dragMarginX = 110.0;

  /// Top margin clamping dragged shapes below corner controls.
  static const double _dragMarginTop = 140.0;

  /// Bottom margin clamping dragged shapes above the bottom canvas edge.
  static const double _dragMarginBottom = 110.0;

  /// Returns the distinct high-contrast fill color assigned to [shape].
  static Color colorForShape(SorterShapeKind shape) {
    return switch (shape) {
      SorterShapeKind.circle => const Color(0xFFE53935),
      SorterShapeKind.square => const Color(0xFF1E88E5),
      SorterShapeKind.triangle => const Color(0xFFFFCA28),
      SorterShapeKind.star => const Color(0xFF8E24AA),
      SorterShapeKind.heart => const Color(0xFFEC407A),
      SorterShapeKind.diamond => const Color(0xFF43A047),
      SorterShapeKind.hexagon => const Color(0xFFFB8C00),
      SorterShapeKind.moon => const Color(0xFF3949AB),
      SorterShapeKind.cloud => const Color(0xFF29B6F6),
      SorterShapeKind.flower => const Color(0xFFD81B60),
      SorterShapeKind.plus => const Color(0xFF00897B),
      SorterShapeKind.oval => const Color(0xFF7CB342),
    };
  }

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  final List<ShapeCutout> _cutouts = [];
  final List<ShapePiece> _pieces = [];
  final StreamController<ShapeSorterEffectEvent> _effectsController =
      StreamController<ShapeSorterEffectEvent>.broadcast(sync: true);

  int? _activeDragPointerId;
  SorterShapeKind? _activeDragShape;
  Offset? _dragStartPosition;
  bool _hasDraggedBeyondThreshold = false;
  SorterShapeKind? _hintedCutoutShape;
  SorterShapeKind? _hintedTrayShape;
  DateTime? _hintEndsAt;
  bool _isCelebrating = false;
  int _completedBoards = 0;
  DateTime? _celebrationStartedAt;
  DateTime? _celebrationEndsAt;
  bool _isSleeping;
  bool _nextSleepCueIsChime = false;

  /// Fixed virtual landscape viewport size for the Activity canvas.
  Size get viewportSize => defaultViewportSize;

  /// Three upper-row silhouette cutouts on the current board.
  List<ShapeCutout> get cutouts => List.unmodifiable(_cutouts);

  /// Three colorful shape pieces on the current board.
  List<ShapePiece> get pieces => List.unmodifiable(_pieces);

  /// Number of shapes matched so far on the current board.
  int get matchedCount => _pieces.where((piece) => piece.isMatched).length;

  /// Currently grabbed or dragged shape, or `null` when idle.
  SorterShapeKind? get activeDragShape => _activeDragShape;

  /// Matching cutout currently pulsing after tapping a tray shape, or `null`.
  SorterShapeKind? get hintedCutoutShape => _hintedCutoutShape;

  /// Matching tray shape currently pulsing after tapping an unfilled cutout, or `null`.
  SorterShapeKind? get hintedTrayShape => _hintedTrayShape;

  /// Whether the 3-of-3 board completion celebration is currently playing.
  bool get isCelebrating => _isCelebrating;

  /// Normalized progress (`0.0..1.0`) through the active board celebration window.
  double get celebrationProgress {
    if (!_isCelebrating || _isSleeping || _celebrationStartedAt == null) {
      return 0.0;
    }
    final elapsedMicros =
        _clock.now().difference(_celebrationStartedAt!).inMicroseconds;
    final totalMicros = boardCelebrationDuration.inMicroseconds;
    if (totalMicros <= 0) return 1.0;
    return (elapsedMicros / totalMicros).clamp(0.0, 1.0);
  }

  /// Whether Wind-Down sleep mode is currently active on the board.
  bool get isSleeping => _isSleeping;

  /// Whether Wind-Down has activated and is waiting for the active drag to finish.
  bool get isWindDownPending => _parentSettings.windDownActive && !_isSleeping;

  /// Whether Quiet Mode is currently enabled.
  bool get isQuietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects emitted by interactions.
  Stream<ShapeSorterEffectEvent> get effects => _effectsController.stream;

  /// Returns the board [ShapePiece] matching [shape].
  ShapePiece pieceFor(SorterShapeKind shape) {
    return _pieces.firstWhere((piece) => piece.shape == shape);
  }

  /// Returns the board [ShapeCutout] matching [shape].
  ShapeCutout cutoutFor(SorterShapeKind shape) {
    return _cutouts.firstWhere((cutout) => cutout.shape == shape);
  }

  /// Handles a raw pointer down for [pointerId] at [position] in virtual Activity space.
  void handlePointerDown(int pointerId, Offset position) {
    if (_isSleeping) {
      _interactDuringSleep(position);
      return;
    }
    if (_isCelebrating) return;
    if (_activeDragPointerId != null) return;

    final hitIndex = _findClosestUnmatchedPieceIndex(position);
    if (hitIndex != null) {
      final piece = _pieces[hitIndex];
      _activeDragPointerId = pointerId;
      _activeDragShape = piece.shape;
      _dragStartPosition = position;
      _hasDraggedBeyondThreshold = false;
      _pieces[hitIndex] = piece.copyWith(isDragged: true);
      notifyListeners();
      return;
    }

    final cutoutIndex = _findClosestCutoutIndex(position);
    if (cutoutIndex == null) return;

    final cutout = _cutouts[cutoutIndex];
    if (!cutout.isFilled) {
      final matchingPiece = pieceFor(cutout.shape);
      _hintedTrayShape = cutout.shape;
      _hintedCutoutShape = null;
      _hintEndsAt = _clock.now().add(hintPulseDuration);
      _audio.play(SoundCue.shapeHintPop, intensity: SoundIntensity.standard);
      _effectsController.add(
        ShapeSorterEffectEvent(
          type: ShapeSorterEffectType.cutoutHintPulse,
          position: cutout.position,
          targetPosition: matchingPiece.trayPosition,
          shape: cutout.shape,
        ),
      );
      notifyListeners();
      return;
    }

    _audio.play(SoundCue.shapeHintPop, intensity: SoundIntensity.standard);
    _effectsController.add(
      ShapeSorterEffectEvent(
        type: ShapeSorterEffectType.shapeHintBounce,
        position: cutout.position,
        shape: cutout.shape,
      ),
    );
  }

  /// Handles raw pointer movement for [pointerId] at [position] in virtual Activity space.
  void handlePointerMove(int pointerId, Offset position) {
    if (_activeDragPointerId != pointerId || _activeDragShape == null) return;

    final dragStart = _dragStartPosition;
    if (!_hasDraggedBeyondThreshold &&
        dragStart != null &&
        (position - dragStart).distance >= dragThreshold) {
      _hasDraggedBeyondThreshold = true;
    }
    if (!_hasDraggedBeyondThreshold) return;

    final clamped = _clampDragPosition(position);
    final pieceIndex = _indexOfPiece(_activeDragShape!);
    _pieces[pieceIndex] = _pieces[pieceIndex].copyWith(position: clamped);

    if (_trySnapActivePiece(clamped)) {
      return;
    }
    notifyListeners();
  }

  /// Handles raw pointer release for [pointerId] at optional [position] in virtual space.
  void handlePointerUp(int pointerId, [Offset? position]) {
    if (_activeDragPointerId != pointerId || _activeDragShape == null) return;

    final shape = _activeDragShape!;
    final pieceIndex = _indexOfPiece(shape);
    final piece = _pieces[pieceIndex];
    final releasePosition = position != null
        ? _clampDragPosition(position)
        : piece.position;

    if (!_hasDraggedBeyondThreshold) {
      final cutout = cutoutFor(shape);
      _pieces[pieceIndex] = piece.copyWith(
        position: piece.trayPosition,
        isDragged: false,
      );
      _clearActiveDrag();
      if (_parentSettings.windDownActive) {
        _enterSleepMode();
        notifyListeners();
        return;
      }
      _hintedCutoutShape = shape;
      _hintedTrayShape = null;
      _hintEndsAt = _clock.now().add(hintPulseDuration);
      _audio.play(SoundCue.shapeHintPop, intensity: SoundIntensity.standard);
      _effectsController.add(
        ShapeSorterEffectEvent(
          type: ShapeSorterEffectType.shapeHintBounce,
          position: piece.trayPosition,
          targetPosition: cutout.position,
          shape: shape,
        ),
      );
      notifyListeners();
      return;
    }

    if (_trySnapActivePiece(releasePosition)) {
      return;
    }

    _pieces[pieceIndex] = piece.copyWith(
      position: piece.trayPosition,
      isDragged: false,
    );
    _clearActiveDrag();
    _audio.play(SoundCue.shapeBounceBack, intensity: SoundIntensity.standard);
    _effectsController.add(
      ShapeSorterEffectEvent(
        type: ShapeSorterEffectType.shapeBounceBack,
        position: releasePosition,
        targetPosition: piece.trayPosition,
        shape: shape,
      ),
    );
    if (_parentSettings.windDownActive) {
      _enterSleepMode();
    }
    notifyListeners();
  }

  /// Handles raw pointer cancellation for [pointerId].
  void handlePointerCancel(int pointerId) {
    if (_activeDragPointerId != pointerId || _activeDragShape == null) return;
    final pieceIndex = _indexOfPiece(_activeDragShape!);
    _pieces[pieceIndex] = _pieces[pieceIndex].copyWith(
      position: _pieces[pieceIndex].trayPosition,
      isDragged: false,
    );
    _clearActiveDrag();
    if (_parentSettings.windDownActive) {
      _enterSleepMode();
    }
    notifyListeners();
  }

  /// Advances hint pulse and board celebration timers against [Clock.now].
  void tick() {
    final now = _clock.now();
    var changed = false;

    if (_hintEndsAt != null && !now.isBefore(_hintEndsAt!)) {
      _hintedCutoutShape = null;
      _hintedTrayShape = null;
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
      _dealFreshBoard();
      changed = true;
    }

    if (changed) {
      notifyListeners();
    }
  }

  void _interactDuringSleep(Offset position) {
    final cue =
        _nextSleepCueIsChime ? SoundCue.windDownChime : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, intensity: SoundIntensity.standard);
    _effectsController.add(
      ShapeSorterEffectEvent(
        type: ShapeSorterEffectType.sleepyZzz,
        position: position,
      ),
    );
  }

  int? _findClosestUnmatchedPieceIndex(Offset position) {
    int? bestIndex;
    var bestDistance = grabHitRadius;
    for (var i = 0; i < _pieces.length; i++) {
      final piece = _pieces[i];
      if (piece.isMatched) continue;
      final distance = (piece.position - position).distance;
      if (distance <= bestDistance) {
        bestDistance = distance;
        bestIndex = i;
      }
    }
    return bestIndex;
  }

  int? _findClosestCutoutIndex(Offset position) {
    int? bestIndex;
    var bestDistance = cutoutHitRadius;
    for (var i = 0; i < _cutouts.length; i++) {
      final distance = (_cutouts[i].position - position).distance;
      if (distance <= bestDistance) {
        bestDistance = distance;
        bestIndex = i;
      }
    }
    return bestIndex;
  }

  int _indexOfPiece(SorterShapeKind shape) {
    return _pieces.indexWhere((piece) => piece.shape == shape);
  }

  int _indexOfCutout(SorterShapeKind shape) {
    return _cutouts.indexWhere((cutout) => cutout.shape == shape);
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

  bool _trySnapActivePiece(Offset position) {
    final shape = _activeDragShape;
    if (shape == null) return false;
    final cutoutIndex = _indexOfCutout(shape);
    final cutout = _cutouts[cutoutIndex];
    if ((position - cutout.position).distance > magneticSnapRadius) {
      return false;
    }

    final pieceIndex = _indexOfPiece(shape);
    _pieces[pieceIndex] = _pieces[pieceIndex].copyWith(
      position: cutout.position,
      isMatched: true,
      isDragged: false,
    );
    _cutouts[cutoutIndex] = cutout.copyWith(isFilled: true);
    _clearActiveDrag();
    _clearHints();

    _audio.play(SoundCue.shapeSnapChime, intensity: SoundIntensity.standard);
    if (!_parentSettings.windDownActive) {
      _audio.play(
        voiceCueForShape(shape),
        intensity: SoundIntensity.spokenPrompt,
      );
    }
    _effectsController.add(
      ShapeSorterEffectEvent(
        type: ShapeSorterEffectType.shapeSnapped,
        position: cutout.position,
        shape: shape,
        subdued: isQuietMode,
      ),
    );

    if (_parentSettings.windDownActive) {
      _enterSleepMode();
    } else if (matchedCount >= shapesPerBoard) {
      _startBoardCelebration(_clock.now());
    }

    notifyListeners();
    return true;
  }

  void _startBoardCelebration(DateTime now) {
    _isCelebrating = true;
    _celebrationStartedAt = now;
    _celebrationEndsAt = now.add(boardCelebrationDuration);
    _audio.play(
      SoundCue.celebrationFanfare,
      intensity: SoundIntensity.loudAlert,
    );
    _audio.play(
      boardPraiseCues[_completedBoards % boardPraiseCues.length],
      intensity: SoundIntensity.spokenPrompt,
    );
    _completedBoards++;
    _effectsController.add(
      ShapeSorterEffectEvent(
        type: ShapeSorterEffectType.boardCelebration,
        position: Offset(
          defaultViewportSize.width / 2,
          defaultCutoutCenters.first.dy,
        ),
        subdued: isQuietMode,
      ),
    );
  }

  void _clearActiveDrag() {
    _activeDragPointerId = null;
    _activeDragShape = null;
    _dragStartPosition = null;
    _hasDraggedBeyondThreshold = false;
  }

  void _clearHints() {
    _hintedCutoutShape = null;
    _hintedTrayShape = null;
    _hintEndsAt = null;
  }

  void _enterSleepMode() {
    _isSleeping = true;
    _isCelebrating = false;
    _celebrationStartedAt = null;
    _celebrationEndsAt = null;
    _clearHints();
  }

  void _dealFreshBoard() {
    final previousShapes = _cutouts.map((cutout) => cutout.shape).toSet();
    final freshPool = SorterShapeKind.values
        .where((shape) => !previousShapes.contains(shape))
        .toList()
      ..shuffle(_random);
    final chosen = <SorterShapeKind>[
      ...freshPool.take(shapesPerBoard),
    ];
    if (chosen.length < shapesPerBoard) {
      final fallbackPool = previousShapes.toList()..shuffle(_random);
      chosen.addAll(fallbackPool.take(shapesPerBoard - chosen.length));
    }

    // Rotate tray order by 1 or 2 slots so no piece starts directly beneath its cutout.
    final shift = 1 + _random.nextInt(shapesPerBoard - 1);
    final trayOrder = [
      for (var i = 0; i < shapesPerBoard; i++)
        chosen[(i + shift) % shapesPerBoard],
    ];

    _cutouts
      ..clear()
      ..addAll([
        for (var i = 0; i < shapesPerBoard; i++)
          ShapeCutout(
            shape: chosen[i],
            position: defaultCutoutCenters[i],
            isFilled: false,
          ),
      ]);

    _pieces
      ..clear()
      ..addAll([
        for (var i = 0; i < shapesPerBoard; i++)
          ShapePiece(
            shape: trayOrder[i],
            color: colorForShape(trayOrder[i]),
            trayPosition: defaultTrayCenters[i],
            position: defaultTrayCenters[i],
            isMatched: false,
            isDragged: false,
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
    if (_pieces.isEmpty || matchedCount >= shapesPerBoard) {
      _dealFreshBoard();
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
