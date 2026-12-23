import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/camera.dart';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flame/particles.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/painting.dart' show EdgeInsets, HSLColor;
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/worlds/world_assets.dart';

final math.Random _defaultParticleRandom = math.Random();

double _between(math.Random rng, double min, double max) =>
    min + rng.nextDouble() * (max - min);

/// Virtual landscape width shared by all Flame Worlds.
const double worldStageVirtualWidth = 1366.0;

/// Virtual landscape height shared by all Flame Worlds.
const double worldStageVirtualHeight = 1024.0;

/// Fixed virtual landscape resolution shared by all Flame Worlds.
const Size worldStageVirtualSize = Size(
  worldStageVirtualWidth,
  worldStageVirtualHeight,
);

/// Peak rotation of a World's swaying tree, in radians.
const double treeSwayRadians = 0.6 * math.pi / 180;

/// Seconds for one full sway cycle of a World's tree.
const double treeSwaySeconds = 7;

/// Peak side-to-side drift of a World's clouds, in stage pixels.
const double cloudDriftPixels = 12;

/// Converts stage [pixels] into the 0-1 positions [NightSkyComponent] takes.
List<Offset> stageFractions(List<(double, double)> pixels) => [
      for (final (x, y) in pixels)
        Offset(x / worldStageVirtualWidth, y / worldStageVirtualHeight),
    ];

/// Night sky background color used across all Worlds during Wind-Down.
const Color nightSkyColor = Color(0xFF0D1B2A);

/// Returns [base] darkened into the Wind-Down night lightness band.
Color dimGroundForWindDown(Color base) {
  final hsl = HSLColor.fromColor(base);
  final dimmedLightness = (hsl.lightness * 0.35).clamp(0.08, 0.35);
  return hsl.withLightness(dimmedLightness).toColor();
}

/// Creates a top-left anchored fixed-resolution camera for a Flame World.
CameraComponent createWorldStageCamera({
  Size viewportSize = worldStageVirtualSize,
}) {
  return CameraComponent.withFixedResolution(
    width: viewportSize.width,
    height: viewportSize.height,
    viewfinder: Viewfinder()..anchor = Anchor.topLeft,
  );
}

/// Converts a widget-local [widgetPosition] into virtual World stage coordinates.
Offset toWorldStageOffset(CameraComponent camera, Offset widgetPosition) {
  final converted = camera.globalToLocal(
    Vector2(widgetPosition.dx, widgetPosition.dy),
  );
  return Offset(converted.x, converted.y);
}

/// Returns the uniform scale from virtual World units to a stage of [widgetSize].
double worldStageScale(
  Size widgetSize, {
  Size virtualSize = worldStageVirtualSize,
}) {
  return math.min(
    widgetSize.width / virtualSize.width,
    widgetSize.height / virtualSize.height,
  );
}

/// Maps a virtual World [point] into widget-local coordinates for a stage of [widgetSize].
Offset fromWorldStageOffset(
  Size widgetSize,
  Offset point, {
  Size virtualSize = worldStageVirtualSize,
}) {
  final scale = worldStageScale(widgetSize, virtualSize: virtualSize);
  final letterboxX = (widgetSize.width - virtualSize.width * scale) / 2;
  final letterboxY = (widgetSize.height - virtualSize.height * scale) / 2;
  return Offset(letterboxX + point.dx * scale, letterboxY + point.dy * scale);
}

/// Builds a closed multi-pointed star [Path] centered at [center].
Path buildStarPath(
  Offset center, {
  required double outerRadius,
  required double innerRadius,
  int points = 5,
}) {
  final path = Path();
  for (var i = 0; i < points * 2; i++) {
    final angle = -math.pi / 2 + i * math.pi / points;
    final radius = i.isEven ? outerRadius : innerRadius;
    final x = center.dx + math.cos(angle) * radius;
    final y = center.dy + math.sin(angle) * radius;
    if (i == 0) {
      path.moveTo(x, y);
    } else {
      path.lineTo(x, y);
    }
  }
  path.close();
  return path;
}

