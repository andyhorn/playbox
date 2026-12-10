import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';

BoxDecoration _overlayDecoration(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.descendant(
      of: find.byType(PaperGrainOverlay),
      matching: find.byType(DecoratedBox),
    ),
  );
  return box.decoration as BoxDecoration;
}

void main() {
  testWidgets('PaperGrainOverlay lets taps reach the widget underneath', (
    tester,
  ) async {
    var pointerDowns = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => pointerDowns++,
                child: const SizedBox.expand(),
              ),
            ),
            const Positioned.fill(child: PaperGrainOverlay()),
          ],
        ),
      ),
    );

    await tester.tapAt(tester.getCenter(find.byType(PaperGrainOverlay)));
    await tester.pump();

    expect(pointerDowns, 1);
  });

  testWidgets('PaperGrainOverlay defaults to worldGrainOpacity', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: PaperGrainOverlay(),
      ),
    );

    expect(_overlayDecoration(tester).image!.opacity, worldGrainOpacity);
  });

  testWidgets('PaperGrainOverlay uses a custom opacity when given', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: PaperGrainOverlay(opacity: 0.4),
      ),
    );

    expect(_overlayDecoration(tester).image!.opacity, 0.4);
  });
}
