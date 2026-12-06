import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Pure Dart controller for an active World's simulation state and viewport bounds.
class WorldController extends ChangeNotifier {
  WorldController({
    required this.definition,
    required this.settings,
    this._parentSettings,
    this._audio = const SilentAudioPort(),
  }) : _wasSleeping = _parentSettings?.windDownActive ?? false {
    _parentSettings?.addListener(_handleParentSettingsChanged);
  }

  final WorldDefinition definition;
  final SettingsStore settings;
  final ParentSettingsController? _parentSettings;
  final AudioPort _audio;

  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;

  /// Fixed virtual landscape viewport size for the World canvas.
  Size get viewportSize =>
      Size(definition.virtualWidth, definition.virtualHeight);

  /// Virtual coordinate bounds `(0, 0, virtualWidth, virtualHeight)`.
  Rect get bounds =>
      Rect.fromLTWH(0, 0, definition.virtualWidth, definition.virtualHeight);

  /// Whether Wind-Down has dimmed the World and put Toys to sleep.
  bool get isSleeping => _parentSettings?.windDownActive ?? false;

  /// Handles a child interaction while the World is in Wind-Down sleep mode.
  void interactDuringSleep() {
    if (!isSleeping) return;
    final cue =
        _nextSleepCueIsChime ? SoundCue.windDownChime : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, intensity: SoundIntensity.standard);
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = isSleeping;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;
    notifyListeners();
  }

  @override
  void dispose() {
    _parentSettings?.removeListener(_handleParentSettingsChanged);
    super.dispose();
  }
}