bool _alwaysVisible() => true;

/// Starry night sky and crescent moon overlay rendered during Wind-Down.
class NightSkyComponent extends Component {
  /// Creates a Wind-Down night sky overlay covering [viewportSize].
  ///
  /// [isVisible] defaults to always visible. [opacity] scales the veil, stars
  /// and moon, and nothing is drawn at 0. [starPositions] and [moonCenter] are
  /// normalised to [viewportSize] and default to the shared sky layout.
  NightSkyComponent({
    this.viewportSize = worldStageVirtualSize,
    this.isVisible = _alwaysVisible,
    this.opacity,
    this.veilColor,
    List<Offset>? starPositions,
    Offset? moonCenter,
  }) : _starPositions = starPositions ?? _defaultStarPositions,
       _moonCenter = moonCenter ?? _defaultMoonCenter {
    final moonPixels = _moonCenterPixels;
    final fullMoon = Path()
      ..addOval(Rect.fromCircle(center: moonPixels, radius: _moonRadius));
    final moonCutout = Path()
      ..addOval(
        Rect.fromCircle(center: moonPixels.translate(14, -8), radius: 32),
      );
    _crescentMoonPath = Path.combine(
      PathOperation.difference,
      fullMoon,
      moonCutout,
    );
  }

  /// Virtual dimensions covered by the starfield and moon.
  final Size viewportSize;

  /// Returns whether the night sky overlay should be drawn on the current frame.
  final bool Function() isVisible;

  /// Optional 0-1 multiplier for the veil, star and moon alpha.
  ///
  /// A null callback means fully opaque.
  final double Function()? opacity;

  /// Optional translucent night veil painted behind the stars and crescent moon.
  final Color? veilColor;

  static const List<Offset> _defaultStarPositions = [
    Offset(0.12, 0.14),
    Offset(0.24, 0.28),
    Offset(0.37, 0.11),
    Offset(0.49, 0.22),
    Offset(0.62, 0.13),
    Offset(0.75, 0.26),
    Offset(0.86, 0.17),
    Offset(0.18, 0.42),
    Offset(0.55, 0.39),
    Offset(0.79, 0.44),
  ];
  static const Offset _defaultMoonCenter = Offset(0.82, 0.22);
  static const double _moonRadius = 38;
  static const Color _starColor = Color(0xFFFFF59D);
  static const Color _moonColor = Color(0xFFFFE082);

  final List<Offset> _starPositions;
  final Offset _moonCenter;
  final Paint _starPaint = Paint()..color = _starColor;
  final Paint _moonPaint = Paint()..color = _moonColor;
  final Paint _veilPaint = Paint();
  late final Path _crescentMoonPath;

  Offset _toPixels(Offset normalised) => Offset(
    viewportSize.width * normalised.dx,
    viewportSize.height * normalised.dy,
  );

  Offset get _moonCenterPixels => _toPixels(_moonCenter);

  double _starRadius(int index) => index.isEven ? 4.5 : 3.0;

  /// Resolved star centres in stage pixels.
  @visibleForTesting
  List<Offset> get starCenters => [
    for (final normalised in _starPositions) _toPixels(normalised),
  ];

  /// Resolved star radii in stage pixels, matching [starCenters].
  @visibleForTesting
  List<double> get starRadii => [
    for (var i = 0; i < _starPositions.length; i++) _starRadius(i),
  ];

  /// Resolved moon centre in stage pixels.
  @visibleForTesting
  Offset get moonCenterPixels => _moonCenterPixels;

  /// Moon disk radius in stage pixels.
  @visibleForTesting
  double get moonRadius => _moonRadius;

