import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/painted_backdrop.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Region of the Airplane Sky backdrop that is open sky, in stage pixels.
///
/// It sits above the hills, and clear of the Home button and the Parent Gate.
const Rect airplaneSkyOpenSky = Rect.fromLTRB(150, 20, 1216, 520);

/// Colour the Airplane Sky sky, sun and hills are modulated toward at full
/// Wind-Down.
const Color airplaneSkyNightTint = Color(0xFF4A5A7A);

/// Centre of the sun, in stage pixels.
const Offset airplaneSkySunCenter = Offset(330, 170);

/// Width the sun is drawn at, in stage pixels.
const double airplaneSkySunWidth = 150;

/// Stage y of the top edge of the far hills.
const double airplaneSkyFarHillsTop = 720;

/// Stage y of the top edge of the near hills.
const double airplaneSkyNearHillsTop = 850;

/// How far the far hills move for each pixel the sky scrolls.
const double airplaneSkyFarHillsFactor = 0.25;

/// How far the near hills move for each pixel the sky scrolls.
const double airplaneSkyNearHillsFactor = 0.55;

final Float64List _identityMatrix = Float64List(16)
  ..[0] = 1
  ..[5] = 1
  ..[10] = 1
  ..[15] = 1;

/// Painted Airplane Sky that fills the stage behind every other layer.
class AirplaneSkyBackdrop extends PaintedBackdrop {
  /// Creates a backdrop covering [size], dimmed by [nightness] (0 day, 1 night).
  AirplaneSkyBackdrop({required super.size, required super.nightness});

  @override
  String get spriteAssetFile => WorldAssets.airplaneSkyBackdrop;

  @override
  Paint paintFor(double nightness) =>
      nightTintPaint(nightness, airplaneSkyNightTint);
}

/// The painted sun, which fades out as Wind-Down deepens.
class SkySunComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader {
  /// Creates a sun dimmed and faded by [nightness] (0 day, 1 night).
  SkySunComponent({required this.nightness})
    : super(
        position: Vector2(airplaneSkySunCenter.dx, airplaneSkySunCenter.dy),
      );

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  @override
  String get spriteAssetFile => WorldAssets.airplaneSkySun;

  @override
  void render(Canvas canvas) {
    final sun = sprite;
    if (sun == null) return;
    final night = nightness();
    final height = airplaneSkySunWidth * sun.srcSize.y / sun.srcSize.x;
    sun.render(
      canvas,
      size: Vector2(airplaneSkySunWidth, height),
      anchor: Anchor.center,
      overridePaint: nightTintPaint(
        night,
        airplaneSkyNightTint,
        opacity: 1 - night,
      ),
    );
  }
}

/// A strip of painted hills that repeats sideways and scrolls with the sky.
///
/// The strip is drawn as one repeating [ImageShader], so two copies side by
/// side can't show a hairline between them.
class ScrollingHillsComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader {
  /// Creates hills from [imageFile] whose top edge sits at [top] and whose
  /// bottom edge reaches the bottom of a stage of [size].
  ///
  /// The hills move [factor] pixels for each pixel [scroll] returns.
  ScrollingHillsComponent({
    required this.imageFile,
    required Size size,
    required this.top,
    required this.factor,
    required this.scroll,
    required this.nightness,
  }) : super(size: Vector2(size.width, size.height));

  /// Filename of the hills strip, relative to [WorldAssets.imagePrefix].
  final String imageFile;

  /// Stage y of the top edge of the hills.
  final double top;

  /// Pixels the hills move for each pixel the sky scrolls.
  final double factor;

  /// Returns how far the sky has scrolled, in stage pixels.
  final double Function() scroll;

  /// Returns the current 0-1 Wind-Down dimming.
  final double Function() nightness;

  ImageShader? _shader;

  @override
  String get spriteAssetFile => imageFile;

  /// Whether the shader has been built and not yet released, for tests.
  @visibleForTesting
  bool get hasShader => _shader != null;

  /// Releases the shader. The game calls it, because Flame doesn't call this
  /// component's own [onRemove] when the World closes.
  void disposeShader() {
    _shader?.dispose();
    _shader = null;
  }

  @override
  void render(Canvas canvas) {
    final strip = sprite;
    if (strip == null) return;
    final shader = _shader ??= ImageShader(
      strip.image,
      TileMode.repeated,
      TileMode.clamp,
      _identityMatrix,
      filterQuality: FilterQuality.medium,
    );
    final shift = scroll() * factor % strip.image.width;
    final paint = nightTintPaint(nightness(), airplaneSkyNightTint)
      ..shader = shader;
    final covered = Rect.fromLTWH(shift - 1, 0, size.x + 2, size.y - top + 1);
    canvas
      ..save()
      ..translate(-shift, top)
      ..drawRect(covered, paint)
      ..restore();
  }
}
