import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/tap_confirm_controller.dart';
import 'package:playbox/ports/clock.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }

  @override
  DateTime now() => _now;
}

void main() {
  test('first tap arms and second tap within window confirms once', () {
    final clock = _FakeClock(DateTime(2026, 12, 9, 9, 0, 0));
    var confirmations = 0;
    final controller = TapConfirmController(
      clock: clock,
      armDuration: const Duration(seconds: 3),
      onConfirmed: () => confirmations++,
    );
    addTearDown(controller.dispose);

    expect(controller.isArmed, isFalse);
    expect(controller.remainingProgress, equals(0.0));
    expect(controller.elapsed, equals(Duration.zero));
    expect(controller.isConfirmed, isFalse);

    controller.tap();
    expect(controller.isArmed, isTrue);
    expect(controller.remainingProgress, equals(1.0));
    expect(controller.isConfirmed, isFalse);
    expect(confirmations, equals(0));

    clock.advance(const Duration(milliseconds: 1500));
    controller.advance();
    expect(controller.isArmed, isTrue);
    expect(controller.remainingProgress, closeTo(0.5, 0.001));
    expect(controller.elapsed, equals(const Duration(milliseconds: 1500)));
    expect(confirmations, equals(0));

    controller.tap();
    expect(controller.isArmed, isFalse);
    expect(controller.remainingProgress, equals(0.0));
    expect(controller.elapsed, equals(Duration.zero));
    expect(controller.isConfirmed, isTrue);
    expect(confirmations, equals(1));
  });

  test('countdown expiration via advance disarms without confirming', () {
    final clock = _FakeClock(DateTime(2026, 12, 9, 9, 0, 0));
    var confirmations = 0;
    final controller = TapConfirmController(
      clock: clock,
      armDuration: const Duration(seconds: 3),
      onConfirmed: () => confirmations++,
    );
    addTearDown(controller.dispose);

    controller.tap();
    clock.advance(const Duration(seconds: 3));
    controller.advance();

    expect(controller.isArmed, isFalse);
    expect(controller.remainingProgress, equals(0.0));
    expect(controller.isConfirmed, isFalse);
    expect(confirmations, equals(0));

    // A later tap arms again instead of confirming immediately.
    controller.tap();
    expect(controller.isArmed, isTrue);
    expect(controller.remainingProgress, equals(1.0));
    expect(confirmations, equals(0));
  });

  test('tap after armDuration elapsed without intermediate advance re-arms instead of confirming', () {
    final clock = _FakeClock(DateTime(2026, 12, 9, 9, 0, 0));
    var confirmations = 0;
    final controller = TapConfirmController(
      clock: clock,
      armDuration: const Duration(seconds: 3),
      onConfirmed: () => confirmations++,
    );
    addTearDown(controller.dispose);

    controller.tap();
    clock.advance(const Duration(milliseconds: 3500));
    controller.tap();

    expect(controller.isArmed, isTrue);
    expect(controller.remainingProgress, equals(1.0));
    expect(controller.isConfirmed, isFalse);
    expect(confirmations, equals(0));

    clock.advance(const Duration(milliseconds: 500));
    controller.tap();
    expect(confirmations, equals(1));
  });

  test('reset clears armed and confirmed state cleanly', () {
    final clock = _FakeClock(DateTime(2026, 12, 9, 9, 0, 0));
    final controller = TapConfirmController(
      clock: clock,
      armDuration: const Duration(seconds: 3),
    );
    addTearDown(controller.dispose);

    controller.tap();
    clock.advance(const Duration(seconds: 1));
    controller.advance();
    expect(controller.isArmed, isTrue);

    controller.reset();
    expect(controller.isArmed, isFalse);
    expect(controller.remainingProgress, equals(0.0));
    expect(controller.elapsed, equals(Duration.zero));
    expect(controller.isConfirmed, isFalse);
  });

  test('backwards clock jump clamps progress to 1.0 without disarming', () {
    final clock = _FakeClock(DateTime(2026, 12, 9, 9, 0, 10));
    final controller = TapConfirmController(
      clock: clock,
      armDuration: const Duration(seconds: 3),
    );
    addTearDown(controller.dispose);

    controller.tap();
    clock.advance(const Duration(seconds: -2));
    controller.advance();

    expect(controller.isArmed, isTrue);
    expect(controller.remainingProgress, equals(1.0));
    expect(controller.elapsed, equals(Duration.zero));
  });
}