  @override
  void render(Canvas canvas) {
    if (!isVisible()) return;
    final level = (opacity?.call() ?? 1.0).clamp(0.0, 1.0);
    if (level <= 0) return;
    final veilBase = veilColor;
    if (veilBase != null) {
      _veilPaint.color = veilBase.withValues(alpha: veilBase.a * level);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, viewportSize.width, viewportSize.height),
        _veilPaint,
      );
    }
    _starPaint.color = _starColor.withValues(alpha: level);
    for (var i = 0; i < _starPositions.length; i++) {
      canvas.drawCircle(
        _toPixels(_starPositions[i]),
        _starRadius(i),
        _starPaint,
      );
    }

    _moonPaint.color = _moonColor.withValues(alpha: level);
    canvas.drawPath(_crescentMoonPath, _moonPaint);
  }
}

class _Mote {
  _Mote({
    required this.center,
    required this.amplitude,
    required this.angularSpeed,
    required this.phase,
    required this.pulsePeriod,
    required this.pulsePhase,
  });

  final Offset center;
  final Offset amplitude;
  final Offset angularSpeed;
  final Offset phase;
  final double pulsePeriod;
  final double pulsePhase;
}

class _Glint {
  _Glint({
    required this.center,
    required this.radius,
    required this.period,
    required this.phase,
  }) : starPath = buildStarPath(
         center,
         outerRadius: radius,
         innerRadius: radius * 0.25,
         points: 4,
       );

  final Offset center;
  final double radius;
  final double period;
  final double phase;
  final Path starPath;

  Rect get bounds => Rect.fromCircle(center: center, radius: radius);
}

/// Softly glowing motes that drift, and star-shaped glints that twinkle.
abstract class DriftAndTwinkleComponent extends Component {
  /// Creates [moteCount] motes and [glintCount] glints, faded by [level].
  ///
  /// Motes drift around points inside [moteRegion], so they can stray a little
  /// way out of it; glints stay inside [glintRegion]. [moteAlpha] and
  /// [glintAlpha] scale how opaque each gets. Pass a seeded [random] for
  /// repeatable layouts.
  DriftAndTwinkleComponent({
    required this.level,
    required int moteCount,
    required Rect moteRegion,
    required this.moteColor,
    required int glintCount,
    required Rect glintRegion,
    required this.glintColor,
    this.moteAlpha = 1,
    this.glintAlpha = 1,
    math.Random? random,
  }) {
    final rng = random ?? _defaultParticleRandom;
    _motes = [for (var i = 0; i < moteCount; i++) _spawnMote(rng, moteRegion)];
    _glints = [
      for (var i = 0; i < glintCount; i++) _spawnGlint(rng, glintRegion),
    ];
  }

  /// Returns the current 0-1 level that scales every alpha.
  final double Function() level;

  /// Colour of the drifting motes.
  final Color moteColor;

  /// Colour of the twinkling glints.
  final Color glintColor;

  /// Alpha of a mote's core at its brightest, drawn over a fainter glow.
  final double moteAlpha;

  /// Alpha of a glint at its brightest.
  final double glintAlpha;

  static const Offset _minMoteDrift = Offset(40, 31);
  static const Offset _maxMoteDrift = Offset(80, 46);
  static const double _moteCoreRadius = 3;
  static const double _moteGlowRadius = 10;
  static const double _moteGlowAlpha = 0.35;

  late final List<_Mote> _motes;
  late final List<_Glint> _glints;
  final Paint _paint = Paint();
  double _time = 0;

  _Mote _spawnMote(math.Random rng, Rect region) {
    final amplitude = Offset(
      _between(rng, _minMoteDrift.dx, _maxMoteDrift.dx),
      _between(rng, _minMoteDrift.dy, _maxMoteDrift.dy),
    );
    final speed = Offset(_between(rng, 12, 20), _between(rng, 12, 20));
    return _Mote(
      center: Offset(
        _between(rng, region.left, region.right),
        _between(rng, region.top, region.bottom),
      ),
      amplitude: amplitude,
      angularSpeed: Offset(speed.dx / amplitude.dx, speed.dy / amplitude.dy),
      phase: Offset(
        _between(rng, 0, math.pi * 2),
        _between(rng, 0, math.pi * 2),
      ),
      pulsePeriod: _between(rng, 2, 4),
      pulsePhase: _between(rng, 0, math.pi * 2),
    );
  }

