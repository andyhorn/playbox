import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart'
    show TextDirection, TextPainter, TextSpan;
import 'package:playbox/activities/activity_assets.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/activities/activity_typography.dart';
import 'package:playbox/controllers/count_play_controller.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/playbox_activity_game.dart';
import 'package:playbox/flame/world_stage_primitives.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Flame `1366×1024` stage for the Count Play Activity.
///
/// Renders the locked Balanced `Top → Bottom` layout (`1–5` props in a centered
/// row/gentle arc, `6–10` in a centered 2×5 grid) above a curated open-top
/// Drop Zone with an `80px` magnetic snap margin and a live incrementing
/// Andika Bold numeral counter badge.
class CountPlayGame extends PlayboxActivityGame {
  /// Creates a Count Play Flame stage backed by [controller].
  CountPlayGame({
    required this.controller,
    required super.parentSettings,
    required super.audio,
    ActivityDefinition? activity,
  }) : super(
          activity: activity ?? ActivityRegistry.byId(ActivityId.countPlay),
          renderDefaultSmokeStage: false,
        );

  /// Locked Balanced prop diameter in virtual `1366×1024` stage units.
  static const double propSize = 122.0;

  /// Locked Balanced grid gutter between props in virtual stage units.
  static const double gridGutter = 28.0;

  /// Locked Balanced magnetic snap margin around the Drop Zone bounds.
  static const double snapMargin = 80.0;

  /// Locked Balanced spring-back duration for partial drops outside the Drop Zone.
  static const int springBackMs = 320;

  /// Locked Playful tap-wiggle hop distance toward the Drop Zone.
  static const double tapWiggleHopDistance = 30.0;

  /// Locked Playful tap-wiggle tilt angle in radians.
  static const double tapWiggleTiltRadians = 0.22;

  /// Movement threshold distinguishing a tap-wiggle from a partial drag.
  static const double tapDragThreshold = 14.0;

  /// Center coordinate of the oversized open-top Drop Zone.
  static const Offset dropZoneCenter = Offset(595, 736);

  /// Dimensions of the oversized open-top Drop Zone.
  static const Size dropZoneSize = Size(490, 260);

  /// Center coordinate of the live incrementing numeral counter badge.
  static const Offset counterBadgeCenter = Offset(975, 736);

  /// Dimensions of the live incrementing numeral counter badge.
  static const Size counterBadgeSize = Size(190, 190);

  /// Pure-Dart semantic controller driving this Count Play stage.
  final CountPlayController controller;

  late final CountPlayDropZoneComponent _dropZone;
  late final CountPlayCounterBadgeComponent _counterBadge;
  final List<CountPlayPropComponent> _props = <CountPlayPropComponent>[];

  StreamSubscription<CountPlayEffectEvent>? _effectSubscription;
  int _renderedPromptGeneration = -1;
  bool _dropZoneHighlighted = false;

  int? _activePointerId;
  int? _activePropId;
  Offset? _lastDragVirtual;
  double _dragDistance = 0.0;

  @override
  bool get isSleeping => controller.isSleeping;

  /// Drop Zone component for stage layout and test inspection.
  CountPlayDropZoneComponent get dropZone => _dropZone;

  /// Live incrementing numeral counter badge component.
  CountPlayCounterBadgeComponent get counterBadge => _counterBadge;

  /// Active prop components currently mounted on the stage.
  List<CountPlayPropComponent> get propComponents => List.unmodifiable(_props);

  /// Inflated Drop Zone rectangle representing the `80px` magnetic snap halo.
  Rect get dropZoneSnapRect => _dropZone.snapRect;

  /// Whether a drag pointer is currently hovering inside the Drop Zone snap halo.
  bool get isDropZoneHighlighted => _dropZoneHighlighted;

  /// Currently dragged semantic prop ID, or `null` when idle.
  int? get activeDragPropId => _activePropId;

