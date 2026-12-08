import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/hold_ring_button.dart';
import 'package:playbox/ui/home_hold_button.dart';
import 'package:playbox/ui/parent_gate_button.dart';
import 'package:playbox/ui/storybook_palette.dart';

class _FixedClock implements Clock {
  @override
  DateTime now() => DateTime(2026);
}

Future<BoxDecoration> _pumpAndReadFace(
  WidgetTester tester, {
  bool showShadow = true,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: HoldRingButton(
          clock: _FixedClock(),
          duration: const Duration(seconds: 1),
          semanticsLabel: 'Test',
          icon: Icons.home_rounded,
          onCompleted: () {},
          showShadow: showShadow,
        ),
      ),
    ),
  );
  final box = tester.widget<DecoratedBox>(
    find.descendant(
      of: find.byType(HoldRingButton),
      matching: find.byType(DecoratedBox),
    ),
  );
  return box.decoration as BoxDecoration;
}

void main() {
  testWidgets('draws walnut border and birch ledge by default', (tester) async {
    final decoration = await _pumpAndReadFace(tester);

    final border = decoration.border! as Border;
    expect(border.top.color, StorybookPalette.deepWalnut);
    expect(border.top.width, 2.5);
    final ledge = decoration.boxShadow!.single;
    expect(ledge.color, StorybookPalette.birchLedge);
    expect(ledge.offset, const Offset(0, 3));
    expect(ledge.blurRadius, 0);
  });

  testWidgets('draws no ledge when showShadow is false', (tester) async {
    final decoration = await _pumpAndReadFace(tester, showShadow: false);

    expect(decoration.boxShadow, isNull);
    expect(decoration.border, isNotNull);
  });

  testWidgets('derives face and ring track defaults from palette tokens', (
    tester,
  ) async {
    final decoration = await _pumpAndReadFace(tester);

    expect(
      decoration.color,
      StorybookPalette.paperCream.withValues(alpha: 0xEB / 0xFF),
    );
    final indicator = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(
      indicator.backgroundColor,
      StorybookPalette.deepWalnut.withValues(alpha: 0x1A / 0xFF),
    );
  });

  testWidgets('draws the progress ring outside the face with a gap', (
    tester,
  ) async {
    await _pumpAndReadFace(tester);

    final faceRect = tester.getRect(
      find.descendant(
        of: find.byType(HoldRingButton),
        matching: find.byType(DecoratedBox),
      ),
    );
    final ringRect = tester.getRect(find.byType(CircularProgressIndicator));
    final buttonRect = tester.getRect(find.byType(HoldRingButton));

    expect(faceRect.width, 88);
    expect(ringRect.center, faceRect.center);
    expect(ringRect.width, greaterThan(faceRect.width + 2 * 4));
    expect(ringRect.contains(faceRect.topLeft), isTrue);
    expect(ringRect.contains(faceRect.bottomRight), isTrue);
    expect(buttonRect.size, const Size(112, 112));
    expect(ringRect, buttonRect);
    final indicator = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(indicator.strokeWidth, 8);
    expect(indicator.strokeAlign, CircularProgressIndicator.strokeAlignInside);
    final paintedInnerRadius = ringRect.width / 2 - indicator.strokeWidth!;
    expect(paintedInnerRadius - faceRect.width / 2, 4);
  });

  for (final (viewport, homeOuter, gateOuter) in [
    (const Size(1366, 1024), 112.0, 100.0),
    (const Size(667, 375), 68.0, 56.0),
  ]) {
    testWidgets('Home and Parent Gate outer sizes at $viewport', (
      tester,
    ) async {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Row(
            children: [
              HomeHoldButton(clock: _FixedClock(), onReturnHome: () {}),
              ParentGateButton(clock: _FixedClock(), onUnlocked: () {}),
            ],
          ),
        ),
      );

      expect(
        tester.getSize(find.byType(HomeHoldButton)),
        Size(homeOuter, homeOuter),
      );
      expect(
        tester.getSize(find.byType(ParentGateButton)),
        Size(gateOuter, gateOuter),
      );
    });
  }
}
