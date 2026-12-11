import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';

/// Decorates an [AudioPort] with Master Volume scaling and Quiet Mode filtering.
class RoutedAudioPort implements AudioPort {
  /// Creates a routed audio port wrapping [delegate] with [settings].
  RoutedAudioPort({required this._delegate, required this._settings});

  /// Relative volume multiplier applied to all non-alert sounds in Quiet Mode.
  static const double quietModeScale = 0.65;

  /// Relative volume multiplier applied to spoken prompts in Quiet Mode.
  static const double quietModeSpokenScale = 0.5;

  final AudioPort _delegate;
  final ParentSettingsController _settings;

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {
    if (_settings.quietMode && intensity == SoundIntensity.loudAlert) {
      return;
    }
    final quietScale = _quietScaleFor(intensity);
    final scaledVolume = (volume * quietScale * _settings.masterVolume).clamp(
      0.0,
      1.0,
    );
    _delegate.play(cue, intensity: intensity, volume: scaledVolume);
  }

  double _quietScaleFor(SoundIntensity intensity) {
    if (!_settings.quietMode) return 1.0;
    return intensity == SoundIntensity.spokenPrompt
        ? quietModeSpokenScale
        : quietModeScale;
  }
}