  /// Computes `Top → Bottom` home slot centers for [count] props (`1..10`).
  ///
  /// `1–5` props form a centered single row with a gentle storybook arc;
  /// `6–10` props form a centered 2×5 grid cleanly above the Drop Zone.
  static List<Vector2> computePropSlots(int count) {
    const centerX = worldStageVirtualWidth / 2;
    const step = propSize + gridGutter;

    if (count <= 5) {
      final totalWidth = (count - 1) * step;
      final startX = centerX - totalWidth / 2;
      return List<Vector2>.generate(count, (i) {
        final norm = count == 1 ? 0.0 : (i / (count - 1)) * 2 - 1;
        final arcOffset = (norm * norm) * 26;
        return Vector2(startX + i * step, 330 + arcOffset);
      });
    }

    const topRowCount = 5;
    final bottomRowCount = count - topRowCount;
    final slots = <Vector2>[];

    final topStartX = centerX - ((topRowCount - 1) * step) / 2;
    for (var i = 0; i < topRowCount; i++) {
      slots.add(Vector2(topStartX + i * step, 265));
    }

    final bottomStartX = centerX - ((bottomRowCount - 1) * step) / 2;
    for (var i = 0; i < bottomRowCount; i++) {
      slots.add(Vector2(bottomStartX + i * step, 265 + step));
    }
    return slots;
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    _dropZone = CountPlayDropZoneComponent()
      ..position = Vector2(dropZoneCenter.dx, dropZoneCenter.dy)
      ..size = Vector2(dropZoneSize.width, dropZoneSize.height)
      ..priority = 10;

    _counterBadge = CountPlayCounterBadgeComponent()
      ..position = Vector2(counterBadgeCenter.dx, counterBadgeCenter.dy)
      ..size = Vector2(counterBadgeSize.width, counterBadgeSize.height)
      ..priority = 15;

    await world.add(_dropZone);
    await world.add(_counterBadge);

    controller.addListener(_onControllerChanged);
    _effectSubscription = controller.effects.listen(_onEffect);

    _rebuildPromptStage();
  }

  @override
  void onRemove() {
    _effectSubscription?.cancel();
    _effectSubscription = null;
    controller.removeListener(_onControllerChanged);
    super.onRemove();
  }

  @override
  void update(double dt) {
    controller.tick();
    super.update(dt);
  }

  /// Returns whether [point] falls inside the `80px` Drop Zone magnetic snap halo.
  bool isInsideSnapZone(Vector2 point) {
    return dropZoneSnapRect.contains(Offset(point.x, point.y));
  }

  /// Handles a Flutter pointer-down event in widget-local coordinates.
  void handleCountPlayPointerDown(int pointerId, Offset widgetPosition) {
    beginPointer(pointerId, toWorldStageOffset(camera, widgetPosition));
  }

  /// Handles a Flutter pointer-move event in widget-local coordinates.
  void handleCountPlayPointerMove(int pointerId, Offset widgetPosition) {
    movePointer(pointerId, toWorldStageOffset(camera, widgetPosition));
  }

  /// Handles a Flutter pointer-up event in widget-local coordinates.
  void handleCountPlayPointerUp(int pointerId, Offset widgetPosition) {
    endPointer(pointerId, toWorldStageOffset(camera, widgetPosition));
  }

  /// Handles a Flutter pointer-cancel event.
  void handleCountPlayPointerCancel(int pointerId) {
    cancelPointer(pointerId);
  }

