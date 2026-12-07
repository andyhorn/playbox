import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/parent_corner_overlay.dart';
import 'package:playbox/ui/storybook_palette.dart';

class _FixedClock implements Clock {
  @override
  DateTime now() => DateTime(2026, 12, 7, 18);
}

void main() {
  testWidgets('parent corner icons and dividers use storybook colors', (
    tester,
  ) async {
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: _FixedClock(),
    );
    addTearDown(settings.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: ParentCornerOverlay(settings: settings, onClose: () {}),
      ),
    );

    final quietIcon = find.byIcon(Icons.notifications_off_rounded);
    final iconColor = tester
        .widget<RichText>(
          find.descendant(of: quietIcon, matching: find.byType(RichText)),
        )
        .text
        .style
        ?.color;
    expect(iconColor, StorybookPalette.deepWalnut);

    final dividerContext = tester.element(find.byType(Divider).first);
    expect(
      DividerTheme.of(dividerContext).color,
      StorybookPalette.deepWalnut.withValues(alpha: 0.2),
    );
  });
}
