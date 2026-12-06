/// Edge port for offline key-value settings persistence.
abstract interface class SettingsStore {
  double? getDouble(String key);
  void setDouble(String key, double value);

  bool? getBool(String key);
  void setBool(String key, bool value);

  int? getInt(String key);
  void setInt(String key, int value);

  String? getString(String key);
  void setString(String key, String value);

  void remove(String key);
}

/// In-memory [SettingsStore] adapter for tests and ephemeral sessions.
class InMemorySettingsStore implements SettingsStore {
  final Map<String, Object> _values = {};

  @override
  double? getDouble(String key) => _values[key] as double?;

  @override
  void setDouble(String key, double value) {
    _values[key] = value;
  }

  @override
  bool? getBool(String key) => _values[key] as bool?;

  @override
  void setBool(String key, bool value) {
    _values[key] = value;
  }

  @override
  int? getInt(String key) => _values[key] as int?;

  @override
  void setInt(String key, int value) {
    _values[key] = value;
  }

  @override
  String? getString(String key) => _values[key] as String?;

  @override
  void setString(String key, String value) {
    _values[key] = value;
  }

  @override
  void remove(String key) {
    _values.remove(key);
  }
}
