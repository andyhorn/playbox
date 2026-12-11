import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' hide TextStyle;

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart' show TextStyle;
import 'package:playbox/activities/activity_assets.dart';
import 'package:playbox/activities/activity_typography.dart';
import 'package:playbox/controllers/find_activity_controller.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/playbox_activity_game.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart';

/// Shared `1366×1024` Flame stage for **Letter Find** and **Number Find** Activities.
///
/// Renders 3 oversized ivory **Choice Tiles** (`260px`, `64px` gutter, `30px`
/// [PaddedHitbox]) in a centered row, progressive miss wobble/glow/dimming,
/// golden sparkles + revealed anchor PNG card on success, and 5-prompt star
/// shower finales, while inheriting Wind-Down sky/sleep from [PlayboxActivityGame].
class FindActivityGame extends PlayboxActivityGame {
  /// Creates a Find Activity Flame stage bound to [controller].
  FindActivityGame({
    required super.activity,
    required super.parentSettings,
    required super.audio,
    required this.controller,
    math.Random? random,
  })  : _random = random ?? math.Random(),
        super(renderDefaultSmokeStage: false);

  /// Prototype-locked Choice Tile square edge length in virtual units.
  static const double choiceTileSize = 260.0;

  /// Prototype-locked horizontal gutter between adjacent Choice Tiles.
  static const double choiceTileGutter = 64.0;

  /// Vertical center of the 3-tile row in `1366×1024` virtual coordinates.
  static const double choiceRowCenterY = 560.0;

  /// Pure-Dart controller driving prompts, misses, pacing, and Wind-Down.
  final FindActivityController controller;

  final math.Random _random;
  final List<FindChoiceTileComponent> _tiles = <FindChoiceTileComponent>[];
  AnchorRevealComponent? _anchorReveal;
  StreamSubscription<FindActivityEffect>? _effectSub;
  List<String> _syncedChoiceKeys = const <String>[];
  String _syncedTargetKey = '';

  @override
  bool get isSleeping => controller.isSleeping;

  /// Currently mounted Choice Tile components in left-to-right display order.
  List<FindChoiceTileComponent> get choiceTiles => List.unmodifiable(_tiles);

