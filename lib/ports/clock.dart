/// Edge port for reading wall/monotonic timestamps.
abstract interface class Clock {
  /// Returns the current timestamp.
  DateTime now();
}

/// Default [Clock] backed by [DateTime.now].
class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();
}
