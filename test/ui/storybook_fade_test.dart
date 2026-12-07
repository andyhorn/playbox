import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/ui/storybook_fade.dart';

void main() {
  late AnimationController controller;

  setUp(() {
    controller = AnimationController(
      vsync: const TestVSync(),
      duration: kStorybookFadeDuration,
    );
  });

  tearDown(() => controller.dispose());

  Future<void> pumpFade(WidgetTester tester) {
    return tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StorybookFadeTransition(
          animation: controller,
          child: const SizedBox.expand(),
        ),
      ),
    );
  }

  bool pointerIgnored(WidgetTester tester) {
    return tester
        .widget<IgnorePointer>(
          find.descendant(
            of: find.byType(StorybookFadeTransition),
            matching: find.byType(IgnorePointer),
          ),
        )
        .ignoring;
  }

  bool semanticsExcluded(WidgetTester tester) {
    return tester
        .widget<ExcludeSemantics>(
          find.descendant(
            of: find.byType(StorybookFadeTransition),
            matching: find.byType(ExcludeSemantics),
          ),
        )
        .excluding;
  }

  testWidgets('ignores pointer below 0.5 while moving forward', (tester) async {
    unawaited(controller.forward());
    controller.value = 0.4;
    await pumpFade(tester);

    expect(controller.status, AnimationStatus.forward);
    expect(pointerIgnored(tester), isTrue);
    expect(semanticsExcluded(tester), isFalse);
  });

  testWidgets('is interactive at 0.5 while moving forward', (tester) async {
    unawaited(controller.forward());
    controller.value = 0.5;
    await pumpFade(tester);

    expect(controller.status, AnimationStatus.forward);
    expect(pointerIgnored(tester), isFalse);
    expect(semanticsExcluded(tester), isFalse);
  });

  testWidgets('is interactive when completed', (tester) async {
    controller.value = 1;
    await pumpFade(tester);

    expect(controller.status, AnimationStatus.completed);
    expect(pointerIgnored(tester), isFalse);
    expect(semanticsExcluded(tester), isFalse);
  });

  testWidgets('ignores pointer and excludes semantics while reversing', (
    tester,
  ) async {
    controller.value = 1;
    unawaited(controller.reverse());
    controller.value = 0.9;
    await pumpFade(tester);

    expect(controller.status, AnimationStatus.reverse);
    expect(pointerIgnored(tester), isTrue);
    expect(semanticsExcluded(tester), isTrue);
  });

  testWidgets('ignores pointer and excludes semantics when dismissed', (
    tester,
  ) async {
    controller.value = 0;
    await pumpFade(tester);

    expect(controller.status, AnimationStatus.dismissed);
    expect(pointerIgnored(tester), isTrue);
    expect(semanticsExcluded(tester), isTrue);
  });

  testWidgets('rebuilds as the animation advances', (tester) async {
    unawaited(controller.forward());
    await pumpFade(tester);
    expect(pointerIgnored(tester), isTrue);

    controller.value = 0.75;
    await tester.pump();

    expect(pointerIgnored(tester), isFalse);
  });
}
