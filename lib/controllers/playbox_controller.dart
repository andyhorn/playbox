import 'package:flutter/foundation.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Currently open Playbox destination outside the Home Hub.
sealed class ActiveDestination {
  const ActiveDestination();
}

/// Active destination representing a Playbox World.
final class ActiveWorld extends ActiveDestination {
  const ActiveWorld(this.world);

  final WorldDefinition world;

  @override
  bool operator ==(Object other) =>
      other is ActiveWorld && other.world.id == world.id;

  @override
  int get hashCode => Object.hash(ActiveWorld, world.id);
}

/// Active destination representing a Playbox Letters & Numbers Activity.
final class ActiveActivity extends ActiveDestination {
  const ActiveActivity(this.activity);

  final ActivityDefinition activity;

  @override
  bool operator ==(Object other) =>
      other is ActiveActivity && other.activity.id == activity.id;

  @override
  int get hashCode => Object.hash(ActiveActivity, activity.id);
}

/// Wind-Down entry chime is a calm acknowledgement, not an attention cue.
const double _windDownEntryChimeVolume = 0.35;

/// Controls navigation between the Home Hub, Worlds, and Activities.
class PlayboxController extends ChangeNotifier {
  PlayboxController({
    required this._audio,
    this._parentSettings,
    List<WorldDefinition> worlds = WorldRegistry.allWorlds,
    List<ActivityDefinition> activities = ActivityRegistry.allActivities,
  }) : _worlds = List.unmodifiable(worlds),
       _activities = List.unmodifiable(activities);

  final AudioPort _audio;
  final ParentSettingsController? _parentSettings;
  final List<WorldDefinition> _worlds;
  final List<ActivityDefinition> _activities;
  ActiveDestination? _activeDestination;

  /// Available Worlds displayed in the Home Hub.
  List<WorldDefinition> get worlds => _worlds;

  /// Available v2 Activities.
  List<ActivityDefinition> get activities => _activities;

  /// Currently open destination, or `null` when viewing the Home Hub.
  ActiveDestination? get activeDestination => _activeDestination;

  /// Currently open World, or `null` when viewing the Home Hub or an Activity.
  WorldDefinition? get activeWorld => switch (_activeDestination) {
    ActiveWorld(:final world) => world,
    _ => null,
  };

  /// Currently open Activity, or `null` when viewing the Home Hub or a World.
  ActivityDefinition? get activeActivity => switch (_activeDestination) {
    ActiveActivity(:final activity) => activity,
    _ => null,
  };

  /// Plays the World's signature sound and opens [id].
  ///
  /// Ignored while another destination is already open.
  void enterWorld(WorldId id) {
    if (_activeDestination != null) return;
    final world = _worlds.firstWhere((item) => item.id == id);
    if (_parentSettings?.windDownActive ?? false) {
      _audio.play(
        SoundCue.windDownChime,
        intensity: SoundIntensity.standard,
        volume: _windDownEntryChimeVolume,
      );
    } else {
      _audio.play(world.entrySound, intensity: world.entrySoundIntensity);
      if (world.greetingVoice case final greeting?) {
        _audio.play(greeting, intensity: SoundIntensity.spokenPrompt);
      }
    }
    _activeDestination = ActiveWorld(world);
    notifyListeners();
  }

  /// Plays the Activity's entry chime and opens [id].
  ///
  /// Ignored while another destination is already open.
  void enterActivity(ActivityId id) {
    if (_activeDestination != null) return;
    final activity = _activities.firstWhere((item) => item.id == id);
    if (_parentSettings?.windDownActive ?? false) {
      _audio.play(
        SoundCue.windDownChime,
        intensity: SoundIntensity.standard,
        volume: _windDownEntryChimeVolume,
      );
    } else {
      _audio.play(activity.entrySound, intensity: SoundIntensity.standard);
    }
    _activeDestination = ActiveActivity(activity);
    notifyListeners();
  }

  /// Exits the active World or Activity and returns to the Home Hub.
  void returnToHomeHub() {
    if (_activeDestination == null) return;
    _activeDestination = null;
    notifyListeners();
  }
}