  _Glint _spawnGlint(math.Random rng, Rect region) {
    final radius = math.min(_between(rng, 7, 11), region.shortestSide / 2);
    final bounds = region.deflate(radius);
    return _Glint(
      center: Offset(
        _between(rng, bounds.left, bounds.right),
        _between(rng, bounds.top, bounds.bottom),
      ),
      radius: radius,
      period: _between(rng, 3, 5),
      phase: _between(rng, 0, math.pi * 2),
    );
  }

  Offset _motePosition(_Mote mote) {
    return Offset(
      mote.center.dx +
          math.sin(_time * mote.angularSpeed.dx + mote.phase.dx) *
              mote.amplitude.dx,
      mote.center.dy +
          math.sin(_time * mote.angularSpeed.dy + mote.phase.dy) *
              mote.amplitude.dy,
    );
  }

  double _wave(double period, double phase) {
    return 0.5 + 0.5 * math.sin(_time * math.pi * 2 / period + phase);
  }

  /// Current mote centres in stage pixels.
  @visibleForTesting
  List<Offset> get motePositions => [
    for (final mote in _motes) _motePosition(mote),
  ];

  /// Bounding rect of each glint in stage pixels.
  @visibleForTesting
  List<Rect> get glintBounds => [for (final glint in _glints) glint.bounds];

  @override
  void update(double dt) {
    super.update(dt);
    if (level() <= 0) return;
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final level = this.level().clamp(0.0, 1.0);
    if (level <= 0) return;

    for (final glint in _glints) {
      final twinkle = 0.3 + 0.7 * _wave(glint.period, glint.phase);
      _paint.color = glintColor.withValues(alpha: twinkle * glintAlpha * level);
      canvas.drawPath(glint.starPath, _paint);
    }

    for (final mote in _motes) {
      final pulse = 0.5 + 0.5 * _wave(mote.pulsePeriod, mote.pulsePhase);
      final alpha = pulse * moteAlpha * level;
      final position = _motePosition(mote);
      _paint.color = moteColor.withValues(alpha: _moteGlowAlpha * alpha);
      canvas.drawCircle(position, _moteGlowRadius, _paint);
      _paint.color = moteColor.withValues(alpha: alpha);
      canvas.drawCircle(position, _moteCoreRadius, _paint);
    }
  }
}

/// Soft fireflies and starlight glints that fade in with Wind-Down nightness.
class SleepAtmosphereComponent extends DriftAndTwinkleComponent {
  /// Creates an atmosphere covering [viewportSize], faded by [nightness].
  ///
  /// Starlight glints stay inside [starlightRegion], which defaults to the
  /// upper 40% of the viewport. Pass a seeded [random] for repeatable layouts.
  SleepAtmosphereComponent({
    Size viewportSize = worldStageVirtualSize,
    required double Function() nightness,
    super.random,
    Rect? starlightRegion,
  }) : super(
         level: nightness,
         moteCount: 8,
         moteRegion: Rect.fromLTRB(
           viewportSize.width * 0.08,
           viewportSize.height * 0.6,
           viewportSize.width * 0.92,
           viewportSize.height * 0.9,
         ),
         moteColor: const Color(0xFFFFF3A0),
         glintCount: 6,
         glintRegion:
             starlightRegion ??
             Rect.fromLTWH(
               0,
               0,
               viewportSize.width,
               viewportSize.height * 0.4,
             ),
         glintColor: const Color(0xFFFFF3C4),
       );

  /// Current firefly centres in stage pixels.
  @visibleForTesting
  List<Offset> get fireflyPositions => motePositions;

  /// Bounding rect of each starlight glint in stage pixels.
  @visibleForTesting
  List<Rect> get starlightBounds => glintBounds;
}

