import 'dart:async' as async;
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/camera.dart';
import 'package:flame/components.dart' hide Timer;
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart'
    show
        FontWeight,
        TextDirection,
        TextPainter,
        TextSpan,
        TextStyle;
import 'package:flutter/widgets.dart' show Curves;
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/prototype/prototype_flame_helpers.dart';
import 'package:playbox/prototype/prototype_state.dart';

/// THROWAWAY FLAME PROTOTYPE (Ticket 11): Count Play pure-drag ergonomics test.
class CountPlayPrototypeGame extends FlameGame with TapCallbacks {
  CountPlayPrototypeGame({required this.state})
      : super(
          camera: CameraComponent.withFixedResolution(
            width: prototypeViewport.width,
            height: prototypeViewport.height,
            viewfinder: Viewfinder()..anchor = Anchor.topLeft,
          ),
        );

  final PrototypeState state;

  static const Color _stageColor = Color(0xFFFFF7EA);
  static const List<_CountTheme> _themes = [
    _CountTheme(
      propAsset: 'traffic_cone.png',
      propLabel: 'cones',
      containerKind: _ContainerKind.dumpTruck,
    ),
    _CountTheme(
      propAsset: 'tabby_cat.png',
      propLabel: 'kitties',
      containerKind: _ContainerKind.wovenBasket,
    ),
    _CountTheme(
      propAsset: 'fire_hydrant.png',
      propLabel: 'hydrants',
      containerKind: _ContainerKind.toyCrate,
    ),
    _CountTheme(
      propAsset: 'fire_truck.png',
      propLabel: 'fire trucks',
      containerKind: _ContainerKind.dumpTruck,
    ),
  ];

  final math.Random _random = math.Random();
  final List<int> _targetBag = <int>[];
  int _lastTarget = -1;
  int _themeIndex = 0;

  late _DropZoneComponent _dropZone;
  late _LiveNumeralBadge _numeralBadge;
  final List<_CountPropComponent> _props = <_CountPropComponent>[];

  int _targetCount = 5;
  int _counted = 0;
  int _promptInRound = 1;
  bool _inputLocked = false;
  bool _dropZoneHighlighted = false;
  bool _wasWindDown = false;
  int _lastRangeMax = 10;
  CountPlayLayout _lastLayout = CountPlayLayout.topToBottom;
  double _lastPropSize = 122;
  double _lastGridGutter = 28;
  async.Timer? _advanceTimer;

  @override
  Color backgroundColor() =>
      state.windDown ? prototypeNightSkyColor : _stageColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _wasWindDown = state.windDown;
    _lastRangeMax = state.numberRangeMax;
    _lastLayout = state.countPlayLayout;
    _lastPropSize = state.propSize;
    _lastGridGutter = state.gridGutter;

    world.add(PrototypeNightSkyComponent(isVisible: () => state.windDown));

    _dropZone = _DropZoneComponent(state: state);
    _numeralBadge = _LiveNumeralBadge(state: state);
    world.add(_dropZone);
    world.add(_numeralBadge);

    state.addListener(_onStateChanged);
    state.onReplayPrompt = _replayPrompt;
    state.onJumpToPromptFive = _jumpToPromptFive;
    state.onTriggerIdleNudge = _pulseNextUncountedProp;
    state.onJumpCountTarget = (target) => _startPrompt(
          forcedTarget: target,
          keepRoundIndex: true,
        );

