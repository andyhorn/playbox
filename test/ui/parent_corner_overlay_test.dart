import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/config/dev_flags.dart';
import 'package:playbox/controllers/activity_settings_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/app_version_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/parent_corner_overlay.dart';
import 'package:playbox/ui/storybook_palette.dart';

class _FixedClock implements Clock {
  @override
  DateTime now() => DateTime(2026, 12, 7, 18);
}

void main() {
  testWidgets('Ambient Soundscapes switch sits between Quiet Mode and Wind-Down and toggles the setting', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = InMemorySettingsStore();
    final settings = ParentSettingsController(
      settings: store,
      clock: _FixedClock(),
    );
    final activitySettings = ActivitySettingsController(settings: store);
    addTearDown(settings.dispose);
    addTearDown(activitySettings.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: ParentCornerOverlay(
          settings: settings,
          activitySettings: activitySettings,
          onClose: () {},
        ),
      ),
    );

    final ambient = find.byKey(const ValueKey('ambientSoundscapesSwitch'));
    expect(ambient, findsOneWidget);
    expect(tester.widget<SwitchListTile>(ambient).value, isTrue);
    final quietY = tester.getTopLeft(find.byKey(const ValueKey('quietModeSwitch'))).dy;
    final ambientY = tester.getTopLeft(ambient).dy;
    final windDownY = tester.getTopLeft(find.text('Wind-Down').first).dy;
    expect(quietY, lessThan(ambientY));
    expect(ambientY, lessThan(windDownY));

    await tester.tap(ambient);
    await tester.pump();
    expect(settings.ambientSoundscapesEnabled, isFalse);
  });

  testWidgets('parent corner icons and dividers use storybook colors', (
    tester,
  ) async {
    final store = InMemorySettingsStore();
    final settings = ParentSettingsController(
      settings: store,
      clock: _FixedClock(),
    );
    final activitySettings = ActivitySettingsController(settings: store);
    addTearDown(settings.dispose);
    addTearDown(activitySettings.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: ParentCornerOverlay(
          settings: settings,
          activitySettings: activitySettings,
          onClose: () {},
        ),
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

  testWidgets(
    'displays Audio & Wind-Down with updated Quiet Mode subtitle and Activities segmented controls',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = InMemorySettingsStore();
      final settings = ParentSettingsController(
        settings: store,
        clock: _FixedClock(),
      );
      final activitySettings = ActivitySettingsController(settings: store);
      addTearDown(settings.dispose);
      addTearDown(activitySettings.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: ParentCornerOverlay(
            settings: settings,
            activitySettings: activitySettings,
            devFlags: DevFlags.allEnabled,
            onClose: () {},
          ),
        ),
      );

      expect(find.text('Audio & Wind-Down'), findsOneWidget);
      expect(
        find.text(
          'Silences loud alerts and softens sounds, voices, and sparkles',
        ),
        findsOneWidget,
      );

      expect(find.text('Activities'), findsOneWidget);
      expect(find.text('Letter Case'), findsOneWidget);
      expect(
        find.text('Letters shown on Letter Find tiles'),
        findsOneWidget,
      );
      expect(find.text('ABC'), findsOneWidget);
      expect(find.text('Aa'), findsOneWidget);
      expect(find.text('abc'), findsOneWidget);

      expect(find.text('Letter Prompt Mode'), findsOneWidget);
      expect(
        find.text('Ask "Find B" vs. "Find /b/" (always reinforces both)'),
        findsOneWidget,
      );
      expect(find.text('Letter Names'), findsOneWidget);
      expect(find.text('Phonics Sounds'), findsOneWidget);

      expect(find.text('Number Range'), findsOneWidget);
      expect(
        find.text('Applies to Number Find and Count Play'),
        findsOneWidget,
      );
      expect(find.text('1–5'), findsOneWidget);
      expect(find.text('1–10'), findsOneWidget);

      // Tap each segmented control and verify controller & persistence update.
      await tester.tap(find.text('Aa'));
      await tester.pump();
      expect(activitySettings.letterCase, equals(LetterCase.upperAndLower));
      expect(
        store.getString(ActivitySettingsKeys.letterCase),
        equals('upperAndLower'),
      );

      await tester.tap(find.text('abc'));
      await tester.pump();
      expect(activitySettings.letterCase, equals(LetterCase.lowercase));

      await tester.tap(find.text('Phonics Sounds'));
      await tester.pump();
      expect(
        activitySettings.letterPromptMode,
        equals(LetterPromptMode.phonicsSound),
      );
      expect(
        store.getString(ActivitySettingsKeys.letterPromptMode),
        equals('phonicsSound'),
      );

      await tester.ensureVisible(find.text('1–10'));
      await tester.pump();
      await tester.tap(find.text('1–10'));
      await tester.pump();
      expect(activitySettings.numberRange, equals(NumberRange.oneToTen));
      expect(
        store.getString(ActivitySettingsKeys.numberRange),
        equals('oneToTen'),
      );
    },
  );

  Future<void> pumpOverlayWithFlags(
    WidgetTester tester, {
    DevFlags devFlags = DevFlags.fromEnvironment,
  }) async {
    final store = InMemorySettingsStore();
    final settings = ParentSettingsController(
      settings: store,
      clock: _FixedClock(),
    );
    final activitySettings = ActivitySettingsController(settings: store);
    addTearDown(settings.dispose);
    addTearDown(activitySettings.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: ParentCornerOverlay(
          settings: settings,
          activitySettings: activitySettings,
          devFlags: devFlags,
          onClose: () {},
        ),
      ),
    );
  }

  testWidgets('shows the app version as a footer when provided', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = InMemorySettingsStore();
    final settings = ParentSettingsController(
      settings: store,
      clock: _FixedClock(),
    );
    final activitySettings = ActivitySettingsController(settings: store);
    addTearDown(settings.dispose);
    addTearDown(activitySettings.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: ParentCornerOverlay(
          settings: settings,
          activitySettings: activitySettings,
          appVersion: const AppVersion(version: '1.0.0', buildNumber: '1'),
          onClose: () {},
        ),
      ),
    );

    final footer = find.text('Version 1.0.0+1');
    expect(footer, findsOneWidget);
    await tester.ensureVisible(footer);
    await tester.pump();
    // The footer sits below the last setting.
    expect(
      tester.getTopLeft(footer).dy,
      greaterThan(tester.getTopLeft(find.text('Wind-Down').first).dy),
    );
  });

  testWidgets('hides the version footer when no app version is provided', (
    tester,
  ) async {
    final store = InMemorySettingsStore();
    final settings = ParentSettingsController(
      settings: store,
      clock: _FixedClock(),
    );
    final activitySettings = ActivitySettingsController(settings: store);
    addTearDown(settings.dispose);
    addTearDown(activitySettings.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: ParentCornerOverlay(
          settings: settings,
          activitySettings: activitySettings,
          onClose: () {},
        ),
      ),
    );

    expect(find.textContaining('Version '), findsNothing);
  });

  testWidgets('hides Activities section when all activity flags are off', (
    tester,
  ) async {
    await pumpOverlayWithFlags(tester);

    expect(find.text('Audio & Wind-Down'), findsOneWidget);
    expect(find.text('Activities'), findsNothing);
    expect(find.text('Letter Case'), findsNothing);
    expect(find.text('Letter Prompt Mode'), findsNothing);
    expect(find.text('Number Range'), findsNothing);
  });

  testWidgets('shows only letter controls when only Letter Find is enabled', (
    tester,
  ) async {
    await pumpOverlayWithFlags(
      tester,
      devFlags: const DevFlags(showLetterFind: true),
    );

    expect(find.text('Activities'), findsOneWidget);
    expect(find.text('Letter Case'), findsOneWidget);
    expect(find.text('Letter Prompt Mode'), findsOneWidget);
    expect(find.text('Number Range'), findsNothing);
  });

  testWidgets('shows only number controls when only Count Play is enabled', (
    tester,
  ) async {
    await pumpOverlayWithFlags(
      tester,
      devFlags: const DevFlags(showCountPlay: true),
    );

    expect(find.text('Activities'), findsOneWidget);
    expect(find.text('Letter Case'), findsNothing);
    expect(find.text('Letter Prompt Mode'), findsNothing);
    expect(find.text('Number Range'), findsOneWidget);
  });
}
