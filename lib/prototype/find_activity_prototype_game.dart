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

/// THROWAWAY FLAME PROTOTYPE (Ticket 11): Letter Find & Number Find 3-tile pacing test.
class FindActivityPrototypeGame extends FlameGame with TapCallbacks {
  FindActivityPrototypeGame({
    required this.state,
    required this.isNumberMode,
  }) : super(
          camera: CameraComponent.withFixedResolution(
            width: prototypeViewport.width,
            height: prototypeViewport.height,
            viewfinder: Viewfinder()..anchor = Anchor.topLeft,
          ),
        );

  final PrototypeState state;
  final bool isNumberMode;

  static const Color _letterBackdrop = Color(0xFFEEF7F2);
  static const Color _numberBackdrop = Color(0xFFEEF4FB);

  static const Map<String, ({String sound, String word, String emoji, String? sprite})>
      _letterCatalog = {
    'A': (sound: '/æ/', word: 'Apple', emoji: '🍎', sprite: null),
    'B': (sound: '/b/', word: 'Bus', emoji: '🚌', sprite: null),
    'C': (sound: '/k/', word: 'Cat', emoji: '🐱', sprite: 'tabby_cat.png'),
    'D': (sound: '/d/', word: 'Duck', emoji: '🦆', sprite: null),
    'E': (sound: '/ɛ/', word: 'Egg', emoji: '🥚', sprite: null),
    'F': (sound: '/f/', word: 'Fire truck', emoji: '🚒', sprite: 'fire_truck.png'),
    'G': (sound: '/g/', word: 'Goat', emoji: '🐐', sprite: null),
    'H': (sound: '/h/', word: 'Hat', emoji: '🎩', sprite: null),
    'I': (sound: '/ɪ/', word: 'Igloo', emoji: '🏠', sprite: null),
    'J': (sound: '/dʒ/', word: 'Jet', emoji: '✈️', sprite: null),
    'K': (sound: '/k/', word: 'Kite', emoji: '🪁', sprite: null),
    'L': (sound: '/l/', word: 'Lion', emoji: '🦁', sprite: null),
    'M': (sound: '/m/', word: 'Moon', emoji: '🌙', sprite: null),
    'N': (sound: '/n/', word: 'Nest', emoji: '🪺', sprite: null),
    'O': (sound: '/ɑ/', word: 'Octopus', emoji: '🐙', sprite: null),
    'P': (sound: '/p/', word: 'Pig', emoji: '🐷', sprite: null),
    'Q': (sound: '/kw/', word: 'Queen', emoji: '👑', sprite: null),
    'R': (sound: '/r/', word: 'Rocket', emoji: '🚀', sprite: null),
    'S': (sound: '/s/', word: 'Sun', emoji: '☀️', sprite: null),
    'T': (sound: '/t/', word: 'Turtle', emoji: '🐢', sprite: null),
    'U': (sound: '/ʌ/', word: 'Umbrella', emoji: '☂️', sprite: null),
    'V': (sound: '/v/', word: 'Van', emoji: '🚐', sprite: null),
    'W': (sound: '/w/', word: 'Wagon', emoji: '🛒', sprite: null),
    'X': (sound: '/ks/', word: 'Fox', emoji: '🦊', sprite: null),
    'Y': (sound: '/j/', word: 'Yo-yo', emoji: '🪀', sprite: null),
    'Z': (sound: '/z/', word: 'Zebra', emoji: '🦓', sprite: null),
  };

  static const Set<String> _mirrorForbiddenPairs = {
    'B|D',
    'D|B',
    'P|Q',
    'Q|P',
    'M|W',
    'W|M',
    '6|9',
    '9|6',
  };

  final math.Random _random = math.Random();
  final List<String> _bag = <String>[];
  String _lastTarget = '';

  final List<_ChoiceTileComponent> _tiles = <_ChoiceTileComponent>[];
  _AnchorRevealComponent? _anchorReveal;

  String _targetKey = 'B';
  int _promptInRound = 1;
  int _missCount = 0;
  bool _inputLocked = false;
  DateTime _lastTapAt = DateTime.fromMillisecondsSinceEpoch(0);
  double _idleSeconds = 0;
  int _idleNudgeStage = 0; // 0: none, 1: spoken repeat sent, 2: visual pulse sent

  bool _wasWindDown = false;
  int _lastRangeMax = 10;
  double _lastTileSize = 260;
  double _lastTileGutter = 64;
  async.Timer? _advanceTimer;

