import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:playbox/ui/storybook_palette.dart';
import 'package:playbox/worlds/world_assets.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Sunlit Playroom launch scene with each destination as a toy on the shelf or rug.
class HomeHubView extends StatefulWidget {
  /// Creates a Playroom Home Hub showing [worlds] and firing [onSelectWorld] on tap.
  ///
  /// Idle sway stops when [reduceMotion] or [windDownActive] is set, and
  /// [windDownActive] also fades in a dusk tint over the whole scene.
  const HomeHubView({
    super.key,
    required this.worlds,
    required this.onSelectWorld,
    this.windDownActive = false,
    this.reduceMotion = false,
  });

  /// Playbox Worlds and Activities displayed as toys; order does not set position.
  final List<WorldDefinition> worlds;

  /// Callback invoked when the child taps a destination toy.
  final ValueChanged<WorldId> onSelectWorld;

  /// Whether Wind-Down sleep is active, stilling the toys and dimming the room.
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

  @override
  Widget build(BuildContext context) {
    final toyWorlds = [
      for (final world in widget.worlds)
        if (_slots.containsKey(world.id)) world,
    ];
    assert(
      toyWorlds.length == widget.worlds.length,
      'Every Home Hub world needs a playroom placement slot.',
    );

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

        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: _PlayroomBackdrop(stageRect: stageRect, worlds: toyWorlds),
            ),
            for (final world in toyWorlds)
              _PlayroomToy(
                key: ValueKey('playroomToy-${world.id.name}'),
                world: world,
                slot: _slots[world.id]!,
                stageRect: stageRect,
                scale: scale,
                sway: _sway,
                swayEnabled: _swayEnabled,
                reduceMotion: widget.reduceMotion,
                onSelectWorld: widget.onSelectWorld,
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
}

const double _stageWidth = 1366;
const double _stageHeight = 1024;
const Duration _swayPeriod = Duration(seconds: 4);
const double _swayAmplitudeRadians = 1.2 * math.pi / 180;
const Duration _liftDuration = Duration(milliseconds: 140);
const Duration _dimDuration = Duration(milliseconds: 1200);
const double _liftDistance = 6;
const double _liftScale = 0.04;
const double _wallEndStop = 0.67;
const double _baseboardEndStop = 0.705;

/// Toy placement and contact shadow, as percentages of the 1366x1024 stage.
class _ToySlot {
  const _ToySlot({
    required this.left,
    required this.bottom,
    required this.width,
    required this.pixelWidth,
    required this.pixelHeight,
    required this.phase,
    required this.shadow,
  });

  final double left;
  final double bottom;
  final double width;
  final double pixelWidth;
  final double pixelHeight;
  final double phase;
  final _PercentRect shadow;

  Rect artRect(Rect stageRect) {
    final artWidth = stageRect.width * width / 100;
    final artHeight = artWidth * pixelHeight / pixelWidth;
    final artLeft = stageRect.left + stageRect.width * left / 100;
    final artBottom = stageRect.bottom - stageRect.height * bottom / 100;
    return Rect.fromLTWH(artLeft, artBottom - artHeight, artWidth, artHeight);
  }
}

class _PercentRect {
  const _PercentRect(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;

  Rect within(Rect stageRect) => Rect.fromLTWH(
    stageRect.left + stageRect.width * left / 100,
    stageRect.top + stageRect.height * top / 100,
    stageRect.width * width / 100,
    stageRect.height * height / 100,
  );
}

const Map<WorldId, _ToySlot> _slots = {
  WorldId.airplaneSky: _ToySlot(
    left: 32.1,
    bottom: 47.5,
    width: 20.1,
    pixelWidth: 640,
    pixelHeight: 325,
    phase: 0,
    shadow: _PercentRect(33.5, 50.2, 17.2, 2.8),
  ),
  WorldId.shapeSorter: _ToySlot(
    left: 55.0,
    bottom: 47.6,
    width: 15.4,
    pixelWidth: 519,
    pixelHeight: 479,
    phase: 0.2,
    shadow: _PercentRect(55.0, 50.2, 14.8, 2.8),
  ),
  WorldId.moveAndGo: _ToySlot(
    left: 78.2,
    bottom: 47.6,
    width: 9.7,
    pixelWidth: 320,
    pixelHeight: 560,
    phase: 0.4,
    shadow: _PercentRect(77.8, 50.2, 10.6, 2.8),
  ),
  WorldId.fireStation: _ToySlot(
    left: 21.2,
    bottom: 10.2,
    width: 25.3,
    pixelWidth: 640,
    pixelHeight: 450,
    phase: 0.6,
    shadow: _PercentRect(21.8, 87.0, 23.8, 3.4),
  ),
  WorldId.digSite: _ToySlot(
    left: 53.8,
    bottom: 10.4,
    width: 24.5,
    pixelWidth: 640,
    pixelHeight: 481,
    phase: 0.8,
    shadow: _PercentRect(54.2, 87.0, 23.0, 3.4),
  ),
};

class _PlayroomBackdrop extends StatelessWidget {
  const _PlayroomBackdrop({required this.stageRect, required this.worlds});

