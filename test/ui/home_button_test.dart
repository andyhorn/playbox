import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/storybook_palette.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }

  @override
  DateTime now() => _now;
}

BoxDecoration _readFaceDecoration(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.descendant(
      of: find.byType(HomeButton),
      matching: find.byType(DecoratedBox),
    ),
  );
  return box.decoration as BoxDecoration;
}

CircularProgressIndicator _readRing(WidgetTester tester) {
  return tester.widget<CircularProgressIndicator>(
    find.descendant(
      of: find.byType(HomeButton),
      matching: find.byType(CircularProgressIndicator),
    ),
  );
}

double _readScale(WidgetTester tester) {
  final transforms = tester.widgetList<Transform>(
    find.descendant(
      of: find.byType(HomeButton),
      matching: find.byType(Transform),
    ),
  );
  // Outer Transform is Transform.scale; inner Transforms are Transform.translate.
  return transforms.first.transform.storage[0];
}

void main() {
  testWidgets('renders warm storybook resting chrome with zero text', (
    tester,
  ) async {
    final clock = _FakeClock(DateTime(2026, 12, 9, 9, 0));

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: HomeButton(clock: clock, onReturnHome: () {}),
        ),
      ),
    );

    expect(find.byType(Text), findsNothing);
    expect(find.bySemanticsLabel('Home'), findsOneWidget);

    final decoration = _readFaceDecoration(tester);
    expect(
      decoration.color,
      StorybookPalette.paperCream.withValues(alpha: 0xEB / 0xFF),
    );
    final border = decoration.border! as Border;
    expect(border.top.color, StorybookPalette.deepWalnut);
    expect(border.top.width, 2.5);
    final ledge = decoration.boxShadow!.single;
    expect(ledge.color, StorybookPalette.birchLedge);
    expect(ledge.offset, const Offset(0, 3));

    final ring = _readRing(tester);
    expect(ring.value, equals(0.0));
    expect(
      ring.backgroundColor,
      StorybookPalette.deepWalnut.withValues(alpha: 0x1A / 0xFF),
    );
    expect(_readScale(tester), closeTo(1.0, 0.001));
  });

  for (final (viewport, expectedOuter, expectedFace) in [
    (const Size(1366, 1024), 112.0, 88.0),
    (const Size(667, 375), 68.0, 44.0),
  ]) {
    testWidgets('uses $expectedOuter outer size at $viewport', (tester) async {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: HomeButton(
              clock: _FakeClock(DateTime(2026, 12, 9, 9, 0)),
              onReturnHome: () {},
            ),
          ),
        ),
      );

      final buttonRect = tester.getRect(find.byType(HomeButton));
      final faceRect = tester.getRect(
        find.descendant(
          of: find.byType(HomeButton),
          matching: find.byType(DecoratedBox),
        ),
      );
      final ringRect = tester.getRect(find.byType(CircularProgressIndicator));

      expect(buttonRect.size, Size(expectedOuter, expectedOuter));
      expect(faceRect.size, Size(expectedFace, expectedFace));
      expect(ringRect, buttonRect);
    });
  }

  testWidgets(
    'first tap arms with marigold glow and countdown ring; second tap within window returns home',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 9, 9, 0));
      var returnCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: HomeButton(clock: clock, onReturnHome: () => returnCount++),
          ),
        ),
      );

      await tester.tap(find.byType(HomeButton));
      await tester.pump();

      expect(returnCount, equals(0));
      expect(_readFaceDecoration(tester).color, StorybookPalette.marigoldOchre);
      expect(_readRing(tester).value, equals(1.0));
      expect(_readScale(tester), greaterThan(1.0));

      clock.advance(const Duration(milliseconds: 1500));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_readRing(tester).value, closeTo(0.5, 0.05));
      expect(returnCount, equals(0));

      await tester.tap(find.byType(HomeButton));
      await tester.pump();
      expect(returnCount, equals(1));
      expect(_readRing(tester).value, equals(0.0));
    },
  );

  testWidgets('single accidental tap expires after 3 seconds without exiting', (
    tester,
  ) async {
    final clock = _FakeClock(DateTime(2026, 12, 9, 9, 0));
    var returnCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: HomeButton(clock: clock, onReturnHome: () => returnCount++),
        ),
      ),
    );

    await tester.tap(find.byType(HomeButton));
    await tester.pump();
    expect(_readRing(tester).value, equals(1.0));

    clock.advance(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 16));

    expect(returnCount, equals(0));
    expect(_readRing(tester).value, equals(0.0));
    expect(
      _readFaceDecoration(tester).color,
      StorybookPalette.paperCream.withValues(alpha: 0xEB / 0xFF),
    );

    // Tapping again after expiration only re-arms; does not return home.
    await tester.tap(find.byType(HomeButton));
    await tester.pump();
    expect(returnCount, equals(0));
    expect(_readRing(tester).value, equals(1.0));
  });

  testWidgets('dragging off the button cancels without arming or exiting', (
    tester,
  ) async {
    final clock = _FakeClock(DateTime(2026, 12, 9, 9, 0));
    var returnCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: HomeButton(clock: clock, onReturnHome: () => returnCount++),
        ),
      ),
    );

    final center = tester.getCenter(find.byType(HomeButton));
    final gesture = await tester.startGesture(center);
    await tester.pump();
    expect(_readFaceDecoration(tester).color, StorybookPalette.birchWood);

    await gesture.moveTo(center + const Offset(150, 150));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(returnCount, equals(0));
    expect(_readRing(tester).value, equals(0.0));
  });

  testWidgets(
    'simultaneous second finger on Home button does not double-trigger exit',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 12, 9, 9, 0));
      var returnCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: HomeButton(clock: clock, onReturnHome: () => returnCount++),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(HomeButton));
      final firstFinger = await tester.startGesture(center);
      await tester.pump();
      final secondFinger = await tester.startGesture(center);
      await tester.pump();
      await secondFinger.up();
      await tester.pump();
      await firstFinger.up();
      await tester.pump();

      // Counts as only one tap (arms cleanly, does not exit).
      expect(returnCount, equals(0));
      expect(_readRing(tester).value, equals(1.0));
    },
  );

  testWidgets(
    'reduce motion suppresses armed scale bounce while keeping highlight',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      final clock = _FakeClock(DateTime(2026, 12, 9, 9, 0));
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: HomeButton(clock: clock, onReturnHome: () {}),
          ),
        ),
      );

      await tester.tap(find.byType(HomeButton));
      await tester.pump();

      expect(_readFaceDecoration(tester).color, StorybookPalette.marigoldOchre);
      expect(_readRing(tester).value, equals(1.0));
      expect(_readScale(tester), closeTo(1.0, 0.001));
    },
  );

  testWidgets('disposing while armed stops ticker cleanly', (tester) async {
    final clock = _FakeClock(DateTime(2026, 12, 9, 9, 0));
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: HomeButton(clock: clock, onReturnHome: () {}),
        ),
      ),
    );

    await tester.tap(find.byType(HomeButton));
    await tester.pump();
    expect(_readRing(tester).value, equals(1.0));

    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    expect(tester.takeException(), isNull);
  });
}
