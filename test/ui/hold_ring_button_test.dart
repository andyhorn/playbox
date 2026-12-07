import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/hold_ring_button.dart';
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
}