  /// Currently displayed Letter Find anchor reveal card, or `null`.
  AnchorRevealComponent? get anchorReveal => _anchorReveal;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    controller.addListener(_syncFromController);
    _effectSub = controller.effects.listen(_handleEffect);
    _syncFromController();
  }

  @override
  void onRemove() {
    controller.removeListener(_syncFromController);
    unawaited(_effectSub?.cancel());
    _effectSub = null;
    super.onRemove();
  }

  @override
  void update(double dt) {
    controller.tick(dt);
    super.update(dt);
  }

  @override
  void onAwakeTap(Offset virtualPoint) {
    final point = Vector2(virtualPoint.dx, virtualPoint.dy);
    for (final tile in _tiles) {
      if (tile.containsPoint(point)) {
        controller.tapTile(tile.tileKey);
        return;
      }
    }
  }

  void _syncFromController() {
    final choices = controller.choices;
    final nextKeys = [for (final c in choices) c.key];
    final choicesChanged = _syncedTargetKey != controller.targetKey ||
        !_listEquals(_syncedChoiceKeys, nextKeys);

    if (choicesChanged) {
      for (final tile in _tiles) {
        tile.removeFromParent();
      }
      _tiles.clear();
      _clearAnchorReveal();

      const step = choiceTileSize + choiceTileGutter;
      final startX = activity.virtualWidth / 2 - step;
      for (var i = 0; i < choices.length; i++) {
        final choice = choices[i];
        final tile = FindChoiceTileComponent(
          tileKey: choice.key,
          displayLabel: choice.displayLabel,
          isTarget: choice.isTarget,
          isNumberMode: controller.mode == FindActivityMode.numbers,
          borderColor: activity.primaryColor,
          nightness: () => nightness,
          position: Vector2(startX + i * step, choiceRowCenterY),
          tileSize: choiceTileSize,
        );
        _tiles.add(tile);
        world.add(tile);
      }
      _syncedChoiceKeys = nextKeys;
      _syncedTargetKey = controller.targetKey;
    }

    final isCelebrating = controller.phase == FindActivityPhase.celebrating;
    final isPrompting = controller.phase == FindActivityPhase.prompting;
    final spotlight = controller.spotlightLevel;

    for (var i = 0; i < _tiles.length && i < choices.length; i++) {
      final tile = _tiles[i];
      final choice = choices[i];
      tile.displayLabel = choice.displayLabel;
      tile.isGlowing = choice.isTarget && (isCelebrating || spotlight >= 1);
      tile.isDimmed = !choice.isTarget && isPrompting && spotlight >= 2;
    }

    if (controller.revealedAnchor == null && _anchorReveal != null) {
      _clearAnchorReveal();
    }
  }

  void _handleEffect(FindActivityEffect effect) {
    switch (effect) {
      case TileMissWobbleEffect(:final tileKey):
        final tile = _tileByKey(tileKey);
        tile?.playMissWobble();
      case TargetIdlePulseEffect(:final targetKey):
        final tile = _tileByKey(targetKey);
        tile?.playSubtlePulse();
      case TargetSuccessEffect(
          :final targetKey,
          :final anchor,
          :final isFinale,
          :final quietMode,
        ):
        final tile = _tileByKey(targetKey);
        if (tile != null) {
          tile.playSuccessBounce();
          final origin = Offset(tile.position.x, tile.position.y);
          world.add(
            createBurstParticles(
              origin: origin,
              color: activity.accentColor,
              count: quietMode ? 8 : 20,
              random: _random,
            )..priority = 50,
          );
          world.add(
            createFloatingStarParticles(
              origin: origin.translate(0, -24),
              count: quietMode ? 3 : 7,
              random: _random,
            )..priority = 52,
          );
          if (anchor != null) {
            _showAnchorReveal(anchor: anchor, aboveTile: tile);
          }
        }
        if (isFinale) {
          _spawnRoundFinaleShower(quietMode: quietMode);
        }
      case SleepyTapEffect():
        break;
    }
  }

  void _showAnchorReveal({
    required LetterAnchor anchor,
    required FindChoiceTileComponent aboveTile,
  }) {
    _clearAnchorReveal();
    final reveal = AnchorRevealComponent(
      letterAnchor: anchor,
      accentColor: activity.accentColor,
      nightness: () => nightness,
      position: Vector2(
        aboveTile.position.x,
        aboveTile.position.y - choiceTileSize / 2 - 92,
      ),
    );
    _anchorReveal = reveal;
    world.add(reveal);
  }

  void _clearAnchorReveal() {
    _anchorReveal?.removeFromParent();
    _anchorReveal = null;
  }

  void _spawnRoundFinaleShower({required bool quietMode}) {
    final emitterCount = quietMode ? 3 : 5;
    final starsPerEmitter = quietMode ? 4 : 7;
    const minX = 220.0;
    final maxX = activity.virtualWidth - 220.0;
    final span = maxX - minX;

    for (var i = 0; i < emitterCount; i++) {
      final fraction = emitterCount == 1 ? 0.5 : i / (emitterCount - 1);
      final x = minX + span * fraction;
      final y = 340.0 + (i.isEven ? 0.0 : 56.0);
      world.add(
        createFloatingStarParticles(
          origin: Offset(x, y),
          count: starsPerEmitter,
          lifespan: 2.0,
          random: _random,
        )..priority = 60,
      );
    }
  }

  FindChoiceTileComponent? _tileByKey(String key) {
    for (final tile in _tiles) {
      if (tile.tileKey == key) return tile;
    }
    return null;
  }

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Oversized warm-ivory Choice Tile rendered in Andika Bold with a `30px` [PaddedHitbox].
class FindChoiceTileComponent extends PositionComponent with PaddedHitbox {
  /// Creates a Choice Tile centered at [position] with edge length [tileSize].
  FindChoiceTileComponent({
    required this.tileKey,
    required this.displayLabel,
    required this.isTarget,
    required this.isNumberMode,
    required this.borderColor,
    required this.nightness,
    required Vector2 position,
    double tileSize = FindActivityGame.choiceTileSize,
  })  : _homePosition = position.clone(),
        super(
          position: position,
          size: Vector2.all(tileSize),
          anchor: Anchor.center,
          priority: 20,
        );

  /// Canonical item identifier (`A`–`Z` or `1`–`10`).
  final String tileKey;

  /// Whether this Choice Tile is the active Prompt target.
  final bool isTarget;

  /// Whether this tile belongs to Number Find (affects 2-character font sizing).
  final bool isNumberMode;

  /// Activity theme color for the subtle resting tile border.
  final Color borderColor;

  /// Current Wind-Down `nightness` (`0.0–1.0`).
  final double Function() nightness;

  /// Rendered glyph string (updates live on Letter Case change).
  String displayLabel;

  /// Whether the warm golden target halo is active (Miss 2+, or success).
  bool isGlowing = false;

  /// Whether this non-target tile is dimmed (Miss 3+).
  bool isDimmed = false;

  final Vector2 _homePosition;
  double _elapsed = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  /// Plays a gentle horizontal wobble when a non-target Choice Tile is tapped.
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

  /// Plays a cheerful bounce when the target Choice Tile is matched.
  void playSuccessBounce() {
    for (final effect in children.whereType<ScaleEffect>().toList()) {
      effect.removeFromParent();
    }
    scale = Vector2.all(1);
    add(
      ScaleEffect.to(
        Vector2.all(1.12),
        EffectController(
          duration: 0.16,
          reverseDuration: 0.22,
          curve: Curves.easeOutBack,
        ),
      ),
    );
  }

