import 'package:flutter/foundation.dart';
import 'package:playbox/ports/clock.dart';

/// Pure Dart controller for two-tap confirmation (tap to arm, tap again to confirm).
class TapConfirmController extends ChangeNotifier {
  /// Creates a controller that stays armed for [armDuration] after the first tap.
  TapConfirmController({
    required this._clock,
    required this._armDuration,
    this._onConfirmed,
  });

  final Clock _clock;
  final Duration _armDuration;
  final VoidCallback? _onConfirmed;

  DateTime? _armedAt;
  Duration _elapsed = Duration.zero;
  double _remainingProgress = 0.0;
  bool _confirmed = false;

  /// Whether the first tap has armed the control and a second tap will confirm.
  bool get isArmed => _armedAt != null;

  /// Remaining armed window normalized in `[0.0, 1.0]` (`0.0` when disarmed).
  double get remainingProgress => _remainingProgress;

  /// Elapsed duration since the control was armed (`Duration.zero` when disarmed).
  Duration get elapsed => _elapsed;

  /// Whether the most recent interaction completed confirmation.
  bool get isConfirmed => _confirmed;

  bool _isExpired(DateTime now) {
    final armedAt = _armedAt;
    if (armedAt == null) return true;
    if (_armDuration <= Duration.zero) return true;
    return now.difference(armedAt) >= _armDuration;
  }

  /// Registers a completed tap: arms on first tap, confirms on second tap before timeout.
  void tap() {
    final now = _clock.now();
    if (_armedAt != null && !_isExpired(now)) {
      _armedAt = null;
      _elapsed = Duration.zero;
      _remainingProgress = 0.0;
      _confirmed = true;
      notifyListeners();
      _onConfirmed?.call();
      return;
    }

    if (_armDuration <= Duration.zero) {
      _armedAt = null;
      _elapsed = Duration.zero;
      _remainingProgress = 0.0;
      _confirmed = true;
      notifyListeners();
      _onConfirmed?.call();
      return;
    }

    _armedAt = now;
    _elapsed = Duration.zero;
    _remainingProgress = 1.0;
    _confirmed = false;
    notifyListeners();
  }

  /// Advances the armed countdown against [Clock.now] and disarms when expired.
  void advance() {
    final armedAt = _armedAt;
    if (armedAt == null) return;

    final rawElapsed = _clock.now().difference(armedAt);
    final clampedElapsed = rawElapsed < Duration.zero
        ? Duration.zero
        : rawElapsed;

    if (clampedElapsed >= _armDuration) {
      _armedAt = null;
      _elapsed = Duration.zero;
      _remainingProgress = 0.0;
      notifyListeners();
      return;
    }

    final totalMicros = _armDuration.inMicroseconds;
    final nextProgress = totalMicros <= 0
        ? 0.0
        : (1.0 - clampedElapsed.inMicroseconds / totalMicros).clamp(0.0, 1.0);

    if (nextProgress == _remainingProgress && clampedElapsed == _elapsed) {
      return;
    }

    _elapsed = clampedElapsed;
    _remainingProgress = nextProgress;
    notifyListeners();
  }

  /// Disarms the control and clears any confirmation state.
  void reset() {
    if (_armedAt == null &&
        _elapsed == Duration.zero &&
        _remainingProgress == 0.0 &&
        !_confirmed) {
      return;
    }
    _armedAt = null;
    _elapsed = Duration.zero;
    _remainingProgress = 0.0;
    _confirmed = false;
    notifyListeners();
  }
}