  final Rect stageRect;
  final List<WorldDefinition> worlds;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _LetterboxBars(stageRect: stageRect),
        Positioned.fromRect(
          rect: stageRect,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage(WorldAssets.playroomBackdropAsset),
                fit: BoxFit.fill,
              ),
            ),
          ),
        ),
        for (final world in worlds)
          Positioned.fromRect(
            rect: _slots[world.id]!.shadow.within(stageRect),
            child: const IgnorePointer(
              child: CustomPaint(painter: _ContactShadowPainter()),
            ),
          ),
      ],
    );
  }
}

class _LetterboxBars extends StatelessWidget {
  const _LetterboxBars({required this.stageRect});

  final Rect stageRect;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: math.max(0, stageRect.left),
          child: const _SideBar(floor: StorybookPalette.playroomFloorLeft),
        ),
        Positioned(
          left: stageRect.right,
          top: 0,
          right: 0,
          bottom: 0,
          child: const _SideBar(floor: StorybookPalette.playroomFloorRight),
        ),
        Positioned(
          left: 0,
          top: 0,
          right: 0,
          height: math.max(0, stageRect.top),
          child: const ColoredBox(color: StorybookPalette.playroomWall),
        ),
        Positioned(
          left: 0,
          top: stageRect.bottom,
          right: 0,
          bottom: 0,
          child: const ColoredBox(color: StorybookPalette.playroomFloorLeft),
        ),
      ],
    );
  }
}

class _SideBar extends StatelessWidget {
  const _SideBar({required this.floor});

  final Color floor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            StorybookPalette.playroomWall,
            StorybookPalette.playroomWall,
            StorybookPalette.playroomBaseboard,
            StorybookPalette.playroomBaseboard,
            floor,
            floor,
          ],
          stops: const [
            0,
            _wallEndStop,
            _wallEndStop,
            _baseboardEndStop,
            _baseboardEndStop,
            1,
          ],
        ),
      ),
    );
  }
}

class _ContactShadowPainter extends CustomPainter {
  const _ContactShadowPainter();

  static const double _opacity = 0x47 / 0xFF;
  static const double _fadeStop = 0.72;

  @override
  void paint(Canvas canvas, Size size) {
    final color = StorybookPalette.deepWalnut.withValues(alpha: _opacity);
    final gradient = RadialGradient(
      colors: [color, color.withValues(alpha: 0)],
      stops: const [0, _fadeStop],
    );
    final farthestCornerRadius = size.width * math.sqrt1_2;
    final unitSquare = Rect.fromCenter(
      center: Offset.zero,
      width: size.width,
      height: size.width,
    );
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(1, size.height / size.width)
      ..drawRect(
        unitSquare,
        Paint()
          ..shader = gradient.createShader(
            Rect.fromCircle(center: Offset.zero, radius: farthestCornerRadius),
          ),
      );
  }

