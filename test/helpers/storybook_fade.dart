import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/ui/storybook_fade.dart';

/// Pumps past the storybook fade so the incoming screen is fully interactive.
///
/// Call after a plain `pump()` has built the transition: the fade runs on the
/// vsync ticker, while hold progress runs on the injected `Clock`.
Future<void> pumpStorybookFade(WidgetTester tester) {
  return tester.pump(kStorybookFadeDuration + const Duration(milliseconds: 16));
}
