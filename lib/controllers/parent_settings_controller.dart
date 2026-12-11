import 'package:flutter/foundation.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';

/// Persistence keys used by [ParentSettingsController].
abstract final class ParentSettingsKeys {
  static const String masterVolume = 'masterVolume';
  static const String quietMode = 'quietMode';
  static const String ambientSoundscapesEnabled = 'ambientSoundscapesEnabled';
  static const String windDownActive = 'windDownActive';
  static const String windDownTargetEpochMs = 'windDownTargetEpochMs';
  static const String windDownTriggeredDateIso = 'windDownTriggeredDateIso';
}

/// Pure Dart controller for Master Volume, Quiet Mode, and Wind-Down state.
class ParentSettingsController extends ChangeNotifier {
  ParentSettingsController({
    required SettingsStore settings,
    required this._clock,
  })  : _settings = settings,
        _masterVolume =
            (settings.getDouble(ParentSettingsKeys.masterVolume) ?? 1.0)
                .clamp(0.0, 1.0),
        _quietMode = settings.getBool(ParentSettingsKeys.quietMode) ?? false,
        _ambientSoundscapesEnabled =
            settings.getBool(ParentSettingsKeys.ambientSoundscapesEnabled) ??
                true,
        _windDownActive =
            settings.getBool(ParentSettingsKeys.windDownActive) ?? false,
        _windDownTargetEpochMs =
            settings.getInt(ParentSettingsKeys.windDownTargetEpochMs),
        _windDownTriggeredDateIso =
            settings.getString(ParentSettingsKeys.windDownTriggeredDateIso) {
    _evaluateWindDown(notify: false);
  }

  final SettingsStore _settings;
  final Clock _clock;

  double _masterVolume;
  bool _quietMode;
  bool _ambientSoundscapesEnabled;
  bool _windDownActive;
  bool _windDownTriggeredImmediately = false;
  int? _windDownTargetEpochMs;
  String? _windDownTriggeredDateIso;

  /// Master audio volume in `[0.0, 1.0]`.
  double get masterVolume => _masterVolume;

  /// Whether Quiet Mode is enabled to suppress loud alerts.
  bool get quietMode => _quietMode;

  /// Whether looping ambient soundscape beds may play (default `true`).
  bool get ambientSoundscapesEnabled => _ambientSoundscapesEnabled;

  /// Whether Wind-Down sleep mode is currently active.
  bool get windDownActive => _windDownActive;

  /// Whether active Wind-Down was triggered immediately via [triggerWindDownNow]
  /// rather than by a scheduled countdown expiring.
  bool get windDownTriggeredImmediately => _windDownTriggeredImmediately;

  /// Remaining time on a scheduled Wind-Down countdown, or `null` if none.
  Duration? get windDownRemaining {
    final targetEpochMs = _windDownTargetEpochMs;
    if (_windDownActive || targetEpochMs == null) return null;
    final remainingMs = targetEpochMs - _clock.now().millisecondsSinceEpoch;
    if (remainingMs <= 0) return Duration.zero;
    return Duration(milliseconds: remainingMs);
  }

  /// Sets [masterVolume], clamped to `[0.0, 1.0]`, and persists it.
  void setMasterVolume(double value) {
    final clamped = value.clamp(0.0, 1.0);
    if (clamped == _masterVolume) return;
    _masterVolume = clamped;
    _settings.setDouble(ParentSettingsKeys.masterVolume, clamped);
    notifyListeners();
  }

  /// Enables or disables Quiet Mode and persists the setting.
  void setQuietMode(bool enabled) {
    if (enabled == _quietMode) return;
    _quietMode = enabled;
    _settings.setBool(ParentSettingsKeys.quietMode, enabled);
    notifyListeners();
  }

  /// Enables or disables ambient soundscapes and persists the setting.
  void setAmbientSoundscapesEnabled(bool enabled) {
    if (enabled == _ambientSoundscapesEnabled) return;
    _ambientSoundscapesEnabled = enabled;
    _settings.setBool(ParentSettingsKeys.ambientSoundscapesEnabled, enabled);
    notifyListeners();
  }

  /// Schedules Wind-Down to activate after [duration].
  void startWindDown(Duration duration) {
    if (duration <= Duration.zero) {
      triggerWindDownNow();
      return;
    }
    final now = _clock.now();
    final target = now.add(duration);
    final scheduledDateIso = _formatLocalDate(now);
    _windDownActive = false;
    _windDownTriggeredImmediately = false;
    _windDownTargetEpochMs = target.millisecondsSinceEpoch;
    _windDownTriggeredDateIso = scheduledDateIso;
    _settings.setBool(ParentSettingsKeys.windDownActive, false);
    _settings.setInt(
      ParentSettingsKeys.windDownTargetEpochMs,
      _windDownTargetEpochMs!,
    );
    _settings.setString(
      ParentSettingsKeys.windDownTriggeredDateIso,
      scheduledDateIso,
    );
    notifyListeners();
  }

  /// Activates Wind-Down immediately and persists it.
  void triggerWindDownNow() {
    _windDownTriggeredImmediately = true;
    _activateWindDown(dateIso: _formatLocalDate(_clock.now()), notify: true);
  }

  /// Clears active Wind-Down and returns the app to awake play.
  void wakeUp() {
    _clearWindDown(notify: true);
  }

  /// Cancels a pending Wind-Down countdown before it activates.
  void cancelWindDown() {
    _clearWindDown(notify: true);
  }

  /// Advances Wind-Down countdown and new-day reset evaluation against [Clock.now].
  void tick() {
    _evaluateWindDown(notify: true);
  }

  void _activateWindDown({required String dateIso, required bool notify}) {
    _windDownActive = true;
    _windDownTargetEpochMs = null;
    _windDownTriggeredDateIso = dateIso;
    _settings.setBool(ParentSettingsKeys.windDownActive, true);
    _settings.remove(ParentSettingsKeys.windDownTargetEpochMs);
    _settings.setString(
      ParentSettingsKeys.windDownTriggeredDateIso,
      dateIso,
    );
    if (notify) {
      notifyListeners();
    }
  }

  void _clearWindDown({required bool notify}) {
    final hadState =
        _windDownActive ||
        _windDownTriggeredImmediately ||
        _windDownTargetEpochMs != null ||
        _windDownTriggeredDateIso != null;
    if (!hadState) return;
    _windDownActive = false;
    _windDownTriggeredImmediately = false;
    _windDownTargetEpochMs = null;
    _windDownTriggeredDateIso = null;
    _settings.setBool(ParentSettingsKeys.windDownActive, false);
    _settings.remove(ParentSettingsKeys.windDownTargetEpochMs);
    _settings.remove(ParentSettingsKeys.windDownTriggeredDateIso);
    if (notify) {
      notifyListeners();
    }
  }

  void _evaluateWindDown({required bool notify}) {
    final todayIso = _formatLocalDate(_clock.now());
    if (_windDownTriggeredDateIso != null &&
        _windDownTriggeredDateIso != todayIso) {
      _clearWindDown(notify: notify);
      return;
    }

    if (_windDownActive) return;

    final targetEpochMs = _windDownTargetEpochMs;
    if (targetEpochMs == null) return;

    if (_clock.now().millisecondsSinceEpoch < targetEpochMs) {
      if (notify) {
        notifyListeners();
      }
      return;
    }

    _windDownTriggeredImmediately = false;
    _activateWindDown(dateIso: todayIso, notify: notify);
  }

  static String _formatLocalDate(DateTime dateTime) {
    final year = dateTime.year.toString().padLeft(4, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final day = dateTime.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
