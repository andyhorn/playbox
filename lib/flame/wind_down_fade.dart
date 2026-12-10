import 'package:flutter/animation.dart';

/// Seconds a World takes to fade into or out of Wind-Down.
const double windDownFadeSeconds = 2.5;

/// Eases a World's visuals into and out of Wind-Down instead of switching.
class WindDownFade {
  /// Creates a fade that starts fully dimmed when [isSleeping] is true.
  WindDownFade({required this.isSleeping, this.duration = windDownFadeSeconds})
    : _progress = isSleeping() ? 1 : 0;

  /// Returns whether the World is currently in Wind-Down.
  final bool Function() isSleeping;

  /// Seconds a full fade takes.
  final double duration;

  double _progress;

  /// The eased 0-1 dimming: 0 is day and 1 is full night.
  double get nightness => Curves.easeInOut.transform(_progress);

  /// Moves toward the current Wind-Down state by [dt] seconds.
  ///
  /// Reverses from the current value if the state changed mid-fade.
  void advance(double dt) {
    final target = isSleeping() ? 1.0 : 0.0;
    final step = dt / duration;
    if (_progress < target) {
      _progress = (_progress + step).clamp(0.0, target);
    } else if (_progress > target) {
      _progress = (_progress - step).clamp(target, 1.0);
    }
  }
}
