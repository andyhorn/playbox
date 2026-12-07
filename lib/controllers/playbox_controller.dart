import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Controls navigation between the Home Hub and the active World.
class PlayboxController extends ChangeNotifier {
  PlayboxController({
    required this._audio,
    this._parentSettings,
    List<WorldDefinition> worlds = WorldRegistry.allWorlds,
  }) : _worlds = List.unmodifiable(worlds);

  final AudioPort _audio;
  final ParentSettingsController? _parentSettings;
  final List<WorldDefinition> _worlds;
  WorldDefinition? _activeWorld;

  /// Available Worlds displayed in the Home Hub.
  List<WorldDefinition> get worlds => _worlds;

  /// Currently open World, or `null` when viewing the Home Hub.
  WorldDefinition? get activeWorld => _activeWorld;

  /// Plays the World's signature sound and opens [id].
  ///
  /// Ignored while another World is already open.
  void enterWorld(WorldId id) {
    if (_activeWorld != null) return;
    final world = _worlds.firstWhere((item) => item.id == id);
    if (_parentSettings?.windDownActive ?? false) {
      _audio.play(SoundCue.windDownChime, intensity: SoundIntensity.standard);
    } else {
      _audio.play(world.entrySound, intensity: world.entrySoundIntensity);
    }
    _activeWorld = world;
    notifyListeners();
  }

  /// Exits the active World and returns to the Home Hub.
  void returnToHomeHub() {
    if (_activeWorld == null) return;
    _activeWorld = null;
    notifyListeners();
  }
}
