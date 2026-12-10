import 'package:flutter/foundation.dart';
import 'package:playbox/ports/clock.dart';

/// Pure Dart controller for continuous press-and-hold gestures (e.g., 3.0s Parent Gate hold).
class HoldController extends ChangeNotifier {
  HoldController({
    required this._clock,
    required this._duration,
    this._onCompleted,
  });

  final Clock _clock;
  final Duration _duration;
  final VoidCallback? _onCompleted;

  DateTime? _startedAt;
  double _progress = 0.0;
  bool _completed = false;

  /// Whether the user is currently holding the control.
  bool get isHolding => _startedAt != null;

  /// Normalized hold progress in `[0.0, 1.0]`.
  double get progress => _progress;

  /// Whether the current hold reached [duration].
  bool get isCompleted => _completed;

  /// Starts tracking a new continuous hold.
  void beginHold() {
    _startedAt = _clock.now();
    _progress = 0.0;
    _completed = false;
    notifyListeners();
  }

  /// Updates hold progress against [Clock.now] and fires completion once at 1.0.
  void advance() {
    final startedAt = _startedAt;
    if (startedAt == null || _completed) return;

    final elapsedMs = _clock.now().difference(startedAt).inMilliseconds;
    final targetMs = _duration.inMilliseconds;
    final nextProgress = targetMs <= 0
        ? 1.0
        : (elapsedMs / targetMs).clamp(0.0, 1.0);
    final completedNow = nextProgress >= 1.0;

    if (nextProgress == _progress && !completedNow) return;

    _progress = nextProgress;
    if (completedNow) {
      _completed = true;
    }
    notifyListeners();

    if (completedNow) {
      _onCompleted?.call();
    }
  }

  /// Cancels an active hold and resets progress to zero.
  void cancel() {
    if (_startedAt == null && _progress == 0.0 && !_completed) return;
    _startedAt = null;
    _progress = 0.0;
    _completed = false;
    notifyListeners();
  }
}
