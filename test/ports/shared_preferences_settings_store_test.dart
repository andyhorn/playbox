import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/ports/shared_preferences_settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('SharedPreferencesSettingsStore persists and removes typed values across instances', () async {
    SharedPreferences.setMockInitialValues({});
    final first = await SharedPreferencesSettingsStore.create();

    first.setDouble('masterVolume', 0.45);
    first.setBool('quietMode', true);
    first.setInt('windDownTargetEpochMs', 1796572800000);
    first.setString('windDownTriggeredDateIso', '2026-12-06');

    final second = await SharedPreferencesSettingsStore.create();
    expect(second.getDouble('masterVolume'), equals(0.45));
    expect(second.getBool('quietMode'), isTrue);
    expect(second.getInt('windDownTargetEpochMs'), equals(1796572800000));
    expect(second.getString('windDownTriggeredDateIso'), equals('2026-12-06'));

    second.remove('windDownTargetEpochMs');
    second.remove('windDownTriggeredDateIso');

    final third = await SharedPreferencesSettingsStore.create();
    expect(third.getInt('windDownTargetEpochMs'), isNull);
    expect(third.getString('windDownTriggeredDateIso'), isNull);
  });
}
