import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:playbox/activities/activity_assets.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/activities/activity_typography.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/ui/storybook_palette.dart';
import 'package:playbox/worlds/world_assets.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Static two-row icon-only Home Hub over the Sunlit Playroom backdrop.
///
/// Top row displays the scenic Worlds (`Fire Station`, `Dig Site`,
/// `Airplane Sky`, `Ocean Reef`, `Slime Lab`, `Train Yard`, `Bug Garden`)
/// clear of `ParentGateButton`. Additional Activities (`Shape Sorter`,
/// `Move & Go`, `Letter Find`, `Number Find`, `Count Play`) wrap cleanly into
/// the second row with zero scrolling and zero cross-mode gating.
class HomeHubView extends StatefulWidget {
  /// Creates a two-row Home Hub showing [worlds] and [activities].
  ///
  /// Idle sway stops when [reduceMotion] or [windDownActive] is set, and
  /// [windDownActive] fades in a starry twilight veil while keeping all 8
  /// cards tappable straight into their sleeping stages.
  const HomeHubView({
    super.key,
    required this.worlds,
    required this.activities,
    required this.onSelectWorld,
    required this.onSelectActivity,
    this.windDownActive = false,
    this.reduceMotion = false,
  });

  /// Playbox Worlds and v1 Activities (Shape Sorter, Move & Go).
  final List<WorldDefinition> worlds;

  /// Playbox v2 Letters & Numbers Activities.
  final List<ActivityDefinition> activities;

  /// Callback invoked when the child taps a World or v1 Activity card.
  final ValueChanged<WorldId> onSelectWorld;

  /// Callback invoked when the child taps a v2 Activity card.
  final ValueChanged<ActivityId> onSelectActivity;

  /// Whether Wind-Down sleep is active, dimming the hub to starry twilight.
  final bool windDownActive;

  /// Whether the system Reduce Motion preference is on.
  final bool reduceMotion;

  @override
  State<HomeHubView> createState() => _HomeHubViewState();
}

