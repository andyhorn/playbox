import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }

  @override
  DateTime now() => _now;
}

class _RecordingSettingsStore extends InMemorySettingsStore {
  final List<String> writes = [];

  @override
  void setBool(String key, bool value) {
    writes.add(key);
    super.setBool(key, value);
  }
}

void main() {
  test('ambientSoundscapesEnabled defaults on, is never written on construction, and persists', () {
    final store = _RecordingSettingsStore();
    final clock = _FakeClock(DateTime(2026, 12, 6, 19, 0));

    final controller = ParentSettingsController(settings: store, clock: clock);
    expect(controller.ambientSoundscapesEnabled, isTrue);
    expect(store.writes, isNot(contains(ParentSettingsKeys.ambientSoundscapesEnabled)));

    controller.setAmbientSoundscapesEnabled(true);
    expect(store.writes, isNot(contains(ParentSettingsKeys.ambientSoundscapesEnabled)));

    var notified = 0;
    controller.addListener(() => notified++);
    controller.setAmbientSoundscapesEnabled(false);
    expect(controller.ambientSoundscapesEnabled, isFalse);
    expect(notified, equals(1));

    final restarted = ParentSettingsController(settings: store, clock: clock);
    expect(restarted.ambientSoundscapesEnabled, isFalse);
  });

  test('masterVolume defaults to 1.0, clamps to [0.0, 1.0], and persists across restarts', () {
    final store = InMemorySettingsStore();
    final clock = _FakeClock(DateTime(2026, 12, 6, 19, 0));

    final controller = ParentSettingsController(settings: store, clock: clock);
    expect(controller.masterVolume, equals(1.0));
    expect(controller.quietMode, isFalse);
    expect(controller.windDownActive, isFalse);
    expect(controller.windDownRemaining, isNull);

    controller.setMasterVolume(1.5);
    expect(controller.masterVolume, equals(1.0));

    controller.setMasterVolume(-0.2);
    expect(controller.masterVolume, equals(0.0));

    controller.setMasterVolume(0.35);
    expect(controller.masterVolume, equals(0.35));

    final restarted = ParentSettingsController(settings: store, clock: clock);
    expect(restarted.masterVolume, equals(0.35));
  });

  test('quietMode toggles and persists across restarts', () {
    final store = InMemorySettingsStore();
    final clock = _FakeClock(DateTime(2026, 12, 6, 19, 0));

    final controller = ParentSettingsController(settings: store, clock: clock);
    expect(controller.quietMode, isFalse);

    controller.setQuietMode(true);
    expect(controller.quietMode, isTrue);

    final restarted = ParentSettingsController(settings: store, clock: clock);
    expect(restarted.quietMode, isTrue);

    restarted.setQuietMode(false);
    expect(restarted.quietMode, isFalse);
    expect(
      ParentSettingsController(settings: store, clock: clock).quietMode,
      isFalse,
    );
  });

  test('Wind-Down countdown activates on expiry and persists across restarts', () {
    final store = InMemorySettingsStore();
    final clock = _FakeClock(DateTime(2026, 12, 6, 19, 0));

    final controller = ParentSettingsController(settings: store, clock: clock);
    controller.startWindDown(const Duration(minutes: 10));

    expect(controller.windDownActive, isFalse);
    expect(controller.windDownRemaining, equals(const Duration(minutes: 10)));

    clock.advance(const Duration(minutes: 4));
    controller.tick();
    expect(controller.windDownActive, isFalse);
    expect(controller.windDownRemaining, equals(const Duration(minutes: 6)));

    final restarted = ParentSettingsController(settings: store, clock: clock);
    expect(restarted.windDownActive, isFalse);
    expect(restarted.windDownRemaining, equals(const Duration(minutes: 6)));

    clock.advance(const Duration(minutes: 6));
    restarted.tick();
    expect(restarted.windDownActive, isTrue);
    expect(restarted.windDownRemaining, isNull);

    clock.advance(const Duration(minutes: 30));
    final afterRestart = ParentSettingsController(settings: store, clock: clock);
    expect(afterRestart.windDownActive, isTrue);
  });

  test('triggerWindDownNow activates Wind-Down immediately and persists', () {
    final store = InMemorySettingsStore();
    final clock = _FakeClock(DateTime(2026, 12, 6, 19, 30));

    final controller = ParentSettingsController(settings: store, clock: clock);
    controller.triggerWindDownNow();

    expect(controller.windDownActive, isTrue);
    expect(controller.windDownRemaining, isNull);

    final restarted = ParentSettingsController(settings: store, clock: clock);
    expect(restarted.windDownActive, isTrue);
  });

  test('wakeUp and cancelWindDown clear active and pending Wind-Down across restarts', () {
    final store = InMemorySettingsStore();
    final clock = _FakeClock(DateTime(2026, 12, 6, 19, 30));

    final controller = ParentSettingsController(settings: store, clock: clock);
    controller.triggerWindDownNow();
    expect(controller.windDownActive, isTrue);

    controller.wakeUp();
    expect(controller.windDownActive, isFalse);
    expect(controller.windDownRemaining, isNull);

    final restarted = ParentSettingsController(settings: store, clock: clock);
    expect(restarted.windDownActive, isFalse);

    restarted.startWindDown(const Duration(minutes: 15));
    expect(restarted.windDownRemaining, equals(const Duration(minutes: 15)));
    restarted.cancelWindDown();
    expect(restarted.windDownRemaining, isNull);
    expect(
      ParentSettingsController(settings: store, clock: clock).windDownRemaining,
      isNull,
    );
  });

  test('Wind-Down clears automatically when a new calendar day begins', () {
    final store = InMemorySettingsStore();
    final clock = _FakeClock(DateTime(2026, 12, 6, 20, 0));

    final controller = ParentSettingsController(settings: store, clock: clock);
    controller.triggerWindDownNow();
    expect(controller.windDownActive, isTrue);

    clock.advance(const Duration(hours: 3, minutes: 59));
    controller.tick();
    expect(controller.windDownActive, isTrue);

    clock.advance(const Duration(minutes: 2));
    controller.tick();
    expect(controller.windDownActive, isFalse);

    final nextDayController = ParentSettingsController(
      settings: store,
      clock: clock,
    );
    nextDayController.triggerWindDownNow();
    expect(nextDayController.windDownActive, isTrue);

    clock.advance(const Duration(days: 1));
    final morningRestart = ParentSettingsController(
      settings: store,
      clock: clock,
    );
    expect(morningRestart.windDownActive, isFalse);
  });

  test('pending Wind-Down scheduled near midnight clears on the next morning instead of activating', () {
    final store = InMemorySettingsStore();
    final clock = _FakeClock(DateTime(2026, 12, 6, 23, 50));

    final controller = ParentSettingsController(settings: store, clock: clock);
    controller.startWindDown(const Duration(minutes: 20));

    clock.advance(const Duration(hours: 8, minutes: 10));
    final morningRestart = ParentSettingsController(
      settings: store,
      clock: clock,
    );
    expect(morningRestart.windDownActive, isFalse);
    expect(morningRestart.windDownRemaining, isNull);
  });

  test('windDownTriggeredImmediately distinguishes immediate Sleep Now from scheduled countdown expiry', () {
    final store = InMemorySettingsStore();
    final clock = _FakeClock(DateTime(2026, 12, 6, 19, 0));

    final controller = ParentSettingsController(settings: store, clock: clock);
    expect(controller.windDownTriggeredImmediately, isFalse);

    // Scheduled countdown expiring sets windDownActive without setting immediate flag.
    controller.startWindDown(const Duration(minutes: 10));
    expect(controller.windDownTriggeredImmediately, isFalse);

    clock.advance(const Duration(minutes: 10));
    controller.tick();
    expect(controller.windDownActive, isTrue);
    expect(controller.windDownTriggeredImmediately, isFalse);

    // Explicit triggerWindDownNow sets windDownTriggeredImmediately to true.
    controller.triggerWindDownNow();
    expect(controller.windDownActive, isTrue);
    expect(controller.windDownTriggeredImmediately, isTrue);

    // wakeUp clears the immediate flag.
    controller.wakeUp();
    expect(controller.windDownActive, isFalse);
    expect(controller.windDownTriggeredImmediately, isFalse);

    // startWindDown and cancelWindDown keep immediate flag false.
    controller.triggerWindDownNow();
    expect(controller.windDownTriggeredImmediately, isTrue);
    controller.startWindDown(const Duration(minutes: 5));
    expect(controller.windDownTriggeredImmediately, isFalse);
    controller.cancelWindDown();
    expect(controller.windDownTriggeredImmediately, isFalse);
  });
}
