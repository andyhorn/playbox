import 'dart:async';

import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/voice_port.dart';

/// Decorates a [VoicePort] with Master Volume scaling and Quiet Mode attenuation.
///
/// Applies `masterVolume * (quietMode ? 0.65 : 1.0)` and pushes volume updates
/// live to the delegate whenever [ParentSettingsController] changes.
class RoutedVoicePort implements VoicePort {
  /// Creates a routed voice port wrapping [delegate] with [settings].
  RoutedVoicePort({
    required this._delegate,
    required this._settings,
  }) {
    _lastAppliedVolume = effectiveVolume;
    unawaited(_delegate.setVolume(_lastAppliedVolume));
    _settings.addListener(_onSettingsChanged);
  }

  /// Relative volume multiplier applied to spoken voice in Quiet Mode.
  static const double quietModeScale = 0.65;

  final VoicePort _delegate;
  final ParentSettingsController _settings;
  late double _lastAppliedVolume;
  bool _disposed = false;

  /// Effective playback volume (`0.0–1.0`) given current Parent Corner settings.
  double get effectiveVolume {
    final quietScale = _settings.quietMode ? quietModeScale : 1.0;
    return (_settings.masterVolume * quietScale).clamp(0.0, 1.0).toDouble();
  }

  void _onSettingsChanged() {
    if (_disposed) return;
    final next = effectiveVolume;
    if ((next - _lastAppliedVolume).abs() > 0.0001) {
      _lastAppliedVolume = next;
      unawaited(_delegate.setVolume(next));
    }
  }

  @override
  Future<VoicePlayResult> speak(VoiceCue cue) async {
    final targetVolume = effectiveVolume;
    if ((targetVolume - _lastAppliedVolume).abs() > 0.0001) {
      _lastAppliedVolume = targetVolume;
      await _delegate.setVolume(targetVolume);
    }
    if (targetVolume <= 0) {
      return VoicePlayResult.completed;
    }
    return _delegate.speak(cue);
  }

  @override
  Future<void> stop() => _delegate.stop();

  @override
  Future<void> setVolume(double volume) => _delegate.setVolume(volume);

  /// Unsubscribes from [ParentSettingsController] updates.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _settings.removeListener(_onSettingsChanged);
  }
}