    state.playSfx(SoundCue.digSiteEntry, baseVolume: 0.65);
    _startPrompt(forcedTarget: state.numberRangeMax == 10 ? 7 : 4);
  }

  @override
  void onRemove() {
    _advanceTimer?.cancel();
    state.removeListener(_onStateChanged);
    if (state.onReplayPrompt == _replayPrompt) {
      state.onReplayPrompt = null;
    }
    if (state.onJumpToPromptFive == _jumpToPromptFive) {
      state.onJumpToPromptFive = null;
    }
    if (state.onTriggerIdleNudge == _pulseNextUncountedProp) {
      state.onTriggerIdleNudge = null;
    }
    state.onJumpCountTarget = null;
    super.onRemove();
  }

  void _onStateChanged() {
    final windDownChanged = _wasWindDown != state.windDown;
    _wasWindDown = state.windDown;

    if (windDownChanged) {
      _advanceTimer?.cancel();
      if (!state.windDown) {
        _startPrompt();
      }
      return;
    }

    if (_lastRangeMax != state.numberRangeMax) {
      _lastRangeMax = state.numberRangeMax;
      _targetBag.clear();
      if (_targetCount > state.numberRangeMax) {
        _startPrompt(keepRoundIndex: true);
        return;
      }
    }

    final geometryChanged = _lastLayout != state.countPlayLayout ||
        _lastPropSize != state.propSize ||
        _lastGridGutter != state.gridGutter;
    if (geometryChanged) {
      _lastLayout = state.countPlayLayout;
      _lastPropSize = state.propSize;
      _lastGridGutter = state.gridGutter;
      _relayoutStage();
    }
  }

  void _jumpToPromptFive() {
    _promptInRound = 5;
    _startPrompt(keepRoundIndex: true);
  }

  void _replayPrompt() {
    if (_inputLocked || state.windDown) return;
    final theme = _themes[_themeIndex % _themes.length];
    state.speak(
      "Let's count $_targetCount ${theme.propLabel}!",
      duration: const Duration(milliseconds: 1200),
    );
    state.updateTelemetry(lastEvent: 'Replayed Count Play prompt');
  }

  void _pulseNextUncountedProp() {
    if (_inputLocked || state.windDown) return;
    for (final prop in _props) {
      if (!prop.isCounted) {
        prop.playTapWiggleHint(_dropZone.position);
        state.updateTelemetry(lastEvent: 'Idle nudge pulsed next prop');
        return;
      }
    }
  }

  int _nextTarget() {
    if (_targetBag.isEmpty) {
      for (var n = 1; n <= state.numberRangeMax; n++) {
        _targetBag.add(n);
      }
      _targetBag.shuffle(_random);
      if (_targetBag.length > 1 && _targetBag.last == _lastTarget) {
        final swap = _targetBag.first;
        _targetBag[0] = _targetBag.last;
        _targetBag[_targetBag.length - 1] = swap;
      }
    }
    final picked = _targetBag.removeLast();
    _lastTarget = picked;
    return picked;
  }

  void _startPrompt({int? forcedTarget, bool keepRoundIndex = false}) {
    _advanceTimer?.cancel();
    _inputLocked = false;
    _counted = 0;
    _dropZoneHighlighted = false;
    _targetCount = forcedTarget ?? _nextTarget();
    if (!keepRoundIndex) {
      _themeIndex = (_themeIndex + 1) % _themes.length;
    }

    final theme = _themes[_themeIndex];
    _dropZone.configure(theme.containerKind, highlighted: false);
    _numeralBadge.setCount(0, animate: false);

    for (final prop in _props) {
      prop.removeFromParent();
    }
    _props.clear();

    _layoutDropZoneAndBadge();
    final slots = _computePropSlots(_targetCount);
    for (var i = 0; i < _targetCount; i++) {
      final prop = _CountPropComponent(
        index: i,
        assetFile: theme.propAsset,
        homePosition: slots[i],
        state: state,
      );
      _props.add(prop);
      world.add(prop);
    }

    state.updateTelemetry(
      promptNumberInRound: _promptInRound,
      countedProps: 0,
      targetCount: _targetCount,
      isCelebrationLocked: false,
      lastEvent: 'Prompt $_promptInRound/5 · Count $_targetCount ${theme.propLabel}',
    );

    if (!state.windDown) {
      state.speak(
        "Let's count to $_targetCount!",
        duration: const Duration(milliseconds: 1150),
      );
    }
  }

  void _relayoutStage() {
    _layoutDropZoneAndBadge();
    final slots = _computePropSlots(_targetCount);
    var settledIndex = 0;
    for (var i = 0; i < _props.length; i++) {
      final prop = _props[i];
      prop.updateHomeSlot(slots[i], Vector2.all(state.propSize));
      if (prop.isCounted) {
        prop.position = _dropZone.slotPositionFor(settledIndex++, _targetCount);
      }
    }
  }

  void _layoutDropZoneAndBadge() {
    if (state.countPlayLayout == CountPlayLayout.topToBottom) {
      _dropZone.position = Vector2(595, 736);
      _dropZone.size = Vector2(490, 260);
      _numeralBadge.position = Vector2(975, 736);
    } else {
      _dropZone.position = Vector2(1070, 650);
      _dropZone.size = Vector2(430, 270);
      _numeralBadge.position = Vector2(1070, 340);
    }
  }

  List<Vector2> _computePropSlots(int count) {
    final size = state.propSize;
    final rawGutter = state.gridGutter;

    if (state.countPlayLayout == CountPlayLayout.topToBottom) {
      const centerX = 683.0;
      if (count <= 5) {
        final step = size + rawGutter;
        final totalWidth = (count - 1) * step;
        final startX = centerX - totalWidth / 2;
        return List<Vector2>.generate(count, (i) {
          final norm = count == 1 ? 0.0 : (i / (count - 1)) * 2 - 1;
          final arcOffset = (norm * norm) * 26;
          return Vector2(startX + i * step, 330 + arcOffset);
        });
      }
      final maxGutter = ((1160 - 5 * size) / 4).clamp(10.0, rawGutter);
      final stepX = size + maxGutter;
      final stepY = size + math.min(maxGutter, 34);
      final slots = <Vector2>[];
      const topRowCount = 5;
      final bottomRowCount = count - topRowCount;
      final topStartX = centerX - ((topRowCount - 1) * stepX) / 2;
      for (var i = 0; i < topRowCount; i++) {
        slots.add(Vector2(topStartX + i * stepX, 265));
      }
      final bottomStartX = centerX - ((bottomRowCount - 1) * stepX) / 2;
      for (var i = 0; i < bottomRowCount; i++) {
        slots.add(Vector2(bottomStartX + i * stepX, 265 + stepY));
      }
      return slots;
    }

    // Left-to-right split layout: props stay clearly left of x=810.
    const leftCenterX = 430.0;
    if (count <= 5) {
      final maxGutter = ((720 - count * size) / math.max(1, count - 1))
          .clamp(12.0, rawGutter);
      final step = size + maxGutter;
      final startX = leftCenterX - ((count - 1) * step) / 2;
      return List<Vector2>.generate(count, (i) {
        final norm = count == 1 ? 0.0 : (i / (count - 1)) * 2 - 1;
        final arcOffset = (norm * norm) * 32;
        return Vector2(startX + i * step, 515 + arcOffset);
      });
    }
    final maxGutter = ((740 - 5 * size) / 4).clamp(8.0, rawGutter);
    final stepX = size + maxGutter;
    final stepY = size + math.min(maxGutter + 8, 42);
    final slots = <Vector2>[];
    const topRowCount = 5;
    final bottomRowCount = count - topRowCount;
    final topStartX = leftCenterX - ((topRowCount - 1) * stepX) / 2;
    for (var i = 0; i < topRowCount; i++) {
      slots.add(Vector2(topStartX + i * stepX, 440));
    }
    final bottomStartX = leftCenterX - ((bottomRowCount - 1) * stepX) / 2;
    for (var i = 0; i < bottomRowCount; i++) {
      slots.add(Vector2(bottomStartX + i * stepX, 440 + stepY));
    }
    return slots;
  }

  Rect get dropZoneSnapRect => _dropZone.toRect().inflate(state.snapMargin);

  bool isInsideSnapZone(Vector2 point) {
    return dropZoneSnapRect.contains(Offset(point.x, point.y));
  }

  void setDropZoneHover(bool hovering) {
    if (_dropZoneHighlighted == hovering) return;
    _dropZoneHighlighted = hovering;
    _dropZone.setHighlighted(hovering);
  }

  void _handlePropDropped(_CountPropComponent prop, {required double dragDistance}) {
    setDropZoneHover(false);
    if (_inputLocked || state.windDown) {
      prop.springBack();
      return;
    }

    if (isInsideSnapZone(prop.position)) {
      final slotPos = _dropZone.slotPositionFor(_counted, _targetCount);
      _counted++;
      prop.settleIntoDropZone(slotPos);
      _numeralBadge.setCount(_counted, animate: true);
      _dropZone.playReceiveBounce();
      state.playSfx(SoundCue.dumpTruckLoad, baseVolume: 0.8);
      world.add(
        spawnPrototypeSparkles(
          slotPos,
          quietMode: state.quietMode,
          baseCount: 10,
        ),
      );

      final isComplete = _counted >= _targetCount;
      state.updateTelemetry(
        countedProps: _counted,
        lastEvent: isComplete
            ? 'Counted $_counted/$_targetCount — Celebrating!'
            : 'Snapped prop into Drop Zone ($_counted/$_targetCount)',
      );

      if (isComplete) {
        _celebrateCompletion();
      } else {
        state.speak(
          '$_counted',
          duration: const Duration(milliseconds: 520),
        );
      }
      return;
    }

    // Small accidental wobble (< 14pt) treated as a tap-wiggle hint rather than dull spring-back.
    if (dragDistance < 14) {
      prop.springBack(immediate: true);
      _handleUncountedPropTapped(prop);
      return;
    }

    prop.springBack();
    state.updateTelemetry(
      lastEvent: 'Partial drop outside snap halo — spring-back (${state.springBackMs}ms)',
    );
  }

  void _handleUncountedPropTapped(_CountPropComponent prop) {
    if (_inputLocked || state.windDown) return;
    prop.playTapWiggleHint(_dropZone.position);
    state.updateTelemetry(
      lastEvent: 'Tap-wiggle hint (${state.tapWiggleStrength.label}) toward Drop Zone',
    );
  }

  void _handleCountedPropTapped(_CountPropComponent prop) {
    if (_inputLocked || state.windDown) return;
    prop.playCountedBounce();
    state.playSfx(SoundCue.trafficConeBeep, baseVolume: 0.45);
    state.updateTelemetry(
      lastEvent: 'Already-counted prop soft bounce (no increment)',
    );
  }

  void _celebrateCompletion() {
    _inputLocked = true;
    final isFinale = _promptInRound >= 5;
    state.updateTelemetry(isCelebrationLocked: true);
    state.playSfx(SoundCue.windDownChime, baseVolume: 0.9);
    _dropZone.playCelebrationHop();
    world.add(
      spawnPrototypeSparkles(
        _dropZone.position,
        quietMode: state.quietMode,
        baseCount: 24,
      ),
    );
    if (isFinale) {
      world.add(spawnPrototypeRoundFinaleShower(quietMode: state.quietMode));
    }

    final affirmation = isFinale
        ? '$_targetCount! Awesome counting! Round finale!'
        : '$_targetCount! Great counting!';
    state.speak(
      affirmation,
      duration: Duration(milliseconds: isFinale ? 1750 : 1250),
      onComplete: () {
        if (state.windDown) return;
        _advanceTimer?.cancel();
        _advanceTimer = async.Timer(
          Duration(milliseconds: state.postVoiceDelayMs),
          () {
            if (state.windDown) return;
            _promptInRound = isFinale ? 1 : _promptInRound + 1;
            _startPrompt();
          },
        );
      },
    );
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (!state.windDown) return;
    state.playSfx(SoundCue.windDownYawn, baseVolume: 0.7);
    world.add(spawnPrototypeSleepyZzz(event.canvasPosition));
    state.updateTelemetry(lastEvent: 'Sleepy Wind-Down tap (Zzz + yawn)');
  }
}

