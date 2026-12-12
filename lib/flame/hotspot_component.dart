import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/controllers/hotspot.dart';

/// Draws a [Hotspot] in a Flame World: it follows the Hotspot's position
/// every frame and calls [onReactionStarted] each time the Hotspot is touched.
abstract class HotspotComponent<K> extends PositionComponent
    with HasGameReference<FlameGame> {
  /// Creates a component of [size] centred on [hotspot].
  HotspotComponent({required this.hotspot, required Vector2 size})
    : _seenReactions = hotspot.reactionCount,
      super(
        size: size,
        anchor: Anchor.center,
        position: Vector2(hotspot.position.dx, hotspot.position.dy),
      );

  /// Moves larger than this in one frame are jumps, such as a car wrapping
  /// back to the start of its lane, and do not turn the art around.
  static const double _maxFrameMove = 200;

  /// The Hotspot this component draws.
  final Hotspot<K> hotspot;

  int _seenReactions;
  bool _isHeadingLeft = false;

  /// Whether the Hotspot last moved to the left.
  bool get isHeadingLeft => _isHeadingLeft;

  /// Starts the reaction look, such as a bounce or a wave.
  void onReactionStarted() {}

  @override
  void update(double dt) {
    super.update(dt);
    _followHotspot();
    if (hotspot.reactionCount != _seenReactions) {
      _seenReactions = hotspot.reactionCount;
      onReactionStarted();
    }
  }

  void _followHotspot() {
    final target = hotspot.position;
    final move = target.dx - position.x;
    if (move != 0 && move.abs() < _maxFrameMove) {
      _isHeadingLeft = move < 0;
    }
    position.setValues(target.dx, target.dy);
  }
}