  @override
  bool shouldRepaint(covariant _ContactShadowPainter oldDelegate) => false;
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
        const DecoratedBox(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: AssetImage(WorldAssets.paperGrainAsset),
              repeat: ImageRepeat.repeat,
              opacity: 0.4,
            ),
          ),
        ),
        AnimatedOpacity(
          key: const ValueKey('playroomWindDownTint'),
          opacity: windDownActive ? 1 : 0,
          duration: reduceMotion ? Duration.zero : _dimDuration,
          child: ColoredBox(
            color: StorybookPalette.duskIndigo.withValues(alpha: 0.28),
          ),
        ),
      ],
    );
  }
}

class _PlayroomToy extends StatefulWidget {
  const _PlayroomToy({
    super.key,
    required this.world,
    required this.slot,
    required this.stageRect,
    required this.scale,
    required this.sway,
    required this.swayEnabled,
    required this.reduceMotion,
    required this.onSelectWorld,
  });

  final WorldDefinition world;
  final _ToySlot slot;
  final Rect stageRect;
  final double scale;
  final Animation<double> sway;
  final bool swayEnabled;
  final bool reduceMotion;
  final ValueChanged<WorldId> onSelectWorld;

  @override
  State<_PlayroomToy> createState() => _PlayroomToyState();
}

class _PlayroomToyState extends State<_PlayroomToy> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (_pressed == pressed) return;
    setState(() => _pressed = pressed);
  }

  Rect _hitRect(Rect art) {
    final minTarget = widget.scale >= 0.7 ? 64.0 : 44.0;
    final minInflate = 12 * widget.scale;
    final inflateX = math.max(minInflate, (minTarget - art.width) / 2);
    final inflateY = math.max(minInflate, (minTarget - art.height) / 2);
    return Rect.fromLTRB(
      art.left - inflateX,
      art.top - inflateY,
      art.right + inflateX,
      art.bottom + inflateY,
    );
  }

  @override
  Widget build(BuildContext context) {
    final world = widget.world;
    final art = widget.slot.artRect(widget.stageRect);
    final hit = _hitRect(art);

    return Positioned.fromRect(
      rect: hit,
      child: Semantics(
        button: true,
        label: world.accessibilityLabel,
        child: GestureDetector(
          key: ValueKey('playroomHit-${world.id.name}'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: () => widget.onSelectWorld(world.id),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fromRect(
                rect: art.shift(-hit.topLeft),
                child: RepaintBoundary(
                  child: _ToyArt(
                    worldId: world.id,
                    phase: widget.slot.phase,
                    scale: widget.scale,
                    sway: widget.sway,
                    swayEnabled: widget.swayEnabled,
                    pressed: _pressed,
                    reduceMotion: widget.reduceMotion,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToyArt extends StatelessWidget {
  const _ToyArt({
    required this.worldId,
    required this.phase,
    required this.scale,
    required this.sway,
    required this.swayEnabled,
    required this.pressed,
    required this.reduceMotion,
  });

  final WorldId worldId;
  final double phase;
  final double scale;
  final Animation<double> sway;
  final bool swayEnabled;
  final bool pressed;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      WorldAssets.homeCardImageAsset(worldId),
      fit: BoxFit.fill,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: pressed ? 1 : 0),
      duration: reduceMotion ? Duration.zero : _liftDuration,
      curve: Curves.easeOut,
      child: image,
      builder: (context, lift, child) {
        return AnimatedBuilder(
          animation: sway,
          child: child,
          builder: (context, child) {
            final angle = swayEnabled
                ? _swayAmplitudeRadians *
                      math.sin(2 * math.pi * (sway.value + phase))
                : 0.0;
            final transform =
                Matrix4.translationValues(0, -_liftDistance * scale * lift, 0)
                    .multiplied(
                      Matrix4.diagonal3Values(
                        1 + _liftScale * lift,
                        1 + _liftScale * lift,
                        1,
                      ),
                    )
                    .multiplied(Matrix4.rotationZ(angle));
            return Transform(
              key: ValueKey('playroomToyArt-${worldId.name}'),
              alignment: Alignment.bottomCenter,
              transform: transform,
              child: child,
            );
          },
        );
      },
    );
  }
}