  /// Begins tracking a raw pointer at [virtualPoint] (`1366×1024`) with palm-resting tolerance.
  void beginPointer(int pointerId, Offset virtualPoint) {
    if (isSleeping) {
      handleTapAtVirtualPosition(virtualPoint);
      return;
    }
    if (controller.isInputLocked) return;
    if (_activePointerId != null) return;

    final point = Vector2(virtualPoint.dx, virtualPoint.dy);

    // Hit-test uncounted props first (topmost first) using PaddedHitbox (30px).
    for (var i = _props.length - 1; i >= 0; i--) {
      final prop = _props[i];
      if (prop.isCounted) continue;
      if (prop.containsPoint(point)) {
        _activePointerId = pointerId;
        _activePropId = prop.propId;
        _lastDragVirtual = virtualPoint;
        _dragDistance = 0.0;
        prop.startDrag();
        return;
      }
    }

    // Hit-test already-counted props for gentle bounce feedback.
    for (var i = _props.length - 1; i >= 0; i--) {
      final prop = _props[i];
      if (!prop.isCounted) continue;
      if (prop.containsPoint(point)) {
        controller.tapCountedProp(prop.propId);
        return;
      }
    }
  }

  /// Updates the active dragged prop for [pointerId] at [virtualPoint].
  void movePointer(int pointerId, Offset virtualPoint) {
    if (_activePointerId != pointerId || _activePropId == null) return;
    if (isSleeping || controller.isInputLocked) {
      _cancelActiveDrag();
      return;
    }

    final prop = _propById(_activePropId!);
    if (prop == null || prop.isCounted) {
      _clearActiveDragState();
      return;
    }

    final previous = _lastDragVirtual ?? virtualPoint;
    final delta = virtualPoint - previous;
    _lastDragVirtual = virtualPoint;
    _dragDistance += delta.distance;

    prop.position
      ..add(Vector2(delta.dx, delta.dy))
      ..x = prop.position.x.clamp(
        prop.size.x / 2,
        activity.virtualWidth - prop.size.x / 2,
      )
      ..y = prop.position.y.clamp(
        120.0,
        activity.virtualHeight - prop.size.y / 2,
      );

    _setDropZoneHover(isInsideSnapZone(prop.position));
  }

  /// Releases the active dragged prop for [pointerId] at optional [virtualPoint].
  void endPointer(int pointerId, [Offset? virtualPoint]) {
    if (_activePointerId != pointerId || _activePropId == null) return;

    if (virtualPoint != null && !isSleeping && !controller.isInputLocked) {
      movePointer(pointerId, virtualPoint);
    }

    final propId = _activePropId;
    if (propId == null) return;
    final prop = _propById(propId);
    final dragDistance = _dragDistance;
    _clearActiveDragState();
    _setDropZoneHover(false);

    if (prop == null) return;
    prop.endDragLift();

    if (isSleeping || controller.isInputLocked) {
      prop.springBack();
      return;
    }

    if (isInsideSnapZone(prop.position)) {
      controller.dropPropInZone(prop.propId);
      return;
    }

    if (dragDistance < tapDragThreshold) {
      prop.snapToHomeImmediate();
      controller.tapUncountedProp(prop.propId);
      return;
    }

    controller.partialDropProp(prop.propId);
  }

  /// Cancels the active drag for [pointerId] and springs the prop home.
  void cancelPointer(int pointerId) {
    if (_activePointerId != pointerId) return;
    _cancelActiveDrag();
  }

  void _cancelActiveDrag() {
    final propId = _activePropId;
    _clearActiveDragState();
    _setDropZoneHover(false);
    if (propId == null) return;
    final prop = _propById(propId);
    if (prop != null && !prop.isCounted) {
      prop.endDragLift();
      prop.springBack();
    }
  }

  void _clearActiveDragState() {
    _activePointerId = null;
    _activePropId = null;
    _lastDragVirtual = null;
    _dragDistance = 0.0;
  }

  void _setDropZoneHover(bool hovering) {
    if (_dropZoneHighlighted == hovering) return;
    _dropZoneHighlighted = hovering;
    _dropZone.setHighlighted(hovering);
  }

  CountPlayPropComponent? _propById(int propId) {
    for (final prop in _props) {
      if (prop.propId == propId) return prop;
    }
    return null;
  }

  void _onControllerChanged() {
    if (controller.isSleeping && _activePointerId != null) {
      _cancelActiveDrag();
    }
    if (controller.promptGeneration != _renderedPromptGeneration) {
      _rebuildPromptStage();
    }
  }

