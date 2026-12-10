import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/ui/home_button.dart';

/// Confirms returning to the Home Hub by tapping [HomeButton] twice.
Future<void> tapHomeToReturn(WidgetTester tester) async {
  final homeButton = find.byType(HomeButton);
  await tester.tap(homeButton);
  await tester.pump();
  await tester.tap(homeButton);
  await tester.pump();
}