/// Faint dust and sparkle that drift over the ground by day and fade out as
/// Wind-Down deepens.
class AmbientDustComponent extends DriftAndTwinkleComponent {
  /// Creates dust that stays inside [region], faded out by [nightness].
  ///
  /// Pass a seeded [random] for repeatable layouts.
  AmbientDustComponent({
    required Rect region,
    required double Function() nightness,
    super.random,
  }) : super(
         level: () => 1 - nightness(),
         moteCount: 10,
         moteRegion: EdgeInsets.symmetric(
           horizontal: DriftAndTwinkleComponent._maxMoteDrift.dx,
           vertical: DriftAndTwinkleComponent._maxMoteDrift.dy,
         ).deflateRect(region),
         moteColor: const Color(0xFFFFF3D6),
         moteAlpha: 0.35,
         glintCount: 4,
         glintRegion: region,
         glintColor: const Color(0xFFFFF3D6),
         glintAlpha: 0.6,
       );
}

/// One bundled image that rocks or drifts gently by day and settles still as
/// Wind-Down deepens.
///
/// The image is drawn with its top-left at the component's position. Both
/// motions follow `sin(2πt / period + phase)`, scaled by `1 − nightness()`.
class AmbientSwayComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader {
  /// Creates a layer drawing [imageFile] with its top-left at [offset].
  ///
  /// The image is drawn [drawWidth] wide, keeping its proportions, or at its
  /// own size when that is null. [swayRadians] rocks the image about [pivot],
  /// given in stage pixels relative to the drawn image's top-left.
  /// [driftPixels] moves it side to side. [tint] is the colour the image is
  /// modulated toward by [nightness].
  AmbientSwayComponent({
    required this.imageFile,
    required Offset offset,
    required this.nightness,
    required this.tint,
    required this.period,
    this.phase = 0,
    this.swayRadians = 0,
    this.pivot = Offset.zero,
    this.driftPixels = 0,
    this.drawWidth,
  }) : assert(period > 0, 'period must be positive'),
       super(position: Vector2(offset.dx, offset.dy));

  /// Filename relative to [WorldAssets.imagePrefix] of the drawn image.
  final String imageFile;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  /// Colour the image is modulated toward at full Wind-Down.
  final Color tint;

  /// Seconds for one full sway cycle.
  final double period;

  /// Starting point in the cycle, in radians.
  final double phase;

  /// Peak rotation about [pivot], in radians.
  final double swayRadians;

  /// Point the image rocks about, relative to its top-left.
  final Offset pivot;

  /// Peak horizontal drift, in stage pixels.
  final double driftPixels;

  /// Width the image is drawn at in stage pixels, or null for its own width.
  final double? drawWidth;

  double _elapsed = 0;

  @override
  String get spriteAssetFile => imageFile;

  double get _wave {
    final settle = 1 - nightness().clamp(0.0, 1.0);
    return settle * math.sin(2 * math.pi * _elapsed / period + phase);
  }

  /// Current rotation about [pivot], in radians.
  @visibleForTesting
  double get swayAngle => swayRadians * _wave;

  /// Current horizontal drift, in stage pixels.
  @visibleForTesting
  double get drift => driftPixels * _wave;

  /// Paint the image is drawn with at the current [nightness].
  @visibleForTesting
  Paint get paint => nightTintPaint(nightness(), tint);

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    final sprite = this.sprite;
    if (sprite == null) return;
    final imageSize = sprite.srcSize;
    final scale = (drawWidth ?? imageSize.x) / imageSize.x;
    canvas
      ..save()
      ..translate(drift + pivot.dx, pivot.dy)
      ..rotate(swayAngle)
      ..translate(-pivot.dx, -pivot.dy);
    sprite.render(canvas, size: imageSize * scale, overridePaint: paint);
    canvas.restore();
  }
}

/// Default cap on concurrent [ParticleSystemComponent]s per stage so rapid
/// multi-finger tapping cannot pile up hundreds of live particle systems.
const int maxActiveParticleSystems = 20;

