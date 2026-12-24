import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/playbox_controller.dart';
import 'package:playbox/ports/ambient_port.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Decides which ambient bed plays, and how loudly, from app state.
///
/// Re-evaluates whenever the open destination or any Parent Corner setting
/// changes, and only talks to the [AmbientPort] when the result differs.
class AmbientSoundscapeController {
  /// Starts following [playbox] and [settings], driving [port].
  AmbientSoundscapeController({
    required this._port,
    required this._settings,
    required this._playbox,
  }) {
    _settings.addListener(_evaluate);
    _playbox.addListener(_evaluate);
    _evaluate();
  }

  /// Bed volume as a fraction of Master Volume.
  static const double bedVolumeScale = 0.2;

  final AmbientPort _port;
  final ParentSettingsController _settings;
  final PlayboxController _playbox;

  AmbientBed? _currentBed;
  double _currentVolume = 0;

  /// Stops following state changes. Leaves the current bed playing.
  void dispose() {
    _settings.removeListener(_evaluate);
    _playbox.removeListener(_evaluate);
  }

  AmbientBed? _desiredBed() {
    if (!_settings.ambientSoundscapesEnabled || _settings.quietMode) {
      return null;
    }
    if (_settings.windDownActive) return AmbientBed.windDown;
    final world = _playbox.activeWorld;
    if (world == null) return null;
    return switch (world.id) {
      WorldId.fireStation => AmbientBed.fireStation,
      WorldId.digSite => AmbientBed.digSite,
      WorldId.airplaneSky => AmbientBed.airplaneSky,
      WorldId.oceanReef => AmbientBed.oceanReef,
      WorldId.slimeLab => AmbientBed.slimeLab,
      WorldId.trainYard => AmbientBed.trainYard,
      WorldId.bugGarden => AmbientBed.bugGarden,
      WorldId.shapeSorter => AmbientBed.shapeSorter,
      WorldId.moveAndGo => AmbientBed.moveAndGo,
      WorldId.colorSort => AmbientBed.shapeSorter,
    };
  }

  void _evaluate() {
    final bed = _desiredBed();
    final volume = (_settings.masterVolume * bedVolumeScale).clamp(0.0, 1.0);

    if (bed == null || volume <= 0) {
      if (_currentBed != null) {
        _currentBed = null;
        _port.stopAmbient();
      }
      return;
    }
    if (bed != _currentBed) {
      _currentBed = bed;
      _currentVolume = volume;
      _port.playAmbient(bed, volume: volume);
    } else if ((volume - _currentVolume).abs() > 0.0001) {
      _currentVolume = volume;
      _port.setAmbientVolume(volume);
    }
  }
}
