import 'dart:async';

import 'package:playbox/ports/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistent [SettingsStore] adapter backed by [SharedPreferences].
class SharedPreferencesSettingsStore implements SettingsStore {
  SharedPreferencesSettingsStore(this._preferences);

  final SharedPreferences _preferences;

  /// Loads [SharedPreferences] and creates a [SharedPreferencesSettingsStore].
  static Future<SharedPreferencesSettingsStore> create() async {
    final preferences = await SharedPreferences.getInstance();
    return SharedPreferencesSettingsStore(preferences);
  }

  @override
  double? getDouble(String key) => _preferences.getDouble(key);

  @override
  void setDouble(String key, double value) {
    unawaited(_preferences.setDouble(key, value));
  }

  @override
  bool? getBool(String key) => _preferences.getBool(key);

  @override
  void setBool(String key, bool value) {
    unawaited(_preferences.setBool(key, value));
  }

  @override
  int? getInt(String key) => _preferences.getInt(key);

  @override
  void setInt(String key, int value) {
    unawaited(_preferences.setInt(key, value));
  }

  @override
  String? getString(String key) => _preferences.getString(key);

  @override
  void setString(String key, String value) {
    unawaited(_preferences.setString(key, value));
  }

  @override
  void remove(String key) {
    unawaited(_preferences.remove(key));
  }
}