final Expando<List<ParticleSystemComponent>> _pendingParticleSystems =
    Expando<List<ParticleSystemComponent>>('pendingParticleSystems');

/// Adds [effect] to [root] unless at least [maxActive] particle systems are
/// already running or queued on [root].
void addCappedParticle(
  Component root,
  ParticleSystemComponent effect, {
  int maxActive = maxActiveParticleSystems,
}) {
  final pending = _pendingParticleSystems[root] ??= <ParticleSystemComponent>[];
  pending.removeWhere(
    (p) => p.isMounted || p.isRemoving || p.isRemoved || root.children.contains(p),
  );
  var active = pending.length;
  if (active >= maxActive) return;
  for (final child in root.children) {
    if (child is ParticleSystemComponent && !child.isRemoving) {
      active++;
      if (active >= maxActive) return;
    }
  }
  pending.add(effect);
  root.add(effect);
}

/// Creates a radial burst of gravity-affected circular particles at [origin].
ParticleSystemComponent createBurstParticles({
  required Offset origin,
  required Color color,
  int count = 14,
  double lifespan = 0.65,
  math.Random? random,
}) {
  final rng = random ?? _defaultParticleRandom;
  return ParticleSystemComponent(
    position: Vector2(origin.dx, origin.dy),
    particle: Particle.generate(
      count: count,
      lifespan: lifespan,
      generator: (_) {
        final angle = rng.nextDouble() * math.pi * 2;
        final speed = 70 + rng.nextDouble() * 140;
        return AcceleratedParticle(
          speed: Vector2(
            math.cos(angle) * speed,
            math.sin(angle) * speed - 60,
          ),
          acceleration: Vector2(0, 260),
          child: CircleParticle(
            radius: 5 + rng.nextDouble() * 4,
            paint: Paint()..color = color,
          ),
        );
      },
    ),
  );
}

/// The celebration's floating paper stars that drift up and fade out.
class FloatingStarParticles extends ParticleSystemComponent {
  /// Creates a floating-star system rendering [particle] at [position].
  FloatingStarParticles({super.particle, super.position});
}

/// Creates [count] paper stars that drift up and fade out from [origin].
FloatingStarParticles createFloatingStarParticles({
  required Offset origin,
  int count = 7,
  double lifespan = 1.8,
  math.Random? random,
}) {
  const colors = [Color(0xFFFFF3C4), Color(0xFFFFE08A), Color(0xFFFFC9A8)];
  const fadeInShare = 0.15;
  final rng = random ?? _defaultParticleRandom;

  return FloatingStarParticles(
    position: Vector2(origin.dx, origin.dy),
    particle: Particle.generate(
      count: count,
      lifespan: lifespan,
      generator: (index) {
        final outerRadius = _between(rng, 9, 14);
        final starPath = buildStarPath(
          Offset.zero,
          outerRadius: outerRadius,
          innerRadius: outerRadius / 2,
        );
        final color = colors[rng.nextInt(colors.length)];
        final spin = _between(rng, -0.6, 0.6);
        final paint = Paint();
        final start = Vector2(_between(rng, -10, 10), _between(rng, -6, 6));
        final end = Vector2(_between(rng, -40, 40), -_between(rng, 140, 220));
        final star = ComputedParticle(
          renderer: (canvas, particle) {
            final progress = particle.progress;
            final alpha = progress < fadeInShare
                ? progress / fadeInShare
                : (1 - progress) / (1 - fadeInShare);
            paint.color = color.withValues(alpha: alpha.clamp(0.0, 1.0));
            canvas.save();
            canvas.rotate(spin * progress);
            canvas.drawPath(starPath, paint);
            canvas.restore();
          },
        );
        return MovingParticle(
          from: start,
          to: end,
          curve: Curves.easeOut,
          child: star,
        );
      },
    ),
  );
}

