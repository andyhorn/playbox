import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/activity_settings_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/parent_corner_overlay.dart';
import 'package:playbox/ui/storybook_palette.dart';

class _FixedClock implements Clock {
  @override
  DateTime now() => DateTime(2026, 12, 7, 18);
}

class _AdvancingClock implements Clock {
  DateTime _now = DateTime(2026, 12, 7, 18);

  void advance(Duration delta) => _now = _now.add(delta);

  @override
  DateTime now() => _now;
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

  Future<ParentSettingsController> pumpOverlay(
    WidgetTester tester,
    Clock clock,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = InMemorySettingsStore();
    final settings = ParentSettingsController(settings: store, clock: clock);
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
    return settings;
  }

  testWidgets(
    'while a timed Wind-Down waits, Sleep Now shows beside Wake Up and sends the World to night at once',
    (tester) async {
      final clock = _AdvancingClock();
      final settings = await pumpOverlay(tester, clock);
      settings.startWindDown(const Duration(minutes: 10));
      clock.advance(const Duration(minutes: 10));
      settings.tick();
      await tester.pump();
      expect(settings.windDownActive, isTrue);
      expect(settings.windDownTriggeredImmediately, isFalse);

      expect(find.text('Wake Up'), findsOneWidget);
      final sleepNow = find.text('Sleep Now');
      expect(sleepNow, findsOneWidget);

      await tester.ensureVisible(sleepNow);
      await tester.tap(sleepNow);
      await tester.pump();

      expect(settings.windDownTriggeredImmediately, isTrue);
      expect(find.text('Wake Up'), findsOneWidget);
      expect(find.text('Sleep Now'), findsNothing);
    },
  );

  testWidgets('after Sleep Now, only Wake Up shows', (tester) async {
    final settings = await pumpOverlay(tester, _FixedClock());

    await tester.ensureVisible(find.text('Sleep Now'));
    await tester.tap(find.text('Sleep Now'));
    await tester.pump();

    expect(settings.windDownTriggeredImmediately, isTrue);
    expect(find.text('Wake Up'), findsOneWidget);
    expect(find.text('Sleep Now'), findsNothing);
  });
}