  void _rebuildPromptStage() {
    _renderedPromptGeneration = controller.promptGeneration;
    _clearActiveDragState();
    _setDropZoneHover(false);

    _dropZone.configure(controller.currentDropZone, highlighted: false);
    _counterBadge.setCount(controller.countedCount, animate: false);

    for (final prop in _props) {
      prop.removeFromParent();
    }
    _props.clear();

    final slots = computePropSlots(controller.targetCount);
    for (final item in controller.props) {
      final prop = CountPlayPropComponent(
        propId: item.id,
        propKind: controller.currentProp,
        homePosition: slots[item.id],
      );
      if (item.isCounted) {
        final slotPos = _dropZone.slotPositionFor(
          item.settledOrder ?? 0,
          controller.targetCount,
        );
        prop.settleIntoDropZone(slotPos, immediate: true);
      }
      _props.add(prop);
      world.add(prop);
    }
  }

  void _onEffect(CountPlayEffectEvent event) {
    switch (event.type) {
      case CountPlayEffectType.promptStarted:
        if (controller.promptGeneration != _renderedPromptGeneration) {
          _rebuildPromptStage();
        }
      case CountPlayEffectType.propCounted:
        final propId = event.propId;
        final settledOrder = event.settledOrder;
        final countedCount = event.countedCount;
        if (propId != null && settledOrder != null) {
          final prop = _propById(propId);
          final slotPos = _dropZone.slotPositionFor(
            settledOrder,
            controller.targetCount,
          );
          prop?.settleIntoDropZone(slotPos);
          world.add(
            createFloatingStarParticles(
              origin: Offset(slotPos.x, slotPos.y),
              count: event.subdued ? 3 : 7,
              lifespan: 1.0,
            )..priority = 60,
          );
        }
        if (countedCount != null) {
          _counterBadge.setCount(countedCount, animate: true);
        }
        _dropZone.playReceiveBounce();
      case CountPlayEffectType.propSpringBack:
        final propId = event.propId;
        if (propId != null) {
          _propById(propId)?.springBack();
        }
      case CountPlayEffectType.propTapWiggle:
      case CountPlayEffectType.idleNudgeWiggle:
        final propId = event.propId;
        if (propId != null) {
          _propById(propId)?.playTapWiggleHint(_dropZone.position);
        }
      case CountPlayEffectType.propCountedBounce:
        final propId = event.propId;
        if (propId != null) {
          _propById(propId)?.playCountedBounce();
        }
      case CountPlayEffectType.promptCelebration:
        _dropZone.playCelebrationHop();
        world.add(
          createFloatingStarParticles(
            origin: Offset(_dropZone.position.x, _dropZone.position.y - 40),
            count: event.subdued ? 6 : 14,
            lifespan: 1.6,
          )..priority = 70,
        );
        if (event.isRoundFinale) {
          final burstCount = event.subdued ? 4 : 9;
          for (final x in const [280.0, 560.0, 820.0, 1086.0]) {
            world.add(
              createFloatingStarParticles(
                origin: Offset(x, 340),
                count: burstCount,
                lifespan: 1.9,
              )..priority = 75,
            );
          }
        }
    }
  }
}