class _HomeHubViewState extends State<HomeHubView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sway;

  bool get _swayEnabled => !widget.reduceMotion && !widget.windDownActive;

  @override
  void initState() {
    super.initState();
    _sway = AnimationController(vsync: this, duration: _swayPeriod);
    if (_swayEnabled) _sway.repeat();
  }

  @override
  void didUpdateWidget(covariant HomeHubView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_swayEnabled && !_sway.isAnimating) {
      _sway.repeat();
    } else if (!_swayEnabled && _sway.isAnimating) {
      _sway.stop();
    }
  }

  @override
  void dispose() {
    _sway.dispose();
    super.dispose();
  }

  List<_HubCardSpec> _buildCards() {
    final worldsById = {for (final world in widget.worlds) world.id: world};
    final activitiesById = {
      for (final activity in widget.activities) activity.id: activity,
    };

    return [
      for (final id in _worldOrder)
        if (worldsById[id] case final world?)
          _HubCardSpec(
            keySuffix: world.id.name,
            accessibilityLabel: world.accessibilityLabel,
            backgroundColor: StorybookPalette.paperCream,
            accentColor: world.primaryColor,
            onTap: () => widget.onSelectWorld(world.id),
            contentBuilder: (_) => Image.asset(
              WorldAssets.homeCardImageAsset(world.id),
              fit: BoxFit.contain,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
          ),
      for (final id in _activityOrder)
        if (activitiesById[id] case final activity?)
          _HubCardSpec(
            keySuffix: activity.id.name,
            accessibilityLabel: activity.accessibilityLabel,
            backgroundColor: StorybookPalette.paperCream,
            accentColor: activity.primaryColor,
            onTap: () => widget.onSelectActivity(activity.id),
            contentBuilder: (scale) => _buildActivityCardArt(activity, scale),
          ),
    ];
  }

  Widget _buildActivityCardArt(ActivityDefinition activity, double scale) {
    return switch (activity.id) {
      ActivityId.letterFind => CustomPaint(
        key: const ValueKey('miniChoiceTiles-letterFind'),
        painter: _MiniChoiceTilesPainter(
          glyphs: const ['A', 'B', 'C'],
          borderColor: activity.primaryColor,
        ),
        child: const SizedBox.expand(),
      ),
      ActivityId.numberFind => CustomPaint(
        key: const ValueKey('miniChoiceTiles-numberFind'),
        painter: _MiniChoiceTilesPainter(
          glyphs: const ['1', '2', '3'],
          borderColor: activity.primaryColor,
        ),
        child: const SizedBox.expand(),
      ),
      ActivityId.countPlay => Image.asset(
        ActivityAssets.homeCountPlayAsset,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        excludeFromSemantics: true,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final cards = _buildCards();

    return LayoutBuilder(
      builder: (context, constraints) {
        final screen = constraints.biggest;
        final scale = math.min(
          screen.width / _stageWidth,
          screen.height / _stageHeight,
        );
        final stageSize = Size(_stageWidth * scale, _stageHeight * scale);
        final stageRect = Alignment.center.inscribe(
          stageSize,
          Offset.zero & screen,
        );

        final cardRects = _wrappedGridRects(
          stageRect: stageRect,
          scale: scale,
          count: cards.length,
        );

        return Stack(
          fit: StackFit.expand,
          children: [
            const RepaintBoundary(
              child: _PlayroomBackdrop(),
            ),
            for (var i = 0; i < cards.length; i++)
              _HomeHubCard(
                key: ValueKey('homeCard-${cards[i].keySuffix}'),
                spec: cards[i],
                rect: cardRects[i],
                scale: scale,
                phase: i * 0.14,
                sway: _sway,
                swayEnabled: _swayEnabled,
                reduceMotion: widget.reduceMotion,
              ),
            IgnorePointer(
              child: RepaintBoundary(
                child: _PlayroomOverlay(
                  windDownActive: widget.windDownActive,
                  reduceMotion: widget.reduceMotion,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  List<Rect> _wrappedGridRects({
    required Rect stageRect,
    required double scale,
    required int count,
  }) {
    if (count == 0) return const [];
    final int columns;
    final double gridTop;
    final double horizontalPadding;
    final double columnGap;
    final double rowGap;
    if (count >= 8) {
      columns = 7;
      gridTop = _sevenColGridTop;
      horizontalPadding = _sevenColHorizontalPadding;
      columnGap = _sevenColColumnGap;
      rowGap = _sevenColRowGap;
    } else if (count >= 7) {
      columns = 6;
      gridTop = _sixColGridTop;
      horizontalPadding = _sixColHorizontalPadding;
      columnGap = _sixColColumnGap;
      rowGap = _sixColRowGap;
    } else if (count >= 4) {
      columns = 4;
      gridTop = _gridTop;
      horizontalPadding = _denseHorizontalPadding;
      columnGap = _denseColumnGap;
      rowGap = _denseRowGap;
    } else {
      columns = 3;
      gridTop = _gridTop;
      horizontalPadding = _horizontalPadding;
      columnGap = _columnGap;
      rowGap = _rowGap;
    }
    final usableWidth = _stageWidth - horizontalPadding * 2;
    final cardWidth = (usableWidth - columnGap * (columns - 1)) / columns;
    final cardHeight = columns > 3 ? cardWidth : _cardHeight;

    return [
      for (var i = 0; i < count; i++)
        Rect.fromLTWH(
          stageRect.left +
              (horizontalPadding + (i % columns) * (cardWidth + columnGap)) *
                  scale,
          stageRect.top +
              (gridTop + (i ~/ columns) * (cardHeight + rowGap)) * scale,
          cardWidth * scale,
          cardHeight * scale,
        ),
    ];
  }
}

const double _stageWidth = 1366;
const double _stageHeight = 1024;
const double _gridTop = 176;
const double _horizontalPadding = 112;
const double _columnGap = 36;
const double _rowGap = 48;
const double _cardHeight = 356;
const double _denseHorizontalPadding = 68;
const double _denseColumnGap = 28;
const double _denseRowGap = 36;
const double _sixColGridTop = 324;
const double _sixColHorizontalPadding = 44;
const double _sixColColumnGap = 18;
const double _sixColRowGap = 36;
const double _sevenColGridTop = 324;
const double _sevenColHorizontalPadding = 38;
const double _sevenColColumnGap = 16;
const double _sevenColRowGap = 36;

const Duration _swayPeriod = Duration(seconds: 4);
const double _swayAmplitudeRadians = 0.85 * math.pi / 180;
const Duration _liftDuration = Duration(milliseconds: 140);
const Duration _dimDuration = Duration(milliseconds: 1200);
const double _liftDistance = 6;
const double _liftScale = 0.035;

const List<WorldId> _worldOrder = [
  WorldId.fireStation,
  WorldId.digSite,
  WorldId.airplaneSky,
  WorldId.oceanReef,
  WorldId.slimeLab,
  WorldId.trainYard,
  WorldId.bugGarden,
  WorldId.shapeSorter,
  WorldId.moveAndGo,
];

const List<ActivityId> _activityOrder = [
  ActivityId.letterFind,
  ActivityId.numberFind,
  ActivityId.countPlay,
];

class _HubCardSpec {
  const _HubCardSpec({
    required this.keySuffix,
    required this.accessibilityLabel,
    required this.backgroundColor,
    required this.accentColor,
    required this.onTap,
    required this.contentBuilder,
  });

  final String keySuffix;
  final String accessibilityLabel;
  final Color backgroundColor;
  final Color accentColor;
  final VoidCallback onTap;
  final Widget Function(double scale) contentBuilder;
}

class _HomeHubCard extends StatefulWidget {
  const _HomeHubCard({
    super.key,
    required this.spec,
    required this.rect,
    required this.scale,
    required this.phase,
    required this.sway,
    required this.swayEnabled,
    required this.reduceMotion,
  });

  final _HubCardSpec spec;
  final Rect rect;
  final double scale;
  final double phase;
  final Animation<double> sway;
  final bool swayEnabled;
  final bool reduceMotion;

  @override
  State<_HomeHubCard> createState() => _HomeHubCardState();
}

class _HomeHubCardState extends State<_HomeHubCard> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (_pressed == pressed) return;
    setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final scale = widget.scale;
    final radius = 28.0 * scale;
    final ledgeHeight = 7.0 * scale;
    final borderWidth = 2.5 * scale;
    final innerPad = 18.0 * scale;

    final cardFace = DecoratedBox(
      decoration: BoxDecoration(
        color: spec.backgroundColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: StorybookPalette.deepWalnut.withValues(alpha: 0.2),
          width: borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: StorybookPalette.birchLedge.withValues(alpha: 0.72),
            offset: Offset(0, ledgeHeight),
            blurRadius: 0,
          ),
          BoxShadow(
            color: StorybookPalette.deepWalnut.withValues(alpha: 0.14),
            offset: Offset(0, ledgeHeight + 6 * scale),
            blurRadius: 14 * scale,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(math.max(0, radius - borderWidth)),
        child: Padding(
          padding: EdgeInsets.all(innerPad),
          child: spec.contentBuilder(scale),
        ),
      ),
    );

    return Positioned.fromRect(
      rect: widget.rect,
      child: Semantics(
        button: true,
        label: spec.accessibilityLabel,
        child: GestureDetector(
          key: ValueKey('homeCardHit-${spec.keySuffix}'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: spec.onTap,
          child: RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: _pressed ? 1 : 0),
              duration: widget.reduceMotion ? Duration.zero : _liftDuration,
              curve: Curves.easeOut,
              child: cardFace,
              builder: (context, lift, child) {
                return AnimatedBuilder(
                  animation: widget.sway,
                  child: child,
                  builder: (context, child) {
                    final angle = widget.swayEnabled
                        ? _swayAmplitudeRadians *
                            math.sin(
                              2 * math.pi * (widget.sway.value + widget.phase),
                            )
                        : 0.0;
                    final transform = Matrix4.translationValues(
                      0,
                      -_liftDistance * scale * lift,
                      0,
                    )
                        .multiplied(
                          Matrix4.diagonal3Values(
                            1 + _liftScale * lift,
                            1 + _liftScale * lift,
                            1,
                          ),
                        )
                        .multiplied(Matrix4.rotationZ(angle));
                    return Transform(
                      key: ValueKey('homeCardArt-${spec.keySuffix}'),
                      alignment: Alignment.center,
                      transform: transform,
                      child: child,
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints three crisp ivory mini Choice Tiles (`A B C` or `1 2 3`) in Andika
/// Bold 700 using [TextPainter] so Home Hub remains free of Flutter [Text]
/// widgets.
class _MiniChoiceTilesPainter extends CustomPainter {
  const _MiniChoiceTilesPainter({
    required this.glyphs,
    required this.borderColor,
  });

  final List<String> glyphs;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (glyphs.isEmpty || size.isEmpty) return;

    final count = glyphs.length;
    final tileGap = size.width * 0.06;
    final tileWidth = (size.width - tileGap * (count - 1)) / count;
    final tileSize = math.min(tileWidth, size.height * 0.56);
    final totalWidth = tileSize * count + tileGap * (count - 1);
    final startX = (size.width - totalWidth) / 2;
    final centerY = size.height / 2;
    final cornerRadius = tileSize * 0.22;

    final facePaint = Paint()..color = ActivityTypography.tileFaceColor;
    final borderPaint = Paint()
      ..color = borderColor.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, tileSize * 0.05);
    final ledgePaint = Paint()..color = borderColor.withValues(alpha: 0.22);

    const tilts = [-0.07, 0.0, 0.07];
    const verticalOffsets = [0.06, -0.07, 0.06];

    for (var i = 0; i < count; i++) {
      final tileCenter = Offset(
        startX + i * (tileSize + tileGap) + tileSize / 2,
        centerY + verticalOffsets[i % verticalOffsets.length] * tileSize,
      );
      final tileRect = Rect.fromCenter(
        center: Offset.zero,
        width: tileSize,
        height: tileSize,
      );
      final rrect = RRect.fromRectAndRadius(
        tileRect,
        Radius.circular(cornerRadius),
      );

      canvas.save();
      canvas
        ..translate(tileCenter.dx, tileCenter.dy)
        ..rotate(tilts[i % tilts.length]);

      // Subtle grounded tile ledge.
      canvas.drawRRect(
        rrect.shift(Offset(0, math.max(2, tileSize * 0.06))),
        ledgePaint,
      );
      canvas.drawRRect(rrect, facePaint);
      canvas.drawRRect(rrect, borderPaint);

      final textPainter = TextPainter(
        text: TextSpan(
          text: glyphs[i],
          style: ActivityTypography.textStyle(
            fontSize: tileSize * 0.58,
            color: ActivityTypography.tileInkColor,
            height: 1.0,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(
        canvas,
        Offset(-textPainter.width / 2, -textPainter.height / 2),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _MiniChoiceTilesPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor || oldDelegate.glyphs != glyphs;
}

class _PlayroomBackdrop extends StatelessWidget {
  const _PlayroomBackdrop();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        color: StorybookPalette.playroomWall,
        image: DecorationImage(
          image: AssetImage(WorldAssets.playroomBackdropAsset),
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

class _PlayroomOverlay extends StatelessWidget {
  const _PlayroomOverlay({
    required this.windDownActive,
    required this.reduceMotion,
  });

  final bool windDownActive;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const PaperGrainOverlay(opacity: 0.4),
        AnimatedOpacity(
          key: const ValueKey('playroomWindDownTint'),
          opacity: windDownActive ? 1 : 0,
          duration: reduceMotion ? Duration.zero : _dimDuration,
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF151E38).withValues(alpha: 0.54),
                      StorybookPalette.duskIndigo.withValues(alpha: 0.38),
                    ],
                  ),
                ),
              ),
              const CustomPaint(
                key: ValueKey('homeHubTwilightStars'),
                painter: _TwilightStarsPainter(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Paints a soft crescent moon and gentle twilight stars across the upper
/// Home Hub band during Wind-Down.
class _TwilightStarsPainter extends CustomPainter {
  const _TwilightStarsPainter();

  static const List<(double x, double y, double radius)> _stars = [
    (0.16, 0.08, 4.5),
    (0.24, 0.12, 3.0),
    (0.35, 0.06, 5.0),
    (0.47, 0.11, 3.5),
    (0.58, 0.07, 4.5),
    (0.69, 0.12, 3.0),
    (0.79, 0.08, 4.5),
    (0.12, 0.56, 3.0),
    (0.88, 0.57, 3.0),
    (0.28, 0.94, 3.0),
    (0.72, 0.94, 3.5),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / _stageWidth, size.height / _stageHeight);
    final moonRadius = 26 * scale;
    final moonCenter = Offset(size.width * 0.085, size.height * 0.09);

    // Warm golden-ivory crescent moon using an even-odd path.
    final moonPath = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: moonCenter, radius: moonRadius)),
      Path()
        ..addOval(
          Rect.fromCircle(
            center: moonCenter + Offset(moonRadius * 0.42, -moonRadius * 0.18),
            radius: moonRadius * 0.84,
          ),
        ),
    );
    canvas.drawPath(
      moonPath,
      Paint()..color = const Color(0xFFFFF3C4).withValues(alpha: 0.88),
    );

    final starPaint = Paint()
      ..color = const Color(0xFFFFF8DC).withValues(alpha: 0.78);
    final haloPaint = Paint()
      ..color = const Color(0xFFFFF8DC).withValues(alpha: 0.22);

    for (final (nx, ny, radius) in _stars) {
      final center = Offset(size.width * nx, size.height * ny);
      final r = radius * scale;
      canvas.drawCircle(center, r * 2.1, haloPaint);
      canvas.drawCircle(center, r, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TwilightStarsPainter oldDelegate) => false;
}
