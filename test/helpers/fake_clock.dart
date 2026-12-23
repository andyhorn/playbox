import 'package:playbox/ports/clock.dart';

/// Controllable [Clock] fake for unit and widget tests.
class FakeClock implements Clock {
  /// Creates a fake clock starting at [_now].
  FakeClock(this._now);

  DateTime _now;

  /// Advances the current time by [delta].
  void advance(Duration delta) {
    _now = _now.add(delta);
  }

  @override
  DateTime now() => _now;
}