/// Oversized open-top Drop Zone container receiving dragged Count Play props.
class CountPlayDropZoneComponent extends PositionComponent
    with HasGameReference<CountPlayGame> {
  /// Creates a center-anchored Drop Zone component.
  CountPlayDropZoneComponent() : super(anchor: Anchor.center);

  final Map<CountPlayDropZone, Sprite> _spriteCache =
      <CountPlayDropZone, Sprite>{};
  CountPlayDropZone _kind = CountPlayDropZone.dumpTruckBed;
  bool _highlighted = false;

  /// Active Drop Zone container kind.
  CountPlayDropZone get kind => _kind;

  /// Whether magnetic hover highlight is currently active.
  bool get isHighlighted => _highlighted;

  /// Inflated `80px` magnetic snap rectangle around this Drop Zone.
  Rect get snapRect => toRect().inflate(CountPlayGame.snapMargin);

  /// Configures the Drop Zone for [kind] and resets hover state.
  void configure(CountPlayDropZone kind, {required bool highlighted}) {
    _kind = kind;
    _highlighted = highlighted;
    if (isMounted && !_spriteCache.containsKey(kind)) {
      unawaited(_loadSprite(kind));
    }
  }

  /// Sets whether a dragged prop is hovering inside the magnetic snap halo.
  void setHighlighted(bool value) {
    _highlighted = value;
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    unawaited(_loadSprite(_kind));
  }

  Future<void> _loadSprite(CountPlayDropZone kind) async {
    try {
      final image = await game.images.load(kind.spriteFile);
      if (!isRemoved) {
        _spriteCache[kind] = Sprite(image);
      }
    } catch (_) {
      // Headless tests without decoded PNGs fall back gracefully to vector drawing.
    }
  }

  /// Returns the settled prop position inside the container for [settledIndex].
  Vector2 slotPositionFor(int settledIndex, int totalCount) {
    final columns = totalCount <= 5 ? math.max(1, totalCount) : 5;
    final row = settledIndex ~/ columns;
    final col = settledIndex % columns;
    final innerWidth = size.x * 0.68;
    final stepX = columns == 1 ? 0.0 : innerWidth / (columns - 1);
    final startX = position.x - innerWidth / 2;
    final x = columns == 1 ? position.x : startX + col * stepX;
    final y = totalCount <= 5 ? position.y - 16 : position.y - 44 + row * 56;
    return Vector2(x, y);
  }

  /// Plays a soft squash-and-stretch receive bounce when a prop snaps in.
  void playReceiveBounce() {
    playBounceEffect(
      this,
      targetScale: Vector2(1.06, 0.94),
      duration: 0.11,
      reverseDuration: 0.14,
    );
  }

  /// Plays a gentle celebration hop when all target props are counted.
  void playCelebrationHop() {
    for (final effect in children.whereType<ScaleEffect>().toList()) {
      effect.removeFromParent();
    }
    scale = Vector2.all(1);
    add(
      ScaleEffect.to(
        Vector2(1.08, 1.08),
        EffectController(
          duration: 0.18,
          reverseDuration: 0.22,
          repeatCount: 2,
        ),
      ),
    );
  }

  @override
  void render(Canvas canvas) {
    final nightness = game.nightness.clamp(0.0, 1.0);
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);

    if (_highlighted && !game.isSleeping) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(16),
          const Radius.circular(44),
        ),
        Paint()..color = const Color(0xFFFFD54F).withValues(alpha: 0.34),
      );
    }

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x / 2, size.y - 8),
        width: size.x * 0.86,
        height: 28,
      ),
      Paint()..color = const Color(0x22000000),
    );

    final sprite = _spriteCache[_kind];
    if (sprite != null) {
      sprite.render(
        canvas,
        position: Vector2.zero(),
        size: size,
        overridePaint: WorldAssets.spritePaint(nightness: nightness),
      );
      return;
    }

    final baseFill = switch (_kind) {
      CountPlayDropZone.dumpTruckBed => const Color(0xFFFFE082),
      CountPlayDropZone.toyCrate => const Color(0xFFD6A87C),
      CountPlayDropZone.wovenBasket => const Color(0xFFE8C18B),
    };
    final fillColor =
        Color.lerp(baseFill, const Color(0xFF2F3E46), nightness * 0.72) ??
            baseFill;
    final rimColor = _highlighted
        ? const Color(0xFFF59E0B)
        : (Color.lerp(
              const Color(0xFFB37B44),
              const Color(0xFF607D8B),
              nightness * 0.72,
            ) ??
            const Color(0xFFB37B44));

    final bodyRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, 22, size.x - 16, size.y - 30),
      const Radius.circular(32),
    );
    canvas.drawRRect(bodyRRect, Paint()..color = fillColor);
    canvas.drawRRect(
      bodyRRect,
      Paint()
        ..color = rimColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = _highlighted ? 8 : 6,
    );
  }
}