/// Creates a directed stream of circular particles from [origin] toward [target].
ParticleSystemComponent createStreamParticles({
  required Offset origin,
  required Offset target,
  required Color color,
  int count = 16,
  double lifespan = 0.55,
  math.Random? random,
}) {
  final rng = random ?? _defaultParticleRandom;
  final dir = Offset(target.dx - origin.dx, target.dy - origin.dy);
  return ParticleSystemComponent(
    position: Vector2(origin.dx, origin.dy),
    particle: Particle.generate(
      count: count,
      lifespan: lifespan,
      generator: (_) {
        final spreadX = (rng.nextDouble() - 0.5) * 80;
        final spreadY = (rng.nextDouble() - 0.5) * 80;
        return AcceleratedParticle(
          speed: Vector2(dir.dx * 1.4 + spreadX, dir.dy * 1.4 + spreadY),
          acceleration: Vector2(0, 180),
          child: CircleParticle(
            radius: 6,
            paint: Paint()..color = color,
          ),
        );
      },
    ),
  );
}

/// Creates gently rising circular particles starting at [origin].
ParticleSystemComponent createRisingParticles({
  required Offset origin,
  required Color color,
  int count = 6,
  double lifespan = 1.0,
}) {
  return ParticleSystemComponent(
    position: Vector2(origin.dx, origin.dy),
    particle: Particle.generate(
      count: count,
      lifespan: lifespan,
      generator: (index) => AcceleratedParticle(
        position: Vector2((index - count / 2) * 16, 0),
        speed: Vector2(10, -55),
        child: CircleParticle(
          radius: 5,
          paint: Paint()..color = color,
        ),
      ),
    ),
  );
}

/// Creates soft yellow rising Wind-Down sleep particles above [origin].
ParticleSystemComponent createSleepyZzzParticles({
  required Offset origin,
  int count = 6,
}) {
  return createRisingParticles(
    origin: origin.translate(0, -40),
    color: const Color(0xFFFFF59D),
    count: count,
  );
}

/// Replaces any running [ScaleEffect] on [component] with a squash-and-stretch bounce tween.
void playBounceEffect(
  PositionComponent component, {
  Vector2? targetScale,
  double duration = 0.14,
  double reverseDuration = 0.16,
}) {
  for (final effect in component.children.whereType<ScaleEffect>().toList()) {
    effect.removeFromParent();
  }
  component.scale = Vector2.all(1);
  component.add(
    ScaleEffect.to(
      targetScale ?? Vector2(1.14, 0.88),
      EffectController(
        duration: duration,
        reverseDuration: reverseDuration,
      ),
    ),
  );
}

/// Draws a pair of gentle closed crescent sleep eyes centered at [leftCenter] and [rightCenter].
void renderClosedSleepEyes(
  Canvas canvas, {
  required Offset leftCenter,
  required Offset rightCenter,
  required double radius,
  double strokeWidth = 3.0,
  Color color = const Color(0xFF1F2937),
}) {
  final eyePaint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.round;

  final eyeWidth = radius * 2;
  final eyeHeight = radius * 1.25;
  final leftRect = Rect.fromCenter(
    center: leftCenter,
    width: eyeWidth,
    height: eyeHeight,
  );
  final rightRect = Rect.fromCenter(
    center: rightCenter,
    width: eyeWidth,
    height: eyeHeight,
  );
  canvas.drawArc(leftRect, 0.15 * math.pi, 0.7 * math.pi, false, eyePaint);
  canvas.drawArc(rightRect, 0.15 * math.pi, 0.7 * math.pi, false, eyePaint);
}

/// Draws a soft yellow Wind-Down sleep `Z` glyph centered horizontally at [centerX].
void renderSleepCue(
  Canvas canvas, {
  required double centerX,
  double top = 6.0,
}) {
  final zPaint = Paint()
    ..color = const Color(0xFFFFF59D)
    ..strokeWidth = 3
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  final zPath = Path()
    ..moveTo(centerX - 8, top - 14)
    ..lineTo(centerX + 6, top - 14)
    ..lineTo(centerX - 8, top)
    ..lineTo(centerX + 6, top);
  canvas.drawPath(zPath, zPaint);
}
