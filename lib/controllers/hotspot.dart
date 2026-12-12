import 'dart:ui';

/// Moves a [Hotspot] each time its World advances.
abstract interface class HotspotMotion {
  /// Returns where a Hotspot now at [position] is after [elapsed] more time.
  Offset advance(Offset position, Duration elapsed);
}

/// An interactive target in a World: a hit area that reacts to a touch with a
/// light cue, and may move along an optional [HotspotMotion].
///
/// A World asks [contains] on finger-down, calls [react] at once, and calls
/// [cancelReaction] when that touch turns into a drag.
class Hotspot<K> {
  /// Creates a Hotspot of [kind] centred on `position` with a [size] hit
  /// area.
  ///
  /// [onReact] runs every time the Hotspot is touched, and the Hotspot stays
  /// [isReacting] for [reactionDuration] afterwards unless cancelled.
  Hotspot({
    required this.kind,
    required this._position,
    required this.size,
    required this.reactionDuration,
    required this.onReact,
    this.motion,
  });

  /// What this Hotspot is, so the World can pick its look and cue.
  final K kind;

  /// Width and height of the hit area, in virtual World units.
  final Size size;

  /// How long [isReacting] stays true after a touch.
  final Duration reactionDuration;

  /// The World's reaction to a touch, such as playing a cue.
  final void Function(Hotspot<K> hotspot) onReact;

  /// How this Hotspot moves, or null for a stationary one.
  final HotspotMotion? motion;

  Offset _position;
  DateTime? _reactingUntil;
  int _reactionCount = 0;

  /// Centre of the hit area in virtual World space.
  Offset get position => _position;

  /// The hit area in virtual World space.
  Rect get hitRect => Rect.fromCenter(
    center: _position,
    width: size.width,
    height: size.height,
  );

  /// Whether a touch at [point] lands on this Hotspot.
  bool contains(Offset point) => hitRect.contains(point);

  /// Whether this Hotspot is still showing its reaction to a touch.
  bool get isReacting => _reactingUntil != null;

  /// How many times this Hotspot has been touched, so a renderer can restart
  /// its reaction look on a fresh touch even while still reacting.
  int get reactionCount => _reactionCount;

  /// Starts this Hotspot's reaction at [now] and runs [onReact].
  void react(DateTime now) {
    _reactionCount += 1;
    _reactingUntil = now.add(reactionDuration);
    onReact(this);
  }

  /// Stops the reaction early, such as when the touch becomes a drag.
  void cancelReaction() {
    _reactingUntil = null;
  }

  /// Moves this Hotspot by [elapsed] along its [motion] and ends a reaction
  /// that has run its course by [now].
  void advance(Duration elapsed, DateTime now) {
    final motion = this.motion;
    if (motion != null) {
      _position = motion.advance(_position, elapsed);
    }
    final until = _reactingUntil;
    if (until != null && !now.isBefore(until)) {
      _reactingUntil = null;
    }
  }
}
