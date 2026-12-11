import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/activity_settings_controller.dart';
import 'package:playbox/ports/settings_store.dart';

class _RecordingSettingsStore extends InMemorySettingsStore {
  int writeCount = 0;

  @override
  void setDouble(String key, double value) {
    writeCount++;
    super.setDouble(key, value);
  }

  @override
  void setBool(String key, bool value) {
    writeCount++;
    super.setBool(key, value);
  }

  @override
  void setInt(String key, int value) {
    writeCount++;
    super.setInt(key, value);
  }

  @override
  void setString(String key, String value) {
    writeCount++;
    super.setString(key, value);
  }

  @override
  void remove(String key) {
    writeCount++;
    super.remove(key);
  }
}

void main() {
  test(
    'defaults to uppercase, letterName, and oneToFive with zero writes on construction',
    () {
      final store = _RecordingSettingsStore();
      final controller = ActivitySettingsController(settings: store);
      addTearDown(controller.dispose);

      expect(controller.letterCase, equals(LetterCase.uppercase));
      expect(controller.letterPromptMode, equals(LetterPromptMode.letterName));
      expect(controller.numberRange, equals(NumberRange.oneToFive));
      expect(store.writeCount, equals(0));
    },
  );

  test('persists letterCase, letterPromptMode, and numberRange round-trip', () {
    final store = _RecordingSettingsStore();
    final controller = ActivitySettingsController(settings: store);
    addTearDown(controller.dispose);

    controller.setLetterCase(LetterCase.upperAndLower);
    controller.setLetterPromptMode(LetterPromptMode.phonicsSound);
    controller.setNumberRange(NumberRange.oneToTen);

    expect(
      store.getString(ActivitySettingsKeys.letterCase),
      equals('upperAndLower'),
    );
    expect(
      store.getString(ActivitySettingsKeys.letterPromptMode),
      equals('phonicsSound'),
    );
    expect(
      store.getString(ActivitySettingsKeys.numberRange),
      equals('oneToTen'),
    );

    final restored = ActivitySettingsController(settings: store);
    addTearDown(restored.dispose);

    expect(restored.letterCase, equals(LetterCase.upperAndLower));
    expect(restored.letterPromptMode, equals(LetterPromptMode.phonicsSound));
    expect(restored.numberRange, equals(NumberRange.oneToTen));

    restored.setLetterCase(LetterCase.lowercase);
    expect(
      store.getString(ActivitySettingsKeys.letterCase),
      equals('lowercase'),
    );
  });

  test(
    'falls back safely to defaults on unknown or corrupt stored strings with zero writes',
    () {
      final store = _RecordingSettingsStore()
        ..setString(ActivitySettingsKeys.letterCase, 'BOGUS_CASE')
        ..setString(ActivitySettingsKeys.letterPromptMode, '123-corrupt')
        ..setString(ActivitySettingsKeys.numberRange, '');
      store.writeCount = 0;

      final controller = ActivitySettingsController(settings: store);
      addTearDown(controller.dispose);

      expect(controller.letterCase, equals(LetterCase.uppercase));
      expect(controller.letterPromptMode, equals(LetterPromptMode.letterName));
      expect(controller.numberRange, equals(NumberRange.oneToFive));
      expect(store.writeCount, equals(0));
    },
  );

  test('notifies listeners only when a setting value actually changes', () {
    final store = _RecordingSettingsStore();
    final controller = ActivitySettingsController(settings: store);
    addTearDown(controller.dispose);

    var notifications = 0;
    controller.addListener(() => notifications++);

    // No-op writes do not notify or persist.
    controller.setLetterCase(LetterCase.uppercase);
    controller.setLetterPromptMode(LetterPromptMode.letterName);
    controller.setNumberRange(NumberRange.oneToFive);
    expect(notifications, equals(0));
    expect(store.writeCount, equals(0));

    // Real changes notify once each.
    controller.setLetterCase(LetterCase.lowercase);
    controller.setLetterPromptMode(LetterPromptMode.phonicsSound);
    controller.setNumberRange(NumberRange.oneToTen);
    expect(notifications, equals(3));
    expect(store.writeCount, equals(3));
  });
}