enum _ContainerKind { dumpTruck, wovenBasket, toyCrate }

class _CountTheme {
  const _CountTheme({
    required this.propAsset,
    required this.propLabel,
    required this.containerKind,
  });

  final String propAsset;
  final String propLabel;
  final _ContainerKind containerKind;
}

class _DropZoneComponent extends PositionComponent
    with HasGameReference<CountPlayPrototypeGame> {
  _DropZoneComponent({required this.state}) : super(anchor: Anchor.center);

  final PrototypeState state;
  _ContainerKind _kind = _ContainerKind.dumpTruck;
  bool _highlighted = false;
  Sprite? _dumpTruckSprite;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final image = await game.images.load('dump_truck.png');
    if (!isRemoved) {
      _dumpTruckSprite = Sprite(image);
    }
  }

  void configure(_ContainerKind kind, {required bool highlighted}) {
    _kind = kind;
    _highlighted = highlighted;
  }

  void setHighlighted(bool value) {
    _highlighted = value;
  }

  Vector2 slotPositionFor(int settledIndex, int totalCount) {
    final columns = totalCount <= 5 ? math.max(1, totalCount) : 5;
    final row = settledIndex ~/ columns;
    final col = settledIndex % columns;
    final innerWidth = size.x * 0.68;
    final stepX = columns == 1 ? 0.0 : innerWidth / (columns - 1);
    final startX = position.x - innerWidth / 2;
    final x = columns == 1 ? position.x : startX + col * stepX;
    final y = totalCount <= 5
        ? position.y - 16
        : position.y - 44 + row * 56;
    return Vector2(x, y);
  }

  void playReceiveBounce() {
    for (final effect in children.whereType<ScaleEffect>().toList()) {
      effect.removeFromParent();
    }
    scale = Vector2.all(1);
    add(
      ScaleEffect.to(
        Vector2(1.06, 0.94),
        EffectController(duration: 0.11, reverseDuration: 0.14),
      ),
    );
  }

  void playCelebrationHop() {
    for (final effect in children.whereType<ScaleEffect>().toList()) {
      effect.removeFromParent();
    }
    scale = Vector2.all(1);
    add(
      ScaleEffect.to(
        Vector2(1.10, 1.10),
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
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    final sleeping = state.windDown;

    // Debug magnetic snap halo.
    if (state.showDebugGuides) {
      final inflated = rect.inflate(state.snapMargin);
      drawDashedRRect(
        canvas,
        RRect.fromRectAndRadius(inflated, const Radius.circular(44)),
        Paint()
          ..color = const Color(0xFFF59E0B).withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    // Active hover magnetic anticipation glow.
    if (_highlighted && !sleeping) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(16),
          const Radius.circular(44),
        ),
        Paint()..color = const Color(0xFFFFD54F).withValues(alpha: 0.34),
      );
    }

    // Soft ground shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x / 2, size.y - 8),
        width: size.x * 0.86,
        height: 28,
      ),
      Paint()..color = const Color(0x22000000),
    );

    if (_kind == _ContainerKind.dumpTruck && _dumpTruckSprite != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(34)),
        Paint()
          ..color = sleeping
              ? const Color(0xFF1F2E40)
              : const Color(0xFFFFF0D4),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(34)),
        Paint()
          ..color = _highlighted
              ? const Color(0xFFF59E0B)
              : const Color(0xFFE0B46C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _highlighted ? 7 : 5,
      );
      _dumpTruckSprite!.render(
        canvas,
        position: Vector2(size.x - 148, size.y - 122),
        size: Vector2(138, 114),
        overridePaint: Paint()
          ..colorFilter = ColorFilter.mode(
            sleeping ? const Color(0xFF5D6D7E) : const Color(0x44FFFFFF),
            sleeping ? BlendMode.modulate : BlendMode.dstOver,
          ),
      );
      return;
    }

    final fillColor = switch (_kind) {
      _ContainerKind.wovenBasket =>
        sleeping ? const Color(0xFF3E352B) : const Color(0xFFE8C18B),
      _ContainerKind.toyCrate =>
        sleeping ? const Color(0xFF2F3E46) : const Color(0xFFD6A87C),
      _ContainerKind.dumpTruck =>
        sleeping ? const Color(0xFF37474F) : const Color(0xFFFFE082),
    };
    final rimColor = _highlighted
        ? const Color(0xFFF59E0B)
        : (sleeping ? const Color(0xFF607D8B) : const Color(0xFFB37B44));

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

    // Subtle open-top inner rim cue.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(24, 34, size.x - 48, 30),
        const Radius.circular(16),
      ),
      Paint()..color = const Color(0x20000000),
    );
  }
}

