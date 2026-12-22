import 'dart:ui';

import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/painted_backdrop.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Region of the Ocean Reef upper water clear of the Home button and Parent Gate.
const Rect oceanReefOpenWater = Rect.fromLTRB(150, 24, 1216, 260);

/// Mid-water region where soft daytime underwater shimmer motes drift.
const Rect oceanReefShimmerRegion = Rect.fromLTRB(80, 220, 1286, 740);

/// Deep moonlit ocean tint blended into the Ocean Reef backdrop during Wind-Down.
const Color oceanReefNightTint = Color(0xFF28415F);

/// Painted underwater Ocean Reef scene filling the stage behind all reef layers.
class OceanReefBackdrop extends PaintedBackdrop {
  /// Creates an Ocean Reef backdrop covering [size], dimmed by [nightness].
  OceanReefBackdrop({required super.size, required super.nightness});

  @override
  String get spriteAssetFile => WorldAssets.oceanReefBackdrop;

  @override
  Paint paintFor(double nightness) =>
      nightTintPaint(nightness, oceanReefNightTint);
}