  /// Plays a gentle single-beat pulse for an idle nudge hint.
  void playSubtlePulse() {
    for (final effect in children.whereType<ScaleEffect>().toList()) {
      effect.removeFromParent();
    }
    scale = Vector2.all(1);
    add(
      ScaleEffect.to(
        Vector2.all(1.08),
        EffectController(
          duration: 0.24,
          reverseDuration: 0.26,
          repeatCount: 2,
        ),
      ),
    );
  }

  /// Resolved Andika Bold [TextStyle] for [displayLabel] (open-top `4` via `cv04=1`).
  TextStyle glyphTextStyle({Color color = ActivityTypography.tileInkColor}) {
    final scaleFactor = size.x / FindActivityGame.choiceTileSize;
    return switch (displayLabel.length) {
      1 => ActivityTypography.singleGlyphStyle(
          fontSize: 144.0 * scaleFactor,
          color: color,
        ),
      2 => isNumberMode
          ? ActivityTypography.twoDigitStyle(
              fontSize: 124.0 * scaleFactor,
              color: color,
            )
          : ActivityTypography.letterPairStyle(
              fontSize: 112.0 * scaleFactor,
              color: color,
            ),
      _ => ActivityTypography.textStyle(
          fontSize: 104.0 * scaleFactor,
          color: color,
          height: 1.0,
        ),
    };
  }

  @override
  void render(Canvas canvas) {
    final n = nightness().clamp(0.0, 1.0);
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(36));

    final opacity = isDimmed && n < 0.5 ? 0.36 : 1.0;
    if (opacity < 1.0) {
      canvas.saveLayer(
        rect.inflate(36),
        Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: opacity),
      );
    }

    if (isGlowing && n < 0.5) {
      final pulse = 0.5 + 0.5 * math.sin(_elapsed * 5.2);
      final haloInflate = 14.0 + pulse * 12.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(haloInflate),
          const Radius.circular(48),
        ),
        Paint()
          ..color =
              const Color(0xFFF59E0B).withValues(alpha: 0.22 + pulse * 0.20),
      );
    }

    // Soft bottom elevation shadow.
    canvas.drawRRect(
      rrect.shift(const Offset(0, 10)),
      Paint()..color = const Color(0x1E000000),
    );

    // Uniform warm ivory tile face (#FFFDF7) transitioning softly into night.
    final faceColor = Color.lerp(
          ActivityTypography.tileFaceColor,
          const Color(0xFF1D2C3C),
          n * 0.85,
        ) ??
        ActivityTypography.tileFaceColor;
    canvas.drawRRect(rrect, Paint()..color = faceColor);

    final restingStroke = Color.lerp(
          borderColor.withValues(alpha: 0.42),
          const Color(0xFF3E5266),
          n,
        ) ??
        borderColor;
    final strokeColor =
        isGlowing && n < 0.5 ? const Color(0xFFF59E0B) : restingStroke;
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isGlowing && n < 0.5 ? 8 : 6,
    );

    final inkColor = Color.lerp(
          ActivityTypography.tileInkColor,
          const Color(0xFF7D93A8),
          n * 0.85,
        ) ??
        ActivityTypography.tileInkColor;
    final textPaint = TextPaint(style: glyphTextStyle(color: inkColor));
    textPaint.render(
      canvas,
      displayLabel,
      Vector2(size.x / 2, size.y / 2),
      anchor: Anchor.center,
    );

    if (opacity < 1.0) {
      canvas.restore();
    }
  }
}

/// Revealed US-phonics anchor card showing the bundled PNG sprite and anchor word.
class AnchorRevealComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  /// Creates an anchor reveal card centered at [position].
  AnchorRevealComponent({
    required this.letterAnchor,
    required this.nightness,
    required Vector2 position,
    this.accentColor = const Color(0xFFF59E0B),
  }) : super(
          position: position,
          size: Vector2(288, 132),
          anchor: Anchor.center,
          priority: 45,
        );

  /// US-phonics anchor metadata (`letter`, `anchorWord`, `spriteFile`).
  final LetterAnchor letterAnchor;

  /// Golden accent border color.
  final Color accentColor;

  /// Current Wind-Down `nightness` (`0.0–1.0`).
  final double Function() nightness;

  @override
  String get spriteAssetFile => letterAnchor.spriteFile;

  late final TextPaint _wordPaint = ActivityTypography.flameTextPaint(
    fontSize: 32,
  );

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
  }

  @override
  void render(Canvas canvas) {
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(32));

    canvas.drawRRect(
      rrect.shift(const Offset(0, 6)),
      Paint()..color = const Color(0x22000000),
    );
    canvas.drawRRect(
      rrect,
      Paint()..color = ActivityTypography.tileFaceColor,
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );

    renderSpriteOrFallback(
      canvas,
      nightness: nightness(),
      position: Vector2(18, 18),
      renderSize: Vector2(96, 96),
      fallbackRadius: 20,
    );

    _wordPaint.render(
      canvas,
      letterAnchor.anchorWord,
      Vector2(126, size.y / 2),
      anchor: Anchor.centerLeft,
    );
  }
}