class _LiveNumeralBadge extends PositionComponent {
  _LiveNumeralBadge({required this.state})
      : super(size: Vector2(190, 190), anchor: Anchor.center, priority: 15);

  final PrototypeState state;
  int _count = 0;

  void setCount(int value, {required bool animate}) {
    _count = value;
    if (!animate) return;
    for (final effect in children.whereType<ScaleEffect>().toList()) {
      effect.removeFromParent();
    }
    scale = Vector2.all(1);
    add(
      ScaleEffect.to(
        Vector2(1.18, 1.18),
        EffectController(duration: 0.12, reverseDuration: 0.16),
      ),
    );
  }

  @override
  void render(Canvas canvas) {
    final sleeping = state.windDown;
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(42));

    canvas.drawRRect(
      rrect.shift(const Offset(0, 8)),
      Paint()..color = const Color(0x1C000000),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = sleeping ? const Color(0xFF1E2D3D) : const Color(0xFFFFFDF7),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = sleeping ? const Color(0xFF455A64) : const Color(0xFFE7D3B1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );

    final label = _count == 0 ? '·' : '$_count';
    final fontSize = _count >= 10 ? 116.0 : 134.0;
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          color: _count == 0
              ? const Color(0xFFCBD5E1)
              : (sleeping ? const Color(0xFF90A4AE) : const Color(0xFF1E293B)),
          height: 1.0,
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

class _CountPropComponent extends PositionComponent
    with DragCallbacks, TapCallbacks, HasGameReference<CountPlayPrototypeGame> {
  _CountPropComponent({
    required this.index,
    required this.assetFile,
    required Vector2 homePosition,
    required this.state,
  })  : _homePosition = homePosition.clone(),
        super(
          position: homePosition.clone(),
          size: Vector2.all(state.propSize),
          anchor: Anchor.center,
          priority: 20,
        );

  final int index;
  final String assetFile;
  final PrototypeState state;

  Vector2 _homePosition;
  Sprite? _sprite;
  bool isCounted = false;
  int? _activePointerId;
  double _dragDistance = 0;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final image = await game.images.load(assetFile);
    if (!isRemoved) {
      _sprite = Sprite(image);
    }
  }

  void updateHomeSlot(Vector2 nextHome, Vector2 nextSize) {
    _homePosition = nextHome.clone();
    size = nextSize.clone();
    if (!isCounted && _activePointerId == null) {
      position = nextHome.clone();
    }
  }

  @override
  bool containsLocalPoint(Vector2 point) {
    final pad = state.hitboxPadding;
    return point.x >= -pad &&
        point.x <= size.x + pad &&
        point.y >= -pad &&
        point.y <= size.y + pad;
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    if (isCounted || state.windDown) return;
    _activePointerId ??= event.pointerId;
    if (_activePointerId != event.pointerId) return;
    _dragDistance = 0;
    _clearMovementEffects();
    priority = 40;
    scale = Vector2.all(1.10);
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    if (_activePointerId != event.pointerId || isCounted) return;
    final delta = event.localDelta;
    _dragDistance += delta.length;
    position.add(delta);
    position.x = position.x.clamp(size.x / 2, prototypeViewport.width - size.x / 2);
    position.y = position.y.clamp(120, prototypeViewport.height - size.y / 2);
    game.setDropZoneHover(game.isInsideSnapZone(position));
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    if (_activePointerId != event.pointerId) return;
    _activePointerId = null;
    priority = 20;
    scale = Vector2.all(1.0);
    game._handlePropDropped(this, dragDistance: _dragDistance);
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    if (_activePointerId != event.pointerId) return;
    _activePointerId = null;
    priority = 20;
    scale = Vector2.all(1.0);
    game.setDropZoneHover(false);
    springBack();
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (_activePointerId != null || state.windDown) return;
    if (isCounted) {
      game._handleCountedPropTapped(this);
    } else {
      game._handleUncountedPropTapped(this);
    }
  }

  void settleIntoDropZone(Vector2 slotPos) {
    isCounted = true;
    priority = 12 + index;
    _clearMovementEffects();
    add(
      MoveEffect.to(
        slotPos,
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

  void springBack({bool immediate = false}) {
    _clearMovementEffects();
    if (immediate) {
      position = _homePosition.clone();
      return;
    }
    add(
      MoveEffect.to(
        _homePosition.clone(),
        EffectController(
          duration: state.springBackMs / 1000.0,
          curve: Curves.easeOutBack,
        ),
      ),
    );
  }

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
    final strength = state.tapWiggleStrength;
    add(
      MoveByEffect(
        dir * strength.hopDistance,
        EffectController(
          duration: 0.16,
          reverseDuration: 0.20,
          curve: Curves.easeOutCubic,
        ),
      ),
    );
    add(
      RotateEffect.to(
        dir.x >= 0 ? strength.tiltRadians : -strength.tiltRadians,
        EffectController(
          duration: 0.14,
          reverseDuration: 0.18,
          curve: Curves.easeInOut,
        ),
      ),
    );
  }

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
    final sleeping = state.windDown;

    if (state.showDebugGuides && !isCounted) {
      final pad = state.hitboxPadding;
      drawDashedRRect(
        canvas,
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-pad, -pad, size.x + pad * 2, size.y + pad * 2),
          const Radius.circular(24),
        ),
        Paint()
          ..color = const Color(0xFF0284C7).withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    // Soft lift shadow while dragging.
    if (_activePointerId != null) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.x / 2, size.y + 12),
          width: size.x * 0.72,
          height: 22,
        ),
        Paint()..color = const Color(0x28000000),
      );
    }

    final sprite = _sprite;
    if (sprite != null) {
      final paint = sleeping
          ? (Paint()
            ..colorFilter = const ColorFilter.mode(
              Color(0xFF7B8CA8),
              BlendMode.modulate,
            ))
          : Paint();
      sprite.render(
        canvas,
        position: Vector2.zero(),
        size: size,
        overridePaint: paint,
      );
      return;
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(8, 8, size.x - 16, size.y - 16),
        const Radius.circular(22),
      ),
      Paint()..color = const Color(0xFFFFB74D),
    );
  }
}