/// Warm ivory Andika Bold numeral badge beside the Drop Zone.
///
/// Hidden when [displayedCount] is `0`, and pops gently on each increment.
class CountPlayCounterBadgeComponent extends PositionComponent
    with HasGameReference<CountPlayGame> {
  /// Creates a center-anchored live counter badge component.
  CountPlayCounterBadgeComponent() : super(anchor: Anchor.center);

  int _count = 0;

  /// Current numeral displayed on the badge (`0` when hidden).
  int get displayedCount => _count;

  /// Whether the badge is visible on stage (hidden until the first prop is counted).
  bool get isVisible => _count > 0;

  /// Updates the displayed count and optionally plays a gentle pop tween.
  void setCount(int value, {required bool animate}) {
    _count = value;
    if (!animate || _count <= 0) {
      scale = Vector2.all(1);
      return;
    }
    playBounceEffect(
      this,
      targetScale: Vector2(1.18, 1.18),
      duration: 0.12,
      reverseDuration: 0.16,
    );
  }

  @override
  void render(Canvas canvas) {
    if (!isVisible) return;

    final nightness = game.nightness.clamp(0.0, 1.0);
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(42));

    canvas.drawRRect(
      rrect.shift(const Offset(0, 8)),
      Paint()..color = const Color(0x1C000000),
    );

    final faceColor = Color.lerp(
          ActivityTypography.tileFaceColor,
          const Color(0xFF1E2D3D),
          nightness * 0.78,
        ) ??
        ActivityTypography.tileFaceColor;
    final borderColor = Color.lerp(
          const Color(0xFFE7D3B1),
          const Color(0xFF455A64),
          nightness * 0.78,
        ) ??
        const Color(0xFFE7D3B1);
    final inkColor = Color.lerp(
          ActivityTypography.tileInkColor,
          const Color(0xFF90A4AE),
          nightness * 0.72,
        ) ??
        ActivityTypography.tileInkColor;

    canvas.drawRRect(rrect, Paint()..color = faceColor);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );

    final fontSize = _count >= 10 ? 116.0 : 136.0;
    final painter = TextPainter(
      text: TextSpan(
        text: '$_count',
        style: ActivityTypography.counterStyle(
          color: inkColor,
          fontSize: fontSize,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    painter.paint(
      canvas,
      Offset(
        (size.x - painter.width) / 2,
        (size.y - painter.height) / 2,
      ),
    );
  }
}

/// Interactive countable Playbox prop with `30px` [PaddedHitbox] and [BundledSprite].
class CountPlayPropComponent extends PositionComponent
    with HasGameReference<FlameGame>, PaddedHitbox, BundledSprite {
  /// Creates a countable prop anchored at [homePosition].
  CountPlayPropComponent({
    required this.propId,
    required this.propKind,
    required Vector2 homePosition,
  })  : _homePosition = homePosition.clone(),
        super(
          position: homePosition.clone(),
          size: Vector2.all(CountPlayGame.propSize),
          anchor: Anchor.center,
          priority: 20,
        );

  /// Zero-based semantic prop identifier matching [CountPlayPropItem.id].
  final int propId;

  /// Curated Playbox prop sprite kind for this Prompt.
  final CountPlayProp propKind;

  final Vector2 _homePosition;
  bool _isCounted = false;
  bool _isDragging = false;

  /// Home slot center in virtual `1366×1024` stage coordinates.
  Vector2 get homePosition => _homePosition.clone();

  /// Whether this prop has already settled into the Drop Zone.
  bool get isCounted => _isCounted;

  /// Whether this prop is currently lifted by an active drag pointer.
  bool get isDragging => _isDragging;

  @override
  String get spriteAssetFile => propKind.spriteFile;

  @override
  Future<void> ensureSpriteLoaded() async {
    try {
      await super.ensureSpriteLoaded();
    } catch (_) {
      // Headless tests without decoded PNGs fall back gracefully.
    }
  }

  /// Lifts the prop above siblings at the start of a drag gesture.
  void startDrag() {
    _isDragging = true;
    _clearMovementEffects();
    priority = 40;
    scale = Vector2.all(1.10);
  }

  /// Restores baseline priority and scale when a drag ends.
  void endDragLift() {
    _isDragging = false;
    if (!_isCounted) {
      priority = 20;
      scale = Vector2.all(1.0);
    }
  }

  /// Snaps back to [homePosition] immediately without spring animation.
  void snapToHomeImmediate() {
    _clearMovementEffects();
    position = _homePosition.clone();
  }

  /// Springs a partially dragged prop back to [homePosition] in `320ms`.
  void springBack() {
    _clearMovementEffects();
    add(
      MoveEffect.to(
        _homePosition.clone(),
        EffectController(
          duration: CountPlayGame.springBackMs / 1000.0,
          curve: Curves.easeOutBack,
        ),
      ),
    );
  }

  /// Moves and scales this prop into its settled [slotPos] inside the Drop Zone.
  void settleIntoDropZone(Vector2 slotPos, {bool immediate = false}) {
    _isCounted = true;
    _isDragging = false;
    priority = 12 + propId;
    _clearMovementEffects();
    if (immediate) {
      position = slotPos.clone();
      scale = Vector2.all(0.76);
      return;
    }
    add(
      MoveEffect.to(
        slotPos.clone(),
        EffectController(duration: 0.22, curve: Curves.easeOutCubic),
      ),
    );
    add(
      ScaleEffect.to(
        Vector2.all(0.76),
        EffectController(duration: 0.22, curve: Curves.easeOutCubic),
      ),
    );
  }

  /// Plays the Playful tap-wiggle hint (`30px` hop toward [dropCenter], `0.22 rad` tilt).
  void playTapWiggleHint(Vector2 dropCenter) {
    _clearMovementEffects();
    position = _homePosition.clone();
    angle = 0;

    final dir = dropCenter - _homePosition;
    if (dir.length > 0.01) {
      dir.normalize();
    } else {
      dir.setValues(0, 1);
    }

    add(
      MoveByEffect(
        dir * CountPlayGame.tapWiggleHopDistance,
        EffectController(
          duration: 0.16,
          reverseDuration: 0.20,
          curve: Curves.easeOutCubic,
        ),
      ),
    );
    add(
      RotateEffect.to(
        dir.x >= 0
            ? CountPlayGame.tapWiggleTiltRadians
            : -CountPlayGame.tapWiggleTiltRadians,
        EffectController(
          duration: 0.14,
          reverseDuration: 0.18,
          curve: Curves.easeInOut,
        ),
      ),
    );
  }

  /// Plays a gentle squash-and-stretch bounce when an already-counted prop is tapped.
  void playCountedBounce() {
    for (final effect in children.whereType<ScaleEffect>().toList()) {
      effect.removeFromParent();
    }
    scale = Vector2.all(0.76);
    add(
      ScaleEffect.to(
        Vector2(0.92, 0.66),
        EffectController(duration: 0.12, reverseDuration: 0.14),
      ),
    );
  }

  void _clearMovementEffects() {
    for (final effect in children.whereType<MoveEffect>().toList()) {
      effect.removeFromParent();
    }
    for (final effect in children.whereType<RotateEffect>().toList()) {
      effect.removeFromParent();
    }
    angle = 0;
  }

  @override
  void render(Canvas canvas) {
    if (_isDragging) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.x / 2, size.y + 12),
          width: size.x * 0.72,
          height: 22,
        ),
        Paint()..color = const Color(0x28000000),
      );
    }

    renderSpriteOrFallback(
      canvas,
      nightness: (game as PlayboxActivityGame).nightness,
      fallbackRadius: 22,
    );
  }
}
