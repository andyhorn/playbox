import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/hold_controller.dart';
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
  test('progress fills proportionally over 0.8 seconds and completes once', () {
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0, 0));
    var completions = 0;
    final hold = HoldController(
      clock: clock,
      duration: const Duration(milliseconds: 800),
      onCompleted: () => completions++,
    );

    expect(hold.isHolding, isFalse);
    expect(hold.progress, equals(0.0));
    expect(hold.isCompleted, isFalse);

    hold.beginHold();
    expect(hold.isHolding, isTrue);
    expect(hold.progress, equals(0.0));

    clock.advance(const Duration(milliseconds: 400));
    hold.advance();
    expect(hold.progress, closeTo(0.5, 0.001));
    expect(hold.isCompleted, isFalse);
    expect(completions, equals(0));

    clock.advance(const Duration(milliseconds: 400));
    hold.advance();
    expect(hold.progress, equals(1.0));
    expect(hold.isCompleted, isTrue);
    expect(completions, equals(1));

    // Additional ticks while still held do not re-trigger completion.
    clock.advance(const Duration(milliseconds: 200));
    hold.advance();
    expect(completions, equals(1));
  });

  test('releasing early cancels and resets progress without completing', () {
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0, 0));
    var completions = 0;
    final hold = HoldController(
      clock: clock,
      duration: const Duration(milliseconds: 800),
      onCompleted: () => completions++,
    );

    hold.beginHold();
    clock.advance(const Duration(milliseconds: 700));
    hold.advance();
    expect(hold.progress, closeTo(0.875, 0.001));
    expect(completions, equals(0));

    hold.cancel();
    expect(hold.isHolding, isFalse);
    expect(hold.progress, equals(0.0));
    expect(hold.isCompleted, isFalse);
    expect(completions, equals(0));

    // Ticking after cancel does nothing until held again.
    clock.advance(const Duration(milliseconds: 500));
    hold.advance();
    expect(hold.progress, equals(0.0));
    expect(completions, equals(0));
  });
}
