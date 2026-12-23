import 'package:flutter/widgets.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Default opacity of the paper grain drawn over sandbox Worlds.
const double worldGrainOpacity = 0.3;

/// A tiled paper-grain texture drawn over a screen that ignores all touches.
///
/// Place it with `Positioned.fill` inside a `Stack`, or directly as a child of
/// a `Stack` with `StackFit.expand`, so it covers the whole screen.
class PaperGrainOverlay extends StatelessWidget {
  /// Creates a paper-grain overlay drawn at [opacity].
  const PaperGrainOverlay({super.key, this.opacity = worldGrainOpacity});

  /// How opaque the grain texture is, from 0 (invisible) to 1 (solid).
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: const AssetImage(WorldAssets.paperGrainAsset),
              repeat: ImageRepeat.repeat,
              opacity: opacity,
            ),
          ),
        ),
      ),
    );
  }
}
