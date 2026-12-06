import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';

/// Decorates an [AudioPort] with Master Volume scaling and Quiet Mode filtering.
class RoutedAudioPort implements AudioPort {
  RoutedAudioPort({
    required this._delegate,
    required this._settings,
  });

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
    final scaledVolume = (volume * _settings.masterVolume).clamp(0.0, 1.0);
    _delegate.play(cue, intensity: intensity, volume: scaledVolume);
  }
}