  @override
  Color backgroundColor() => state.windDown
      ? prototypeNightSkyColor
      : (isNumberMode ? _numberBackdrop : _letterBackdrop);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _wasWindDown = state.windDown;
    _lastRangeMax = state.numberRangeMax;
    _lastTileSize = state.tileSize;
    _lastTileGutter = state.tileGutter;

    world.add(PrototypeNightSkyComponent(isVisible: () => state.windDown));

    state.addListener(_onStateChanged);
    state.onReplayPrompt = _replayPrompt;
    state.onJumpToPromptFive = _jumpToPromptFive;
    state.onTriggerIdleNudge = _triggerIdleNudgeNow;
    state.onJumpCountTarget = null;

    state.playSfx(SoundCue.fireStationEntry, baseVolume: 0.65);
    // Start with 'C' (real tabby_cat.png sprite!) or '4' so first prompt is vivid.
    _startPrompt(forcedTarget: isNumberMode ? '4' : 'C');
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
    if (state.onTriggerIdleNudge == _triggerIdleNudgeNow) {
      state.onTriggerIdleNudge = null;
    }
    super.onRemove();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_inputLocked || state.windDown || state.isSpeaking) return;
    _idleSeconds += dt;
    if (_idleNudgeStage == 0 && _idleSeconds >= 7.0) {
      _idleNudgeStage = 1;
      _idleSeconds = 0;
      if (state.quietMode) {
        _pulseTargetTile();
        state.updateTelemetry(
          lastEvent: 'Idle nudge (Quiet Mode: visual pulse only)',
        );
      } else {
        state.speak(
          'Find $_targetKey!',
          duration: const Duration(milliseconds: 900),
        );
        state.updateTelemetry(lastEvent: 'Idle nudge #1 (~7s): calm repeat');
      }
    } else if (_idleNudgeStage == 1 && _idleSeconds >= 7.0) {
      _idleNudgeStage = 2;
      _pulseTargetTile();
      state.updateTelemetry(
        lastEvent: 'Idle nudge #2 (+7s): subtle visual pulse, then quiet',
      );
    }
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

    if (isNumberMode && _lastRangeMax != state.numberRangeMax) {
      _lastRangeMax = state.numberRangeMax;
      _bag.clear();
      final currentNumeric = int.tryParse(_targetKey) ?? 1;
      if (currentNumeric > state.numberRangeMax) {
        _startPrompt(keepRoundIndex: true);
        return;
      }
    }

    if (_lastTileSize != state.tileSize || _lastTileGutter != state.tileGutter) {
      _lastTileSize = state.tileSize;
      _lastTileGutter = state.tileGutter;
      _layoutTiles();
    }
  }

  void _jumpToPromptFive() {
    _promptInRound = 5;
    _startPrompt(keepRoundIndex: true);
  }

  void _replayPrompt() {
    if (_inputLocked || state.windDown) return;
    _idleSeconds = 0;
    state.speak(
      'Find $_targetKey!',
      duration: const Duration(milliseconds: 900),
    );
    state.updateTelemetry(lastEvent: 'Speaker button replayed "Find $_targetKey!"');
  }

  void _triggerIdleNudgeNow() {
    if (_inputLocked || state.windDown) return;
    if (_idleNudgeStage == 0) {
      _idleNudgeStage = 1;
      _idleSeconds = 0;
      if (state.quietMode) {
        _pulseTargetTile();
        state.updateTelemetry(lastEvent: 'Previewed Quiet Mode visual idle pulse');
      } else {
        state.speak(
          'Find $_targetKey!',
          duration: const Duration(milliseconds: 900),
        );
        state.updateTelemetry(lastEvent: 'Previewed Idle Nudge #1 (spoken repeat)');
      }
    } else {
      _idleNudgeStage = 2;
      _pulseTargetTile();
      state.updateTelemetry(lastEvent: 'Previewed Idle Nudge #2 (target pulse)');
    }
  }

  void _pulseTargetTile() {
    for (final tile in _tiles) {
      if (tile.canonicalKey == _targetKey) {
        tile.playSubtlePulse();
        break;
      }
    }
  }

  List<String> _activePool() {
    if (isNumberMode) {
      return List<String>.generate(state.numberRangeMax, (i) => '${i + 1}');
    }
    return _letterCatalog.keys.toList();
  }

  String _nextTarget() {
    final pool = _activePool();
    if (_bag.isEmpty) {
      _bag.addAll(pool);
      _bag.shuffle(_random);
      if (_bag.length > 1 && _bag.last == _lastTarget) {
        final swap = _bag.first;
        _bag[0] = _bag.last;
        _bag[_bag.length - 1] = swap;
      }
    }
    final next = _bag.removeLast();
    _lastTarget = next;
    return next;
  }

  List<String> _buildThreeChoices(String target) {
    final candidates = _activePool().where((item) {
      if (item == target) return false;
      if (_mirrorForbiddenPairs.contains('$target|$item')) return false;
      return true;
    }).toList()
      ..shuffle(_random);

    final chosen = <String>[target];
    for (final candidate in candidates) {
      final collidesWithChosen = chosen.any(
        (existing) => _mirrorForbiddenPairs.contains('$existing|$candidate'),
      );
      if (collidesWithChosen) continue;
      chosen.add(candidate);
      if (chosen.length == 3) break;
    }
    chosen.shuffle(_random);
    return chosen;
  }

  void _startPrompt({String? forcedTarget, bool keepRoundIndex = false}) {
    _advanceTimer?.cancel();
    _anchorReveal?.removeFromParent();
    _anchorReveal = null;

    _inputLocked = false;
    _missCount = 0;
    _idleSeconds = 0;
    _idleNudgeStage = 0;
    _targetKey = forcedTarget ?? _nextTarget();

    final choices = _buildThreeChoices(_targetKey);
    for (final tile in _tiles) {
      tile.removeFromParent();
    }
    _tiles.clear();

    for (var i = 0; i < choices.length; i++) {
      final tile = _ChoiceTileComponent(
        canonicalKey: choices[i],
        isTarget: choices[i] == _targetKey,
        isNumberMode: isNumberMode,
        state: state,
      );
      _tiles.add(tile);
      world.add(tile);
    }
    _layoutTiles();

    state.updateTelemetry(
      promptNumberInRound: _promptInRound,
      missCount: 0,
      isCelebrationLocked: false,
      lastEvent: 'Prompt $_promptInRound/5 · Find $_targetKey',
    );

    if (!state.windDown) {
      state.speak(
        'Find $_targetKey!',
        duration: const Duration(milliseconds: 900),
      );
    }
  }

  void _layoutTiles() {
    if (_tiles.isEmpty) return;
    final tileSize = state.tileSize;
    final gutter = state.tileGutter;
    final step = tileSize + gutter;
    const centerX = 683.0;
    const centerY = 555.0;
    final startX = centerX - step;
    for (var i = 0; i < _tiles.length; i++) {
      _tiles[i].updateGeometry(
        Vector2(startX + i * step, centerY),
        Vector2.all(tileSize),
      );
    }
  }

  void _handleTileTapped(_ChoiceTileComponent tile) {
    if (_inputLocked || state.windDown) return;
    final now = DateTime.now();
    if (now.difference(_lastTapAt).inMilliseconds < state.bounceDebounceMs) {
      state.updateTelemetry(
        lastEvent: 'Debounced micro-tap (<${state.bounceDebounceMs}ms)',
      );
      return;
    }
    _lastTapAt = now;
    _idleSeconds = 0;

    if (tile.isTarget) {
      _celebrateSuccess(tile);
      return;
    }

    _missCount++;
    tile.playMissWobble();
    state.playSfx(SoundCue.blockKnock, baseVolume: 0.55);

    if (_missCount == 2) {
      for (final item in _tiles) {
        if (item.isTarget) item.setWarmGlow(true);
      }
    } else if (_missCount >= 3) {
      for (final item in _tiles) {
        if (item.isTarget) {
          item.setWarmGlow(true);
        } else {
          item.setDimmed(true);
        }
      }
    }

    final cueSummary = switch (_missCount) {
      1 => 'Miss 1: soft plunk + wobble + repeat',
      2 => 'Miss 2: warm golden glow on target "$_targetKey"',
      _ => 'Miss $_missCount: dimmed distractors + target glow',
    };
    state.updateTelemetry(missCount: _missCount, lastEvent: cueSummary);
    state.speak(
      'Find $_targetKey!',
      duration: const Duration(milliseconds: 850),
    );
  }

  void _celebrateSuccess(_ChoiceTileComponent targetTile) {
    _inputLocked = true;
    final isFinale = _promptInRound >= 5;
    targetTile.setWarmGlow(true);
    targetTile.playSuccessBounce();
    state.updateTelemetry(
      isCelebrationLocked: true,
      lastEvent: isFinale
          ? 'Correct "$_targetKey"! Prompt 5/5 star shower finale!'
          : 'Correct "$_targetKey"! Auto-advance in +${state.postVoiceDelayMs}ms post-voice',
    );
    state.playSfx(SoundCue.windDownChime, baseVolume: 0.9);
    world.add(
      spawnPrototypeSparkles(
        targetTile.position,
        quietMode: state.quietMode,
        baseCount: 24,
      ),
    );
    if (isFinale) {
      world.add(spawnPrototypeRoundFinaleShower(quietMode: state.quietMode));
    }

    late final String spokenLine;
    late final Duration voiceDuration;
    if (isNumberMode) {
      spokenLine = 'Yes! $_targetKey!';
      voiceDuration = const Duration(milliseconds: 1150);
    } else {
      final entry = _letterCatalog[_targetKey]!;
      spokenLine = '$_targetKey! $_targetKey says ${entry.sound} — ${entry.word}!';
      voiceDuration = Duration(milliseconds: isFinale ? 2350 : 2050);
      final reveal = _AnchorRevealComponent(
        letter: _targetKey,
        word: entry.word,
        emoji: entry.emoji,
        spriteAsset: entry.sprite,
        position: Vector2(targetTile.position.x, targetTile.position.y - state.tileSize / 2 - 96),
      );
      _anchorReveal = reveal;
      world.add(reveal);
    }

    state.speak(
      spokenLine,
      duration: voiceDuration,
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

class _ChoiceTileComponent extends PositionComponent
    with TapCallbacks, HasGameReference<FindActivityPrototypeGame> {
  _ChoiceTileComponent({
    required this.canonicalKey,
    required this.isTarget,
    required this.isNumberMode,
    required this.state,
  }) : super(anchor: Anchor.center, priority: 20);

  final String canonicalKey;
  final bool isTarget;
  final bool isNumberMode;
  final PrototypeState state;

  Vector2 _homePosition = Vector2.zero();
  bool _warmGlow = false;
  bool _dimmed = false;
  double _elapsed = 0;

  void updateGeometry(Vector2 nextPos, Vector2 nextSize) {
    _homePosition = nextPos.clone();
    position = nextPos.clone();
    size = nextSize.clone();
  }

  void setWarmGlow(bool value) {
    _warmGlow = value;
  }

  void setDimmed(bool value) {
    _dimmed = value;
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
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  @override
  void onTapUp(TapUpEvent event) {
    game._handleTileTapped(this);
  }

  void playMissWobble() {
    for (final effect in children.whereType<MoveEffect>().toList()) {
      effect.removeFromParent();
    }
    for (final effect in children.whereType<RotateEffect>().toList()) {
      effect.removeFromParent();
    }
    position = _homePosition.clone();
    angle = 0;
    add(
      MoveByEffect(
        Vector2(16, 0),
        EffectController(
          duration: 0.08,
          reverseDuration: 0.08,
          repeatCount: 2,
          alternate: true,
        ),
      ),
    );
    add(
      RotateEffect.to(
        0.06,
        EffectController(
          duration: 0.08,
          reverseDuration: 0.08,
          repeatCount: 2,
          alternate: true,
        ),
      ),
    );
  }

  void playSuccessBounce() {
    for (final effect in children.whereType<ScaleEffect>().toList()) {
      effect.removeFromParent();
    }
    scale = Vector2.all(1);
    add(
      ScaleEffect.to(
        Vector2(1.12, 1.12),
        EffectController(
          duration: 0.16,
          reverseDuration: 0.22,
          curve: Curves.easeOutBack,
        ),
      ),
    );
  }

  void playSubtlePulse() {
    for (final effect in children.whereType<ScaleEffect>().toList()) {
      effect.removeFromParent();
    }
    scale = Vector2.all(1);
    add(
      ScaleEffect.to(
        Vector2(1.08, 1.08),
        EffectController(
          duration: 0.24,
          reverseDuration: 0.26,
          repeatCount: 2,
        ),
      ),
    );
  }

  String _displayGlyph() {
    if (isNumberMode) return canonicalKey;
    return switch (state.letterCase) {
      PrototypeLetterCase.uppercase => canonicalKey.toUpperCase(),
      PrototypeLetterCase.lowercase => canonicalKey.toLowerCase(),
      PrototypeLetterCase.pairs =>
        '${canonicalKey.toUpperCase()}${canonicalKey.toLowerCase()}',
    };
  }

  @override
  void render(Canvas canvas) {
    final sleeping = state.windDown;
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(36));

    if (state.showDebugGuides) {
      final pad = state.hitboxPadding;
      drawDashedRRect(
        canvas,
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-pad, -pad, size.x + pad * 2, size.y + pad * 2),
          const Radius.circular(42),
        ),
        Paint()
          ..color = const Color(0xFF0284C7).withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    final opacity = _dimmed && !sleeping ? 0.36 : 1.0;
    if (opacity < 1.0) {
      canvas.saveLayer(rect.inflate(36), Paint()..color = Color.fromRGBO(255, 255, 255, opacity));
    }

    if (_warmGlow && !sleeping) {
      final pulse = 0.5 + 0.5 * math.sin(_elapsed * 5.2);
      final haloInflate = 14.0 + pulse * 12.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(haloInflate),
          const Radius.circular(48),
        ),
        Paint()
          ..color = const Color(0xFFF59E0B).withValues(alpha: 0.22 + pulse * 0.20),
      );
    }

    // Soft bottom shadow.
    canvas.drawRRect(
      rrect.shift(const Offset(0, 10)),
      Paint()..color = const Color(0x1E000000),
    );

    // Uniform warm ivory tile face (Ticket 12).
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = sleeping ? const Color(0xFF1D2C3C) : const Color(0xFFFFFDF7),
    );

    final borderColor = _warmGlow && !sleeping
        ? const Color(0xFFF59E0B)
        : (sleeping
            ? const Color(0xFF3E5266)
            : (isNumberMode ? const Color(0xFFBDD4EE) : const Color(0xFFB7D9C8)));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = _warmGlow && !sleeping ? 8 : 6,
    );

    final glyph = _displayGlyph();
    final scaleFactor = size.x / 260.0;
    final baseFontSize = switch (glyph.length) {
      1 => 144.0,
      2 => isNumberMode ? 124.0 : 112.0,
      _ => 104.0,
    };

    final painter = TextPainter(
      text: TextSpan(
        text: glyph,
        style: TextStyle(
          fontSize: baseFontSize * scaleFactor,
          fontWeight: FontWeight.w800,
          color: sleeping ? const Color(0xFF7D93A8) : const Color(0xFF1E293B),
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

    if (opacity < 1.0) {
      canvas.restore();
    }
  }
}

class _AnchorRevealComponent extends PositionComponent
    with HasGameReference<FindActivityPrototypeGame> {
  _AnchorRevealComponent({
    required this.letter,
    required this.word,
    required this.emoji,
    required this.spriteAsset,
    required Vector2 position,
  }) : super(
          position: position,
          size: Vector2(270, 128),
          anchor: Anchor.center,
          priority: 45,
        );

  final String letter;
  final String word;
  final String emoji;
  final String? spriteAsset;
  Sprite? _sprite;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    scale = Vector2.all(0.4);
    add(
      ScaleEffect.to(
        Vector2.all(1.0),
        EffectController(duration: 0.24, curve: Curves.easeOutBack),
      ),
    );
    if (spriteAsset != null) {
      final image = await game.images.load(spriteAsset!);
      if (!isRemoved) {
        _sprite = Sprite(image);
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(32));

    canvas.drawRRect(
      rrect.shift(const Offset(0, 6)),
      Paint()..color = const Color(0x22000000),
    );
    canvas.drawRRect(rrect, Paint()..color = const Color(0xFFFFFDF7));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = const Color(0xFFF59E0B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );

    if (_sprite != null) {
      _sprite!.render(
        canvas,
        position: Vector2(18, 16),
        size: Vector2(96, 96),
      );
    } else {
      final emojiPainter = TextPainter(
        text: TextSpan(
          text: emoji,
          style: const TextStyle(fontSize: 64),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      emojiPainter.paint(
        canvas,
        Offset(28, (size.y - emojiPainter.height) / 2),
      );
    }

    final wordPainter = TextPainter(
      text: TextSpan(
        text: word,
        style: const TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          color: Color(0xFF1E293B),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.x - 134);

    wordPainter.paint(
      canvas,
      Offset(122, (size.y - wordPainter.height) / 2),
    );
  }
}
